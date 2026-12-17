import SwiftUI

struct SupporterBoardView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var summary: SupporterFeed?
    @State private var entries: [PublicSupporter] = []
    @State private var loading = false
    @State private var loaded = false
    @State private var error: String?
    private let feedURL = SupporterFeedClient.configuredURL()

    private var rankedTopThree: [(rank: Int, record: PublicSupporter)] {
        Array(entries.prefix(3).enumerated())
            .filter { $0.element.amountCents != nil }
            .map { (rank: $0.offset + 1, record: $0.element) }
    }

    private var remainingEntries: [(rank: Int, record: PublicSupporter)] {
        let podiumIDs = Set(rankedTopThree.map { $0.record.id })
        return entries.enumerated()
            .filter { !podiumIDs.contains($0.element.id) }
            .map { (rank: $0.offset + 1, record: $0.element) }
    }

    var body: some View {
        let theme = StudioTheme(scheme: colorScheme)
        ZStack {
            theme.background.ignoresSafeArea()

            // Subtle warm gold studio top glow
            RadialGradient(
                colors: [Color(red: 0.96, green: 0.78, blue: 0.30).opacity(theme.isDark ? 0.14 : 0.10), .clear],
                center: .top,
                startRadius: 10,
                endRadius: 300
            )
            .ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    // Header Banner + CTA
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 5) {
                            HStack(spacing: 6) {
                                Image(systemName: "crown.fill")
                                    .foregroundStyle(Color(red: 0.96, green: 0.76, blue: 0.26))
                                Text("荣耀支持榜")
                                    .font(.title3.weight(.bold))
                                    .foregroundStyle(theme.primaryText)
                            }
                            Text("App 完全免费，感谢每一份自愿支持")
                                .font(.caption)
                                .foregroundStyle(theme.secondaryText)
                        }
                        Spacer()
                        NavigationLink {
                            AuthorSponsorView()
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "cup.and.saucer.fill")
                                    .font(.caption.weight(.semibold))
                                Text("去支持")
                                    .font(.caption.weight(.bold))
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(
                                LinearGradient(
                                    colors: [Color(red: 0.98, green: 0.80, blue: 0.34), Color(red: 0.88, green: 0.62, blue: 0.18)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                in: Capsule()
                            )
                            .foregroundStyle(.black)
                            .shadow(color: Color(red: 0.96, green: 0.75, blue: 0.24).opacity(0.35), radius: 8, y: 3)
                        }
                    }
                    .padding(.horizontal, 4)

                    // Summary & Progress Card
                    if let summary, summary.totalAmount != nil || summary.goal != nil || !(summary.notes ?? "").isEmpty {
                        summaryCard(summary: summary, theme: theme)
                    }

                    if feedURL == nil {
                        AppUnavailableView(
                            "公示名单准备中",
                            systemImage: "heart.text.clipboard",
                            description: Text("尚未配置云端 JSON 地址，暂时无法获取记录。")
                        )
                        .padding(.top, 30)
                    } else if let error {
                        VStack(spacing: 10) {
                            Text(error)
                                .font(.caption)
                                .foregroundStyle(theme.secondaryText)
                            Button("重新获取") { Task { await load() } }
                                .buttonStyle(.borderedProminent)
                                .disabled(loading)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(20)
                        .background(theme.dockSurface, in: RoundedRectangle(cornerRadius: 20))
                    } else if loading && entries.isEmpty {
                        HStack {
                            Spacer()
                            ProgressView("正在获取荣耀榜单…")
                                .padding(.vertical, 32)
                            Spacer()
                        }
                    } else if loaded && entries.isEmpty {
                        AppUnavailableView(
                            "虚位以待",
                            systemImage: "crown",
                            description: Text("成为第一位点亮荣耀榜的支持者吧。")
                        )
                        .padding(.top, 20)
                    } else {
                        // Top 3 Podium Stage (2nd | 1st Elevated | 3rd)
                        if !rankedTopThree.isEmpty {
                            podiumSection(theme: theme)
                        }

                        // Featured Messages from Top 3
                        let topMessages = rankedTopThree.filter { !$0.record.message.isEmpty }
                        if !topMessages.isEmpty {
                            VStack(spacing: 8) {
                                ForEach(topMessages, id: \.record.id) { item in
                                    HStack(alignment: .top, spacing: 10) {
                                        Text("TOP \(item.rank)")
                                            .font(.system(size: 9, weight: .black, design: .rounded))
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 3)
                                            .background(podiumStyle(for: item.rank).primary.opacity(0.2), in: Capsule())
                                            .foregroundStyle(podiumStyle(for: item.rank).primary)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(item.record.publicName)
                                                .font(.caption.weight(.semibold))
                                                .foregroundStyle(theme.primaryText)
                                            Text("“\(item.record.message)”")
                                                .font(.caption)
                                                .foregroundStyle(theme.secondaryText)
                                        }
                                        Spacer()
                                    }
                                    .padding(12)
                                    .background(theme.dockSurface, in: RoundedRectangle(cornerRadius: 14))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 14)
                                            .stroke(podiumStyle(for: item.rank).primary.opacity(0.3), lineWidth: 1)
                                    )
                                }
                            }
                        }

                        // Remaining Entries (Rank 4+)
                        if !remainingEntries.isEmpty {
                            Text("更多支持者")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(theme.secondaryText)
                                .padding(.horizontal, 4)

                            VStack(spacing: 0) {
                                ForEach(Array(remainingEntries.enumerated()), id: \.element.record.id) { idx, item in
                                    HStack(spacing: 12) {
                                        Text(String(format: "%02d", item.rank))
                                            .font(.system(size: 12, weight: .bold, design: .rounded))
                                            .monospacedDigit()
                                            .foregroundStyle(theme.secondaryText)
                                            .frame(width: 28, height: 28)
                                            .background(theme.tileSurface, in: Circle())

                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(item.record.publicName)
                                                .font(.subheadline.weight(.semibold))
                                                .foregroundStyle(theme.primaryText)
                                            if !item.record.message.isEmpty {
                                                Text(item.record.message)
                                                    .font(.caption)
                                                    .foregroundStyle(theme.secondaryText)
                                                    .lineLimit(2)
                                            }
                                            Text(item.record.donatedOn)
                                                .font(.caption2)
                                                .foregroundStyle(theme.tertiaryText)
                                        }

                                        Spacer()

                                        Text(item.record.amountText)
                                            .font(.subheadline.weight(.semibold).monospacedDigit())
                                            .foregroundStyle(theme.accent)
                                    }
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 12)

                                    if idx < remainingEntries.count - 1 {
                                        Divider().overlay(theme.divider).padding(.leading, 56)
                                    }
                                }
                            }
                            .background(theme.dockSurface, in: RoundedRectangle(cornerRadius: 20))
                            .overlay(RoundedRectangle(cornerRadius: 20).stroke(theme.borderGradient, lineWidth: 1))
                            .shadow(color: theme.cardShadow, radius: 10, y: 4)
                        }
                    }

                    Text("仅公示已确认到账并同意公示的记录，支持匿名与隐藏金额。如需更正或撤回，请联系作者。")
                        .font(.caption2)
                        .foregroundStyle(theme.tertiaryText)
                        .padding(.horizontal, 4)
                        .padding(.bottom, 12)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
            }
            .refreshable { await load() }
        }
        .navigationTitle("打赏榜")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .onChangeCompat(of: scenePhase) { _, phase in
            if phase == .active { Task { await load() } }
        }
    }

    @ViewBuilder
    private func summaryCard(summary: SupporterFeed, theme: StudioTheme) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(summary.hasHiddenAmounts ? "已公开金额合计" : "累计支持")
                        .font(.caption)
                        .foregroundStyle(theme.secondaryText)
                    Text(summary.totalAmountText ?? "未公布")
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .foregroundStyle(
                            LinearGradient(
                                colors: [Color(red: 0.98, green: 0.80, blue: 0.34), theme.accent],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                }
                Spacer()
                if let goalText = summary.goalText {
                    VStack(alignment: .trailing, spacing: 4) {
                        Text("目标金额")
                            .font(.caption)
                            .foregroundStyle(theme.secondaryText)
                        Text(goalText)
                            .font(.headline.monospacedDigit())
                            .foregroundStyle(theme.primaryText)
                    }
                }
            }

            if let progress = summary.progress {
                VStack(alignment: .leading, spacing: 6) {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(theme.divider)
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [Color(red: 0.98, green: 0.80, blue: 0.34), theme.accent],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: max(6, geo.size.width * min(1, max(0, progress))))
                        }
                    }
                    .frame(height: 6)

                    Text(summary.goalReached ? "目标已达成，感谢每一位支持者" : "已完成 " + progress.formatted(.percent.precision(.fractionLength(1))))
                        .font(.caption2)
                        .foregroundStyle(theme.secondaryText)
                }
            }

            if let notes = summary.notes, !notes.isEmpty {
                Divider().overlay(theme.divider)
                Text(notes)
                    .font(.caption)
                    .foregroundStyle(theme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .background(theme.dockSurface, in: RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(theme.borderGradient, lineWidth: 1))
        .shadow(color: theme.cardShadow, radius: 10, y: 4)
    }

    @ViewBuilder
    private func podiumSection(theme: StudioTheme) -> some View {
        let first = rankedTopThree.first { $0.rank == 1 }
        let second = rankedTopThree.first { $0.rank == 2 }
        let third = rankedTopThree.first { $0.rank == 3 }

        HStack(alignment: .bottom, spacing: 10) {
            if let second {
                PodiumCard(
                    rank: 2,
                    record: second.record,
                    style: podiumStyle(for: 2),
                    theme: theme,
                    reduceMotion: reduceMotion,
                    isChampion: false
                )
            }
            if let first {
                PodiumCard(
                    rank: 1,
                    record: first.record,
                    style: podiumStyle(for: 1),
                    theme: theme,
                    reduceMotion: reduceMotion,
                    isChampion: true
                )
            }
            if let third {
                PodiumCard(
                    rank: 3,
                    record: third.record,
                    style: podiumStyle(for: 3),
                    theme: theme,
                    reduceMotion: reduceMotion,
                    isChampion: false
                )
            }
        }
        .padding(.top, 8)
    }

    private func podiumStyle(for rank: Int) -> PodiumStyle {
        switch rank {
        case 1:
            return PodiumStyle(
                badge: "榜首",
                icon: "crown.fill",
                primary: Color(red: 0.96, green: 0.77, blue: 0.25),
                gradient: [Color(red: 1.0, green: 0.89, blue: 0.50), Color(red: 0.84, green: 0.62, blue: 0.16), Color(red: 1.0, green: 0.94, blue: 0.68)]
            )
        case 2:
            return PodiumStyle(
                badge: "TOP 2",
                icon: "medal.fill",
                primary: Color(red: 0.74, green: 0.80, blue: 0.88),
                gradient: [Color(red: 0.90, green: 0.94, blue: 0.98), Color(red: 0.58, green: 0.65, blue: 0.75), Color(red: 0.92, green: 0.95, blue: 0.98)]
            )
        default:
            return PodiumStyle(
                badge: "TOP 3",
                icon: "medal.fill",
                primary: Color(red: 0.86, green: 0.56, blue: 0.34),
                gradient: [Color(red: 0.96, green: 0.73, blue: 0.54), Color(red: 0.72, green: 0.42, blue: 0.22), Color(red: 0.98, green: 0.82, blue: 0.66)]
            )
        }
    }

    @MainActor private func load() async {
        guard !loading, let feedURL else { return }
        loading = true
        error = nil
        entries = []
        summary = nil
        loaded = false
        defer { loading = false }
        do {
            let feed = try await SupporterFeedClient(url: feedURL).fetch()
            try Task.checkCancellation()
            summary = feed
            entries = feed.entries
            loaded = true
        } catch is CancellationError {
        } catch {
            self.error = error.localizedDescription
        }
    }
}

private struct PodiumStyle {
    let badge: String
    let icon: String
    let primary: Color
    let gradient: [Color]
}

private struct PodiumCard: View {
    let rank: Int
    let record: PublicSupporter
    let style: PodiumStyle
    let theme: StudioTheme
    let reduceMotion: Bool
    let isChampion: Bool

    @State private var shimmerOffset: CGFloat = -1.4
    @State private var crownFloat = false

    var body: some View {
        VStack(spacing: isChampion ? 10 : 8) {
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [style.primary.opacity(isChampion ? 0.38 : 0.22), .clear],
                            center: .center,
                            startRadius: 4,
                            endRadius: isChampion ? 30 : 22
                        )
                    )
                    .frame(width: isChampion ? 54 : 42, height: isChampion ? 54 : 42)

                Image(systemName: style.icon)
                    .font(.system(size: isChampion ? 24 : 18, weight: .bold))
                    .foregroundStyle(
                        LinearGradient(colors: style.gradient, startPoint: .topLeading, endPoint: .bottomTrailing)
                    )
                    .offset(y: isChampion && crownFloat && !reduceMotion ? -3 : 0)
                    .shadow(color: style.primary.opacity(0.6), radius: isChampion ? 8 : 4)
            }

            Text(style.badge)
                .font(.system(size: 9.5, weight: .black, design: .rounded))
                .tracking(0.8)
                .padding(.horizontal, 8)
                .padding(.vertical, 2.5)
                .background(style.primary.opacity(0.20), in: Capsule())
                .foregroundStyle(style.primary)

            Text(record.publicName)
                .font(.system(size: isChampion ? 14 : 12.5, weight: .bold))
                .foregroundStyle(theme.primaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.75)

            Text(record.amountText)
                .font(.system(size: isChampion ? 15 : 13, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(
                    LinearGradient(colors: style.gradient, startPoint: .leading, endPoint: .trailing)
                )
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            Text(record.donatedOn)
                .font(.system(size: 9))
                .foregroundStyle(theme.tertiaryText)
                .lineLimit(1)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, isChampion ? 16 : 12)
        .frame(maxWidth: .infinity)
        .frame(minHeight: isChampion ? 176 : 150)
        .background(
            ZStack {
                theme.dockSurface
                LinearGradient(
                    colors: [style.primary.opacity(isChampion ? 0.16 : 0.08), .clear],
                    startPoint: .top,
                    endPoint: .bottom
                )
                // Metallic Shimmer Sweep
                if !reduceMotion {
                    GeometryReader { geo in
                        LinearGradient(
                            colors: [.clear, style.primary.opacity(isChampion ? 0.24 : 0.14), .clear],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                        .frame(width: geo.size.width * 0.75)
                        .rotationEffect(.degrees(22))
                        .offset(x: shimmerOffset * geo.size.width * 1.5)
                    }
                }
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: isChampion ? 22 : 18))
        .overlay(
            RoundedRectangle(cornerRadius: isChampion ? 22 : 18)
                .stroke(
                    LinearGradient(colors: style.gradient, startPoint: .topLeading, endPoint: .bottomTrailing),
                    lineWidth: isChampion ? 1.8 : 1.2
                )
        )
        .shadow(
            color: style.primary.opacity(isChampion ? 0.28 : 0.12),
            radius: isChampion ? 14 : 8,
            y: isChampion ? 6 : 4
        )
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.linear(duration: isChampion ? 2.6 : 3.4).repeatForever(autoreverses: false)) {
                shimmerOffset = 1.6
            }
            if isChampion {
                withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) {
                    crownFloat = true
                }
            }
        }
    }
}
