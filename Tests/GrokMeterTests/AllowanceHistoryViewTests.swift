import AppKit
import XCTest
@testable import GrokMeter

@MainActor
final class AllowanceHistoryViewTests: XCTestCase {
    private let now = UsageCycle.parse("2026-12-21T21:00:00Z")!
    private let utc = TimeZone(secondsFromGMT: 0)!
    private let hour: TimeInterval = 3600

    private func history(_ samples: [(hoursAgo: Double, used: Double)]) -> AllowanceHistory {
        let boundary = now.addingTimeInterval(-72 * hour)
        let old = UsageCycle(start: boundary.addingTimeInterval(-168 * hour), end: boundary)!
        let new = UsageCycle(start: boundary, end: boundary.addingTimeInterval(168 * hour))!
        var history = AllowanceHistory()
        for (age, used) in samples {
            let date = now.addingTimeInterval(-age * hour)
            history.record(.init(observedAt: date, period: date < boundary ? old : new, percentUsed: used))
        }
        return history
    }

    private func makeChart(_ data: AllowanceHistory, expanded: Bool = false,
                           stale: Bool = false) throws -> (AllowanceHistoryView, NSView) {
        _ = NSApplication.shared
        let view = AllowanceHistoryView(expanded: expanded)
        view.frame.size = expanded ? NSSize(width: 376, height: 188) : NSSize(width: 280, height: 107)
        view.update(history: data, now: now, stale: stale, timeZone: utc)
        view.layoutSubtreeIfNeeded()
        let plot = try XCTUnwrap(view.subviews.first { $0.accessibilityRole() == .slider })
        return (view, plot)
    }

    private func key(_ character: String, in plot: NSView) throws {
        let event = try XCTUnwrap(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [],
            timestamp: 0, windowNumber: 0, context: nil, characters: character,
            charactersIgnoringModifiers: character, isARepeat: false, keyCode: 0))
        plot.keyDown(with: event)
    }

    func testNoReadingZeroAndNearBoundariesHaveDistinctReadouts() throws {
        let (view, plot) = try makeChart(.init())
        XCTAssertTrue((plot.accessibilityValueDescription() ?? "").contains("Waiting"))
        view.update(history: history([(49, 0), (37, 0.01), (25, 99.9), (13, 99.99), (1, 100)]),
                    now: now, stale: false, timeZone: utc)
        XCTAssertTrue((plot.accessibilityValueDescription() ?? "").hasPrefix("0% left"))
        for expected in ["<0.1% left", "0.1% left", "<100% left", "100% left", "No reading"] {
            XCTAssertTrue(plot.accessibilityPerformDecrement())
            XCTAssertTrue((plot.accessibilityValueDescription() ?? "").hasPrefix(expected))
        }
        XCTAssertTrue(plot.accessibilityPerformIncrement())
        XCTAssertTrue((plot.accessibilityValueDescription() ?? "").hasPrefix("100% left"))
    }

    func testResetIsSeparateFromFirstReadingAfterGapAndSameWeekIncrease() throws {
        let readings = history([(72.0 + 1.0 / 60.0, 88), (37, 4), (13, 48), (1, 24)])
        let (view, plot) = try makeChart(readings, expanded: true)
        XCTAssertNil(view.subviews.first { $0 is NSButton })
        try key("\u{f72b}", in: plot) // End
        XCTAssertTrue((plot.accessibilityValueDescription() ?? "").contains("Same week"))
        XCTAssertFalse((plot.accessibilityValueDescription() ?? "").contains("Reset"))
        for _ in 0..<3 { try key("\u{f702}", in: plot) }
        let first = try XCTUnwrap(plot.accessibilityValueDescription())
        XCTAssertTrue(first.contains("96% left"))
        XCTAssertTrue(first.contains("Dec 20, 08:00"))
        XCTAssertTrue(first.contains("Reset Dec 18, 21:00"))
        for _ in 0..<2 { try key("\u{f702}", in: plot) }
        XCTAssertTrue((plot.accessibilityValueDescription() ?? "").contains("No reading"))
        XCTAssertTrue((plot.accessibilityValueDescription() ?? "").contains("Reset Dec 18, 21:00"))
        try key("\u{f702}", in: plot)
        XCTAssertTrue((plot.accessibilityValueDescription() ?? "").contains("Dec 18, 20:59"))
        try key("\u{f703}", in: plot)
        XCTAssertTrue((plot.accessibilityValueDescription() ?? "").contains("No reading"))
        try key("\u{1b}", in: plot)
        XCTAssertTrue((plot.accessibilityValueDescription() ?? "").hasPrefix("76% left"))
    }

    func testStaleLatestStaysTimestampedAndExpiredPeriodCannotLookCurrent() throws {
        let (view, plot) = try makeChart(history([(13, 20)]), stale: true)
        let latest = try XCTUnwrap(plot.accessibilityValueDescription())
        XCTAssertTrue(latest.contains("Stale"))
        XCTAssertTrue(latest.contains("Dec 21, 08:00"))
        try key("\u{f729}", in: plot) // Home
        XCTAssertEqual(plot.accessibilityValue() as? Int, 1)
        view.clearSelection()
        XCTAssertEqual(plot.accessibilityValueDescription(), latest)
        view.update(history: history([(85, 10)]), now: now, stale: false,
                    timeZone: TimeZone(secondsFromGMT: 9 * 3600)!)
        XCTAssertTrue((plot.accessibilityValueDescription() ?? "").contains("Stale"))
        XCTAssertTrue((plot.accessibilityValueDescription() ?? "").contains("Dec 18, 17:00"))
    }

    func testRefreshingASelectedGapDoesNotShiftToAnEarlierReading() throws {
        let readings = history([(25, 20), (1, 84)])
        let (view, plot) = try makeChart(readings)
        try key("\u{f702}", in: plot)
        let selected = plot.accessibilityValue() as? Int
        view.update(history: readings, now: now.addingTimeInterval(120), stale: false, timeZone: utc)
        XCTAssertEqual(plot.accessibilityValue() as? Int, selected)
        XCTAssertTrue((plot.accessibilityValueDescription() ?? "").hasPrefix("No reading"))
    }

    func testNewPeriodAtRightEdgeRemainsSelectableBesidePreviousReading() throws {
        let (view, plot) = try makeChart(.init())
        for age in [0.0, 0.1] {
            let boundary = now.addingTimeInterval(-age)
            let before = UsageCycle(start: boundary.addingTimeInterval(-168 * hour), end: boundary)!
            let after = UsageCycle(start: boundary, end: boundary.addingTimeInterval(168 * hour))!
            var data = AllowanceHistory()
            data.record(.init(observedAt: now.addingTimeInterval(-hour), period: before, percentUsed: 99))
            data.record(.init(observedAt: now, period: after, percentUsed: 7))
            view.update(history: data, now: now, stale: false, timeZone: utc)
            for (distance, expected) in [(3.0, "1% left"), (0.5, "93% left")] {
                let point = NSPoint(x: plot.bounds.maxX - distance, y: plot.bounds.midY)
                let event = try XCTUnwrap(NSEvent.mouseEvent(with: .mouseMoved, location: plot.convert(point, to: nil),
                    modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil,
                    eventNumber: 0, clickCount: 0, pressure: 0))
                plot.mouseMoved(with: event)
                let readout = try XCTUnwrap(plot.accessibilityValueDescription())
                XCTAssertTrue(readout.hasPrefix(expected), readout)
                XCTAssertEqual(readout.contains("Reset"), distance < 1)
            }
            view.clearSelection()
        }
    }

    func testFirstReadingExplainsHowHistoryBuildsAndWhereTheLinkGoes() throws {
        let (chart, plot) = try makeChart(history([(1, 25)]))
        let link = try XCTUnwrap(chart.subviews.first { $0 is NSButton } as? NSButton)
        XCTAssertTrue(link.title.contains("history"))
        XCTAssertTrue(plot.accessibilityValueDescription()?.contains("this Mac") == true)
    }

    func testFullHeightPointerNavigationDoesNotPinAndDetailLinkWorks() throws {
        let (view, plot) = try makeChart(history([(25, 100), (1, 25)]))
        let window = NSWindow(contentRect: view.bounds, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = view
        defer { window.contentView = nil; window.close() }
        view.layoutSubtreeIfNeeded()
        view.focusChart()
        XCTAssertTrue(window.firstResponder === plot)
        let latest = plot.accessibilityValueDescription()
        for y in [1, plot.bounds.height - 1] {
            let point = NSPoint(x: plot.bounds.width * 53.5 / 56, y: y)
            let event = try XCTUnwrap(NSEvent.mouseEvent(with: .mouseMoved, location: plot.convert(point, to: nil),
                modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber, context: nil,
                eventNumber: 0, clickCount: 1, pressure: 0))
            plot.mouseMoved(with: event)
            XCTAssertTrue((plot.accessibilityValueDescription() ?? "").hasPrefix("0% left"))
            plot.mouseDown(with: event)
            plot.mouseExited(with: event)
            XCTAssertEqual(plot.accessibilityValueDescription(), latest)
        }
        try key("\u{f702}", in: plot)
        window.makeFirstResponder(nil)
        XCTAssertEqual(plot.accessibilityValueDescription(), latest)
        var opened = false
        view.onOpenDetails = { opened = true }
        try XCTUnwrap(view.subviews.first { $0 is NSButton } as? NSButton).performClick(nil)
        XCTAssertTrue(opened)
    }
}
