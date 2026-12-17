import PhotosUI
import SwiftUI

struct TyreAnchorPoint: Codable, Equatable {
    var x: Double
    var y: Double

    static func defaultPoint(for id: String) -> TyreAnchorPoint {
        switch id {
        case "backLeft": return TyreAnchorPoint(x: 0.16, y: 0.19)
        case "frontLeft": return TyreAnchorPoint(x: 0.78, y: 0.19)
        case "backRight": return TyreAnchorPoint(x: 0.16, y: 0.84)
        case "frontRight": return TyreAnchorPoint(x: 0.62, y: 0.84)
        default: return TyreAnchorPoint(x: 0.50, y: 0.50)
        }
    }
}

@MainActor
final class VehiclePhotoStore: ObservableObject {
    static let shared = VehiclePhotoStore()

    @Published private(set) var revision = 0

    private let defaults = UserDefaults.standard

    private init() {}

    func customImage(for vin: String) -> UIImage? {
        guard !vin.isEmpty, let url = imageURL(for: vin),
              let data = try? Data(contentsOf: url) else { return nil }
        return UIImage(data: data)
    }

    func saveCustomImage(_ data: Data, for vin: String) {
        guard !vin.isEmpty, let url = imageURL(for: vin),
              let image = UIImage(data: data),
              let png = image.pngData() else { return }
        try? png.write(to: url, options: .atomic)
        revision += 1
    }

    func removeCustomImage(for vin: String) {
        guard !vin.isEmpty, let url = imageURL(for: vin) else { return }
        try? FileManager.default.removeItem(at: url)
        revision += 1
    }

    func anchor(for tyreID: String, vin: String) -> TyreAnchorPoint {
        let map = loadAnchors(for: vin)
        return map[tyreID] ?? .defaultPoint(for: tyreID)
    }

    func setAnchor(_ point: TyreAnchorPoint, for tyreID: String, vin: String) {
        guard !vin.isEmpty else { return }
        var map = loadAnchors(for: vin)
        map[tyreID] = TyreAnchorPoint(
            x: min(max(point.x, 0.08), 0.92),
            y: min(max(point.y, 0.10), 0.90)
        )
        if let data = try? JSONEncoder().encode(map) {
            defaults.set(data, forKey: anchorsKey(for: vin))
        }
        revision += 1
    }

    func resetAnchors(for vin: String) {
        guard !vin.isEmpty else { return }
        defaults.removeObject(forKey: anchorsKey(for: vin))
        revision += 1
    }

    private func loadAnchors(for vin: String) -> [String: TyreAnchorPoint] {
        guard !vin.isEmpty,
              let data = defaults.data(forKey: anchorsKey(for: vin)),
              let decoded = try? JSONDecoder().decode([String: TyreAnchorPoint].self, from: data) else {
            return [:]
        }
        return decoded
    }

    private func anchorsKey(for vin: String) -> String {
        "chery.tyreAnchors.v1.\(vin)"
    }

    private func imageURL(for vin: String) -> URL? {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first?
            .appendingPathComponent("vehicle_photo_\(vin).png")
    }
}

// MARK: - Interactive Photo & Tire Calibrator View

struct VehiclePhotoCalibratorView: View {
    let vin: String
    let vehicleName: String
    let tyres: [TyreReading]

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var photoStore = VehiclePhotoStore.shared
    @State private var selectedItem: PhotosPickerItem?

    private let tyreOrder: [(String, String)] = [
        ("frontLeft", "左前"),
        ("frontRight", "右前"),
        ("backLeft", "左后"),
        ("backRight", "右后"),
    ]

    var body: some View {
        let theme = StudioTheme(scheme: colorScheme)
        NavigationStack {
            ZStack {
                theme.background.ignoresSafeArea()

                VStack(spacing: 20) {
                    Text("直接拖动四个胎压标签到车辆对应轮子位置")
                        .font(.caption)
                        .foregroundStyle(theme.secondaryText)
                        .padding(.top, 8)

                    // Interactive Stage
                    GeometryReader { geo in
                        let w = geo.size.width
                        let h = geo.size.height

                        ZStack {
                            vehicleImageView(theme: theme)
                                .frame(maxWidth: w * 0.92, maxHeight: h * 0.92)

                            ForEach(tyreOrder, id: \.0) { id, title in
                                let reading = tyres.first { $0.id == id }
                                let anchor = photoStore.anchor(for: id, vin: vin)
                                DraggableTyrePin(
                                    title: title,
                                    pressure: reading?.pressureText(unit: .bar) ?? "2.4",
                                    theme: theme
                                )
                                .position(x: anchor.x * w, y: anchor.y * h)
                                .gesture(
                                    DragGesture()
                                        .onChanged { value in
                                            let nx = value.location.x / max(w, 1)
                                            let ny = value.location.y / max(h, 1)
                                            photoStore.setAnchor(TyreAnchorPoint(x: nx, y: ny), for: id, vin: vin)
                                        }
                                )
                            }
                        }
                        .frame(width: w, height: h)
                    }
                    .frame(height: 250)
                    .background(theme.dockSurface, in: RoundedRectangle(cornerRadius: 22))
                    .overlay(RoundedRectangle(cornerRadius: 22).stroke(theme.borderGradient, lineWidth: 1))
                    .padding(.horizontal, 18)

                    // Actions
                    VStack(spacing: 12) {
                        PhotosPicker(selection: $selectedItem, matching: .images) {
                            Label("从相册选择车辆图片（支持透明 PNG）", systemImage: "photo.on.rectangle")
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(theme.accent, in: RoundedRectangle(cornerRadius: 14))
                                .foregroundStyle(theme.isDark ? .black : .white)
                        }

                        HStack(spacing: 12) {
                            Button {
                                photoStore.resetAnchors(for: vin)
                            } label: {
                                Text("重置胎压位置")
                                    .font(.subheadline.weight(.medium))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(theme.dockSurface, in: RoundedRectangle(cornerRadius: 12))
                                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(theme.borderGradient, lineWidth: 1))
                            }

                            if photoStore.customImage(for: vin) != nil {
                                Button(role: .destructive) {
                                    photoStore.removeCustomImage(for: vin)
                                } label: {
                                    Text("恢复默认车图")
                                        .font(.subheadline.weight(.medium))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 12)
                                        .background(theme.dockSurface, in: RoundedRectangle(cornerRadius: 12))
                                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(theme.borderGradient, lineWidth: 1))
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 18)

                    Spacer()
                }
            }
            .navigationTitle("\(vehicleName) · 车图与胎压")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
            .onChangeCompat(of: selectedItem) { _, newItem in
                guard let newItem else { return }
                Task {
                    if let data = try? await newItem.loadTransferable(type: Data.self) {
                        photoStore.saveCustomImage(data, for: vin)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func vehicleImageView(theme: StudioTheme) -> some View {
        if let custom = photoStore.customImage(for: vin) {
            Image(uiImage: custom)
                .resizable()
                .scaledToFit()
                .clipShape(RoundedRectangle(cornerRadius: 14))
        } else {
            Image(theme.carImageName)
                .resizable()
                .scaledToFit()
        }
    }
}

private struct DraggableTyrePin: View {
    let title: String
    let pressure: String
    let theme: StudioTheme

    var body: some View {
        VStack(spacing: 1) {
            Text("\(pressure) bar")
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(theme.primaryText)
            Text(title)
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(theme.accent)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(theme.accent, lineWidth: 1.5))
        .shadow(color: .black.opacity(0.2), radius: 6, y: 2)
    }
}
