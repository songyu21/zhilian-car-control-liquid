#if BLUETOOTH_KEYS_ENABLED
import SwiftUI

/// Everyday BLE-key controls. Protocol probes stay outside the user flow.
struct SelfKeyView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var channel = SelfKeyChannel.shared
    @StateObject private var renewalService = DigitalKeyService()
    @AppStorage("dkLastVIN") private var storedVIN = ""
    @AppStorage("dkSelfKeyDaemon") private var daemonOn = false
    @State private var vin = UserDefaults.standard.string(forKey: "dkLastVIN") ?? ""
    @State private var materialReady: Bool?
    @State private var credentialPresent = false
    @State private var configurationReady = false
    @State private var configurationDetail = ""
    @State private var confirmingType = false
    @State private var refreshing = false
    @State private var operationError = ""
    @State private var showLog = false
    @State private var unlocked = false
    @State private var renewNote = ""
    #if DEBUG
    @State private var showDeveloperTools = false
    @State private var expectedName = ""
    @State private var rawPairingIdentifier = ""
    #endif

    private var theme: StudioTheme { StudioTheme(scheme: colorScheme) }
    private var targetVIN: String {
        let selected = (model.selected?.vin ?? "").trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        return selected.isEmpty ? vin.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() : selected
    }
    private var vehicleName: String {
        guard let selected = model.selected, selected.vin == targetVIN, !selected.name.isEmpty else {
            return targetVIN.isEmpty ? "尚未选择车辆" : "当前车辆"
        }
        return selected.name
    }
    private var livePairCode: String? { channel.running ? channel.displayedPairingCode : nil }
    private func pairingTargetName() throws -> String {
        let metadata = model.selected?.vin == targetVIN ? model.selected?.bleMetadata : nil
        #if DEBUG
        return try SelfPairingConfigurationStore.expectedName(vin: targetVIN, explicitName: expectedName, metadata: metadata)
        #else
        return try SelfPairingConfigurationStore.expectedName(vin: targetVIN, metadata: metadata)
        #endif
    }

    var body: some View {
        List {
            connectionSummary
            Section("当前车辆") {
                Label {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(vehicleName).font(.body.weight(.medium))
                        Text(targetVIN.isEmpty ? "请先在首页选择车辆" : "VIN 尾号 " + targetVIN.suffix(4))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                } icon: {
                    Image(systemName: "car.side.fill").foregroundStyle(theme.accent)
                }
            }
            if !targetVIN.isEmpty {
                keySection
                if materialReady == true && unlocked {
                    if !configurationReady {
                        Section {
                            Label("车辆连接资料待完善", systemImage: "exclamationmark.circle").foregroundStyle(.orange)
                            Text("请先更新车辆资料。如果仍无法连接，可通过连接记录反馈。")
                                .font(.subheadline).foregroundStyle(.secondary)
                            refreshVehicleButton
                        }
                        configurationDiagnostics
                        if canConfirmPairingType {
                            Section {
                                Button { confirmPairingType() } label: {
                                    if confirmingType {
                                        HStack(spacing: 8) {
                                            ProgressView().controlSize(.small)
                                            Text("正在保存…")
                                        }
                                    } else {
                                        Label("按本车资料确认配对类型 2", systemImage: "checkmark.shield")
                                    }
                                }
                                .disabled(confirmingType || channel.running)
                            } footer: {
                                Text("确认本车使用类型 2 配对码后才点。保存后本机记住原始蓝牙 ID 与类型，之后不必再等云端重复下发。")
                            }
                        }
                    }
                    if channel.needsPairing {
                        Section("首次配对") {
                            Text("请靠近车辆并点「连接车辆」。如果系统弹出蓝牙配对请求，请输入本页顶部显示的六位码。")
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    connectionSection
                }
            }
            if !operationError.isEmpty {
                Section {
                    Label(operationError, systemImage: "exclamationmark.circle").font(.callout).foregroundStyle(.orange)
                }
            }
            Section {
                Button { showLog = true } label: { Label("连接记录与反馈", systemImage: "text.bubble") }
            } footer: {
                Text(unlocked ? "首次连接请在车旁完成配对。连接成功后，能否开门或启动车辆以实车反馈为准。"
                     : "授权验证需要联网；完成授权不会自动领取钥匙或连接车辆。")
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(theme.background)
        .navigationTitle(livePairCode.map { "配对码：\($0)" } ?? "数字钥匙")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .top, spacing: 0) { pairingCodeBanner }
        .task {
            channel.restoreLog(); VehicleKeyMaterial.purgeLegacyCache()
            renewalService.loadLocalState()
            await tryAutoRenew()
        }
        .onAppear {
            if (channel.running || channel.daemonRunning),
               channel.vehicleVIN != targetVIN || !KeyAccessGate.unlocked(vin: targetVIN) { disconnect() }
            refreshLocalState()
            loadAutomaticPairingParameters()
            daemonOn = channel.daemonRunning
        }
        .onChangeCompat(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            Task { await tryAutoRenew() }
        }
        .onChangeCompat(of: model.selected) { previous, next in
            if previous?.vin != next?.vin {
                if channel.running || channel.daemonRunning { disconnect() }
                operationError = ""
                #if DEBUG
                expectedName = ""
                rawPairingIdentifier = ""
                #endif
            }
            if let next, !next.vin.isEmpty { vin = next.vin }
            refreshLocalState()
            loadAutomaticPairingParameters()
        }
        .onChangeCompat(of: channel.daemonRunning) { _, active in daemonOn = active }
        .sheet(isPresented: $showLog) { connectionLog }
        #if DEBUG
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showDeveloperTools = true } label: { Image(systemName: "wrench.and.screwdriver") }
                    .accessibilityLabel("开发者工具")
            }
        }
        .sheet(isPresented: $showDeveloperTools) { developerTools }
        #endif
    }

    private var connectionSummary: some View {
        Section {
            HStack(alignment: .top, spacing: 16) {
                Image(systemName: !unlocked ? "lock.shield" : channel.isConnectionVerified ? "key.radiowaves.forward.fill" : "key.horizontal.fill")
                    .font(.system(size: 26, weight: .medium))
                    .foregroundStyle(channel.isConnectionVerified ? theme.statusReady : theme.accent)
                    .frame(width: 54, height: 54)
                    .background((channel.isConnectionVerified ? theme.statusReady : theme.accent).opacity(0.12),
                                in: RoundedRectangle(cornerRadius: 16))
                VStack(alignment: .leading, spacing: 7) {
                    Text(unlocked ? channel.userStatusTitle : "需要本地配置").font(.title3.weight(.semibold))
                    Text(unlocked ? channel.userStatusMessage : "请保存本车的本地配置，再使用合法授权的钥匙材料。")
                        .font(.subheadline).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                if unlocked && channel.running && !channel.isConnectionVerified {
                    ProgressView().controlSize(.small).padding(.top, 5)
                }
            }.padding(.vertical, 10)
        }
    }

    private var keySection: some View {
        Section("本机钥匙") {
            if !unlocked {
                Label("尚未配置当前车辆", systemImage: "lock.shield")
                    .foregroundStyle(.orange)
                NavigationLink { IngeekVendorView(authorizationOnly: true) } label: {
                    Label("配置当前车辆", systemImage: "person.badge.key")
                }.disabled(channel.running)
                Text("先填写本地配置，再检查官方钥匙授权及本机材料。无需开发者授权码。")
                    .font(.caption).foregroundStyle(.secondary)
            } else {
                NavigationLink { IngeekVendorView(authorizationOnly: true) } label: {
                    Label("本车蓝牙配置（修改/补齐模板）", systemImage: "slider.horizontal.3")
                }.disabled(channel.running)
                if materialReady == nil {
                    HStack(spacing: 10) { ProgressView(); Text("正在检查钥匙…") }
                } else if materialReady == true {
                    Label("本机钥匙已保存", systemImage: "checkmark.seal.fill").foregroundStyle(theme.statusReady)
                    if renewalService.materialIsTemporary == false {
                        Text("已领取 op 31 直领的长期/授权钥匙（不是 24 小时临时钥匙）。")
                            .font(.caption).foregroundStyle(.secondary)
                    } else if let at = renewalService.materialDownloadedAt {
                        let formatter: DateFormatter = {
                            let f = DateFormatter()
                            f.locale = Locale(identifier: "zh_CN")
                            f.dateFormat = "MM-dd HH:mm"
                            return f
                        }()
                        let expires = at.addingTimeInterval(24 * 3600)
                        Text(renewalService.materialIsTemporary == true
                             ? (expires > Date()
                                ? "临时钥匙有效期至 \(formatter.string(from: expires))；联网打开 App 会自动续期。"
                                : "临时钥匙已过期；联网打开 App 会自动续领。")
                             : "钥匙已保存；若为临时钥匙，联网打开 App 会自动续领。")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    if !renewNote.isEmpty {
                        Text(renewNote).font(.caption).foregroundStyle(theme.statusReady)
                    }
                    NavigationLink { DigitalKeyView() } label: {
                        Label("管理本机钥匙", systemImage: "key.horizontal")
                    }.disabled(channel.running)
                } else {
                    Label(credentialPresent ? "钥匙暂不可用" : "尚未领取钥匙", systemImage: "key.fill").foregroundStyle(.orange)
                    Text(credentialPresent ? "请先检查本机钥匙，再按提示处理。" : "先为这台手机领取钥匙，再到车旁连接。")
                        .font(.subheadline).foregroundStyle(.secondary)
                    NavigationLink { DigitalKeyView() } label: {
                        Label(credentialPresent ? "检查与领取钥匙" : "领取钥匙", systemImage: "arrow.down.circle")
                    }.disabled(channel.running)
                }
            }
        }
    }

    /// App 联网打开且钥匙剩余不足 12 小时（或已过期）时自动续领；无网时直接跳过。
    @MainActor
    private func tryAutoRenew() async {
        guard !targetVIN.isEmpty, !model.isDemo, KeyAccessGate.unlocked(vin: targetVIN) else { return }
        let before = renewalService.materialDownloadedAt
        let renewed = await renewalService.autoRenewIfNeeded(vin: targetVIN)
        renewalService.loadLocalState()
        if renewed {
            refreshLocalState()
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "zh_CN")
            formatter.dateFormat = "MM-dd HH:mm"
            if let at = renewalService.materialDownloadedAt {
                renewNote = "已自动续期至 " + formatter.string(from: at.addingTimeInterval(24 * 3600))
            } else {
                renewNote = "已自动续期"
            }
        } else if let before, before.addingTimeInterval(24 * 3600) <= Date(),
                  renewalService.message.contains("网络") {
            renewNote = "临时钥匙已过期；请连网后打开本页自动续领"
        }
    }

    private var connectionSection: some View {
        Section {
            Button {
                if channel.running || channel.daemonRunning { disconnect() } else { connect() }
            } label: {
                Label(channel.running || channel.daemonRunning ? "断开连接" : "连接车辆",
                      systemImage: channel.running || channel.daemonRunning ? "xmark.circle" : "antenna.radiowaves.left.and.right")
                    .font(.body.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 40)
            }
            .buttonStyle(.borderedProminent)
            .tint(channel.running || channel.daemonRunning ? Color.secondary : theme.accent)
            .disabled(!channel.running && !channel.daemonRunning && (!configurationReady || model.isDemo))
            .listRowSeparator(.hidden)
            Toggle(isOn: Binding(get: { daemonOn }, set: setAutomaticConnection)) {
                Label("自动重连（打开 App 自动连车）", systemImage: "arrow.triangle.2.circlepath")
            }
            .disabled(!channel.daemonRunning && (channel.running || !configurationReady || channel.needsPairing || model.isDemo))
            Toggle(isOn: Binding(get: { channel.autoUnlockEnabled },
                                 set: { UserDefaults.standard.set($0, forKey: SelfKeyChannel.autoUnlockKey) })) {
                Label("靠近自动解锁", systemImage: "lock.open")
            }
            Toggle(isOn: Binding(get: { channel.autoLockEnabled },
                                 set: { UserDefaults.standard.set($0, forKey: SelfKeyChannel.autoLockKey) })) {
                Label("远离自动上锁", systemImage: "lock.fill")
            }
            Button {
                channel.runNearbyScan(vin: targetVIN)
                showLog = true
            } label: {
                Label("扫描附近蓝牙（排查找不到车）", systemImage: "dot.radiowaves.left.and.right")
            }
            .disabled(channel.running || channel.daemonRunning)
            if channel.sessionEstablished {
                HStack(spacing: 10) {
                    Button {
                        Task { await channel.sendVehicleCommand(unlock: true) }
                        showLog = true
                    } label: {
                        Label("解锁", systemImage: "lock.open").frame(maxWidth: .infinity, minHeight: 34)
                    }
                    .buttonStyle(.borderedProminent).tint(theme.accent)
                    Button {
                        Task { await channel.sendVehicleCommand(unlock: false) }
                        showLog = true
                    } label: {
                        Label("上锁", systemImage: "lock.fill").frame(maxWidth: .infinity, minHeight: 34)
                    }
                    .buttonStyle(.bordered)
                }
                .listRowSeparator(.hidden)
            }
        } header: { Text("连接") } footer: {
            Text(daemonOn ? "已开启自动重连：车在附近时自动建会话，信号 ≥ -75 dBm 自动解锁；连续 6 秒 ≤ -80 dBm 自动上锁。后台连接受系统调度影响。"
                 : channel.running ? "本次连接保持约 4 分钟。若需自动重连，请先断开本次连接，再打开开关。"
                 : "单次连接保持约 4 分钟。首次配对完成后，可开启自动重连。")
        }
    }

    private var refreshVehicleButton: some View {
        Button {
            refreshing = true
            Task {
                await model.refresh()
                loadAutomaticPairingParameters()
                refreshLocalState()
                // 把同步结果也写进「连接记录」，否则用户点完看不到任何回执。
                channel.appendExternalLog(["资料同步：\(configurationDetail)"])
                refreshing = false
            }
        } label: {
            HStack(spacing: 8) {
                if refreshing { ProgressView().controlSize(.small) }
                Text(refreshing ? "正在更新…" : "更新车辆资料")
            }
        }
        .disabled(refreshing || model.isBusy || !model.loggedIn || model.isDemo || model.provider != .chery || channel.running)
    }

    private var currentMetadata: VehicleBLEMetadata? {
        model.selected?.vin == targetVIN ? model.selected?.bleMetadata : nil
    }

    /// 只在「本车资料已经够算码，只差类型」时允许确认，避免缺 ID 时乱点。
    private var canConfirmPairingType: Bool {
        guard !configurationReady, let metadata = currentMetadata,
              metadata.rawIdentifier != nil else { return false }
        if metadata.bleNameType == 2 { return true }
        return SelfPairingConfigurationStore.diagnostics(vin: targetVIN).cloudNameType == 2
    }

    /// 普通界面可见的只读诊断：只显示「有/无」和尾号，不回传完整标识。
    /// 用户截图一张就能分清卡在奇瑞资料、本机云端配置还是本机缓存。
    @ViewBuilder private var configurationDiagnostics: some View {
        let metadata = currentMetadata
        let local = SelfPairingConfigurationStore.diagnostics(vin: targetVIN)
        Section {
            LabeledContent("本车云端资料", value: metadata == nil ? "未返回" : "已返回")
            LabeledContent("原始蓝牙 ID", value: metadata?.rawIdentifier.map { "有（\(shortTail($0))）" } ?? "缺")
            LabeledContent("名称类型", value: metadata?.bleNameType.map(String.init) ?? "缺")
            LabeledContent("配对码类型", value: (metadata?.pairCodeType ?? local.cloudPairCodeType).map(String.init) ?? "缺")
            LabeledContent("云端配置", value: local.profilePresent ? (local.profileExpired ? "已过期" : "有效") : "无")
            LabeledContent("本机缓存", value: local.localRawTail.map { "有（\($0)）" } ?? "无")
            if !configurationDetail.isEmpty {
                Text(configurationDetail)
                    .font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
            }
        } header: { Text("资料诊断") } footer: {
            Text("首次连接需要「原始蓝牙 ID + 类型 2」。缺任何一项都会停在这里；连接记录里可看每次同步的结果。")
        }
    }

    private func shortTail(_ identifier: String) -> String {
        let value = identifier.uppercased()
        return value.count <= 4 ? value : "…" + String(value.suffix(4))
    }

    private func confirmPairingType() {
        guard let metadata = currentMetadata, let raw = metadata.rawIdentifier else { return }
        confirmingType = true
        operationError = ""
        do {
            let name = try pairingTargetName()
            try SelfPairingConfigurationStore.save(rawIdentifier: raw, type: 2,
                                                   vin: targetVIN, expectedName: name)
            loadAutomaticPairingParameters()
        } catch {
            let message = (error as? LocalizedError)?.errorDescription ?? "\(error)"
            configurationDetail = message
            operationError = "没能保存配对资料：" + message
        }
        confirmingType = false
    }

    @ViewBuilder private var pairingCodeBanner: some View {
        if let code = livePairCode {
            VStack(spacing: 6) {
                Text("蓝牙配对码").font(.caption).foregroundStyle(.secondary)
                Text(code).font(.system(size: 40, weight: .bold, design: .monospaced))
                Text("输入系统配对框 · 点数字可复制").font(.caption).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity).padding(.vertical, 12)
            .background(.regularMaterial)
            .onTapGesture { UIPasteboard.general.string = code }
            .accessibilityElement(children: .combine).accessibilityAddTraits(.isButton)
            .accessibilityHint("复制本次蓝牙配对码")
        }
    }

    private var connectionLog: some View {
        NavigationStack {
            ScrollView {
                Text(channel.lines.isEmpty ? "暂无连接记录。连接遇到问题时，可在这里导出记录。" : channel.lines.joined(separator: "\n"))
                    .font(.system(.caption, design: .monospaced)).textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading).padding()
            }
            .navigationTitle("连接记录").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if let url = channel.exportLogURL() {
                        ShareLink(item: url) { Label("导出记录", systemImage: "square.and.arrow.up") }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) { Button("完成") { showLog = false } }
            }
        }
    }

    private func refreshLocalState() {
        unlocked = KeyAccessGate.unlocked(vin: targetVIN)
        guard unlocked else { materialReady = false; credentialPresent = false; return }
        let status = VehicleKeyMaterial.status()
        materialReady = status.ready
        credentialPresent = status.hasCredential
    }

    /// Opening this page consumes only the selected vehicle and local cache.
    /// Registration and key download always require an explicit user action.
    private func loadAutomaticPairingParameters() {
        configurationReady = false
        guard unlocked else { configurationDetail = "请先配置当前车辆。"; return }
        do {
            let name = try pairingTargetName()
            if model.provider == .chery, !model.isDemo,
               let car = model.selected, car.vin == targetVIN,
               let metadata = car.bleMetadata, metadata.rawIdentifier != nil {
                try SelfPairingConfigurationStore.record(metadata: metadata, vin: targetVIN, expectedName: name)
            }
            _ = try SelfPairingConfigurationStore.resolve(vin: targetVIN, expectedName: name)
            configurationReady = true
            configurationDetail = "本车连接资料已就绪。"
        } catch { configurationDetail = error.localizedDescription }
        #if DEBUG
        rawPairingIdentifier = SelfPairingConfigurationStore.rawIdentifier(vin: targetVIN) ?? ""
        #endif
    }

    private func connect() {
        operationError = ""
        storedVIN = targetVIN
        vin = targetVIN
        do {
            let name = try pairingTargetName()
            if channel.needsPairing { channel.clearPairingBlock() }
            channel.start(expectedName: name, vin: targetVIN, monitorSeconds: 240)
        } catch { operationError = "连接资料不完整，请更新车辆资料后重试。" }
    }
    private func disconnect() { channel.stop(); daemonOn = false }
    private func setAutomaticConnection(_ on: Bool) {
        operationError = ""
        if !on { channel.stopDaemon(); daemonOn = false; return }
        do {
            let name = try pairingTargetName()
            storedVIN = targetVIN
            channel.startDaemon(expectedName: name, vin: targetVIN)
            daemonOn = channel.daemonRunning
        } catch {
            daemonOn = false
            operationError = "连接资料不完整，请更新车辆资料后重试。"
        }
    }

    #if DEBUG
    private var developerTools: some View {
        NavigationStack {
            Form {
                Section("本车资料") {
                    LabeledContent("VIN", value: targetVIN)
                    TextField("广播名覆盖（留空自动读取）", text: $expectedName)
                        .textInputAutocapitalization(.characters).autocorrectionDisabled()
                    if let name = try? pairingTargetName() { LabeledContent("已识别广播", value: name) }
                    Text(configurationDetail).font(.caption).textSelection(.enabled)
                    refreshVehicleButton
                    TextField("原始蓝牙 ID", text: $rawPairingIdentifier)
                        .textInputAutocapitalization(.characters).autocorrectionDisabled()
                    Button("确认类型 2 并保存本车参数") {
                        do {
                            try SelfPairingConfigurationStore.save(rawIdentifier: rawPairingIdentifier,
                                type: 2, vin: targetVIN, expectedName: pairingTargetName())
                            loadAutomaticPairingParameters()
                        } catch { configurationDetail = error.localizedDescription }
                    }.disabled(channel.running)
                }
                Section("诊断信息") {
                    LabeledContent("阶段", value: channel.phase.title)
                    LabeledContent("状态帧", value: "\(channel.frameCount)")
                    Text(channel.detail).font(.caption)
                }
            }
            .navigationTitle("开发者工具").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("完成") { showDeveloperTools = false } } }
        }
    }
    #endif
}
#endif
