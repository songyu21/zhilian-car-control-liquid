import XCTest
import CheryVehicleSDK
@testable import CheryCore

final class VehicleBLEMetadataTests: XCTestCase {
    private let vin = "LVVTEST0000000001"
    private let otherVIN = "LVVTEST0000000002"

    private func row(_ fields: [String: JSON] = [:]) -> JSON {
        .object(fields.merging(["vin": .string(vin), "platform": .string("0")]) { old, _ in old })
    }

    func testVehiclePreservesExplicitMetadataWithoutInferringType() throws {
        let car = try Vehicle(row(["bleMac": .string("00:11:22:33:44:55"),
            "dkType": .number(1), "dkVersion": .number(3)]))
        XCTAssertEqual(car.bleMetadata?.vin, vin)
        XCTAssertEqual(car.bleMetadata?.rawIdentifier, "001122334455")
        XCTAssertNil(car.bleMetadata?.pairCodeType)
        XCTAssertNil(car.bleMetadata?.bleNameType)
        XCTAssertNil(try Vehicle(vin: vin, name: "合成车辆", platform: "0").bleMetadata)
    }

    func testCustomerObjectAndJSONStringProduceSameMetadata() throws {
        let customer: JSON = .object(["vin": .string(vin), "modelCode": .string("SYNTHETIC_MODEL")])
        let fields: [String: JSON] = ["rawBLEIdentifier": .string("001122334455"),
            "bleMac": .string("00-11-22-33-44-55"), "pairCodeType": .string("2"),
            "bleNameType": .number(2), "customerData": customer]
        let parsed = VehicleBLEMetadata(row(fields), expectedVIN: vin)
        var serialized = fields
        serialized["customerData"] = .string(try customer.compact())
        XCTAssertEqual(parsed, VehicleBLEMetadata(row(serialized), expectedVIN: vin))
        XCTAssertEqual(parsed?.pairCodeType, 2)
        XCTAssertEqual(parsed?.bleNameType, 2)
        XCTAssertEqual(parsed?.modelCode, "SYNTHETIC_MODEL")
    }

    func testExplicitUnsupportedTypesArePreservedForCaller() {
        let value = VehicleBLEMetadata(row(["pairCodeType": .number(9), "bleNameType": .string("4"),
            "vehicleModel": .string("SYNTHETIC_MODEL")]), expectedVIN: vin)
        XCTAssertEqual(value?.pairCodeType, 9)
        XCTAssertEqual(value?.bleNameType, 4)
        XCTAssertEqual(value?.modelCode, "SYNTHETIC_MODEL")
    }

    func testConflictingAddressesTypesAndModelsRejectWholeMetadata() {
        let conflicts: [[String: JSON]] = [
            ["bleMac": .string("001122334455"), "rawBLEIdentifier": .string("AABBCCDDEEFF")],
            ["pairCodeType": .number(2), "customerData": .object(["pairCodeType": .number(1)])],
            ["bleNameType": .number(2), "customerData": .object(["bleNameType": .number(1)])],
            ["vehicleModel": .string("SYNTHETIC_A"), "customerData": .object(["modelCode": .string("SYNTHETIC_B")])]
        ]
        for fields in conflicts { XCTAssertNil(VehicleBLEMetadata(row(fields), expectedVIN: vin)) }
    }

    func testSelectedVINAndNestedVINMustMatch() {
        let fields: [String: JSON] = ["bleMac": .string("001122334455")]
        XCTAssertNil(VehicleBLEMetadata(row(fields), expectedVIN: otherVIN))
        XCTAssertNil(VehicleBLEMetadata(row(fields), expectedVIN: ""))
        XCTAssertNil(VehicleBLEMetadata(row(fields), expectedVIN: "not-a-vin"))
        XCTAssertNil(VehicleBLEMetadata(.object(fields), expectedVIN: vin))
        var nested = fields
        nested["customerData"] = .object(["vin": .string(otherVIN)])
        XCTAssertNil(VehicleBLEMetadata(row(nested), expectedVIN: vin))
    }

    func testMalformedFieldsNeverBecomePairingInputs() {
        let invalid: [[String: JSON]] = [
            ["bleMac": .string("CHR48F4634D1002")],
            ["bleMac": .string("12345678-1234-1234-1234-123456789012")],
            ["bleMac": .string("0:011:22:33:44:55")],
            ["bleMac": .string("ﬀ1122334455")],
            ["bleMac": .bool(true)], ["pairCodeType": .bool(true)],
            ["pairCodeType": .number(2.5)], ["bleNameType": .string("２")],
            ["customerData": .string("invalid json")],
            ["customerData": .string("[]")]
        ]
        for fields in invalid { XCTAssertNil(VehicleBLEMetadata(row(fields), expectedVIN: vin)) }
        XCTAssertNil(VehicleBLEMetadata(row(["bleNameSuffix": .string("48F4634D1002"),
            "peripheralIdentifier": .string("12345678-1234-1234-1234-123456789012")]), expectedVIN: vin))
    }

    func testDescriptionRedactsIdentity() {
        let value = VehicleBLEMetadata(row(["bleMac": .string("001122334455")]), expectedVIN: vin)!
        for text in [String(describing: value), String(reflecting: value)] {
            XCTAssertFalse(text.contains("001122334455"))
            XCTAssertFalse(text.contains(vin))
        }
    }
}
