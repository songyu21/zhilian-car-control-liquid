#if BLUETOOTH_KEYS_ENABLED
import SwiftUI
struct IngeekVendorView: View {
    var authorizationOnly = false
    @EnvironmentObject private var model: AppModel
    @State private var json = ""
    @State private var status = ""
    @StateObject private var bridge = IngeekVendorBridge.shared
    var body: some View {
        Form {
            Section("本地蓝牙配置") {
                Text("配置保存到本机钥匙串；车辆钥匙仍需官方账号登录态和合法签发的钥匙材料。")
                TextEditor(text: $json).frame(minHeight: 260).autocorrectionDisabled().textInputAutocapitalization(.never)
                    .font(.system(.caption, design: .monospaced))
                Button("按默认模板填入（六项互操作常量 + 当前车辆资料）") {
                    fillTemplate(userInitiated: true)
                }
                Button("保存当前车辆配置") {
                    do {
                        guard let car = model.selected else { throw VehicleShortcutError("请先选择车辆。") }
                        let profile = try JSONDecoder().decode(DKProfile.self, from: Data(json.utf8))
                        try DKProfileStore.saveLocal(profile, expectedVIN: car.vin)
                        status = "已保存本地配置；不代表车辆钥匙认证成功。下一步回上一页打开「蓝牙钥匙与配对」。"
                    } catch { status = error.localizedDescription }
                }
                .font(.body.weight(.medium))
                Text(status).font(.caption).foregroundStyle(.secondary)
            }
            Section("自研连接") {
                NavigationLink("蓝牙钥匙与配对") { SelfKeyView().environmentObject(model) }
                NavigationLink("官方授权材料检查与领取") { DigitalKeyView().environmentObject(model) }
                NavigationLink("实验协议诊断") { DigitalKeyBLEView().environmentObject(model) }
            }
            if !authorizationOnly {
                Section("原厂 SDK 桥接（需自行合法提供厂商库）") {
                    Button("初始化厂商 SDK") { Task { await bridge.loadAndInitialize() } }
                    Button("连接当前车辆") {
                        guard let vin = model.selected?.vin else { return }
                        Task { await bridge.connectVehicle(vin: vin) }
                    }
                    Text("未包含厂商二进制；无厂商库时此路径不可用。配对和实际车控须由使用者明确发起。")
                }
            }
        }
        .navigationTitle("蓝牙钥匙本地配置")
        .onAppear {
            if let car = model.selected, let profile = DKProfileStore.authorizedProfile(vin: car.vin) {
                if profile.hasProvisioningInterop,
                   let data = try? JSONEncoder().encode(profile) {
                    json = String(decoding: data, as: UTF8.self)
                    status = "已载入本机已保存的配置。"
                } else {
                    // 旧版本保存的配置可能没有 dkFingerprint / dkParamKey，用默认模板补齐后再保存。
                    fillTemplate(userInitiated: false)
                    status = "检测到本机旧配置缺少领料必需的应用指纹/请求密钥，已按默认模板补齐草稿（保留原有车辆字段），请点「保存当前车辆配置」。"
                }
            } else if json.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                fillTemplate(userInitiated: false)
            }
        }
    }

    /// 六项整车通用的互操作常量（与瑞云智行 1.0.4 反编译信息一致，不是个人凭据）。
    private enum Defaults {
        static let appId = "cb54653a1e3d6f6e"
        static let companyId = "001014006"
        static let apiBase = "https://cloudrivechery.mychery.com"
        static let apiPath = "/cheryAppData/DKtrans/business"
        static let dkFingerprint = "11be9804df01ae44c02bf434ce9278e26728945d"
        static let dkParamKey = "MTIzNDU2Nzg4NzY1NDMyMQ=="
    }

    private func fillTemplate(userInitiated: Bool) {
        guard let car = model.selected else {
            if userInitiated { status = "请先在首页选择车辆。" }
            return
        }
        let vin = car.vin.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let meta = car.bleMetadata?.vin == vin ? car.bleMetadata : nil
        let existing = DKProfileStore.authorizedProfile(vin: vin)
        let metaRaw = meta?.rawIdentifier.flatMap { SelfKeyTarget.normalized($0) } ?? ""
        let existingRaw = existing?.rawBLEIdentifier.flatMap { SelfKeyTarget.normalized($0) } ?? ""
        let raw = metaRaw.isEmpty ? existingRaw : metaRaw
        let existingSuffix = existing?.bleSuffix.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() ?? ""
        let suffix: String
        if !existingSuffix.isEmpty, existingSuffix.count == 12, existingSuffix.allSatisfy({ $0.isHexDigit }) {
            suffix = existingSuffix
        } else {
            suffix = raw.isEmpty ? "" : SelfKeyTarget.derivedSuffix(forRaw: raw)
        }
        let pairType = meta?.pairCodeType ?? existing?.pairCodeType ?? 2
        let nameType = meta?.bleNameType ?? existing?.bleNameType ?? 2
        let exp = Date().timeIntervalSince1970 + 365 * 24 * 3600
        var draft: [String: Any] = [
            "v": 1,
            "vin": vin,
            "blePrefix": "CHR",
            "bleSuffix": suffix,
            "rssiThreshold": -70,
            "statusOffset": 8,
            "statusLength": 4,
            "appId": Defaults.appId,
            "companyId": Defaults.companyId,
            "apiBase": Defaults.apiBase,
            "apiPath": Defaults.apiPath,
            "dkFingerprint": Defaults.dkFingerprint,
            "dkParamKey": Defaults.dkParamKey,
            "bleNameType": nameType,
            "exp": exp
        ]
        if !raw.isEmpty { draft["rawBLEIdentifier"] = raw }
        if let modelCode = meta?.modelCode ?? existing?.model, !modelCode.isEmpty { draft["model"] = modelCode }
        if pairType == 2 { draft["pairCodeType"] = 2 }
        if let data = try? JSONSerialization.data(withJSONObject: draft, options: [.prettyPrinted, .sortedKeys]),
           let text = String(data: data, encoding: .utf8) {
            json = text
        }
        var notes: [String] = []
        notes.append(meta == nil ? "云端未返回本车蓝牙资料" : "已带入本车云端资料")
        if raw.isEmpty {
            notes.append("缺少原始蓝牙 ID 与后缀，请先回首页刷新车辆资料或手填 rawBLEIdentifier（12 位十六进制）与 bleSuffix")
        } else {
            notes.append("广播名后缀按类型 2 规则由原始 ID 派生为 CHR\(suffix)")
        }
        if let t = meta?.bleNameType { notes.append("云端名称类型 \(t)") }
        if meta?.pairCodeType == nil { notes.append("云端未返回配对码类型，草稿按类型 2 填入，需在上一页资料诊断里核实") }
        status = (userInitiated ? "已按默认模板填入草稿（未保存）。" : "已按默认模板预填草稿。") + notes.joined(separator: "；") + "。核对后点「保存当前车辆配置」。"
    }
}
#endif