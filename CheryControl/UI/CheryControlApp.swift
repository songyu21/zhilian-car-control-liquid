import SwiftUI
import AppIntents
import UIKit

@main struct CheryControlApp: App {
    @UIApplicationDelegateAdaptor(CheryApplicationDelegate.self) private var delegate
    @StateObject private var model = AppModel.shared
    @StateObject private var updates = AppUpdateService()
    @StateObject private var theme = AppThemeStore()
    @AppStorage("chery.colorScheme") private var colorSchemeMode = "system"

    init() {
        #if !WIDGETS_DISABLED
        WidgetFeedback.shared.configure()
        #endif
        // 崩殂取证从启动第一秒就挂上。
        //
        // 以前是在「加载并初始化 SDK」里面才挂，结果崩溃发生在更早的路径上时
        // 每个会话记一条启动记录：用户来反馈时，至少能知道日志是哪一版、什么时候的。
        DiagnosticLog.shared.record("app.launch", [
            "version": Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "unknown",
            "build": Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "unknown",
        ])
    }

    private var preferredScheme: ColorScheme? {
        switch colorSchemeMode {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }

    private func applyWindowAppearance(_ mode: String) {
        let style: UIUserInterfaceStyle = mode == "light" ? .light : mode == "dark" ? .dark : .unspecified
        for scene in UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }) {
            for window in scene.windows {
                window.overrideUserInterfaceStyle = style
            }
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(model)
                .environmentObject(updates)
                .environmentObject(theme)
                .environment(\.appAccent, theme.color)
                .preferredColorScheme(preferredScheme)
                .onAppear { applyWindowAppearance(colorSchemeMode) }
                .onChangeCompat(of: colorSchemeMode) { _, next in applyWindowAppearance(next) }
                .task {
                    WatchPhoneBridge.shared.publish(model: model)
                    CheryAppShortcuts.updateAppShortcutParameters()

                }
        }
    }
}
