import Foundation

/// Android classic BLE command plaintexts recovered from hajirui-1.0.20.
/// This type only describes the inner session plaintext. It does not encrypt,
/// frame, send, or claim that the vehicle is ready to accept a command.
public enum IngeekClassicVehicleCommand: Sendable {
    case unlock
    case lock

    /// The Android client wraps this body in type 0x04 / command 0xA1 only
    /// after login and account authorization have completed.
    public var sessionPlaintext: Data {
        switch self {
        case .unlock:
            return Data([0x01, 0x03, 0x01, 0x01, 0x01])
        case .lock:
            return Data([0x01, 0x03, 0x01, 0x01, 0x00])
        }
    }

    public var label: String {
        switch self {
        case .unlock: return "解锁"
        case .lock: return "上锁"
        }
    }
}
