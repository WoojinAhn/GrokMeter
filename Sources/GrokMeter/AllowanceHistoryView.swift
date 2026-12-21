import AppKit

@MainActor
final class AllowanceHistoryView: NSView {
    var onOpenDetails: (() -> Void)?

    private let expanded: Bool
    private let plot = Plot()
    private let link = NSButton()
    private var buckets: [AllowanceBucket] = []
    private var latest: Int?
    private var selected: Int?
    private var stale = false
    private let date = DateFormatter()
    private let timestamp = DateFormatter()
    private var amount = ""
    private var time = ""
    private var context = ""

    init(expanded: Bool) {
        self.expanded = expanded
        super.init(frame: .zero)
        for formatter in [date, timestamp] { formatter.locale = Locale(identifier: "en_US_POSIX") }
        date.dateFormat = "MMM d"
        timestamp.dateFormat = "MMM d, HH:mm"
        plot.setAccessibilityElement(true)
        plot.setAccessibilityRole(.slider)
        plot.setAccessibilityLabel("Weekly allowance left, last 28 days")
        plot.setAccessibilityHelp("Use the left and right arrows to explore readings. Escape returns to the latest.")
        plot.focusRingType = .exterior
        addSubview(plot)
        if !expanded {
            link.isBordered = false
            link.font = .systemFont(ofSize: 11)
            link.contentTintColor = .linkColor
            link.target = self
            link.action = #selector(openDetails)
            link.setAccessibilityLabel("Open 28 days of allowance history in Usage")
            addSubview(link)
        }
    }

    required init?(coder: NSCoder) { nil }

    override var intrinsicContentSize: NSSize {
        NSSize(width: NSView.noIntrinsicMetric, height: expanded ? 188 : 107)
    }

    override func layout() {
        super.layout()
        let bottom: CGFloat = expanded ? 47 : 23
        let top: CGFloat = expanded ? 64 : 30
        plot.frame = NSRect(x: 0, y: bottom, width: max(0, bounds.width - 31),
                            height: max(0, bounds.height - top - bottom))
        if !expanded {
            link.frame = NSRect(x: 42, y: 0, width: max(0, plot.frame.width - 84), height: 20)
        }
    }

    func update(history: AllowanceHistory, now: Date, stale: Bool, timeZone: TimeZone) {
        let anchor = selected.map { index in
            let bucket = buckets[index]
            // A gap's leading edge falls into the previous bin as soon as the clock advances.
            return bucket.observation?.observedAt ?? bucket.start.addingTimeInterval(bucket.end.timeIntervalSince(bucket.start) / 2)
        }
        buckets = history.buckets(at: now)
        latest = buckets.lastIndex { $0.observation != nil }
        selected = anchor.flatMap { index(at: $0) }
        self.stale = stale || (latest.flatMap { buckets[$0].observation?.period.end } ?? .distantFuture) <= now
        timestamp.timeZone = timeZone
        date.timeZone = timeZone
        plot.setAccessibilityMinValue(1)
        plot.setAccessibilityMaxValue(buckets.count)
        refreshReadout()
    }

    @objc private func openDetails() { onOpenDetails?() }

    func focusChart() { window?.makeFirstResponder(plot) }
    func clearSelection() { select(nil) }

    private func index(at instant: Date) -> Int? {
        guard let first = buckets.first, let last = buckets.last,
              instant >= first.start, instant <= last.end else { return nil }
        return buckets.lastIndex { $0.start <= instant }
    }

    // Keep even a reset exactly at the right edge visible and selectable.
    private var columnEdges: [CGFloat] {
        guard let first = buckets.first, let last = buckets.last else { return [] }
        let width = plot.bounds.width
        let scale = width / last.end.timeIntervalSince(first.start)
        let minimum = min(2, width / CGFloat(buckets.count))
        var edges: [CGFloat] = [0]
        for i in buckets.indices.dropLast() {
            let end = buckets[i].end.timeIntervalSince(first.start) * scale
            let limit = width - CGFloat(buckets.count - i - 1) * minimum
            edges.append(min(limit, max(end, edges[i] + minimum)))
        }
        edges.append(width)
        return edges
    }

    private func select(_ index: Int?) {
        guard selected != index else { return }
        selected = index
        refreshReadout()
        NSAccessibility.post(element: plot, notification: .valueChanged)
    }

    private func move(by delta: Int) -> Bool {
        let next = (selected ?? latest ?? 0) + delta
        guard buckets.indices.contains(next) else { return false }
        select(next)
        return true
    }

    private func refreshReadout() {
        guard let end = buckets.last?.end else { return }
        let index = selected ?? latest
        let bucket = index.map { buckets[$0] }
        let sample = bucket?.observation
        let instant = sample?.observedAt ?? bucket?.end ?? end
        let zone = timestamp.timeZone.abbreviation(for: instant) ?? timestamp.timeZone.identifier
        let when = timestamp.string(from: instant)
        if let sample {
            // Binary subtraction would put 99.9% used below the 0.1% left threshold.
            let remaining = NSDecimalNumber(decimal: 100 - Decimal(sample.percentUsed)).doubleValue
            let percent = UsagePercentFormatter.percent(remaining)
            amount = percent.replacingOccurrences(of: ".0%", with: "%") + " left"
            let prefix = stale && index == latest ? "Stale" : "Seen"
            time = "\(prefix) · \(when)"
        } else {
            amount = "No reading"
            time = selected == nil ? "Waiting for data" : "Until · \(when)"
        }

        let firstReading = latest.map { idx in !buckets[..<idx].contains { $0.observation != nil } } == true
        context = firstReading && selected == nil ? "History starts on this Mac" : ""
        if let selected {
            let previous = buckets[..<selected].last { $0.observation != nil }?.observation
            // A reset may fall in an empty interval before the first reading of a new week.
            let reset = bucket?.resetAt ?? sample.flatMap { current in
                previous?.period.end == current.period.start ? current.period.start : nil
            }
            if let reset {
                context = "Reset " + timestamp.string(from: reset)
                if let resetZone = timestamp.timeZone.abbreviation(for: reset), resetZone != zone {
                    context += " " + resetZone
                }
            } else if let previous, let sample, previous.period == sample.period,
                      previous.percentUsed > sample.percentUsed {
                context = "Same week"
            }
        }
        let whenSpoken = index == nil ? time : "\(time) \(zone)"
        time = whenSpoken
        if !expanded {
            link.title = selected != nil && !context.isEmpty ? context + " ›" : "28-day history ›"
            link.toolTip = "Open Usage. History starts with readings on this Mac."
        }
        plot.setAccessibilityValue((index ?? 0) + 1)
        plot.setAccessibilityValueDescription([amount, whenSpoken, context].filter { !$0.isEmpty }.joined(separator: " · "))
        needsDisplay = true
    }

    // MARK: - Input

    private final class Plot: NSView {
        private var chart: AllowanceHistoryView? { superview as? AllowanceHistoryView }
        private var area: NSTrackingArea?
        override var acceptsFirstResponder: Bool { true }
        override var focusRingMaskBounds: NSRect { bounds }
        override func drawFocusRingMask() { bounds.fill() }

        override func resignFirstResponder() -> Bool {
            chart?.clearSelection()
            return super.resignFirstResponder()
        }

        override func updateTrackingAreas() {
            super.updateTrackingAreas()
            if let area { removeTrackingArea(area) }
            let tracking = NSTrackingArea(rect: .zero, options: [
                .inVisibleRect, .activeAlways, .mouseEnteredAndExited, .mouseMoved
            ], owner: self)
            addTrackingArea(tracking)
            area = tracking
        }

        override func mouseMoved(with event: NSEvent) {
            let point = convert(event.locationInWindow, from: nil)
            guard let chart, bounds.contains(point) else {
                chart?.clearSelection()
                return
            }
            chart.select(chart.columnEdges.dropLast().lastIndex { $0 <= point.x })
        }

        override func mouseDown(with event: NSEvent) {
            window?.makeFirstResponder(self)
            mouseMoved(with: event)
        }

        override func mouseEntered(with event: NSEvent) { mouseMoved(with: event) }
        override func mouseDragged(with event: NSEvent) { mouseMoved(with: event) }
        override func mouseExited(with event: NSEvent) { chart?.clearSelection() }
        override func accessibilityPerformIncrement() -> Bool { chart?.move(by: 1) ?? false }
        override func accessibilityPerformDecrement() -> Bool { chart?.move(by: -1) ?? false }

        override func keyDown(with event: NSEvent) {
            guard let chart, !chart.buckets.isEmpty else { return super.keyDown(with: event) }
            switch event.specialKey {
            case .leftArrow: _ = chart.move(by: -1)
            case .rightArrow: _ = chart.move(by: 1)
            case .home: chart.select(0)
            case .end: chart.select(chart.buckets.count - 1)
            default:
                if event.charactersIgnoringModifiers == "\u{1b}", chart.selected != nil {
                    chart.clearSelection()
                } else {
                    super.keyDown(with: event)
                }
            }
        }
    }

    // MARK: - Drawing

    override func draw(_ dirtyRect: NSRect) {
        let rect = plot.frame
        guard let first = buckets.first, let last = buckets.last, !rect.isEmpty else { return }
        if expanded {
            label("Weekly allowance left", x: 0, y: bounds.maxY - 8, size: 12, color: .labelColor, weight: .semibold)
            label("28 days", x: bounds.maxX, y: bounds.maxY - 8, alignment: .right)
        }
        let center = bounds.maxY - (expanded ? 34 : 13)
        let dark = effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        let warning: NSColor = dark ? .systemOrange : NSColor(srgbRed: 0.58, green: 0.38, blue: 0.14, alpha: 1)
        let color: NSColor = stale && latest != nil && (selected == nil || selected == latest) ? warning : .labelColor
        label(amount, x: 0, y: center, size: expanded ? 21 : 14, color: color, weight: .semibold)
        label(time, x: bounds.maxX, y: center, size: expanded ? 12 : 11, alignment: .right)

        for tick in [0, 50, 100] {
            let y = rect.minY + rect.height * CGFloat(tick) / 100
            NSColor.separatorColor.setFill()
            NSRect(x: 0, y: y, width: rect.width, height: 1).fill()
            label("\(tick)%", x: rect.maxX + 3, y: y, size: 10)
        }
        let edges = columnEdges
        let blue: NSColor = dark ? NSColor(srgbRed: 0.50, green: 0.77, blue: 1, alpha: 1) : .systemBlue
        for (index, bucket) in buckets.enumerated() {
            let left = edges[index]
            let width = edges[index + 1] - left
            let active = selected == index
            let opacity: CGFloat = selected == nil || active ? 1 : 0.3
            if let sample = bucket.observation {
                let height = sample.percentUsed == 100 ? 2 : max(1, (100 - sample.percentUsed) * rect.height / 100)
                let bar = NSRect(x: left, y: rect.minY, width: width, height: height)
                let fill: NSColor = active || sample.percentUsed == 100 ? .labelColor : blue
                fill.withAlphaComponent(opacity).setFill()
                bar.insetBy(dx: min(0.6, width / 4), dy: 0).fill()
            } else {
                hatch(NSRect(x: left, y: rect.minY, width: width, height: rect.height), opacity: opacity)
            }
            if active {
                NSColor.labelColor.setFill()
                NSRect(x: left + width / 2 - 0.5, y: rect.minY, width: 1, height: rect.height).fill()
            }
        }
        var lastLabel: CGFloat = -.infinity
        for i in buckets.indices where buckets[i].resetAt != nil {
            let position = edges[i]
            dashedLine(at: position, bottom: rect.minY, height: rect.height + 2)
            if expanded, position > 17, position < rect.width - 17, position - lastLabel >= 36 {
                label("Reset", x: position, y: rect.maxY + 8, alignment: .center)
                lastLabel = position
            }
        }
        let baseline = rect.minY - 13
        label(date.string(from: first.start), x: 0, y: baseline)
        label(date.string(from: last.end), x: rect.maxX, y: baseline, alignment: .right)
        if expanded {
            label(context.isEmpty ? "12-hour windows" : context, x: rect.midX, y: baseline, alignment: .center)
            dashedLine(at: 2, bottom: 6, height: 12)
            label("Confirmed reset", x: 9, y: 12)
            hatch(NSRect(x: 116, y: 6, width: 12, height: 12), opacity: 1)
            label("No reading", x: 133, y: 12)
            NSColor.labelColor.setFill()
            NSRect(x: 215, y: 10, width: 12, height: 2).fill()
            label("0% left", x: 232, y: 12)
        }
    }

    private func hatch(_ rect: NSRect, opacity: CGFloat) {
        NSGraphicsContext.saveGraphicsState()
        rect.clip()
        let path = NSBezierPath()
        for offset in stride(from: floor((rect.minX - rect.height) / 7) * 7, to: rect.maxX, by: 7) {
            path.move(to: .init(x: offset, y: rect.minY))
            path.line(to: .init(x: offset + rect.height, y: rect.maxY))
        }
        NSColor.labelColor.withAlphaComponent(max(0.24, 0.36 * opacity)).setStroke()
        path.stroke()
        NSGraphicsContext.restoreGraphicsState()
    }

    private func dashedLine(at x: CGFloat, bottom: CGFloat, height: CGFloat) {
        NSColor.labelColor.setStroke()
        let line = NSBezierPath()
        line.setLineDash([3, 2], count: 2, phase: 0)
        line.move(to: .init(x: x, y: bottom))
        line.line(to: .init(x: x, y: bottom + height))
        line.stroke()
    }

    private func label(_ text: String, x: CGFloat, y: CGFloat, size: CGFloat = 11,
                       color: NSColor = .labelColor.withAlphaComponent(0.72), weight: NSFont.Weight = .regular,
                       alignment: NSTextAlignment = .left) {
        let value = NSAttributedString(string: text, attributes: [
            .font: NSFont.monospacedDigitSystemFont(ofSize: size, weight: weight),
            .foregroundColor: color
        ])
        let extent = value.size()
        let offset = alignment == .center ? extent.width / 2 : alignment == .right ? extent.width : 0
        value.draw(at: NSPoint(x: x - offset, y: y - extent.height / 2))
    }
}
