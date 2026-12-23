import BatterySources
import SwiftUI

struct DeviceRow: View {
    let device: Device
    let now: Date
    let options: PopoverOptions

    private var status: Device.Status { device.status(at: now, lowThreshold: options.lowThreshold) }

    var body: some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 9)
                .fill(.quaternary)
                .frame(width: 32, height: 32)
                .overlay {
                    Image(systemName: device.kind.symbol)
                        .symbolRenderingMode(.monochrome)
                        .font(.system(size: 18, weight: .medium))
                }
            VStack(alignment: .leading, spacing: 2) {
                Text(device.name)
                    .font(.system(size: 13, weight: .medium))
                    .lineLimit(1)
                statusLine
            }
            Spacer(minLength: 0)
            switch options.levelStyle {
            case .circle:
                HStack(spacing: 8) {
                    if options.showsPercentages { percent }
                    LevelRing(level: device.level, status: status, thickness: 3.5)
                        .frame(width: 26, height: 26)
                }
            case .line:
                VStack(alignment: .trailing, spacing: 5) {
                    if options.showsPercentages { percent }
                    LevelLine(level: device.level, status: status, width: 56, height: 3)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
    }

    private var percent: some View {
        HStack(alignment: .firstTextBaseline, spacing: 1) {
            Text("\(device.level)")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(status == .low ? AnyShapeStyle(.red) : AnyShapeStyle(.primary))
            Text("%")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder private var statusLine: some View {
        HStack(spacing: 3) {
            switch status {
            case .charging:
                if options.showsBolt { Image(systemName: "bolt.fill").font(.system(size: 9, weight: .medium)).foregroundStyle(.green) }
                Text(device.isCharging ? "Charging" : "On power").foregroundStyle(.secondary)
            case .stale where options.showsAge:
                Text("\(Duration.seconds(Int(now.timeIntervalSince(device.updatedAt))).formatted(.units(allowed: [.days, .hours, .minutes], width: .abbreviated, maximumUnitCount: 1))) ago")
                    .foregroundStyle(.orange)
            case .low, .normal, .stale:
                Text("Connected").foregroundStyle(.secondary)
            }
        }
        .font(.system(size: 11))
    }
}
