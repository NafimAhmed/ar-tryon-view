import Flutter
import XCTest
@testable import ar_tryon_view

class RunnerTests: XCTestCase {
  func testInvalidPlacementRequest() {
    let call = FlutterMethodCall(methodName: "open", arguments: [:])
    let received = expectation(description: "Missing mode rejected")
    IosPlacement.handle(call) { result in
      XCTAssertEqual((result as? FlutterError)?.code, "BAD_ARGUMENT")
      received.fulfill()
    }
    waitForExpectations(timeout: 1)
  }
}
