import Foundation

/// Compiled into this binary so installed-version notes remain available offline.
public enum InstalledReleaseNotes {
    public static let text = """
    • 修复奇瑞 QQ 协议登录问题。
    • 优化滑块验证码的加载逻辑。
    • 增加一个隐藏功能，自己发现吧。
    """
}
public enum SupporterPresentationPolicy {
    public static func identity(version: String, build: String) -> String { version + "(" + build + ")" }
    public static func shouldPresent(current: String, lastPresented: String, isActive: Bool, isBusy: Bool, hasAlert: Bool, isDemo: Bool) -> Bool {
        !current.isEmpty && current != lastPresented && isActive && !isBusy && !hasAlert && !isDemo
    }
}
