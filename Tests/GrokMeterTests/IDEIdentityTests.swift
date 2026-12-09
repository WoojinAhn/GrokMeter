import Foundation
import XCTest
@testable import GrokMeter

final class IDEIdentityTests: XCTestCase {
    func testLocalizedNameOverridesUnchangedRawBundleName() throws {
        try withBundle(name: "Cursor", displayName: "Cursor", localizedName: "Grok Build") { url in
            XCTAssertEqual(IDEIdentity.displayName(at: url), "Grok Build")
            XCTAssertEqual(Bundle(url: url)?.infoDictionary?["CFBundleDisplayName"] as? String, "Cursor")
        }
    }

    func testUnlocalizedInstalledNameRemainsUnchanged() throws {
        try withBundle(name: "Cursor", displayName: "Cursor") { url in
            XCTAssertEqual(IDEIdentity.displayName(at: url), "Cursor")
        }
    }

    func testFallsBackToBundleNameThenVerifiedLegacyName() throws {
        try withBundle(name: "Grok Build", displayName: "  ") { url in
            XCTAssertEqual(IDEIdentity.displayName(at: url), "Grok Build")
        }
        try withBundle(name: nil, displayName: nil) { url in
            XCTAssertEqual(IDEIdentity.displayName(at: url), "Cursor")
        }
        XCTAssertEqual(IDEIdentity.displayName(at: nil), "Cursor")
    }

    private func withBundle(name: String?, displayName: String?, localizedName: String? = nil,
                            check: (URL) throws -> Void) throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("GrokMeterIDEIdentity-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let url = root.appendingPathComponent("Fixture.app")
        let contents = url.appendingPathComponent("Contents")
        try FileManager.default.createDirectory(at: contents, withIntermediateDirectories: true)
        var info: [String: String] = ["CFBundleIdentifier": "test.ide.\(UUID().uuidString)",
                                     "CFBundlePackageType": "APPL", "CFBundleDevelopmentRegion": "en"]
        info["CFBundleName"] = name
        info["CFBundleDisplayName"] = displayName
        try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
            .write(to: contents.appendingPathComponent("Info.plist"))
        if let localizedName {
            let resources = contents.appendingPathComponent("Resources/en.lproj")
            try FileManager.default.createDirectory(at: resources, withIntermediateDirectories: true)
            try PropertyListSerialization.data(fromPropertyList: ["CFBundleDisplayName": localizedName,
                                                                  "CFBundleName": localizedName], format: .xml, options: 0)
                .write(to: resources.appendingPathComponent("InfoPlist.strings"))
        }
        try check(url)
    }
}
