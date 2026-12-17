import SwiftUI

struct FreeAppNoticeView: View {
    @Environment(\.appAccent) private var themeAccent
    let onAcknowledge: () -> Void
    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 42)).foregroundStyle(themeAccent)
                    .accessibilityHidden(true)
                Text("本 App 完全免费")
                    .font(.title2.bold()).multilineTextAlignment(.center)
                Text("如果你付费购买了本 App，请联系商家退款。\n\n如需协助，请联系作者。")
                    .font(.body).lineSpacing(6).multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                FollowAuthorButton(title: "联系作者（抖音）", icon: "bubble.left.and.bubble.right")
                    .font(.subheadline)
                Button(action: onAcknowledge) {
                    Text("我知道了").fontWeight(.semibold)
                        .frame(maxWidth: .infinity).padding(.vertical, 12)
                }.buttonStyle(.borderedProminent).tint(themeAccent).foregroundStyle(themeAccent.legibleForeground)
            }.padding(28).padding(.top, 18)
        }
    }
}
