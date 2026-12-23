import BatterySources
import SwiftUI

struct PopoverOptions: Equatable {
    var lowThreshold = PreferenceDefault.lowThreshold
    var levelStyle = LevelStyle.circle
    var showsNames = true
    var showsPercentages = true
    var showsBolt = true
    var showsAge = true
}

struct DeviceCell: View {
    let device: Device
    let now: Date
    let options: PopoverOptions

    private var status: Device.Status { device.status(at: now, lowThreshold: options.lowThreshold) }

    var body: some View {
        VStack(spacing: 5) {
            switch options.levelStyle {
            case .circle: DeviceRing(device: device, status: status)
            case .line: DeviceTile(device: device, status: status)
            }
            if options.showsPercentages || (status == .charging && options.showsBolt) {
                HStack(spacing: 2) {
                    if status == .charging && options.showsBolt {
                        Image(systemName: "bolt.fill")
                            .font(.system(size: 9, weight: .medium))
                            .foregroundStyle(.green)
                    }
                    if options.showsPercentages {
                        Text("\(device.level)%")
                            .font(.system(size: 12, weight: .semibold))
                    }
                }
            }
            if options.showsNames {
                Text(device.name)
                    .font(.system(size: 10))
                    .foregroundStyle(status == .stale ? .orange : .secondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            if status == .stale && options.showsAge {
                Text(Duration.seconds(Int(now.timeIntervalSince(device.updatedAt))).formatted(.units(allowed: [.days, .hours, .minutes], width: .abbreviated, maximumUnitCount: 1)))
                    .font(.system(size: 10))
                    .foregroundStyle(.orange)
            }
        }
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

extension Device.Status {
    var tint: AnyShapeStyle {
        switch self {
        case .stale: AnyShapeStyle(.tertiary)
        case .charging: AnyShapeStyle(.green)
        case .low: AnyShapeStyle(.red)
        case .normal: AnyShapeStyle(.primary)
        }
    }
}

struct LevelRing: View {
    let level: Int
    let status: Device.Status
    let thickness: CGFloat

    var body: some View {
        ZStack {
            Circle()
                .inset(by: thickness / 2)
                .stroke(.quaternary, lineWidth: thickness)
            Circle()
                .inset(by: thickness / 2)
                .trim(from: 0, to: Double(level) / 100)
                .stroke(status.tint, lineWidth: thickness)
                .rotationEffect(.degrees(-90))
        }
    }
}

struct LevelLine: View {
    let level: Int
    let status: Device.Status
    let width: CGFloat
    let height: CGFloat

    var body: some View {
        Capsule()
            .fill(.quaternary)
            .frame(width: width, height: height)
            .overlay(alignment: .leading) {
                Capsule().fill(status.tint).frame(width: width * CGFloat(level) / 100)
            }
    }
}

struct DeviceRing: View {
    let device: Device
    let status: Device.Status

    var body: some View {
        ZStack {
            LevelRing(level: device.level, status: status, thickness: 4)
            Image(systemName: device.kind.symbol)
                .symbolRenderingMode(.monochrome)
                .font(.system(size: 19, weight: .medium))
                .frame(width: 30, height: 30)
        }
        .frame(width: 52, height: 52)
    }
}

struct DeviceTile: View {
    let device: Device
    let status: Device.Status

    var body: some View {
        VStack(spacing: 7) {
            Image(systemName: device.kind.symbol)
                .symbolRenderingMode(.monochrome)
                .font(.system(size: 21, weight: .medium))
            LevelLine(level: device.level, status: status, width: 34, height: 4)
        }
        .frame(width: 52, height: 52)
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 14))
    }
}

struct PinnedCard: View {
    let device: Device
    let now: Date
    let options: PopoverOptions

    var body: some View {
        let status = device.status(at: now, lowThreshold: options.lowThreshold)
        HStack(spacing: 12) {
            LevelRing(level: device.level, status: status, thickness: 4)
                .frame(width: 44, height: 44)
                .overlay {
                    Image(systemName: device.kind.symbol)
                        .symbolRenderingMode(.monochrome)
                        .font(.system(size: 17, weight: .medium))
                }
            VStack(alignment: .leading, spacing: 2) {
                Text(device.name).font(.system(size: 13, weight: .medium)).lineLimit(1)
                Text("Lowest level").font(.system(size: 11)).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Text("\(device.level)%")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(status == .low ? AnyShapeStyle(.red) : AnyShapeStyle(.primary))
        }
        .padding(12)
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 16))
        .padding(.horizontal, 4)
        .accessibilityElement(children: .combine)
    }
}
