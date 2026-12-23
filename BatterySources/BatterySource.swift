public protocol BatterySource {
    func readings() async -> [Device]
}
