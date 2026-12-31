import XCTest
@testable import ContabillCore

final class VersioneAppTests: XCTestCase {
    func testMostraVersioneEBuild() {
        let versione = VersioneApp(info: ["CFBundleShortVersionString": "0.1.0", "CFBundleVersion": "7"])
        XCTAssertEqual(versione.etichetta, "Versione 0.1.0 (7)")
    }

    func testSenzaDatiNonSiBlocca() {
        XCTAssertEqual(VersioneApp(info: [:]).etichetta, "Versione ? (?)")
    }
}
