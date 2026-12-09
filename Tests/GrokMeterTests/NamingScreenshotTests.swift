import AppKit
import XCTest
@testable import GrokMeter

@MainActor
final class NamingScreenshotTests: XCTestCase {
    func testSignedOutGuidanceNamesTheExternalEditor() throws {
        _ = NSApplication.shared
        let suite = "GrokMeter.NamingGuidanceTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        for name in ["Cursor", "Grok Build"] {
            let viewModel = makeTestUsageViewModel(defaults: defaults, ideDisplayName: name)
            viewModel.ideAppPresenceCheck = { true }
            let popover = MenuBarPopoverViewController(viewModel: viewModel, onLogin: {}, onSettings: {})
            _ = popover.view
            for (available, expectedLabel, expectedButton) in [
                (false, "\(name) is not signed in. Open it and sign in — this app connects automatically.", "Open \(name)"),
                (true, "Sign in to \(name) to connect automatically.", "Connect \(name)"),
            ] {
                viewModel.ideCredentialAvailable = available
                popover.updateUI()
                let children = views(popover.view)
                XCTAssertTrue(children.compactMap { ($0 as? NSTextField)?.stringValue }.contains(expectedLabel))
                XCTAssertTrue(children.compactMap { ($0 as? NSButton)?.title }.contains(expectedButton))
            }
            let usage = SettingsUsageTabViewController(viewModel: viewModel)
            _ = usage.view
            usage.updateUI()
            XCTAssertTrue(views(usage.view).compactMap { ($0 as? NSTextField)?.stringValue }
                .contains("Connect \(name) to view recent usage."))
        }
    }

    func testSettingsNamingSurfacesRenderSyntheticArtifacts() throws {
        _ = NSApplication.shared
        let suite = "GrokMeter.NamingScreenshotTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(true, forKey: "splitMenuBarPercentagesEnabled")
        defaults.set(true, forKey: "jumpEffectEnabled")
        defaults.set(true, forKey: "weeklyChartEnabled")
        let viewModel = makeTestUsageViewModel(defaults: defaults, ideDisplayName: "Grok Build")
        viewModel.devBuildCommit = "fixture-157"
        viewModel.devBuildDate = nil
        viewModel.activeAuthSource = .ide
        viewModel.authState = .loggedIn
        viewModel.activityRefreshEnabled = true
        viewModel.notificationEnabled = true
        let json = #"{"billingCycleStart":"2026-12-01T00:00:00Z","billingCycleEnd":"2027-01-01T00:00:00Z","membershipType":"ultra","individualUsage":{"plan":{"enabled":true,"used":18200,"limit":40000,"autoPercentUsed":3,"apiPercentUsed":43.2},"onDemand":{"enabled":true,"used":200,"limit":1000}}}"#
        let summary = try JSONDecoder().decode(UsageSummaryResponse.self, from: Data(json.utf8))
        let usage = UsageResponse(models: [:], startOfMonth: nil)
        let user = UserInfoResponse(email: "demo@example.com", name: "Demo User", sub: "synthetic-naming")
        viewModel.usageData = UsageDisplayData.from(summary: summary, usage: usage, userInfo: user)
        viewModel.splitUsage.accept(summary: summary, usage: usage, userInfo: user,
                                    generation: 1, enterpriseScope: false)
        let surfaces: [(String, NSViewController, [String])] = [
            ("general", SettingsGeneralTabViewController(viewModel: viewModel),
             ["Refresh on Grok Build activity", "Auth: Grok Build"]),
            ("alerts-with-paid", SettingsNotificationsTabViewController(viewModel: viewModel),
             ["Grok Models", "Paid budget"]),
            ("display-percentages", SettingsAppearanceTabViewController(viewModel: viewModel),
             ["Show percentages"]),
        ]
        for (name, controller, expectedLabels) in surfaces {
            _ = controller.view
            let size = controller.view.fittingSize
            let window = NSWindow(contentRect: NSRect(origin: .zero, size: size),
                                  styleMask: [.borderless], backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.appearance = NSAppearance(named: .aqua)
            controller.view.appearance = window.appearance
            window.contentViewController = controller
            window.setContentSize(size)
            controller.view.layoutSubtreeIfNeeded()
            defer { window.contentViewController = nil; window.close() }
            let labels = views(controller.view).compactMap { ($0 as? NSTextField)?.stringValue }
            for label in expectedLabels { XCTAssertTrue(labels.contains(label), label) }
            XCTAssertEqual(size.width, 440, accuracy: 1)
            let bitmap = try XCTUnwrap(controller.view.bitmapImageRepForCachingDisplay(in: controller.view.bounds))
            window.appearance?.performAsCurrentDrawingAppearance {
                controller.view.cacheDisplay(in: controller.view.bounds, to: bitmap)
            }
            let contents = NSImage(size: controller.view.bounds.size)
            contents.addRepresentation(bitmap)
            let rendered = NSImage(size: controller.view.bounds.size, flipped: false) { rect in
                NSColor.windowBackgroundColor.setFill()
                rect.fill()
                contents.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1)
                return true
            }
            var png: Data?
            window.appearance?.performAsCurrentDrawingAppearance {
                png = rendered.tiffRepresentation.flatMap(NSBitmapImageRep.init(data:))?
                    .representation(using: .png, properties: [:])
            }
            let data = try XCTUnwrap(png)
            XCTAssertGreaterThan(data.count, 1_000, name)
            if let directory = ProcessInfo.processInfo.environment["CM_UI_ARTIFACT_DIR"] {
                let url = URL(fileURLWithPath: directory, isDirectory: true)
                try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
                try data.write(to: url.appendingPathComponent("\(name).png"))
            }
        }
    }

    private func views(_ view: NSView) -> [NSView] {
        [view] + view.subviews.flatMap(views)
    }
}
