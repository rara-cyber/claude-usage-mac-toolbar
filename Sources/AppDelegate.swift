import AppKit
import ServiceManagement

class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private var pollTimer: Timer?
    private let client = UsageClient()
    private var lastUsage: UsageData?

    // Preferences
    private var invert: Bool = false
    private var warningThreshold: Double = 85
    private var highlightPeak: Bool = true

    private let warningOptions: [Double] = [70, 75, 80, 85, 90, 95]
    private var miWarningItems: [NSMenuItem] = []

    // Menu items (for updating checkmarks)
    private var miUsed: NSMenuItem!
    private var miRemaining: NSMenuItem!
    private var miSessionReset: NSMenuItem!
    private var miWeeklyReset: NSMenuItem!
    private var miPeakStatus: NSMenuItem!
    private var miHighlightPeak: NSMenuItem!
    private var sessionBarView: BarRenderer.UsageBarMenuView!
    private var weeklyBarView: BarRenderer.UsageBarMenuView!
    private let usageHistory = UsageHistory()
    private var faqWindow: NSWindow?
    private var miLaunchAtLogin: NSMenuItem!

    func applicationDidFinishLaunching(_ notification: Notification) {
        loadPrefs()

        // Create status item
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.imagePosition = .imageOnly

        // Build menu
        let menu = NSMenu()

        // Session usage
        let sessionBarItem = NSMenuItem()
        sessionBarView = BarRenderer.UsageBarMenuView(title: "Session")
        sessionBarItem.view = sessionBarView
        menu.addItem(sessionBarItem)

        miSessionReset = NSMenuItem(title: "Resets in: ...", action: nil, keyEquivalent: "")
        miSessionReset.isEnabled = false
        menu.addItem(miSessionReset)

        menu.addItem(.separator())

        // Weekly usage
        let weeklyBarItem = NSMenuItem()
        weeklyBarView = BarRenderer.UsageBarMenuView(title: "Weekly")
        weeklyBarItem.view = weeklyBarView
        menu.addItem(weeklyBarItem)

        miWeeklyReset = NSMenuItem(title: "Resets: ...", action: nil, keyEquivalent: "")
        miWeeklyReset.isEnabled = false
        menu.addItem(miWeeklyReset)

        menu.addItem(.separator())

        // Peak hours (5–11 AM Pacific, shown in local time)
        miPeakStatus = NSMenuItem(title: "Peak hours: ...", action: nil, keyEquivalent: "")
        miPeakStatus.isEnabled = false
        menu.addItem(miPeakStatus)

        miHighlightPeak = NSMenuItem(title: "Highlight Peak Hours", action: #selector(toggleHighlightPeak), keyEquivalent: "")
        miHighlightPeak.target = self
        menu.addItem(miHighlightPeak)

        menu.addItem(.separator())

        miUsed = NSMenuItem(title: "Show Used", action: #selector(setUsed), keyEquivalent: "")
        miUsed.target = self
        menu.addItem(miUsed)

        miRemaining = NSMenuItem(title: "Show Remaining", action: #selector(setRemaining), keyEquivalent: "")
        miRemaining.target = self
        menu.addItem(miRemaining)

        menu.addItem(.separator())

        // Warning threshold submenu
        let warningSub = NSMenu()
        miWarningItems.removeAll()
        for value in warningOptions {
            let item = NSMenuItem(title: "\(Int(value))%",
                                  action: #selector(setWarningThreshold(_:)),
                                  keyEquivalent: "")
            item.target = self
            item.tag = Int(value)
            warningSub.addItem(item)
            miWarningItems.append(item)
        }
        let warningParent = NSMenuItem(title: "Warning Threshold",
                                       action: nil, keyEquivalent: "")
        warningParent.submenu = warningSub
        menu.addItem(warningParent)

        menu.addItem(.separator())

        let refreshItem = NSMenuItem(title: "Refresh Now", action: #selector(refreshNow), keyEquivalent: "r")
        refreshItem.target = self
        menu.addItem(refreshItem)

        let faqItem = NSMenuItem(title: "About & FAQ", action: #selector(showFAQ), keyEquivalent: "")
        faqItem.target = self
        menu.addItem(faqItem)

        miLaunchAtLogin = NSMenuItem(title: "Launch at Login", action: #selector(toggleLaunchAtLogin), keyEquivalent: "")
        miLaunchAtLogin.target = self
        menu.addItem(miLaunchAtLogin)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit", action: #selector(quit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        menu.delegate = self
        statusItem.menu = menu
        updateMenuChecks()
        updatePeakStatus()

        // Render the last persisted snapshot immediately so the icon is not
        // blank during the first poll's network round-trip.
        if let cached = usageHistory.cachedUsage() {
            lastUsage = cached
            updateDisplay()
        } else {
            setStatusImage(BarRenderer.renderUnauthenticated())
        }

        // Poll immediately, then every 60s
        poll()
        pollTimer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            self?.poll()
        }
    }

    // MARK: - Status bar rendering

    private func setStatusImage(_ image: NSImage) {
        statusItem.button?.image = image
        statusItem.button?.imagePosition = .imageOnly
    }

    // MARK: - Polling

    private func poll() {
        DispatchQueue.global(qos: .utility).async { [weak self] in
            guard let self = self else { return }
            let usage = self.client.fetchUsage()

            DispatchQueue.main.async {
                if usage == nil && !self.client.isAuthenticated {
                    self.setStatusImage(BarRenderer.renderUnauthenticated())
                    self.miSessionReset.title = "Resets in: n/a"
                    self.miWeeklyReset.title = "Resets: n/a"
                    self.sessionBarView.update(percentage: 0, invert: self.invert, warningThreshold: self.warningThreshold)
                    self.weeklyBarView.update(percentage: 0, invert: self.invert, warningThreshold: self.warningThreshold)
                    self.updatePeakStatus()
                    return
                }

                if usage == nil {
                    if self.lastUsage == nil {
                        self.setStatusImage(BarRenderer.renderUnauthenticated())
                    }
                    return
                }

                self.lastUsage = usage
                self.usageHistory.record(usage!)
                self.updateDisplay()

                // Adjust timer interval on backoff
                self.pollTimer?.invalidate()
                let interval: TimeInterval = self.client.isBackedOff ? 300 : 60
                self.pollTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
                    self?.poll()
                }
            }
        }
    }

    private func updateDisplay() {
        updatePeakStatus()

        guard let usage = lastUsage else {
            setStatusImage(BarRenderer.renderUnauthenticated())
            return
        }

        let peakActive = highlightPeak && PeakHours.isActive()

        // Update menu bars and reset times
        sessionBarView.update(percentage: usage.fiveHourPct, invert: invert, warningThreshold: warningThreshold, peakActive: peakActive)
        weeklyBarView.update(percentage: usage.sevenDayPct, invert: invert, warningThreshold: warningThreshold, peakActive: peakActive)
        miSessionReset.title = "Resets in \(formatResetTime(usage.fiveHourReset))"
        miWeeklyReset.title = "Resets \(formatResetTimeAbsolute(usage.sevenDayReset))"

        // Update toolbar — two stacked bars, session + weekly
        let image = BarRenderer.renderCircles(
            sessionPct: usage.fiveHourPct,
            weeklyPct: usage.sevenDayPct,
            invert: invert,
            warningThreshold: warningThreshold,
            peakActive: peakActive
        )
        setStatusImage(image)
    }

    /// Refresh the dropdown's peak-hours status row. The violet dot only shows
    /// when peak is live *and* highlighting is on — matching the bar color.
    private func updatePeakStatus() {
        let label = PeakHours.statusLabel()
        let lit = highlightPeak && PeakHours.isActive()
        let font = NSFont.menuFont(ofSize: 13)

        if lit {
            let s = NSMutableAttributedString(string: "● ", attributes: [
                .foregroundColor: BarRenderer.colorViolet, .font: font
            ])
            s.append(NSAttributedString(string: "Peak hours: \(label)", attributes: [
                .foregroundColor: NSColor.labelColor, .font: font
            ]))
            miPeakStatus.attributedTitle = s
        } else {
            miPeakStatus.attributedTitle = NSAttributedString(string: "Peak hours: \(label)", attributes: [
                .foregroundColor: NSColor.secondaryLabelColor, .font: font
            ])
        }
    }

    // MARK: - NSMenuDelegate

    func menuWillOpen(_ menu: NSMenu) {
        // Peak status drifts with the clock; refresh the moment the menu opens.
        updateDisplay()
    }

    // MARK: - Menu checks

    private func updateMenuChecks() {
        miUsed.state = !invert ? .on : .off
        miRemaining.state = invert ? .on : .off

        for item in miWarningItems {
            item.state = Double(item.tag) == warningThreshold ? .on : .off
        }

        miHighlightPeak.state = highlightPeak ? .on : .off

        if #available(macOS 13.0, *) {
            miLaunchAtLogin.state = SMAppService.mainApp.status == .enabled ? .on : .off
        } else {
            miLaunchAtLogin.isHidden = true
        }
    }

    // MARK: - Menu actions

    @objc private func setUsed() {
        invert = false
        updateMenuChecks()
        updateDisplay()
        savePrefs()
    }

    @objc private func setRemaining() {
        invert = true
        updateMenuChecks()
        updateDisplay()
        savePrefs()
    }

    @objc private func setWarningThreshold(_ sender: NSMenuItem) {
        warningThreshold = Double(sender.tag)
        updateMenuChecks()
        updateDisplay()
        savePrefs()
    }

    @objc private func toggleHighlightPeak() {
        highlightPeak.toggle()
        updateMenuChecks()
        updateDisplay()
        savePrefs()
    }

    @objc private func refreshNow() {
        poll()
    }

    @objc private func toggleLaunchAtLogin() {
        if #available(macOS 13.0, *) {
            do {
                if SMAppService.mainApp.status == .enabled {
                    try SMAppService.mainApp.unregister()
                } else {
                    try SMAppService.mainApp.register()
                }
            } catch {
                // Silently ignore — may fail if app is not in /Applications
            }
            updateMenuChecks()
        }
    }

    @objc private func showFAQ() {
        if let w = faqWindow {
            w.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let w = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 520, height: 460),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        w.title = "Claude Usage Bar — About & FAQ"
        w.center()
        w.isReleasedWhenClosed = false

        let scroll = NSScrollView(frame: w.contentView!.bounds)
        scroll.autoresizingMask = [.width, .height]
        scroll.hasVerticalScroller = true
        scroll.drawsBackground = false

        let text = NSTextView(frame: NSRect(x: 0, y: 0, width: scroll.contentSize.width, height: 0))
        text.isEditable = false
        text.isSelectable = true
        text.drawsBackground = false
        text.textContainerInset = NSSize(width: 16, height: 16)
        text.autoresizingMask = [.width]
        text.textContainer?.widthTracksTextView = true

        text.textStorage?.setAttributedString(faqContent())

        scroll.documentView = text
        w.contentView = scroll
        w.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        faqWindow = w
    }

    private func faqContent() -> NSAttributedString {
        let result = NSMutableAttributedString()

        let titleFont = NSFont.systemFont(ofSize: 18, weight: .bold)
        let headingFont = NSFont.systemFont(ofSize: 14, weight: .semibold)
        let bodyFont = NSFont.systemFont(ofSize: 13, weight: .regular)
        let titleColor = NSColor.labelColor
        let bodyColor = NSColor.secondaryLabelColor

        func addTitle(_ str: String) {
            result.append(NSAttributedString(string: str + "\n\n", attributes: [
                .font: titleFont, .foregroundColor: titleColor
            ]))
        }

        func addHeading(_ str: String) {
            result.append(NSAttributedString(string: str + "\n", attributes: [
                .font: headingFont, .foregroundColor: titleColor
            ]))
        }

        func addBody(_ str: String) {
            result.append(NSAttributedString(string: str + "\n\n", attributes: [
                .font: bodyFont, .foregroundColor: bodyColor
            ]))
        }

        addTitle("Claude Usage Bar")
        addBody("""
            SIÁN Agency maintains this independent macOS utility. \
            It is not affiliated with or endorsed by Anthropic.
            """)
        result.append(NSAttributedString(string: "SIÁN Agency", attributes: [
            .font: bodyFont, .link: "https://www.sian-agency.online"
        ]))
        result.append(NSAttributedString(string: "  ·  ", attributes: [.font: bodyFont]))
        result.append(NSAttributedString(string: "Contact support", attributes: [
            .font: bodyFont, .link: "mailto:hello@sian-agency.online"
        ]))
        result.append(NSAttributedString(string: "\n\n", attributes: [.font: bodyFont]))

        addHeading("How does authentication work?")
        addBody("""
            Sign in to Claude Code on this Mac. Claude Usage Bar reads the \
            OAuth token from macOS Keychain and uses it to request your usage \
            from Anthropic. You do not need a separate API key.
            """)

        addHeading("Where is my data stored?")
        addBody("""
            Usage history and preferences stay on your Mac. The app sends \
            authenticated usage requests to api.anthropic.com and collects \
            no analytics. When saving a new reading, it removes snapshots \
            older than seven days from this file.\n\n\
            ~/Library/Application Support/ClaudeUsageBar/usage_history.json
            """)

        addHeading("How often does it refresh?")
        addBody("""
            The app checks usage every 60 seconds by default. Choose \
            "Refresh Now" to request a new reading at any time.
            """)

        addHeading("What are the two usage windows?")
        addBody("""
            The top bar tracks your five-hour session. The bottom bar \
            tracks your seven-day weekly limit. The menu shows when each \
            window resets.
            """)

        return result
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }

    // MARK: - Preferences

    private func loadPrefs() {
        let d = UserDefaults.standard
        invert = d.bool(forKey: "invert")
        let stored = d.double(forKey: "warningThreshold")
        warningThreshold = stored > 0 ? stored : 85
        highlightPeak = d.object(forKey: "highlightPeak") == nil ? true : d.bool(forKey: "highlightPeak")
    }

    private func savePrefs() {
        let d = UserDefaults.standard
        d.set(invert, forKey: "invert")
        d.set(warningThreshold, forKey: "warningThreshold")
        d.set(highlightPeak, forKey: "highlightPeak")
    }

    // MARK: - Helpers

    private func formatResetTime(_ resets: String?) -> String {
        guard let resets = resets else { return "unknown" }

        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

        // Try with fractional seconds first, then without
        guard let resetDate = formatter.date(from: resets) ?? {
            formatter.formatOptions = [.withInternetDateTime]
            return formatter.date(from: resets)
        }() else {
            return "unknown"
        }

        let delta = resetDate.timeIntervalSinceNow
        if delta <= 0 { return "< 1m" }

        let hours = Int(delta) / 3600
        let minutes = (Int(delta) % 3600) / 60

        if hours > 0 {
            return "\(hours)h \(minutes)m"
        }
        return "\(minutes)m"
    }

    private func formatResetTimeAbsolute(_ resets: String?) -> String {
        guard let resets = resets else { return "unknown" }

        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

        guard let resetDate = formatter.date(from: resets) ?? {
            formatter.formatOptions = [.withInternetDateTime]
            return formatter.date(from: resets)
        }() else {
            return "unknown"
        }

        let df = DateFormatter()
        df.dateFormat = "EEE, HH:mm"
        return df.string(from: resetDate)
    }
}
