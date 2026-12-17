import SwiftUI

struct TyreStatusStrip: View {
    let readings: [TyreReading]
    var embedded = false
    @Environment(\.appAccent) private var themeAccent
    @Environment(\.dynamicTypeSize) private var dynamicType
    @AppStorage("chery.tyrePressureUnit") private var unitRaw = TyrePressureUnit.bar.rawValue

    private var unit: TyrePressureUnit {
        TyrePressureUnit(rawValue: unitRaw) ?? .bar
    }

    private var gridColumns: [GridItem] {
        let count = dynamicType.isAccessibilitySize ? 2 : 4
        return Array(repeating: GridItem(.flexible(minimum: 0), spacing: 0), count: count)
    }

    var body: some View {
        LazyVGrid(columns: gridColumns, spacing: 12) {
            ForEach(readings) { tyre in
                TyreStatusCell(
                    tyre: tyre,
                    unit: unit,
                    accent: themeAccent,
                    accessibilitySize: dynamicType.isAccessibilitySize
                )
            }
        }
        .padding(.vertical, embedded ? 0 : 12)
        .background(
            Color.white.opacity(embedded ? 0 : 0.055),
            in: RoundedRectangle(cornerRadius: 18)
        )
    }
}

private struct TyreStatusCell: View {
    let tyre: TyreReading
    let unit: TyrePressureUnit
    let accent: Color
    let accessibilitySize: Bool

    private var titleFont: Font {
        accessibilitySize ? .caption : .system(size: 9)
    }

    private var pressureColor: Color {
        if tyre.warning == true { return .orange }
        if tyre.pressureKPa == nil { return .secondary }
        return accent
    }

    private var spokenDescription: String {
        tyre.title + "胎压 " + tyre.pressureText(unit: unit) + " " + unit.rawValue + "，胎温 " + tyre.temperatureText
    }

    var body: some View {
        VStack(spacing: 4) {
            titleRow
            pressureRow
                .foregroundStyle(pressureColor)
        }
        .padding(.horizontal, 10)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spokenDescription)
    }

    private var titleRow: some View {
        HStack(spacing: 3) {
            Text(tyre.title).foregroundStyle(.secondary)
            Spacer(minLength: 2)
            Text(tyre.temperatureText).foregroundStyle(.secondary)
        }
        .font(titleFont)
        .lineLimit(1)
        .minimumScaleFactor(0.8)
    }

    private var pressureRow: some View {
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            Text(tyre.pressureText(unit: unit))
                .font(.system(size: 17, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(unit.rawValue)
                .font(.system(size: 8))
                .foregroundStyle(.secondary)
                .fixedSize()
        }
    }
}
