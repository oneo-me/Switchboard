import XCTest
@testable import Switchboard

final class SessionKeyTests: XCTestCase {
    func testSessionIdentityIncludesProjectAndTerminal() {
        let projectA = UUID()
        let projectB = UUID()
        let terminal = UUID()

        XCTAssertNotEqual(
            SessionKey(projectID: projectA, terminalID: terminal),
            SessionKey(projectID: projectB, terminalID: terminal)
        )
    }
}
