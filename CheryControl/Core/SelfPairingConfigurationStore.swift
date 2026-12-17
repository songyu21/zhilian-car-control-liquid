#if BLUETOOTH_KEYS_ENABLED
#if canImport(UIKit)
import Foundation
import CoreFoundation

/// Stores only verified per-vehicle pairing inputs. It neither obtains account
/// authorization nor makes requests, and never borrows another VIN's profile.
enum SelfPairingConfigurationStore {
    enum ConfigurationError: LocalizedError {
        case missingVIN
        case missingTarget
        case missingNameType
        case invalidTarget
        case targetMismatch
        case expiredProfile
        case missingIdentifier
        case missingType
        case unsupportedNameType
        case invalidCache

        var errorDescription: String? {
            switch self {
            case .missingVIN: return "请先选择本次配对的车辆。"
            case .missingTarget: return "还没有这辆车的蓝牙广播目标，请先读取本车云端资料或选择本车广播。"
            case .missingNameType: return "缺少本车蓝牙名称类型，不能仅凭原始 ID 推测广播名；请先核实云端配置。"
            case .invalidTarget: return "本车广播名配置无效，需要 CHR 加十二位十六进制后缀。"
            case .targetMismatch: return "配对配置与当前车辆广播名不一致，请核对本车资料后重新保存。"
            case .expiredProfile: return "这辆车的远程钥匙配置已过期，请重新获取配置或填写已核实的本车配对资料。"
            case .missingIdentifier: return "缺少本车原始蓝牙 ID，请填写云端原始 BLE ID，不能使用广播名后缀替代。"
            case .missingType: return "缺少本车配对码类型，请核实后填写；只有原始蓝牙 ID 还不能确定算法。"
            case .unsupportedNameType: return "这辆车的蓝牙名称类型尚未支持，不能套用现有配对算法。"
            case .invalidCache: return "本车配对配置缓存不完整或关联不一致，请核对后重新保存。"
            }
        }
    }

    private static let cachePrefix = "dk.selfPairing.configuration."
    private static let cloudPrefix = "dk.selfPairing.cloudMetadata."
    private static let legacyRawPrefix = "dk.vendor.rawBLEIdentifier."
    private static let legacyTypePrefix = "dk.vendor.pairCodeType."

    private struct CloudRecord {
        let target: SelfKeyTarget
        let pairCodeType: Int?
        let bleNameType: Int?
    }

    /// Recover only this VIN's known target. An explicitly entered malformed
    /// name is an error, not permission to pick another nearby CHR peripheral.
    static func expectedName(vin: String, explicitName: String = "", metadata: VehicleBLEMetadata? = nil) throws -> String {
        let vin = try canonicalVIN(vin)
        if let metadata, try canonicalVIN(metadata.vin) != vin { throw ConfigurationError.targetMismatch }
        if let explicit = nonempty(explicitName) { return try canonicalName(explicit) }
        let profile = freshProfile(vin: vin)
        if let profile, let target = try profileTargetName(profile) { return target }
        if let cloud = try cloudRecord(vin: vin) { return cloud.target.advertisedName }
        if let stored = UserDefaults.standard.object(forKey: cachePrefix + vin) {
            guard let record = stored as? [String: Any], record["vin"] as? String == vin,
                  let name = nonempty(record["expectedName"] as? String),
                  let raw = nonempty(record["rawIdentifier"] as? String) else { throw ConfigurationError.invalidCache }
            let savedName = try canonicalName(name)
            let target = try SelfKeyTarget(rawIdentifier: raw, advertisedSuffix: String(savedName.dropFirst(3)))
            return target.advertisedName
        }
        // No known name: derive only from an explicitly declared name type 2.
        // A pairCodeType or dkType value is not a substitute for bleNameType.
        if let metadata {
            guard let raw = nonempty(metadata.rawIdentifier) else { throw ConfigurationError.missingIdentifier }
            return try derivedName(raw: raw, nameType: metadata.bleNameType)
        }
        if let profile, let raw = nonempty(profile.rawBLEIdentifier) {
            return try derivedName(raw: raw, nameType: profile.bleNameType)
        }
        if profile == nil, !matchingProfiles(vin: vin).isEmpty { throw ConfigurationError.expiredProfile }
        throw ConfigurationError.missingTarget
    }

    /// A read-only cloud result contributes inputs, never a new key or a
    /// guessed algorithm. Unknown types remain absent in the saved record.
    static func record(metadata: VehicleBLEMetadata, vin: String, expectedName: String) throws {
        let vin = try canonicalVIN(vin)
        guard try canonicalVIN(metadata.vin) == vin else { throw ConfigurationError.targetMismatch }
        let expected = try Self.expectedName(vin: vin, explicitName: expectedName, metadata: metadata)
        guard let raw = nonempty(metadata.rawIdentifier) else { throw ConfigurationError.missingIdentifier }
        let target = try SelfKeyTarget(rawIdentifier: raw, advertisedSuffix: String(expected.dropFirst(3)))
        var record: [String: Any] = [
            "version": 1, "vin": vin, "expectedName": expected,
            "rawIdentifier": target.rawIdentifier
        ]
        if let type = metadata.pairCodeType { record["pairCodeType"] = type }
        if let type = metadata.bleNameType { record["bleNameType"] = type }
        if let model = nonempty(metadata.modelCode) { record["modelCode"] = model }
        // Explicit unsupported types are retained so an old manual type 2
        // cannot hide the latest cloud declaration during resolve/save.
        UserDefaults.standard.set(record, forKey: cloudPrefix + vin)
    }

    /// UI prefill only. A raw ID is not a complete executable configuration.
    /// It is always selected by this VIN, and checked against its own target.
    static func rawIdentifier(vin: String) -> String? {
        guard let vin = try? canonicalVIN(vin) else { return nil }
        if let profile = freshProfile(vin: vin), let raw = nonempty(profile.rawBLEIdentifier) {
            guard let name = try? profileTargetName(profile),
                  let target = try? SelfKeyTarget(rawIdentifier: raw, advertisedSuffix: String(name.dropFirst(3))) else { return nil }
            return target.rawIdentifier
        }
        if let cloud = try? cloudRecord(vin: vin) { return cloud.target.rawIdentifier }
        if let record = UserDefaults.standard.dictionary(forKey: cachePrefix + vin),
           record["vin"] as? String == vin,
           let raw = nonempty(record["rawIdentifier"] as? String),
           let name = record["expectedName"] as? String,
           let expected = try? canonicalName(name),
           let target = try? SelfKeyTarget(rawIdentifier: raw, advertisedSuffix: String(expected.dropFirst(3))) {
            return target.rawIdentifier
        }
        return UserDefaults.standard.string(forKey: legacyRawPrefix + vin).flatMap(SelfKeyTarget.normalized)
    }

    /// 只读诊断：只回答「有没有」，不回传任何完整标识。
    /// 用于普通界面定位到底卡在奇瑞资料、本机云端配置，还是本机缓存。
    struct Diagnostics {
        var cloudRawTail: String?
        var cloudPairCodeType: Int?
        var cloudNameType: Int?
        var profilePresent = false
        var profileExpired = false
        var localRawTail: String?
        var localPairCodeType: Int?
        var localConfirmed = false
        var legacyPresent = false
    }

    static func diagnostics(vin: String) -> Diagnostics {
        var result = Diagnostics()
        guard let vin = try? canonicalVIN(vin) else { return result }
        if let cloud = try? cloudRecord(vin: vin) {
            result.cloudRawTail = tail(cloud.target.rawIdentifier)
            result.cloudPairCodeType = cloud.pairCodeType
            result.cloudNameType = cloud.bleNameType
        }
        let profiles = matchingProfiles(vin: vin)
        result.profilePresent = !profiles.isEmpty
        result.profileExpired = !profiles.isEmpty && freshProfile(vin: vin) == nil
        if let record = UserDefaults.standard.dictionary(forKey: cachePrefix + vin),
           record["vin"] as? String == vin {
            if let raw = nonempty(record["rawIdentifier"] as? String) { result.localRawTail = tail(raw) }
            result.localPairCodeType = explicitInteger(record["pairCodeType"])
            result.localConfirmed = nonempty(record["confirmedRawIdentifier"] as? String) != nil
        }
        result.legacyPresent = nonempty(UserDefaults.standard.string(forKey: legacyRawPrefix + vin)) != nil
        return result
    }

    private static func tail(_ identifier: String) -> String {
        let value = identifier.uppercased()
        return value.count <= 4 ? value : "…" + String(value.suffix(4))
    }

    static func resolve(vin: String, expectedName: String) throws -> PairCode.Configuration {
        let vin = try canonicalVIN(vin)
        let expected = try Self.expectedName(vin: vin, explicitName: expectedName)
        let defaults = UserDefaults.standard
        let profiles = matchingProfiles(vin: vin)
        let fresh = freshProfile(vin: vin)
        if let fresh { try validateProfile(fresh, expectedName: expected) }
        let cloud = try cloudRecord(vin: vin)
        if let cloud { try validateCloud(cloud, expectedName: expected) }
        let preferredRaw = nonempty(fresh?.rawBLEIdentifier) ?? cloud?.target.rawIdentifier
        let declaredType = fresh?.pairCodeType ?? cloud?.pairCodeType
        // 云端当前下发的名称类型优先：类型 1 的实测广播后缀不一定等于
        // SHA256(raw) 派生值；只有类型 2 才强制自洽。
        let declaredNameType = cloud?.bleNameType ?? fresh?.bleNameType
        let effectiveNameType = declaredNameType ?? 2
        if let raw = preferredRaw, let type = declaredType {
            return try PairCode.Configuration(rawIdentifier: raw, advertisedSuffix: expected,
                pairCodeType: type, bleNameType: effectiveNameType)
        }

        if let stored = defaults.object(forKey: cachePrefix + vin) {
            guard let record = stored as? [String: Any], record["vin"] as? String == vin,
                  let name = record["expectedName"] as? String,
                  let raw = nonempty(record["rawIdentifier"] as? String) else { throw ConfigurationError.invalidCache }
            let savedName = try canonicalName(name)
            let target = try SelfKeyTarget(rawIdentifier: raw, advertisedSuffix: String(savedName.dropFirst(3)))
            let type = explicitInteger(record["pairCodeType"])
            let nameType = declaredNameType ?? explicitInteger(record["bleNameType"]) ?? 2
            if let cloud {
                // A new explicit manual confirmation can fill a missing cloud
                // type, but only for the exact same VIN, target and raw bytes.
                // Old manual records have no confirmedRawIdentifier marker.
                let confirmed = record["confirmedRawIdentifier"] as? String
                guard savedName == expected,
                      target.rawIdentifier == cloud.target.rawIdentifier,
                      confirmed == target.rawIdentifier,
                      preferredRaw.flatMap(SelfKeyTarget.normalized) == target.rawIdentifier,
                      let type else { throw ConfigurationError.missingType }
                return try PairCode.Configuration(rawIdentifier: target.rawIdentifier, advertisedSuffix: expected,
                    pairCodeType: type, bleNameType: nameType)
            }
            guard savedName == expected else { throw ConfigurationError.targetMismatch }
            guard let type = declaredType ?? type else { throw ConfigurationError.missingType }
            return try PairCode.Configuration(rawIdentifier: preferredRaw ?? target.rawIdentifier,
                advertisedSuffix: expected, pairCodeType: type, bleNameType: nameType)
        }

        // Raw-only legacy entries never imply type 2. With a current cloud
        // record lacking type, old legacy confirmations are not inherited.
        if cloud != nil { throw ConfigurationError.missingType }
        let legacyRaw = nonempty(defaults.string(forKey: legacyRawPrefix + vin))
        if let raw = preferredRaw ?? legacyRaw {
            guard let type = declaredType ?? explicitInteger(defaults.object(forKey: legacyTypePrefix + vin)) else {
                throw ConfigurationError.missingType
            }
            return try PairCode.Configuration(rawIdentifier: raw, advertisedSuffix: expected,
                pairCodeType: type, bleNameType: effectiveNameType)
        }
        if fresh == nil, !profiles.isEmpty { throw ConfigurationError.expiredProfile }
        throw ConfigurationError.missingIdentifier
    }

    /// 实车广播名与本机保存的不一致时自愈：只有当这个广播名正好等于
    /// 「CHR + SHA256(本车原始 ID)」时才接受，说明本车就是类型 2 规则，
    /// 之前保存的后缀属于别的来源（写错或抄了别的车），可以安全纠正。
    @discardableResult
    static func healAdvertisedName(_ advertised: String, vin: String) throws -> Bool {
        let vin = try canonicalVIN(vin)
        let name = try canonicalName(advertised)
        let defaults = UserDefaults.standard
        let fresh = freshProfile(vin: vin)
        let cloud = try cloudRecord(vin: vin)
        var cachedRecord = defaults.dictionary(forKey: cachePrefix + vin)
            .flatMap { $0["vin"] as? String == vin ? $0 : nil }
        let raw = nonempty(fresh?.rawBLEIdentifier)
            ?? cloud?.target.rawIdentifier
            ?? cachedRecord.flatMap { $0["rawIdentifier"] as? String }.flatMap(nonempty)
            ?? nonempty(defaults.string(forKey: legacyRawPrefix + vin))
        guard let raw else { throw ConfigurationError.missingIdentifier }
        guard let normalized = SelfKeyTarget.normalized(raw) else {
            throw SelfKeyTarget.ValidationError.badIdentifier
        }
        let derived = try canonicalName("CHR" + SelfKeyTarget.derivedSuffix(forRaw: normalized))
        guard derived == name else { return false }

        // 1) 本地 DK 配置：把广播名后缀改成实车值，名称类型记为 2。
        if var profile = fresh {
            profile.bleSuffix = String(name.dropFirst(3))
            profile.bleNameType = 2
            try DKProfileStore.saveLocal(profile, expectedVIN: vin)
        }
        // 2) 云端资料缓存与 3) 本机配对缓存同步纠正。
        var cloudRecordNew = cloud == nil ? nil : defaults.dictionary(forKey: cloudPrefix + vin)
        if cloudRecordNew != nil {
            cloudRecordNew?["expectedName"] = name
            cloudRecordNew?["bleNameType"] = 2
            defaults.set(cloudRecordNew, forKey: cloudPrefix + vin)
        }
        if cachedRecord != nil {
            cachedRecord?["expectedName"] = name
            cachedRecord?["bleNameType"] = 2
            cachedRecord?["rawIdentifier"] = normalized
            cachedRecord?["confirmedRawIdentifier"] = normalized
            defaults.set(cachedRecord, forKey: cachePrefix + vin)
        }
        defaults.set(normalized, forKey: legacyRawPrefix + vin)
        return true
    }

    static func save(rawIdentifier: String, type: Int, vin: String, expectedName: String) throws {
        let vin = try canonicalVIN(vin)
        let expected = try Self.expectedName(vin: vin, explicitName: expectedName)
        let fresh = freshProfile(vin: vin)
        let cloud = try cloudRecord(vin: vin)
        if let fresh { try validateProfile(fresh, expectedName: expected) }
        if let cloud { try validateCloud(cloud, expectedName: expected) }
        let nameType = cloud?.bleNameType ?? fresh?.bleNameType ?? 2
        let configuration = try PairCode.Configuration(rawIdentifier: rawIdentifier,
            advertisedSuffix: expected, pairCodeType: type, bleNameType: nameType)
        if let cloud {
            guard cloud.target.rawIdentifier == configuration.target.rawIdentifier else { throw ConfigurationError.targetMismatch }
        }
        let defaults = UserDefaults.standard
        defaults.set([
            "version": 1, "vin": vin, "expectedName": expected,
            "rawIdentifier": configuration.target.rawIdentifier,
            "confirmedRawIdentifier": configuration.target.rawIdentifier,
            "pairCodeType": type,
            "bleNameType": nameType
        ], forKey: cachePrefix + vin)
        defaults.set(configuration.target.rawIdentifier, forKey: legacyRawPrefix + vin)
        defaults.set(type, forKey: legacyTypePrefix + vin)
    }

    private static func cloudRecord(vin: String) throws -> CloudRecord? {
        guard let value = UserDefaults.standard.object(forKey: cloudPrefix + vin) else { return nil }
        guard let record = value as? [String: Any], record["vin"] as? String == vin,
              let name = record["expectedName"] as? String,
              let raw = nonempty(record["rawIdentifier"] as? String) else { throw ConfigurationError.invalidCache }
        let expected = try canonicalName(name)
        let target = try SelfKeyTarget(rawIdentifier: raw, advertisedSuffix: String(expected.dropFirst(3)))
        let pairType = explicitInteger(record["pairCodeType"])
        let nameType = explicitInteger(record["bleNameType"])
        guard record["pairCodeType"] == nil || pairType != nil,
              record["bleNameType"] == nil || nameType != nil else { throw ConfigurationError.invalidCache }
        return CloudRecord(target: target, pairCodeType: pairType, bleNameType: nameType)
    }

    private static func validateCloud(_ record: CloudRecord, expectedName: String) throws {
        guard record.target.advertisedName == expectedName else { throw ConfigurationError.targetMismatch }
        // 云端记录里的广播名是明确的 expectedName，不靠 bleNameType 推导；
        // 类型 1（本车服务端实测值）与类型 2 都放行，其它未知类型仍拒绝。
        if let type = record.bleNameType, ![1, 2].contains(type) { throw ConfigurationError.unsupportedNameType }
        if let type = record.pairCodeType, type != 2 { throw PairCode.Failure.unsupportedType }
    }

    private static func matchingProfiles(vin: String) -> [DKProfile] {
        [DKProfileStore.active, DKProfileStore.cached(vin: vin)].compactMap { $0 }
            .filter { $0.vin.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() == vin }
    }
    private static func freshProfile(vin: String) -> DKProfile? {
        matchingProfiles(vin: vin).filter { $0.exp.isFinite && !$0.isExpired }.max { $0.exp < $1.exp }
    }
    private static func validateProfile(_ profile: DKProfile, expectedName: String) throws {
        if let knownName = try profileTargetName(profile), knownName != expectedName { throw ConfigurationError.targetMismatch }
        // 只有 bleSuffix 为空、必须从原始 ID 推导广播名时，bleNameType 才必须为 2
        // （由 derivedName 把守）。后缀已明确写死时，类型 1 也放行。
        if nonempty(profile.bleSuffix) == nil {
            if let type = profile.bleNameType, type != 2 { throw ConfigurationError.unsupportedNameType }
        } else if let type = profile.bleNameType, ![1, 2].contains(type) {
            throw ConfigurationError.unsupportedNameType
        }
        if let type = profile.pairCodeType, type != 2 { throw PairCode.Failure.unsupportedType }
    }
    private static func profileTargetName(_ profile: DKProfile) throws -> String? {
        if let prefix = nonempty(profile.blePrefix), prefix.uppercased() != "CHR" {
            throw ConfigurationError.invalidTarget
        }
        if nonempty(profile.bleSuffix) != nil { return try canonicalName(profile.bleFullName) }
        guard let raw = nonempty(profile.rawBLEIdentifier), profile.bleNameType == 2 else { return nil }
        return try derivedName(raw: raw, nameType: profile.bleNameType)
    }
    private static func derivedName(raw: String, nameType: Int?) throws -> String {
        guard let nameType else { throw ConfigurationError.missingNameType }
        guard nameType == 2 else { throw ConfigurationError.unsupportedNameType }
        guard let normalized = SelfKeyTarget.normalized(raw) else { throw SelfKeyTarget.ValidationError.badIdentifier }
        return try canonicalName("CHR" + SelfKeyTarget.derivedSuffix(forRaw: normalized))
    }
    private static func canonicalVIN(_ vin: String) throws -> String {
        let value = vin.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !value.isEmpty else { throw ConfigurationError.missingVIN }
        return value
    }
    private static func canonicalName(_ name: String) throws -> String {
        let text = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.unicodeScalars.allSatisfy({ $0.isASCII }) else { throw ConfigurationError.invalidTarget }
        let name = text.uppercased()
        guard name.hasPrefix("CHR"), name.count == 15,
              name.dropFirst(3).allSatisfy({ $0.isASCII && $0.isHexDigit }) else { throw ConfigurationError.invalidTarget }
        return name
    }
    private static func nonempty(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
    private static func explicitInteger(_ value: Any?) -> Int? {
        guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID(),
              number.doubleValue.isFinite, number.doubleValue == Double(number.intValue) else { return nil }
        return number.intValue
    }
}
#endif
#endif
