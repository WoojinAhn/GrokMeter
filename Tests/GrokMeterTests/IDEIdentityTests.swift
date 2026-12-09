import Foundation
import XCTest
@testable import GrokMeter

final class IDEIdentityTests: XCTestCase {
    func testRegisteredApplicationWinsOverFallbackPaths() {
        let registered = URL(fileURLWithPath: "/Custom/Editor.app")
        XCTAssertEqual(IDEIdentity.applicationURL(registeredURL: registered, fileExists: { _ in
            XCTFail("Registered target must not need a fallback lookup")
            return false
        }), registered)
    }

    func testFallbackFindsCurrentThenLegacyApplication() {
        let current = "/Applications/Grok Build.app"
        let legacy = "/Applications/Cursor.app"
        for existing in [[current], [legacy], [current, legacy]] {
            XCTAssertEqual(IDEIdentity.applicationURL(registeredURL: nil, fileExists: existing.contains)?.path,
                           existing.contains(current) ? current : legacy)
        }
        XCTAssertNil(IDEIdentity.applicationURL(registeredURL: nil, fileExists: { _ in false }))
    }

    func testLocalizedNameOverridesUnchangedRawBundleName() throws {
        for appName in ["Grok Build.app", "Cursor.app"] {
            try withBundle(name: "Cursor", displayName: "Cursor", localizedName: "Grok Build", appName: appName) { url in
                XCTAssertEqual(IDEIdentity.displayName(at: url), "Grok Build")
                XCTAssertEqual(Bundle(url: url)?.infoDictionary?["CFBundleDisplayName"] as? String, "Cursor")
            }
        }
    }

    func testUnlocalizedInstalledNameRemainsUnchanged() throws {
        try withBundle(name: "Cursor", displayName: "Cursor") { url in
            XCTAssertEqual(IDEIdentity.displayName(at: url), "Cursor")
        }
    }

    func testFallsBackToBundleNameThenKnownApplicationIdentity() throws {
        try withBundle(name: "Grok Build", displayName: "  ") { url in
            XCTAssertEqual(IDEIdentity.displayName(at: url), "Grok Build")
        }
        try withBundle(name: nil, displayName: nil) { url in
            XCTAssertEqual(IDEIdentity.displayName(at: url), "Grok Build")
        }
        try withBundle(name: nil, displayName: nil, appName: "Cursor.app") { url in
            XCTAssertEqual(IDEIdentity.displayName(at: url), "Cursor")
        }
        XCTAssertEqual(IDEIdentity.displayName(at: nil), "Grok Build")
    }

    private func withBundle(name: String?, displayName: String?, localizedName: String? = nil,
                            appName: String = "Fixture.app", check: (URL) throws -> Void) throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("GrokMeterIDEIdentity-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let url = root.appendingPathComponent(appName)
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
