#if BLUETOOTH_KEYS_ENABLED
import SwiftUI
import CoreLocation
import MapKit

// MARK: - 液态玻璃控车首页（车辆 / 我的）

/// 页面跳转统一走 NavigationView + 隐藏 NavigationLink，兼容 iOS 16，不依赖 sheet。
enum LiquidRoute: Hashable { case key, settings, map, appearance
    /// 调试用：LIQUID_ROUTE=key|settings|map|appearance 直接打开对应页面
    static var preview: LiquidRoute? {
        switch ProcessInfo.processInfo.environment["LIQUID_ROUTE"] {
        case "key": return .key
        case "settings": return .settings
        case "map": return .map
        case "appearance": return .appearance
        default: return nil
        }
    }
}

/// 推入的页面：显式把导航栏打开（根视图隐藏了导航栏，iOS 16 会继承）。
struct NavDest<Content: View>: View {
    @ViewBuilder var content: () -> Content
    var body: some View {
        content()
            .navigationBarHidden(false)
    }
}

struct LiquidRootView: View {
    @State private var tab = ProcessInfo.processInfo.environment["LIQUID_TAB"] == "1" ? 1 : 0

    var body: some View {
        NavigationView {
            ZStack(alignment: .bottom) {
                LiquidBackground()
                Group {
                    if tab == 0 { VehicleTabPage() } else { MineTabPage() }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                LiquidTabBar(tab: $tab)
                    .padding(.horizontal, 24)
                    .padding(.bottom, 8)
            }
            .navigationBarHidden(true)
        }
        .navigationViewStyle(.stack)
        .ignoresSafeArea(.keyboard)
    }
}

struct LiquidBackground: View {
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        LinearGradient(colors: scheme == .dark
                       ? [Color(red: 0.05, green: 0.06, blue: 0.08), Color(red: 0.10, green: 0.11, blue: 0.14)]
                       : [Color.white, Color(red: 0.93, green: 0.945, blue: 0.96)],
                       startPoint: .top, endPoint: .bottom)
            .ignoresSafeArea()
    }
}

/// 半透明玻璃面板：模糊底 + 大圆角 + 细高光描边。
struct GlassPanel: ViewModifier {
    var radius: CGFloat = 24
    func body(content: Content) -> some View {
        content
            .background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(.ultraThinMaterial))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(colors: [Color.white.opacity(0.35), Color.white.opacity(0.08)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing),
                        lineWidth: 1)
            )
    }
}

extension View {
    func glassPanel(radius: CGFloat = 24) -> some View { modifier(GlassPanel(radius: radius)) }
}

/// 按下时缩小 + 变淡，所有按钮都有看得见的反馈。
struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.55 : 1)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// iOS 蓝牙标识（用路径画，连接亮蓝 / 未连接灰色）。
struct BluetoothGlyph: View {
    var color: Color
    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            Path { p in
                p.move(to: CGPoint(x: w * 0.5, y: h * 0.02))
                p.addLine(to: CGPoint(x: w * 0.5, y: h * 0.98))
                p.move(to: CGPoint(x: w * 0.5, y: h * 0.02))
                p.addLine(to: CGPoint(x: w * 0.88, y: h * 0.28))
                p.addLine(to: CGPoint(x: w * 0.12, y: h * 0.72))
                p.move(to: CGPoint(x: w * 0.5, y: h * 0.98))
                p.addLine(to: CGPoint(x: w * 0.88, y: h * 0.72))
                p.addLine(to: CGPoint(x: w * 0.12, y: h * 0.28))
            }
            .stroke(color, style: StrokeStyle(lineWidth: max(1.6, w * 0.09), lineCap: .round, lineJoin: .round))
        }
    }
}

/// 顶部提示条；放在标题下方，避免被状态栏挡住。
struct ToastView: View {
    var text: String
    var body: some View {
        Text(text)
            .font(.footnote.weight(.medium))
            .padding(.horizontal, 16).padding(.vertical, 10)
            .glassPanel(radius: 18)
            .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
            .transition(.move(edge: .top).combined(with: .opacity))
    }
}

// MARK: - 车辆页

struct VehicleTabPage: View {
    @EnvironmentObject private var model: AppModel
    @ObservedObject private var channel = SelfKeyChannel.shared
    @StateObject private var location = PlateLocationProvider.shared
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("vehicle.plate") private var plate = "粤B·00000"
    @AppStorage("vehicle.customName") private var customName = ""
    @State private var toast: String?
    @State private var route: LiquidRoute?

    private var connected: Bool { channel.running && channel.sessionEstablished }
    /// 左上角车名：自己在「我的」里改的名字 > 云端车名 > 默认
    private var carTitle: String {
        let alias = model.selected.flatMap { VehicleAliases().alias(vin: $0.vin) } ?? ""
        if !alias.isEmpty { return alias }
        if !customName.isEmpty { return customName }
        let name = model.selected?.name ?? ""
        return name.isEmpty ? "艾瑞泽8 1.6T 睿" : name
    }

    var body: some View {
        GeometryReader { geo in
            let h = geo.size.height
            ScrollView(showsIndicators: false) {
                VStack(spacing: h * 0.025) {
                    header
                    carView(height: h * 0.2)
                    actionBar
                    HStack(spacing: 12) { keyCard; locationCard }.frame(minHeight: h * 0.09)
                    listCard
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 110)
                .frame(minHeight: h, alignment: .top)
            }
            .background(
                // 隐藏的跳转入口：iOS 16 上稳定可用
                VStack {
                    NavigationLink(tag: .key, selection: $route) { NavDest { SelfKeyView() } } label: { EmptyView() }
                    NavigationLink(tag: .settings, selection: $route) { NavDest { SettingsView() } } label: { EmptyView() }
                    NavigationLink(tag: .map, selection: $route) { NavDest { VehicleMapView(location: location) } } label: { EmptyView() }
                }.hidden()
            )
            .overlay(alignment: .top) {
                if let toast { ToastView(text: toast).padding(.top, h * 0.09) }
            }
            .animation(.easeInOut(duration: 0.25), value: toast)
        }
        .onAppear {
            restoreDaemon(); location.start()
            // 调试：LIQUID_ROUTE=xxx 启动后自动进入对应页面，等同于点击
            if let preview = LiquidRoute.preview { DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { route = preview } }
        }
        .onChangeCompat(of: scenePhase) { _, phase in if phase == .active { restoreDaemon() } }
    }

    /// 之前开着「自动重连」的话，打开 App 就自己连车，不用每次点蓝牙图标。
    private func restoreDaemon() {
        let vin = (model.selected?.vin ?? "").trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let metadata = model.selected?.bleMetadata
        channel.restoreDaemonIfEnabled(vin: vin, metadata: metadata)
    }

    /// 右上角蓝牙：没连接就一键开启「自动连接」（走近自动解锁、走远自动上锁，之后打开 App 自动恢复）；
    /// 已连接/正在找车时再点一下才断开。钥匙资料没配好时仍进入钥匙页处理。
    private func toggleBluetooth() {
        let vin = (model.selected?.vin ?? "").trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if channel.daemonRunning || channel.running {
            channel.stopDaemon(); channel.stop()
            toastMessage("已断开蓝牙钥匙")
            return
        }
        guard !vin.isEmpty, KeyAccessGate.unlocked(vin: vin) else {
            route = .key; toastMessage("请先完成蓝牙钥匙配置"); return
        }
        guard let name = try? SelfPairingConfigurationStore.expectedName(vin: vin, metadata: model.selected?.bleMetadata) else {
            route = .key; toastMessage("缺少连接资料，请先连接一次"); return
        }
        if channel.needsPairing { route = .key; toastMessage("需要先完成蓝牙配对"); return }
        channel.startDaemon(expectedName: name, vin: vin)
        toastMessage(channel.daemonRunning ? "已开启自动连接 · 靠近解锁 / 远离上锁" : "自动连接启动失败，请进钥匙页检查")
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text(carTitle).font(.title3.weight(.semibold))
                Text(connected ? "蓝牙钥匙已连接" : (channel.daemonRunning ? "正在寻找车辆…" : "蓝牙钥匙未连接"))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Button { toggleBluetooth() } label: {
                ZStack {
                    Circle().fill(.ultraThinMaterial).frame(width: 44, height: 44)
                        .overlay(Circle().strokeBorder(Color.white.opacity(0.3), lineWidth: 1))
                    BluetoothGlyph(color: connected ? Color(red: 0.25, green: 0.55, blue: 1.0) : Color.gray)
                        .frame(width: 18, height: 26)
                }
                .shadow(color: connected ? Color.blue.opacity(0.45) : .clear, radius: 10)
            }
            .buttonStyle(PressableStyle())
            .accessibilityLabel(connected ? "蓝牙钥匙已连接" : "蓝牙钥匙未连接")
        }
    }

    /// 黑色车模（官网图 1745×744）+ 挂在车头牌照凹槽的港澳白牌。
    private func carView(height: CGFloat) -> some View {
        GeometryReader { g in
            let imageWidth = g.size.width * 0.9
            let imageHeight = imageWidth / 2.345
            ZStack(alignment: .topLeading) {
                Image("Arrizo8Black")
                    .resizable()
                    .scaledToFit()
                    .frame(width: imageWidth, height: imageHeight)
                    .shadow(color: .black.opacity(0.25), radius: 18, y: 14)
                PlateView(text: plate)
                    .frame(width: imageWidth * 0.1, height: imageWidth * 0.034)
                    .position(x: imageWidth * 0.121, y: imageHeight * 0.648)
            }
            .frame(width: imageWidth, height: imageHeight)
            .position(x: g.size.width / 2, y: g.size.height / 2)
        }
        .frame(height: height)
    }

    private var actionBar: some View {
        HStack(spacing: 0) {
            action("解锁", "lock.open.fill", highlight: true) { send(unlock: true) }
            action("上锁", "lock.fill") { send(unlock: false) }
            action("启动", "power") { route = .key; toastMessage("进车后踩刹车按启动键即可") }
            action("后备箱", "shippingbox") { toastMessage("后备箱指令暂未适配，先用车内开关") }
        }
        .padding(.vertical, 14)
        .glassPanel(radius: 30)
    }

    private func action(_ title: String, _ symbol: String, highlight: Bool = false,
                        handler: @escaping () -> Void) -> some View {
        Button(action: handler) {
            VStack(spacing: 8) {
                ZStack {
                    Circle()
                        .fill(highlight ? Color.blue : Color.primary.opacity(0.08))
                        .frame(width: 54, height: 54)
                    Image(systemName: symbol)
                        .font(.system(size: 20, weight: .medium))
                        .foregroundStyle(highlight ? .white : .primary)
                }
                Text(title).font(.caption).foregroundStyle(.primary)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
    }

    private func send(unlock: Bool) {
        guard connected else {
            toastMessage("蓝牙钥匙未连接，点右上角蓝牙图标先连接")
            return
        }
        Task { await channel.sendVehicleCommand(unlock: unlock) }
        toastMessage(unlock ? "解锁指令已发" : "上锁指令已发")
    }

    private func toastMessage(_ text: String) {
        withAnimation { toast = text }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
            withAnimation { if self.toast == text { self.toast = nil } }
        }
    }

    private var keyCard: some View {
        Button { route = .key } label: {
            VStack(alignment: .leading, spacing: 8) {
                Label("蓝牙钥匙", systemImage: "key.fill").font(.subheadline.weight(.medium))
                HStack(spacing: 6) {
                    Circle().fill(connected ? Color.green : (channel.daemonRunning ? Color.orange : Color.gray))
                        .frame(width: 7, height: 7)
                    Text(connected ? (channel.autoUnlockEnabled ? "已连接 · 靠近自动解锁" : "已连接 · 会话正常")
                                   : (channel.daemonRunning ? "正在寻找车辆…" : "未连接"))
                        .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .glassPanel(radius: 22)
        }
        .buttonStyle(PressableStyle())
    }

    private var locationCard: some View {
        Button { route = .map } label: {
            VStack(alignment: .leading, spacing: 8) {
                Label("车辆位置", systemImage: "mappin.and.ellipse").font(.subheadline.weight(.medium))
                Text(location.summary).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .glassPanel(radius: 22)
        }
        .buttonStyle(PressableStyle())
    }

    private var listCard: some View {
        VStack(spacing: 0) {
            row("连接记录", "link") { route = .key }
            Divider().overlay(Color.primary.opacity(0.06))
            row("钥匙管理", "key") { route = .key }
            Divider().overlay(Color.primary.opacity(0.06))
            row("设置", "gearshape") { route = .settings }
        }
        .padding(.vertical, 4)
        .glassPanel(radius: 24)
    }

    private func row(_ title: String, _ symbol: String, handler: @escaping () -> Void) -> some View {
        Button(action: handler) {
            HStack(spacing: 14) {
                ZStack {
                    Circle().fill(Color.primary.opacity(0.08)).frame(width: 36, height: 36)
                    Image(systemName: symbol).font(.system(size: 15, weight: .medium))
                }
                Text(title).font(.body)
                Spacer()
                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 16).padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
    }
}

/// 港澳样式车牌：白底、黑色细边框、黑字。
struct PlateView: View {
    var text: String
    var body: some View {
        Text(text)
            .font(.system(size: 9, weight: .heavy, design: .rounded))
            .minimumScaleFactor(0.4)
            .lineLimit(1)
            .foregroundStyle(.black)
            .padding(.horizontal, 3)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.white)
            .overlay(RoundedRectangle(cornerRadius: 2).strokeBorder(Color.black, lineWidth: 1))
            .shadow(color: .black.opacity(0.3), radius: 2, y: 1)
    }
}

/// 一次性定位，用来在首页显示车辆所在位置。8 秒拿不到就显示「暂无定位信息」。
final class PlateLocationProvider: NSObject, ObservableObject, CLLocationManagerDelegate {
    static let shared = PlateLocationProvider()
    @Published var summary = "定位中…"
    @Published var coordinate: CLLocationCoordinate2D?
    private let manager = CLLocationManager()
    private var timeoutWork: DispatchWorkItem?
    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }
    func start() {
        timeoutWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            if self?.coordinate == nil { self?.summary = "暂无定位信息" }
        }
        timeoutWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 8, execute: work)
        switch manager.authorizationStatus {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        case .denied, .restricted:
            timeoutWork?.cancel()
            summary = "未授权定位（请在系统设置里打开）"
        default: manager.requestLocation()
        }
    }
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let loc = locations.last else { return }
        timeoutWork?.cancel()
        coordinate = loc.coordinate
        let stamp = DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .short)
        summary = "当前位置 · \(stamp)"
        CLGeocoder().reverseGeocodeLocation(loc) { [weak self] placemarks, _ in
            guard let place = placemarks?.first else { return }
            let city = place.locality ?? place.administrativeArea ?? ""
            let street = place.thoroughfare ?? ""
            let text = [city, street].filter { !$0.isEmpty }.joined(separator: " · ")
            if !text.isEmpty { DispatchQueue.main.async { self?.summary = text } }
        }
        manager.stopUpdatingLocation()
    }
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        if manager.authorizationStatus == .authorizedWhenInUse || manager.authorizationStatus == .authorizedAlways {
            manager.requestLocation()
        } else if manager.authorizationStatus == .denied {
            summary = "未授权定位（请在系统设置里打开）"
        }
    }
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        summary = "暂无定位信息"
    }
}

/// 车辆位置地图：显示手机当前位置（手机在车边时就是车的位置）。
private struct Pin: Identifiable { let id = UUID(); let coordinate: CLLocationCoordinate2D }

struct VehicleMapView: View {
    @ObservedObject var location: PlateLocationProvider
    var body: some View {
        ZStack {
            Map(coordinateRegion: .constant(MKCoordinateRegion(
                center: location.coordinate ?? CLLocationCoordinate2D(latitude: 27.24, longitude: 111.47),
                span: MKCoordinateSpan(latitudeDelta: 0.005, longitudeDelta: 0.005))),
                interactionModes: [], annotationItems: location.coordinate.map { [Pin(coordinate: $0)] } ?? []) { pin in
                MapMarker(coordinate: pin.coordinate)
            }
            .ignoresSafeArea(edges: .bottom)
            if location.coordinate == nil {
                Text("等待定位…").font(.footnote).foregroundStyle(.secondary)
                    .padding(12).glassPanel(radius: 14)
            }
        }
        .navigationTitle("车辆位置")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - 我的页

struct MineTabPage: View {
    @EnvironmentObject private var model: AppModel
    @ObservedObject private var channel = SelfKeyChannel.shared
    @AppStorage("vehicle.plate") private var plate = "粤B·00000"
    @AppStorage("vehicle.customName") private var customName = ""
    @AppStorage("chery.colorScheme") private var colorScheme = "system"
    @State private var route: LiquidRoute?
    @State private var editingPlate = false
    @State private var editingName = false
    @State private var draft = ""
    @State private var nameDraft = ""

    private var connected: Bool { channel.running && channel.sessionEstablished }
    private var currentName: String {
        let alias = model.selected.flatMap { VehicleAliases().alias(vin: $0.vin) } ?? ""
        if !alias.isEmpty { return alias }
        if !customName.isEmpty { return customName }
        return model.selected?.cloudName ?? "艾瑞泽8 1.6T 睿"
    }
    private var cloudName: String { model.selected?.cloudName ?? "（未登录云端）" }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                Text("我的").font(.largeTitle.weight(.bold)).frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 8)
                ownerCard
                listCard
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 120)
            .background(
                VStack {
                    NavigationLink(tag: .key, selection: $route) { NavDest { SelfKeyView() } } label: { EmptyView() }
                    NavigationLink(tag: .settings, selection: $route) { NavDest { SettingsView() } } label: { EmptyView() }
                    NavigationLink(tag: .appearance, selection: $route) { NavDest { AppearanceView() } } label: { EmptyView() }
                }.hidden()
            )
        }
        .alert("车牌号码", isPresented: $editingPlate) {
            TextField("如 粤B·00000", text: $draft)
            Button("保存") {
                let value = draft.trimmingCharacters(in: .whitespacesAndNewlines)
                if !value.isEmpty { plate = value }
            }
            Button("取消", role: .cancel) {}
        } message: { Text("显示在车模车头的港澳样式白牌上") }
        .alert("车辆名称", isPresented: $editingName) {
            TextField("例如 艾瑞泽8 1.6T 睿", text: $nameDraft)
            Button("保存") {
                let value = nameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                let limited = String(value.prefix(30))
                customName = limited
                if let vin = model.selected?.vin { VehicleAliases().set(limited, vin: vin) }
                model.objectWillChange.send()
            }
            Button("取消", role: .cancel) {}
        } message: { Text("云端原名：\(cloudName)。改名只影响本机显示，车辆仍按 VIN 识别。") }
    }

    private var ownerCard: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle().fill(Color.primary.opacity(0.08)).frame(width: 54, height: 54)
                Image(systemName: "person.fill").foregroundStyle(.secondary)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text("车主").font(.headline)
                HStack(spacing: 6) {
                    Circle().fill(connected ? Color.green : Color.gray).frame(width: 7, height: 7)
                    Text(connected ? "蓝牙钥匙已连接" : "蓝牙钥匙未连接").font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
        }
        .padding(16)
        .glassPanel(radius: 24)
    }

    private var listCard: some View {
        VStack(spacing: 0) {
            Button { nameDraft = currentName; editingName = true } label: {
                rowLabel("车辆名称", "car", trailing: currentName)
            }.buttonStyle(PressableStyle())
            Divider().overlay(Color.primary.opacity(0.06))
            Button { draft = plate; editingPlate = true } label: {
                rowLabel("车牌号码", "rectangle.grid.1x2", trailing: plate)
            }.buttonStyle(PressableStyle())
            Divider().overlay(Color.primary.opacity(0.06))
            Button { route = .key } label: { rowLabel("钥匙管理", "key") }.buttonStyle(PressableStyle())
            Divider().overlay(Color.primary.opacity(0.06))
            Button { route = .key } label: { rowLabel("连接记录", "link") }.buttonStyle(PressableStyle())
            Divider().overlay(Color.primary.opacity(0.06))
            Button { route = .appearance } label: {
                rowLabel("外观", "circle.lefthalf.filled", trailing: AppearanceView.title(for: colorScheme))
            }.buttonStyle(PressableStyle())
            Divider().overlay(Color.primary.opacity(0.06))
            Button { route = .settings } label: { rowLabel("设置", "gearshape") }.buttonStyle(PressableStyle())
        }
        .padding(.vertical, 4)
        .glassPanel(radius: 24)
    }

    private func rowLabel(_ title: String, _ symbol: String, trailing: String? = nil) -> some View {
        HStack(spacing: 14) {
            ZStack {
                Circle().fill(Color.primary.opacity(0.08)).frame(width: 36, height: 36)
                Image(systemName: symbol).font(.system(size: 15, weight: .medium))
            }
            Text(title).font(.body)
            Spacer()
            if let trailing { Text(trailing).font(.subheadline).foregroundStyle(.secondary) }
            Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 16).padding(.vertical, 13)
        .contentShape(Rectangle())
    }
}

// MARK: - 外观 / 设置

struct AppearanceView: View {
    @AppStorage("chery.colorScheme") private var colorScheme = "system"
    static func title(for raw: String) -> String {
        switch raw { case "light": return "浅色"; case "dark": return "深色"; default: return "跟随系统" }
    }
    var body: some View {
        Form {
            Section {
                Picker("外观", selection: $colorScheme) {
                    Text("浅色").tag("light")
                    Text("深色").tag("dark")
                    Text("跟随系统").tag("system")
                }
                .pickerStyle(.segmented)
            } footer: {
                Text("跟随系统时，白天浅色、夜间深色自动切换。")
            }
        }
        .navigationTitle("外观")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel
    @AppStorage("chery.colorScheme") private var colorScheme = "system"
    @State private var classic = false
    var body: some View {
        List {
            Section("Apple Watch") {
                NavigationLink { WatchSettingsView() } label: {
                    Label("手表快捷按钮与同步", systemImage: "applewatch")
                }
            }
            Section("外观") {
                Picker("外观", selection: $colorScheme) {
                    Text("浅色").tag("light"); Text("深色").tag("dark"); Text("跟随系统").tag("system")
                }
                .pickerStyle(.segmented)
            }
            Section("更多") {
                Button("经典界面（云端车控 / 布局编辑）") { classic = true }
            }
            Section("关于") {
                let version = (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")
                    + " (" + (Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "") + ")"
                HStack { Text("版本"); Spacer(); Text(version).foregroundStyle(.secondary) }
            }
        }
        .navigationTitle("设置")
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(isPresented: $classic) { ClassicHostView() }
    }
}

/// 把旧的首页（MainTabView）整屏装进来，关掉后回到新界面。
struct ClassicHostView: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        ZStack(alignment: .topTrailing) {
            MainTabView()
            Button { dismiss() } label: {
                Image(systemName: "xmark.circle.fill").font(.title2)
                    .foregroundStyle(.secondary).padding()
            }
        }
    }
}

// MARK: - 底部液态玻璃导航

struct LiquidTabBar: View {
    @Binding var tab: Int
    var body: some View {
        HStack(spacing: 0) {
            item(0, "车辆", "car.fill")
            Rectangle().fill(Color.primary.opacity(0.12)).frame(width: 1, height: 34)
            item(1, "我的", "person.fill")
        }
        .frame(height: 76)
        .glassPanel(radius: 38)
        .shadow(color: .black.opacity(0.12), radius: 16, y: 6)
    }
    private func item(_ index: Int, _ title: String, _ symbol: String) -> some View {
        Button {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) { tab = index }
        } label: {
            VStack(spacing: 5) {
                Image(systemName: symbol).font(.system(size: 20, weight: .semibold))
                Text(title).font(.caption.weight(.medium))
            }
            .foregroundStyle(tab == index ? Color.blue : Color.secondary)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
    }
}
#endif
