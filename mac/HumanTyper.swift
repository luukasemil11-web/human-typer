// Human Typer for Mac.
//
// Paste text, press Start, click into your Google Doc during the countdown,
// and the text gets typed with realistic rhythm, pauses and corrected typos.
//
// Stop with Cmd+Shift+9, Esc, the Stop button, or by moving the mouse into
// the top-left corner of the screen. While Cmd/Ctrl/Option is held the typer
// waits, so its letters never turn into shortcuts like Cmd+A.
//
// Everything runs on the main thread, scheduled with DispatchQueue.main.

import AppKit
import ApplicationServices

// QWERTY neighbours, used to make believable typos.
let neighbours: [Character: String] = [
    "q": "wa", "w": "qeas", "e": "wrds", "r": "etdf", "t": "ryfg", "y": "tugh",
    "u": "yihj", "i": "uojk", "o": "ipkl", "p": "ol", "a": "qwsz", "s": "awedxz",
    "d": "serfcx", "f": "drtgvc", "g": "ftyhbv", "h": "gyujnb", "j": "huikmn",
    "k": "jiolm", "l": "kop", "z": "asx", "x": "zsdc", "c": "xdfv", "v": "cfgb",
    "b": "vghn", "n": "bhjm", "m": "njk",
]
let sentenceEnd: Set<Character> = [".", "!", "?"]
let clauseEnd: Set<Character> = [",", ";", ":"]

enum Act {
    case type(Character)
    case back
    case wait(Double)
}

// MARK: - Keyboard

enum Keys {
    static let kReturn: CGKeyCode = 36, kTab: CGKeyCode = 48, kBackspace: CGKeyCode = 51
    static let kEscape: CGKeyCode = 53, k9: CGKeyCode = 25

    // A private source keeps our synthetic events out of the hardware key state we poll.
    static let source = CGEventSource(stateID: .privateState)

    static func send(_ ch: Character) {
        let utf16 = Array(String(ch).utf16)
        for down in [true, false] {
            guard let e = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: down) else { continue }
            e.flags = []
            e.keyboardSetUnicodeString(stringLength: utf16.count, unicodeString: utf16)
            e.post(tap: .cghidEventTap)
        }
    }

    static func press(_ key: CGKeyCode) {
        for down in [true, false] {
            guard let e = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: down) else { continue }
            e.flags = []
            e.post(tap: .cghidEventTap)
        }
    }

    // HID system state = real hardware only, so the bot's own keystrokes never count.
    static func down(_ key: CGKeyCode) -> Bool { CGEventSource.keyState(.hidSystemState, key: key) }
    static var flags: CGEventFlags { CGEventSource.flagsState(.hidSystemState) }

    static func stopPressed() -> Bool {
        let f = flags
        return (f.contains(.maskCommand) && f.contains(.maskShift) && down(k9)) || down(kEscape)
    }

    static func shortcutModifierHeld() -> Bool {
        !flags.intersection([.maskCommand, .maskControl, .maskAlternate]).isEmpty
    }
}

// MARK: - App

final class AppDelegate: NSObject, NSApplicationDelegate {
    var window: NSWindow!
    let textView = NSTextView()
    let wpm = NSSlider(), typos = NSSlider(), pauses = NSSlider(), countdown = NSSlider()
    let startBtn = NSButton(title: "Start", target: nil, action: nil)
    let pauseBtn = NSButton(title: "Pause", target: nil, action: nil)
    let stopBtn = NSButton(title: "Stop", target: nil, action: nil)
    let progress = NSProgressIndicator()
    let status = NSTextField(labelWithString: "")

    var queue: [Act] = []
    var total = 0
    var running = false
    var paused = false
    var generation = 0       // bumps on every start/stop so stale callbacks do nothing
    var watchTimer: Timer?

    func applicationDidFinishLaunching(_ note: Notification) {
        buildMenu()
        buildWindow()
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ app: NSApplication) -> Bool { true }

    func buildMenu() {
        // Gives Cmd+Q, Cmd+V, Cmd+A etc. in the text box.
        let main = NSMenu()
        let appItem = NSMenuItem(); main.addItem(appItem)
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Quit Human Typer", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        let editItem = NSMenuItem(); main.addItem(editItem)
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        edit.addItem(.separator())
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = edit
        NSApp.mainMenu = main
    }

    func buildWindow() {
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 560, height: 520),
                          styleMask: [.titled, .closable, .miniaturizable, .resizable],
                          backing: .buffered, defer: false)
        window.title = "Human Typer"
        window.minSize = NSSize(width: 440, height: 440)
        window.level = .floating
        window.center()

        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        scroll.borderType = .bezelBorder
        textView.isRichText = false
        textView.allowsUndo = true
        textView.font = .systemFont(ofSize: 13)
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.autoresizingMask = [.width]
        textView.textContainer?.widthTracksTextView = true
        scroll.documentView = textView
        scroll.heightAnchor.constraint(greaterThanOrEqualToConstant: 140).isActive = true

        let grid = NSGridView(views: [
            slider(wpm, "Speed (WPM)", 15, 150, 55) { "\(Int($0))" },
            slider(typos, "Typos (% of words)", 0, 15, 3) { String(format: "%.1f", $0) },
            slider(pauses, "Thinking pauses (% of sentences)", 0, 40, 8) { "\(Int($0))" },
            slider(countdown, "Countdown (s)", 2, 15, 5) { "\(Int($0))" },
        ])
        grid.column(at: 1).width = 220
        grid.column(at: 2).width = 36
        grid.rowSpacing = 6

        for (b, sel) in [(startBtn, #selector(start)), (pauseBtn, #selector(togglePause)), (stopBtn, #selector(stopClicked))] {
            b.target = self; b.action = sel; b.bezelStyle = .rounded
        }
        startBtn.keyEquivalent = ""
        pauseBtn.isEnabled = false
        stopBtn.isEnabled = false
        let buttons = NSStackView(views: [startBtn, pauseBtn, stopBtn])

        progress.isIndeterminate = false
        progress.style = .bar
        status.textColor = .secondaryLabelColor
        status.lineBreakMode = .byTruncatingTail
        setStatus("Ready. To stop: Cmd+Shift+9, Esc, or mouse to the top-left corner.")

        let stack = NSStackView(views: [NSTextField(labelWithString: "Paste your text:"), scroll, grid, buttons, progress, status])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 8
        stack.edgeInsets = NSEdgeInsets(top: 12, left: 12, bottom: 12, right: 12)
        for v in [scroll, progress, status] {
            v.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -24).isActive = true
        }
        scroll.setContentHuggingPriority(.defaultLow, for: .vertical)
        window.contentView = stack
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(textView)
    }

    func slider(_ s: NSSlider, _ label: String, _ lo: Double, _ hi: Double, _ value: Double,
                _ fmt: @escaping (Double) -> String) -> [NSView] {
        s.minValue = lo; s.maxValue = hi; s.doubleValue = value
        let val = NSTextField(labelWithString: fmt(value))
        let handler = SliderHandler(slider: s, label: val, fmt: fmt)
        handlers.append(handler)
        s.target = handler; s.action = #selector(SliderHandler.changed)
        return [NSTextField(labelWithString: label), s, val]
    }
    var handlers: [SliderHandler] = []

    func setStatus(_ s: String) { status.stringValue = s }

    // MARK: Planning

    func buildActions(_ text: String) -> [Act] {
        var acts: [Act] = []
        let typoP = typos.doubleValue / 100
        let pauseP = pauses.doubleValue / 100
        let chars = Array(text)
        var i = 0
        while i < chars.count {
            let ch = chars[i]
            let lower = Character(ch.lowercased())
            // Possibly fumble a letter, sometimes typing on a bit before noticing.
            if let near = neighbours[lower], Double.random(in: 0..<1) < typoP / 4 {
                var wrong = near.randomElement()!
                if ch.isUppercase { wrong = Character(wrong.uppercased()) }
                acts.append(.type(wrong))
                let want = [0, 0, 1, 1, 2].randomElement()!
                var extra = 0
                while extra < want, i + 1 + extra < chars.count, !chars[i + 1 + extra].isWhitespace {
                    acts.append(.type(chars[i + 1 + extra]))
                    extra += 1
                }
                acts.append(.wait(.random(in: 0.25...0.7)))
                for _ in 0...extra { acts.append(.back) }
                acts.append(.wait(.random(in: 0.08...0.25)))
            }
            acts.append(.type(ch))
            if sentenceEnd.contains(ch), Double.random(in: 0..<1) < pauseP {
                acts.append(.wait(.random(in: 1.5...4.5)))
            }
            i += 1
        }
        return acts
    }

    func charDelay(_ ch: Character, prev: Character) -> Double {
        let base = 60 / (max(wpm.doubleValue.rounded(), 1) * 5)   // seconds per character
        var d = gauss(base, base * 0.35)
        if ch == " " { d *= .random(in: 1.0...1.6) }
        else if ch == "\n" { d *= .random(in: 3...6) }
        else if sentenceEnd.contains(prev) { d *= .random(in: 2.5...4.5) }
        else if clauseEnd.contains(prev) { d *= .random(in: 1.5...2.5) }
        else if ch.isUppercase || !(ch.isLetter || ch.isNumber) { d *= .random(in: 1.2...1.8) }  // shift / symbols
        if Double.random(in: 0..<1) < 0.02 { d += .random(in: 0.3...1.0) }                       // micro-hesitation
        return max(d, 0.015)
    }

    func gauss(_ mean: Double, _ sd: Double) -> Double {
        let u1 = 1 - Double.random(in: 0..<1), u2 = Double.random(in: 0..<1)
        return mean + sd * (-2 * log(u1)).squareRoot() * cos(2 * .pi * u2)
    }

    // MARK: Control

    func later(_ seconds: Double, _ f: @escaping () -> Void) {
        let gen = generation
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { [weak self] in
            guard let self, self.generation == gen, self.running else { return }
            f()
        }
    }

    @objc func start() {
        let text = textView.string.replacingOccurrences(of: "\r\n", with: "\n")
        if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            setStatus("Paste some text first.")
            return
        }
        // Typing into other apps needs Accessibility permission for this app.
        let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        if !AXIsProcessTrustedWithOptions(opts) {
            setStatus("Allow Human Typer in Privacy & Security → Accessibility, then press Start again.")
            return
        }
        queue = buildActions(text)
        total = queue.count
        progress.minValue = 0
        progress.maxValue = Double(total)
        progress.doubleValue = 0
        generation += 1
        running = true
        paused = false
        startBtn.isEnabled = false
        stopBtn.isEnabled = true
        pauseBtn.isEnabled = false
        pauseBtn.title = "Pause"
        textView.isEditable = false
        watchTimer = Timer.scheduledTimer(withTimeInterval: 0.03, repeats: true) { [weak self] _ in
            guard let self, self.running else { return }
            if Keys.stopPressed() { self.stop("Stopped by hotkey.") }
            else if self.failsafe() { self.stop("Stopped by failsafe (mouse in corner).") }
        }
        countdownTick(Int(countdown.doubleValue.rounded()), "Click into your Google Doc now! Starting in %d…")
    }

    func countdownTick(_ n: Int, _ fmt: String) {
        if n <= 0 {
            pauseBtn.isEnabled = true
            setStatus("Typing… (Cmd+Shift+9 or Esc to stop)")
            step()
            return
        }
        setStatus(String(format: fmt, n))
        later(1) { self.countdownTick(n - 1, fmt) }
    }

    func failsafe() -> Bool {
        guard let p = CGEvent(source: nil)?.location else { return false }   // top-left origin
        return p.x <= 3 && p.y <= 3
    }

    func step() {
        guard running, !paused else { return }
        guard !queue.isEmpty else { stop("Done!"); return }
        if Keys.shortcutModifierHeld() {
            // Never type while Cmd/Ctrl/Option is down, or letters become shortcuts.
            later(0.03) { self.step() }
            return
        }
        let act = queue.removeFirst()
        progress.doubleValue = Double(total - queue.count)
        var delay = 0.0
        switch act {
        case .type(let ch):
            switch ch {
            case "\n", "\r\n": Keys.press(Keys.kReturn)
            case "\t": Keys.press(Keys.kTab)
            default: Keys.send(ch)
            }
            var next: Character = " "
            if case .type(let n)? = queue.first { next = n }
            delay = charDelay(next, prev: ch)
        case .back:
            Keys.press(Keys.kBackspace)
            delay = .random(in: 0.06...0.14)
        case .wait(let s):
            delay = s
        }
        later(delay) { self.step() }
    }

    @objc func togglePause() {
        guard running else { return }
        paused.toggle()
        if paused {
            generation += 1                  // cancel the pending step
            pauseBtn.title = "Resume"
            setStatus("Paused. Press Resume, then click back into the doc.")
        } else {
            pauseBtn.title = "Pause"
            pauseBtn.isEnabled = false
            countdownTick(3, "Click back into the doc! Resuming in %d…")
        }
    }

    @objc func stopClicked() { stop("Stopped.") }

    func stop(_ msg: String) {
        running = false
        paused = false
        generation += 1
        watchTimer?.invalidate()
        watchTimer = nil
        queue = []
        startBtn.isEnabled = true
        stopBtn.isEnabled = false
        pauseBtn.isEnabled = false
        pauseBtn.title = "Pause"
        textView.isEditable = true
        setStatus(msg)
    }
}

final class SliderHandler: NSObject {
    let slider: NSSlider, label: NSTextField, fmt: (Double) -> String
    init(slider: NSSlider, label: NSTextField, fmt: @escaping (Double) -> String) {
        self.slider = slider; self.label = label; self.fmt = fmt
    }
    @objc func changed() { label.stringValue = fmt(slider.doubleValue) }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()
