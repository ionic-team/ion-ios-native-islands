import XCTest
@testable import IONNativeIslandsLib

final class NIBridgeSecurityTests: XCTestCase {
    private func command(
        island: String = "map-1",
        method: String,
        instance: Int? = 1
    ) -> Result<NIIslandCommand, NIBridgeError> {
        NIBridgeSecurity.command(island: island, type: "acme.map", method: method, instance: instance)
    }

    /// Why a command carrying `params` is refused, or nil.
    private func paramsError(_ params: Any) -> String? {
        NIBridgeSecurity.operationError("command", payload: ["params": params])?.code
    }

    func testReadsCreateWithItsInstanceAndUpdate() throws {
        XCTAssertEqual(try command(method: "create", instance: 3).get(), .create(instance: 3))
        XCTAssertEqual(try command(method: "update", instance: nil).get(), .update)
    }

    func testRefusesWhatNativeCannotRun() {
        XCTAssertEqual(command(method: "capture").failure?.code, "unknown_command")
        for instance in [nil, 0] as [Int?] {
            XCTAssertEqual(command(method: "create", instance: instance).failure?.code, "invalid_request")
        }
        XCTAssertEqual(command(island: "", method: "create").failure?.code, "invalid_request")
        XCTAssertEqual(NIBridgeSecurity.operationError("reset", payload: ["value": Date()])?.code, "invalid_request")
    }

    func testAnInstanceIsAPositiveInteger() {
        XCTAssertEqual(NIBridgeSecurity.commandInstance(NSNumber(value: 2)), 2)
        XCTAssertNil(NIBridgeSecurity.commandInstance(NSNumber(value: 2.5)))
        XCTAssertNil(NIBridgeSecurity.commandInstance(true))
    }

    func testRefusesAnInstanceTooLargeForAnInteger() {
        XCTAssertNil(NIBridgeSecurity.commandInstance(NSNumber(value: 9_223_372_036_854_775_808.0)))
    }

    func testReadsWhatWebKitDeliversAsFoundationObjects() throws {
        let json = Data(#"{"items":[{"key":"r1","properties":{"score":12,"live":true,"name":"Ada","t0":1.5e12}},null]}"#.utf8)
        XCTAssertNil(paramsError(try JSONSerialization.jsonObject(with: json)))
    }

    func testReadsSwiftValuesAsTheirFoundationTypes() {
        let params: [String: Any] = [
            "name": "Ada", "score": 12, "ratio": 0.5, "live": true, "none": NSNull(),
            "tags": ["a", "b"], "rows": [["key": "r1", "at": [1, 2]]], "empty": [String: Any](),
        ]
        XCTAssertNil(paramsError(params))
    }

    func testRefusesKeysThatAreNotStringsNumbersThatAreNotFiniteAndOtherObjects() {
        XCTAssertEqual(paramsError(["value": NSDictionary(dictionary: [NSNumber(value: 1): "one"])]), "invalid_request")
        XCTAssertEqual(paramsError(["value": [1, Double.nan]]), "invalid_request")
        XCTAssertEqual(paramsError(["value": NSNumber(value: Double.infinity)]), "invalid_request")
        XCTAssertEqual(paramsError(["value": ["at": [Date()]]]), "invalid_request")
        XCTAssertEqual(paramsError(["value": NSObject()]), "invalid_request")
    }

    func testRefusesParamsNestedTooDeeplyToWalk() {
        var nested: Any = 1
        for _ in 0 ..< 10_000 { nested = [nested] }
        XCTAssertEqual(paramsError(["value": nested]), "invalid_request")
        var shallow: Any = 1
        for _ in 0 ..< 20 { shallow = [shallow] }
        XCTAssertNil(paramsError(["value": shallow]))
    }
}

private extension Result {
    var failure: Failure? {
        if case let .failure(error) = self { return error }
        return nil
    }
}
