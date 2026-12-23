import Foundation

/// The few MobileDevice entry points needed to read an iPhone, an iPad or a paired Apple Watch, the way Xcode reaches them.
nonisolated struct MobileDevice: Sendable {
    typealias Device = UnsafeMutableRawPointer
    typealias Notification = @convention(c) (UnsafeMutableRawPointer?, UnsafeMutableRawPointer?) -> Void
    typealias Subscribe = @convention(c) (Notification, UInt32, UInt32, UnsafeMutableRawPointer?, UnsafeMutablePointer<UnsafeMutableRawPointer?>, CFDictionary?) -> Int32
    typealias Call = @convention(c) (Device) -> Int32
    typealias CopyIdentifier = @convention(c) (Device) -> Unmanaged<CFString>?
    typealias CopyValue = @convention(c) (Device, CFString?, CFString?) -> Unmanaged<CFTypeRef>?
    typealias Retention = @convention(c) (UnsafeRawPointer) -> UnsafeRawPointer?

    let subscribe: Subscribe
    /// Absent, the subscription simply stays open.
    let unsubscribe: Call?
    let connect: Call, validatePairing: Call, startSession: Call, stopSession: Call, disconnect: Call
    let interfaceType: Call
    let copyIdentifier: CopyIdentifier
    let copyValue: CopyValue
    let retain: Retention
    let release: @convention(c) (UnsafeRawPointer) -> Void

    init?() {
        // The framework is private to Apple: if a macOS update removes or renames anything, this source reports nothing and the rest of the app is unaffected.
        guard let library = dlopen("/System/Library/PrivateFrameworks/MobileDevice.framework/MobileDevice", RTLD_NOW),
              let system = dlopen(nil, RTLD_NOW)
        else { return nil }
        func load<T>(_ handle: UnsafeMutableRawPointer, _ name: String, as _: T.Type) -> T? {
            dlsym(handle, name).map { unsafeBitCast($0, to: T.self) }
        }
        guard let subscribe = load(library, "AMDeviceNotificationSubscribeWithOptions", as: Subscribe.self),
              let connect = load(library, "AMDeviceConnect", as: Call.self),
              let validatePairing = load(library, "AMDeviceValidatePairing", as: Call.self),
              let startSession = load(library, "AMDeviceStartSession", as: Call.self),
              let stopSession = load(library, "AMDeviceStopSession", as: Call.self),
              let disconnect = load(library, "AMDeviceDisconnect", as: Call.self),
              let interfaceType = load(library, "AMDeviceGetInterfaceType", as: Call.self),
              let copyIdentifier = load(library, "AMDeviceCopyDeviceIdentifier", as: CopyIdentifier.self),
              let copyValue = load(library, "AMDeviceCopyValue", as: CopyValue.self),
              let retain = load(system, "CFRetain", as: Retention.self),
              let release = load(system, "CFRelease", as: (@convention(c) (UnsafeRawPointer) -> Void).self)
        else { return nil }
        self.subscribe = subscribe
        unsubscribe = load(library, "AMDeviceNotificationUnsubscribe", as: Call.self)
        self.connect = connect
        self.validatePairing = validatePairing
        self.startSession = startSession
        self.stopSession = stopSession
        self.disconnect = disconnect
        self.interfaceType = interfaceType
        self.copyIdentifier = copyIdentifier
        self.copyValue = copyValue
        self.retain = retain
        self.release = release
    }
}

/// Follows the iPhones, iPads and Apple Watches this Mac can reach, over USB or Wi-Fi, and keeps their last reading.
nonisolated final class IOSDeviceMonitor: @unchecked Sendable {
    static let shared = IOSDeviceMonitor()

    private struct Attachment {
        let id: String
        let interface: Int32
    }

    private static let usbmuxCompanionInterface: Int32 = 3
    private static let batteryDomain = "com.apple.mobile.battery"

    private let mobileDevice = MobileDevice()
    // Concurrent so that one device that does not answer cannot hold the others back; a device is never read twice at once.
    private let queue = DispatchQueue(label: "omnivolt.ios-devices", attributes: .concurrent)
    private let lock = NSLock()
    private var attachments: [MobileDevice.Device: Attachment] = [:]
    private var refreshing: Set<String> = []
    private var readings: [String: Device] = [:]
    private var timer: DispatchSourceTimer?
    private var notification: UnsafeMutableRawPointer?
    private var isRunning = false
    private var onReading: (@MainActor @Sendable () -> Void)?

    // Must run on the main thread: the framework delivers its notifications on the run loop of the thread that subscribed.
    func start(every interval: TimeInterval, onReading: (@MainActor @Sendable () -> Void)?) {
        guard let mobileDevice, notification == nil else { return }
        lock.withLock { (isRunning, self.onReading) = (true, onReading) }
        let options = ["NotificationOptionSearchForPairedDevices": true] as CFDictionary
        var subscription: UnsafeMutableRawPointer?
        guard mobileDevice.subscribe({ info, _ in IOSDeviceMonitor.shared.handle(info) }, 0, 0, nil, &subscription, options) == 0 else { return }
        notification = subscription

        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now() + interval, repeating: interval, leeway: .seconds(5))
        timer.setEventHandler { [self] in
            for id in lock.withLock({ Set(attachments.values.map(\.id)) }) { queue.async { [self] in refresh(id) } }
        }
        timer.resume()
        self.timer = timer
    }

    // On the main thread, as start.
    func stop() {
        // Without a way to unsubscribe it goes on: a second subscription would report every device twice.
        guard let mobileDevice, let notification, let unsubscribe = mobileDevice.unsubscribe else { return }
        timer?.cancel()
        timer = nil
        _ = unsubscribe(notification)
        self.notification = nil
        let left = lock.withLock {
            defer { (isRunning, attachments, readings, onReading) = (false, [:], [:], nil) }
            return Array(attachments.keys)
        }
        left.forEach { mobileDevice.release($0) }
    }

    func snapshot() -> [Device] {
        lock.withLock { Array(readings.values) }
    }

    private func handle(_ info: UnsafeMutableRawPointer?) {
        guard let info, let mobileDevice, let device = info.load(as: MobileDevice.Device?.self) else { return }
        // The notification record is { device, message, subscription }: message 1 is a device appearing, 2 one going away.
        let message = info.load(fromByteOffset: MemoryLayout<UnsafeMutableRawPointer>.size, as: UInt32.self)
        guard let id = mobileDevice.copyIdentifier(device)?.takeRetainedValue() as String? else { return }

        switch message {
        case 1:
            _ = mobileDevice.retain(device)
            // A device reachable over USB and Wi-Fi arrives as two objects with the same identifier: each is kept until its own disconnection.
            let previous = lock.withLock { attachments.updateValue(Attachment(id: id, interface: mobileDevice.interfaceType(device)), forKey: device) }
            if previous != nil { mobileDevice.release(device) }
            queue.async { [self] in refresh(id) }
        case 2:
            if lock.withLock({ attachments.removeValue(forKey: device) }) != nil { mobileDevice.release(device) }
        default:
            break
        }
    }

    private func refresh(_ id: String) {
        guard let mobileDevice else { return }
        // The device is retained under the lock, so a disconnection on the main thread cannot free it while it is being read.
        let claimed: (pointer: MobileDevice.Device, interface: Int32)? = lock.withLock {
            guard !refreshing.contains(id),
                  let best = attachments.filter({ $0.value.id == id }).min(by: { $0.value.interface < $1.value.interface })
            else { return nil }
            refreshing.insert(id)
            _ = mobileDevice.retain(best.key)
            return (best.key, best.value.interface)
        }
        guard let claimed else { return }
        let device = claimed.pointer
        defer {
            lock.withLock { _ = refreshing.remove(id) }
            mobileDevice.release(device)
        }
        guard mobileDevice.connect(device) == 0 else { return }
        defer { _ = mobileDevice.disconnect(device) }

        // A watch has no session with this Mac: its values are asked for one key at a time. A phone or a tablet needs a validated pairing and a session.
        let isWatch = claimed.interface == Self.usbmuxCompanionInterface
        if !isWatch {
            guard mobileDevice.validatePairing(device) == 0, mobileDevice.startSession(device) == 0 else { return }
        }
        defer { if !isWatch { _ = mobileDevice.stopSession(device) } }

        func value(_ domain: String?, _ key: String) -> CFTypeRef? {
            mobileDevice.copyValue(device, domain as CFString?, key as CFString)?.takeRetainedValue()
        }
        guard let product = value(nil, "ProductType") as? String, let kind = Device.Kind(productType: product),
              let level = (value(Self.batteryDomain, "BatteryCurrentCapacity") as? NSNumber)?.intValue
        else { return }
        let reading = Device(
            id: id,
            name: value(nil, "DeviceName") as? String ?? product,
            kind: kind,
            level: min(100, max(0, level)),
            isCharging: (value(Self.batteryDomain, "BatteryIsCharging") as? NSNumber)?.boolValue ?? false,
            isPluggedIn: (value(Self.batteryDomain, "ExternalConnected") as? NSNumber)?.boolValue ?? false,
            updatedAt: .now,
            connection: claimed.interface == 1 ? .usb : isWatch ? .viaPhone : .wifi
        )
        let changed: (@MainActor @Sendable () -> Void)? = lock.withLock {
            // Stopped while it was read.
            guard isRunning else { return nil }
            readings[id] = reading
            return onReading
        }
        if let changed { Task { @MainActor in changed() } }
    }
}

/// iPhones, iPads and Apple Watches paired with this Mac, by cable or Wi-Fi. A device that leaves keeps its last reading and its date.
public struct IOSDeviceBatterySource: BatterySource {
    /// Reads each device when it comes in reach, then at the given interval, and says so when a reading arrives.
    public init(every interval: TimeInterval = 60, onReading: (@MainActor @Sendable () -> Void)? = nil) {
        IOSDeviceMonitor.shared.start(every: interval, onReading: onReading)
    }

    /// Lets go of every device, for an app that stops showing them.
    public func stop() { IOSDeviceMonitor.shared.stop() }

    public func readings() async -> [Device] { IOSDeviceMonitor.shared.snapshot() }
}
