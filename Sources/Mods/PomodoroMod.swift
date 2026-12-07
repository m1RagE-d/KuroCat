import Foundation
import AppKit

// MARK: - Pomodoro Config & State Types

enum PomodoroCapsuleStyle: Int, CaseIterable {
    case compactPill = 0  // 164x30, swaps cycle badge for action icons on hover
    case miniChip    = 1  // 102x26, ultra-minimal dot + mm:ss
    case standardBar = 2  // 214x32, always shows controls beside timer

    var localizedTitle: String {
        switch self {
        case .compactPill: return L("极简胶囊（悬停显按钮）", "Compact Pill (Hover Controls)", "Компактная капсула")
        case .miniChip:    return L("超迷你模式（最小占地）", "Mini Chip (Smallest)", "Мини-чип")
        case .standardBar: return L("常显控制条", "Always-Visible Controls", "Панель с кнопками")
        }
    }

    var size: NSSize {
        switch self {
        case .compactPill: return NSSize(width: 164, height: 30)
        case .miniChip:    return NSSize(width: 102, height: 26)
        case .standardBar: return NSSize(width: 214, height: 32)
        }
    }
}

enum PomodoroAnchorMode: Int, CaseIterable {
    case dockAboveCat = 0
    case dockBelowCat = 1
    case freeFloat    = 2

    var localizedTitle: String {
        switch self {
        case .dockAboveCat: return L("吸附小猫上方", "Dock Above Cat", "Над котиком")
        case .dockBelowCat: return L("吸附小猫下方", "Dock Below Cat", "Под котиком")
        case .freeFloat:    return L("自由悬浮（记住位置）", "Free Float (Saved Position)", "Свободно на экране")
        }
    }
}

enum PomodoroPhase: Int {
    case idle = 0
    case focus = 1
    case shortBreak = 2
    case completed = 3

    var isFocus: Bool { self == .focus }
    var isBreak: Bool { self == .shortBreak }
}

enum PomodoroSoundStyle: Int, CaseIterable {
    case off   = 0
    case glass = 1
    case purr  = 2
    case pop   = 3
    case ping  = 4
    case hero  = 5

    var localizedTitle: String {
        switch self {
        case .off:   return L("关闭", "Off", "Выкл.")
        case .glass: return L("清脆玻璃 (Glass)", "Crisp Glass", "Стекло (Glass)")
        case .purr:  return L("柔和呼噜 (Purr)", "Soft Purr", "Мурлыканье (Purr)")
        case .pop:   return L("轻柔水滴 (Pop)", "Gentle Pop", "Капля (Pop)")
        case .ping:  return L("清透单音 (Ping)", "Clean Ping", "Звон (Ping)")
        case .hero:  return L("温暖和弦 (Hero)", "Warm Chord (Hero)", "Аккорд (Hero)")
        }
    }

    var focusEndSoundName: String? {
        switch self {
        case .off:   return nil
        case .glass: return "Glass"
        case .purr:  return "Purr"
        case .pop:   return "Pop"
        case .ping:  return "Ping"
        case .hero:  return "Hero"
        }
    }

    var breakEndSoundName: String? {
        switch self {
        case .off:   return nil
        case .glass: return "Tink"
        case .purr:  return "Purr"
        case .pop:   return "Pop"
        case .ping:  return "Tink"
        case .hero:  return "Ping"
        }
    }
}

final class PomodoroSettings {
    static let shared = PomodoroSettings()
    private let d = UserDefaults.standard

    private enum Keys {
        static let isOpen       = "KuroCatMod.Pomodoro.IsOpen"
        static let focusMin     = "KuroCatMod.Pomodoro.FocusMinutes"
        static let breakMin     = "KuroCatMod.Pomodoro.BreakMinutes"
        static let totalCycles  = "KuroCatMod.Pomodoro.TotalCycles"
        static let autoAdvance  = "KuroCatMod.Pomodoro.AutoAdvance"
        static let playSound    = "KuroCatMod.Pomodoro.PlaySound"
        static let soundStyle   = "KuroCatMod.Pomodoro.SoundStyle"
        static let soundVolume  = "KuroCatMod.Pomodoro.SoundVolume"
        static let showCatToast = "KuroCatMod.Pomodoro.ShowCatToast"
        static let style        = "KuroCatMod.Pomodoro.CapsuleStyle"
        static let appearance   = "KuroCatMod.Pomodoro.Appearance"
        static let anchorMode   = "KuroCatMod.Pomodoro.AnchorMode"
        static let allSpaces    = "KuroCatMod.Pomodoro.AllSpaces"
        static let posX         = "KuroCatMod.Pomodoro.PosX"
        static let posY         = "KuroCatMod.Pomodoro.PosY"
    }

    var isOpen: Bool {
        get { d.bool(forKey: Keys.isOpen) }
        set { d.set(newValue, forKey: Keys.isOpen) }
    }

    var focusMinutes: Int {
        get {
            let v = d.integer(forKey: Keys.focusMin)
            return v > 0 ? min(180, max(1, v)) : 25
        }
        set { d.set(min(180, max(1, newValue)), forKey: Keys.focusMin) }
    }

    var breakMinutes: Int {
        get {
            let v = d.integer(forKey: Keys.breakMin)
            return v > 0 ? min(60, max(1, v)) : 5
        }
        set { d.set(min(60, max(1, newValue)), forKey: Keys.breakMin) }
    }

    var totalCycles: Int {
        get {
            let v = d.integer(forKey: Keys.totalCycles)
            return v > 0 ? min(12, max(1, v)) : 4
        }
        set { d.set(min(12, max(1, newValue)), forKey: Keys.totalCycles) }
    }

    var autoAdvance: Bool {
        get {
            if d.object(forKey: Keys.autoAdvance) == nil { return true }
            return d.bool(forKey: Keys.autoAdvance)
        }
        set { d.set(newValue, forKey: Keys.autoAdvance) }
    }

    var soundStyle: PomodoroSoundStyle {
        get {
            if d.object(forKey: Keys.soundStyle) != nil {
                return PomodoroSoundStyle(rawValue: d.integer(forKey: Keys.soundStyle)) ?? .glass
            }
            // Migrate legacy boolean if present
            if d.object(forKey: Keys.playSound) != nil && !d.bool(forKey: Keys.playSound) {
                return .off
            }
            return .glass
        }
        set {
            d.set(newValue.rawValue, forKey: Keys.soundStyle)
            d.set(newValue != .off, forKey: Keys.playSound)
        }
    }

    var soundVolume: Int {
        get {
            if d.object(forKey: Keys.soundVolume) == nil { return 70 }
            return min(100, max(0, d.integer(forKey: Keys.soundVolume)))
        }
        set { d.set(min(100, max(0, newValue)), forKey: Keys.soundVolume) }
    }

    var showCatToast: Bool {
        get {
            if d.object(forKey: Keys.showCatToast) == nil { return true }
            return d.bool(forKey: Keys.showCatToast)
        }
        set { d.set(newValue, forKey: Keys.showCatToast) }
    }

    var capsuleStyle: PomodoroCapsuleStyle {
        get { PomodoroCapsuleStyle(rawValue: d.integer(forKey: Keys.style)) ?? .compactPill }
        set { d.set(newValue.rawValue, forKey: Keys.style) }
    }

    var appearance: ModAppearanceMode {
        get { ModAppearanceMode(rawValue: d.integer(forKey: Keys.appearance)) ?? .auto }
        set { d.set(newValue.rawValue, forKey: Keys.appearance) }
    }

    var anchorMode: PomodoroAnchorMode {
        get { PomodoroAnchorMode(rawValue: d.integer(forKey: Keys.anchorMode)) ?? .dockAboveCat }
        set { d.set(newValue.rawValue, forKey: Keys.anchorMode) }
    }

    var allSpaces: Bool {
        get {
            if d.object(forKey: Keys.allSpaces) == nil { return true }
            return d.bool(forKey: Keys.allSpaces)
        }
        set { d.set(newValue, forKey: Keys.allSpaces) }
    }

    var savedOrigin: CGPoint? {
        get {
            guard d.object(forKey: Keys.posX) != nil, d.object(forKey: Keys.posY) != nil else { return nil }
            return CGPoint(x: d.double(forKey: Keys.posX), y: d.double(forKey: Keys.posY))
        }
        set {
            if let pt = newValue {
                d.set(Double(pt.x), forKey: Keys.posX)
                d.set(Double(pt.y), forKey: Keys.posY)
            } else {
                d.removeObject(forKey: Keys.posX)
                d.removeObject(forKey: Keys.posY)
            }
        }
    }
}

// MARK: - Pomodoro Mod Controller

final class PomodoroMod: KuroMod {
    static let shared = PomodoroMod()
    let modId = "pomodoro"

    private let settings = PomodoroSettings.shared
    private weak var context: ModContext?

    // Timer state
    private(set) var phase: PomodoroPhase = .idle
    private(set) var isRunning: Bool = false
    private(set) var currentCycle: Int = 1
    private(set) var remainingSeconds: Int = 25 * 60
    private(set) var phaseTotalSeconds: Int = 25 * 60
    private var phaseEndDate: Date?
    private var tickTimer: Timer?

    // Desktop floating capsule & quick settings popover
    private var panel: PomodoroCapsulePanel?
    private var quickPopover: NSPopover?
    private var activeSound: NSSound?
    private var hiddenByFullscreen: Bool = false
    private var fullScreenOverlay: Bool = false

    private init() {
        remainingSeconds = settings.focusMinutes * 60
        phaseTotalSeconds = remainingSeconds
    }

    var formattedTime: String {
        let clamped = max(0, remainingSeconds)
        let mins = clamped / 60
        let secs = clamped % 60
        return String(format: "%02d:%02d", mins, secs)
    }

    var progressFraction: CGFloat {
        guard phaseTotalSeconds > 0, phase == .focus || phase == .shortBreak else {
            return phase == .completed ? 1.0 : 0.0
        }
        let elapsed = max(0, phaseTotalSeconds - remainingSeconds)
        return min(1.0, max(0.0, CGFloat(elapsed) / CGFloat(phaseTotalSeconds)))
    }

    var cycleText: String {
        "\(currentCycle)/\(settings.totalCycles)"
    }

    var activeDockedAboveFrame: NSRect? {
        guard settings.isOpen, settings.anchorMode == .dockAboveCat, let panel, panel.isVisible else { return nil }
        return panel.frame
    }

    // MARK: - KuroMod Lifecycle

    func attach(context: ModContext) {
        self.context = context
        remainingSeconds = settings.focusMinutes * 60
        phaseTotalSeconds = remainingSeconds
        if settings.isOpen {
            showPanel()
        }
    }

    func willTerminate() {
        tickTimer?.invalidate()
        tickTimer = nil
        activeSound?.stop()
        activeSound = nil
        quickPopover?.close()
        quickPopover = nil
        panel?.orderOut(nil)
        panel = nil
    }

    func appendMenuItems(to menu: NSMenu) {
        let title: String
        if isRunning || phase == .focus || phase == .shortBreak {
            let dot = phase.isBreak ? "☕" : "🍅"
            title = "\(dot) " + L("番茄钟", "Pomodoro Timer", "Помодоро") + "  \(formattedTime) · \(cycleText)"
        } else {
            title = "🍅 " + L("番茄钟 (Pomodoro)", "Pomodoro Timer", "Таймер Помодоро")
        }
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.state = settings.isOpen ? .on : .off
        item.setModAction { [weak self] in
            self?.toggleOpen()
        }
        menu.addItem(item)
    }

    func syncWindowBehavior(fullScreenOverlay: Bool, hiddenByFullscreen: Bool) {
        self.fullScreenOverlay = fullScreenOverlay
        self.hiddenByFullscreen = hiddenByFullscreen
        guard let panel else { return }
        ModWindowBehavior.apply(to: panel, allSpaces: settings.allSpaces, fullScreenOverlay: fullScreenOverlay)
        panel.alphaValue = hiddenByFullscreen ? 0.0 : 1.0
        panel.ignoresMouseEvents = hiddenByFullscreen
        if settings.isOpen && !hiddenByFullscreen {
            panel.orderFrontRegardless()
        }
    }

    func handleOverlayFrameChanged() {
        repositionPanel()
    }

    func handleLanguageChanged() {
        quickPopover?.close()
        quickPopover = nil
        panel?.capsuleView.needsDisplay = true
    }

    // MARK: - Open / Close / Layout

    func setOpen(_ open: Bool) {
        settings.isOpen = open
        if open {
            showPanel()
        } else {
            quickPopover?.close()
            panel?.orderOut(nil)
        }
        NotesMod.shared.repositionChipPanel()
        context?.refreshSettingsUI()
    }

    func toggleOpen() {
        setOpen(!settings.isOpen)
    }

    private func showPanel() {
        if panel == nil {
            let p = PomodoroCapsulePanel(mod: self)
            panel = p
        }
        guard let panel else { return }
        applyPanelAppearanceAndSize()
        repositionPanel()
        ModWindowBehavior.apply(to: panel, allSpaces: settings.allSpaces, fullScreenOverlay: fullScreenOverlay)
        panel.alphaValue = hiddenByFullscreen ? 0.0 : 1.0
        panel.ignoresMouseEvents = hiddenByFullscreen
        panel.orderFrontRegardless()
        panel.capsuleView.needsDisplay = true
    }

    func applyPanelAppearanceAndSize() {
        guard let panel else { return }
        let targetSize = settings.capsuleStyle.size
        let oldFrame = panel.frame
        if oldFrame.size != targetSize {
            // Keep horizontally centered around previous midpoint
            let newOrigin = CGPoint(
                x: oldFrame.midX - targetSize.width * 0.5,
                y: oldFrame.midY - targetSize.height * 0.5
            )
            let clamped = ModWindowBehavior.clampFrameToVisibleScreen(NSRect(origin: newOrigin, size: targetSize))
            panel.setFrame(clamped, display: true)
        }
        panel.appearance = settings.appearance.nsAppearance
        ModWindowBehavior.apply(to: panel, allSpaces: settings.allSpaces, fullScreenOverlay: fullScreenOverlay)
        repositionPanel()
        panel.capsuleView.needsDisplay = true
    }

    func repositionPanel() {
        guard let panel, settings.isOpen else { return }
        let size = settings.capsuleStyle.size

        switch settings.anchorMode {
        case .dockAboveCat, .dockBelowCat:
            if let overlay = context?.overlayWindow {
                let phys = overlay.physicsFrameInScreen
                let scale = max(0.35, phys.width / CatPhysics.canvasSize.width)
                let x = phys.midX - size.width * 0.5
                let y: CGFloat
                if settings.anchorMode == .dockAboveCat {
                    // Sit neatly just above the cat's ears without floating too high
                    y = phys.maxY - 22.0 * scale
                } else {
                    y = phys.minY - size.height - 4.0
                }
                let clamped = ModWindowBehavior.clampFrameToVisibleScreen(NSRect(origin: CGPoint(x: x, y: y), size: size))
                panel.setFrame(clamped, display: true)
                NotesMod.shared.repositionChipPanel()
                return
            }
            fallthrough
        case .freeFloat:
            let origin: CGPoint
            if let saved = settings.savedOrigin {
                origin = saved
            } else if let overlay = context?.overlayWindow {
                let phys = overlay.physicsFrameInScreen
                origin = CGPoint(x: phys.midX - size.width * 0.5, y: phys.maxY - 12)
            } else {
                let vis = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
                origin = CGPoint(x: vis.maxX - size.width - 40, y: vis.minY + 340)
            }
            let clamped = ModWindowBehavior.clampFrameToVisibleScreen(NSRect(origin: origin, size: size))
            panel.setFrame(clamped, display: true)
        }
    }

    fileprivate func userDraggedPanel(to origin: CGPoint) {
        let clamped = ModWindowBehavior.clampFrameToVisibleScreen(NSRect(origin: origin, size: settings.capsuleStyle.size))
        panel?.setFrameOrigin(clamped.origin)
        settings.savedOrigin = clamped.origin
        if settings.anchorMode != .freeFloat {
            settings.anchorMode = .freeFloat
            context?.refreshSettingsUI()
        }
    }

    // MARK: - Timer Controls

    func toggleStartPause() {
        if isRunning {
            pause()
        } else {
            startOrResume()
        }
    }

    func startOrResume() {
        switch phase {
        case .idle, .completed:
            currentCycle = 1
            phase = .focus
            phaseTotalSeconds = settings.focusMinutes * 60
            remainingSeconds = phaseTotalSeconds
        case .focus, .shortBreak:
            if remainingSeconds <= 0 {
                phaseTotalSeconds = (phase == .focus ? settings.focusMinutes : settings.breakMinutes) * 60
                remainingSeconds = phaseTotalSeconds
            }
        }
        isRunning = true
        phaseEndDate = Date().addingTimeInterval(TimeInterval(remainingSeconds))
        ensureTickTimer()
        refreshCapsule()
    }

    func pause() {
        syncRemainingFromClock()
        isRunning = false
        phaseEndDate = nil
        tickTimer?.invalidate()
        tickTimer = nil
        refreshCapsule()
    }

    func reset() {
        isRunning = false
        phaseEndDate = nil
        tickTimer?.invalidate()
        tickTimer = nil
        phase = .idle
        currentCycle = 1
        phaseTotalSeconds = settings.focusMinutes * 60
        remainingSeconds = phaseTotalSeconds
        refreshCapsule()
    }

    func skipPhase() {
        switch phase {
        case .idle, .completed:
            startOrResume()
        case .focus:
            transitionToBreak(triggerAlerts: false)
        case .shortBreak:
            if currentCycle < settings.totalCycles {
                currentCycle += 1
                transitionToFocus(triggerAlerts: false)
            } else {
                finishAllCycles(triggerAlerts: false)
            }
        }
    }

    func updateDurations(focusMinutes: Int? = nil, breakMinutes: Int? = nil, totalCycles: Int? = nil) {
        if let f = focusMinutes { settings.focusMinutes = f }
        if let b = breakMinutes { settings.breakMinutes = b }
        if let c = totalCycles  { settings.totalCycles = c }

        if currentCycle > settings.totalCycles {
            currentCycle = settings.totalCycles
        }
        if phase == .idle || phase == .completed {
            phase = .idle
            currentCycle = 1
            phaseTotalSeconds = settings.focusMinutes * 60
            remainingSeconds = phaseTotalSeconds
        }
        refreshCapsule()
    }

    private func ensureTickTimer() {
        tickTimer?.invalidate()
        let timer = Timer(timeInterval: 0.25, repeats: true) { [weak self] _ in
            self?.onTick()
        }
        timer.tolerance = 0.08
        RunLoop.main.add(timer, forMode: .common)
        tickTimer = timer
    }

    private func syncRemainingFromClock() {
        guard isRunning, let end = phaseEndDate else { return }
        remainingSeconds = max(0, Int(ceil(end.timeIntervalSinceNow)))
    }

    private func onTick() {
        guard isRunning, let end = phaseEndDate else { return }
        let newRemaining = max(0, Int(ceil(end.timeIntervalSinceNow)))
        if newRemaining != remainingSeconds {
            remainingSeconds = newRemaining
            refreshCapsule()
        }
        if newRemaining <= 0 {
            handlePhaseCompleted()
        }
    }

    private func handlePhaseCompleted() {
        switch phase {
        case .focus:
            transitionToBreak(triggerAlerts: true)
        case .shortBreak:
            if currentCycle < settings.totalCycles {
                currentCycle += 1
                transitionToFocus(triggerAlerts: true)
            } else {
                finishAllCycles(triggerAlerts: true)
            }
        case .idle, .completed:
            pause()
        }
    }

    private func transitionToBreak(triggerAlerts: Bool) {
        phase = .shortBreak
        phaseTotalSeconds = settings.breakMinutes * 60
        remainingSeconds = phaseTotalSeconds
        if triggerAlerts {
            if let name = settings.soundStyle.focusEndSoundName {
                playAlertSound(named: name)
            }
            if settings.showCatToast {
                context?.showCatToast(L(
                    "🍅 专注完成！休息 \(settings.breakMinutes) 分钟 (\(cycleText))",
                    "🍅 Focus done! Break \(settings.breakMinutes)m (\(cycleText))",
                    "🍅 Фокус завершён! Перерыв \(settings.breakMinutes) мин (\(cycleText))"
                ))
            }
        }
        if settings.autoAdvance && (isRunning || triggerAlerts) {
            isRunning = true
            phaseEndDate = Date().addingTimeInterval(TimeInterval(remainingSeconds))
            ensureTickTimer()
        } else {
            isRunning = false
            phaseEndDate = nil
            tickTimer?.invalidate()
            tickTimer = nil
        }
        refreshCapsule()
    }

    private func transitionToFocus(triggerAlerts: Bool) {
        phase = .focus
        phaseTotalSeconds = settings.focusMinutes * 60
        remainingSeconds = phaseTotalSeconds
        if triggerAlerts {
            if let name = settings.soundStyle.breakEndSoundName {
                playAlertSound(named: name)
            }
            if settings.showCatToast {
                context?.showCatToast(L(
                    "🔥 休息结束，开始第 \(cycleText) 轮专注",
                    "🔥 Break over! Focus \(cycleText)",
                    "🔥 Перерыв окончен! Фокус \(cycleText)"
                ))
            }
        }
        if settings.autoAdvance && (isRunning || triggerAlerts) {
            isRunning = true
            phaseEndDate = Date().addingTimeInterval(TimeInterval(remainingSeconds))
            ensureTickTimer()
        } else {
            isRunning = false
            phaseEndDate = nil
            tickTimer?.invalidate()
            tickTimer = nil
        }
        refreshCapsule()
    }

    private func finishAllCycles(triggerAlerts: Bool) {
        phase = .completed
        isRunning = false
        phaseEndDate = nil
        remainingSeconds = 0
        tickTimer?.invalidate()
        tickTimer = nil
        if triggerAlerts {
            if let first = settings.soundStyle.focusEndSoundName {
                playAlertSound(named: first)
            }
            if let second = settings.soundStyle.breakEndSoundName {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
                    self?.playAlertSound(named: second)
                }
            }
            if settings.showCatToast {
                context?.showCatToast(L(
                    "🎉 全部 \(settings.totalCycles) 轮番茄钟完成！",
                    "🎉 All \(settings.totalCycles) Pomodoro cycles done!",
                    "🎉 Все \(settings.totalCycles) циклов Помодоро завершены!"
                ))
            }
        }
        refreshCapsule()
    }

    func previewAlertSound() {
        guard let name = settings.soundStyle.focusEndSoundName else { return }
        playAlertSound(named: name)
    }

    private func playAlertSound(named name: String) {
        guard settings.soundStyle != .off, settings.soundVolume > 0 else { return }
        guard let sound = NSSound(named: NSSound.Name(name))?.copy() as? NSSound else { return }
        sound.volume = Float(settings.soundVolume) / 100.0
        activeSound?.stop()
        activeSound = sound
        sound.play()
    }

    private func refreshCapsule() {
        panel?.capsuleView.needsDisplay = true
    }

    // MARK: - Quick Popover & Context Menu

    func toggleQuickPopover(from view: NSView) {
        if let pop = quickPopover, pop.isShown {
            pop.close()
            return
        }
        let pop = NSPopover()
        pop.behavior = .transient
        pop.animates = true
        pop.contentSize = NSSize(width: 236, height: 210)
        pop.contentViewController = PomodoroQuickPopoverController(mod: self) { [weak self] in
            self?.quickPopover?.close()
            self?.context?.openModsSettings()
        }
        pop.appearance = settings.appearance.nsAppearance
        pop.show(relativeTo: view.bounds, of: view, preferredEdge: .maxY)
        quickPopover = pop
    }

    func buildCapsuleContextMenu() -> NSMenu {
        let menu = NSMenu()
        let toggleTitle = isRunning
            ? L("⏸ 暂停", "⏸ Pause", "⏸ Пауза")
            : (phase == .idle || phase == .completed
               ? L("▶ 开始专注", "▶ Start Focus", "▶ Начать фокус")
               : L("▶ 继续", "▶ Resume", "▶ Продолжить"))
        let toggleItem = NSMenuItem(title: toggleTitle, action: nil, keyEquivalent: "")
        toggleItem.setModAction { [weak self] in self?.toggleStartPause() }
        menu.addItem(toggleItem)

        let skipItem = NSMenuItem(title: L("⏭ 跳到下一段", "⏭ Skip Phase", "⏭ Пропустить этап"), action: nil, keyEquivalent: "")
        skipItem.setModAction { [weak self] in self?.skipPhase() }
        menu.addItem(skipItem)

        let resetItem = NSMenuItem(title: L("↻ 重置", "↻ Reset", "↻ Сброс"), action: nil, keyEquivalent: "")
        resetItem.setModAction { [weak self] in self?.reset() }
        menu.addItem(resetItem)

        menu.addItem(.separator())

        // Style submenu
        let styleMenu = NSMenu()
        for style in PomodoroCapsuleStyle.allCases {
            let it = NSMenuItem(title: style.localizedTitle, action: nil, keyEquivalent: "")
            it.state = settings.capsuleStyle == style ? .on : .off
            it.setModAction { [weak self] in
                self?.settings.capsuleStyle = style
                self?.applyPanelAppearanceAndSize()
                self?.context?.refreshSettingsUI()
            }
            styleMenu.addItem(it)
        }
        let styleParent = NSMenuItem(title: L("胶囊样式", "Capsule Style", "Стиль капсулы"), action: nil, keyEquivalent: "")
        styleParent.submenu = styleMenu
        menu.addItem(styleParent)

        // Anchor submenu
        let anchorMenu = NSMenu()
        for anchor in PomodoroAnchorMode.allCases {
            let it = NSMenuItem(title: anchor.localizedTitle, action: nil, keyEquivalent: "")
            it.state = settings.anchorMode == anchor ? .on : .off
            it.setModAction { [weak self] in
                self?.settings.anchorMode = anchor
                self?.repositionPanel()
                self?.context?.refreshSettingsUI()
            }
            anchorMenu.addItem(it)
        }
        let anchorParent = NSMenuItem(title: L("桌面位置", "Position", "Расположение"), action: nil, keyEquivalent: "")
        anchorParent.submenu = anchorMenu
        menu.addItem(anchorParent)

        // Appearance submenu
        let appMenu = NSMenu()
        for mode in ModAppearanceMode.allCases {
            let it = NSMenuItem(title: mode.localizedTitle, action: nil, keyEquivalent: "")
            it.state = settings.appearance == mode ? .on : .off
            it.setModAction { [weak self] in
                self?.settings.appearance = mode
                self?.applyPanelAppearanceAndSize()
                self?.context?.refreshSettingsUI()
            }
            appMenu.addItem(it)
        }
        let appParent = NSMenuItem(title: L("外观主题", "Theme", "Тема"), action: nil, keyEquivalent: "")
        appParent.submenu = appMenu
        menu.addItem(appParent)

        menu.addItem(.separator())

        let settingsItem = NSMenuItem(title: L("⚙️ 打开扩展设置…", "⚙️ Mod Settings…", "⚙️ Настройки модов…"), action: nil, keyEquivalent: "")
        settingsItem.setModAction { [weak self] in self?.context?.openModsSettings() }
        menu.addItem(settingsItem)

        let hideItem = NSMenuItem(title: L("关闭番茄钟", "Close Timer", "Закрыть таймер"), action: nil, keyEquivalent: "")
        hideItem.setModAction { [weak self] in self?.setOpen(false) }
        menu.addItem(hideItem)

        return menu
    }

    // MARK: - Settings Tab UI (Integrated in KuroCat Settings -> 扩展)

    func buildSettingsSection(in doc: NSView, padX: CGFloat, cardW: CGFloat, startY: CGFloat, onRebuildSettings: @escaping () -> Void) -> CGFloat {
        var y = startY
        doc.addSubview(ModSettingsRowBuilder.makeSectionHeader(
            L("🍅 番茄钟 (POMODORO TIMER)", "🍅 POMODORO TIMER", "🍅 ТАЙМЕР ПОМОДОРО"),
            x: padX, y: y, width: cardW
        ))
        y += 20

        let rowH: CGFloat = 41
        let rows = 12
        let cardH = CGFloat(rows) * rowH + 6
        let card = ModCardView(frame: NSRect(x: padX, y: y, width: cardW, height: cardH))

        // Row 0: Open / Close desktop timer
        let r0: CGFloat = 3
        card.addSubview(ModSettingsRowBuilder.makeLabel(
            L("显示桌面番茄钟", "Show Desktop Pomodoro Timer", "Показать таймер на рабочем столе"),
            yPos: r0, width: 320
        ))
        card.addSubview(ModSettingsRowBuilder.makeSwitch(settings.isOpen, yPos: r0, rowH: rowH, cardW: cardW) { [weak self] on in
            self?.setOpen(on)
        })
        ModSettingsRowBuilder.addDivider(to: card, yPos: r0 + rowH, cardW: cardW)

        // Row 1: Capsule Style
        let r1 = r0 + rowH
        card.addSubview(ModSettingsRowBuilder.makeLabel(L("胶囊样式", "Capsule Style", "Стиль капсулы"), yPos: r1, width: 150))
        let stylePopup = NSPopUpButton(frame: NSRect(x: cardW - 16 - 230, y: r1 + 8, width: 230, height: 24), pullsDown: false)
        stylePopup.addItems(withTitles: PomodoroCapsuleStyle.allCases.map { $0.localizedTitle })
        stylePopup.selectItem(at: settings.capsuleStyle.rawValue)
        stylePopup.setModAction { [weak self] sender in
            guard let p = sender as? NSPopUpButton, let style = PomodoroCapsuleStyle(rawValue: p.indexOfSelectedItem) else { return }
            self?.settings.capsuleStyle = style
            self?.applyPanelAppearanceAndSize()
        }
        card.addSubview(stylePopup)
        ModSettingsRowBuilder.addDivider(to: card, yPos: r1 + rowH, cardW: cardW)

        // Row 2: Anchor Position
        let r2 = r0 + rowH * 2
        card.addSubview(ModSettingsRowBuilder.makeLabel(L("桌面位置", "Position", "Расположение"), yPos: r2, width: 150))
        let anchorPopup = NSPopUpButton(frame: NSRect(x: cardW - 16 - 230, y: r2 + 8, width: 230, height: 24), pullsDown: false)
        anchorPopup.addItems(withTitles: PomodoroAnchorMode.allCases.map { $0.localizedTitle })
        anchorPopup.selectItem(at: settings.anchorMode.rawValue)
        anchorPopup.setModAction { [weak self] sender in
            guard let p = sender as? NSPopUpButton, let mode = PomodoroAnchorMode(rawValue: p.indexOfSelectedItem) else { return }
            self?.settings.anchorMode = mode
            self?.repositionPanel()
        }
        card.addSubview(anchorPopup)
        ModSettingsRowBuilder.addDivider(to: card, yPos: r2 + rowH, cardW: cardW)

        // Row 3: Appearance
        let r3 = r0 + rowH * 3
        card.addSubview(ModSettingsRowBuilder.makeLabel(L("胶囊主题", "Theme", "Тема"), yPos: r3, width: 150))
        let appPopup = NSPopUpButton(frame: NSRect(x: cardW - 16 - 230, y: r3 + 8, width: 230, height: 24), pullsDown: false)
        appPopup.addItems(withTitles: ModAppearanceMode.allCases.map { $0.localizedTitle })
        appPopup.selectItem(at: settings.appearance.rawValue)
        appPopup.setModAction { [weak self] sender in
            guard let p = sender as? NSPopUpButton, let mode = ModAppearanceMode(rawValue: p.indexOfSelectedItem) else { return }
            self?.settings.appearance = mode
            self?.applyPanelAppearanceAndSize()
        }
        card.addSubview(appPopup)
        ModSettingsRowBuilder.addDivider(to: card, yPos: r3 + rowH, cardW: cardW)

        // Row 4: Focus duration + quick presets
        let r4 = r0 + rowH * 4
        card.addSubview(ModSettingsRowBuilder.makeLabel(L("专注时长（分钟）", "Focus Duration (min)", "Фокус (мин)"), yPos: r4, width: 148))
        let focusPresets = [15, 25, 45, 50]
        var px: CGFloat = 166
        for preset in focusPresets {
            let btn = ModPillButton(
                title: "\(preset)",
                frame: NSRect(x: px, y: r4 + 9, width: 34, height: 23),
                fontSize: 11,
                selected: settings.focusMinutes == preset
            ) { [weak self] in
                self?.updateDurations(focusMinutes: preset)
                onRebuildSettings()
            }
            card.addSubview(btn)
            px += 38
        }
        addStepperControls(
            to: card, yPos: r4, cardW: cardW,
            value: settings.focusMinutes, minVal: 1, maxVal: 180, unit: L("分", "m", "м")
        ) { [weak self] newVal in
            self?.updateDurations(focusMinutes: newVal)
            onRebuildSettings()
        }
        ModSettingsRowBuilder.addDivider(to: card, yPos: r4 + rowH, cardW: cardW)

        // Row 5: Break duration
        let r5 = r0 + rowH * 5
        card.addSubview(ModSettingsRowBuilder.makeLabel(L("休息时长（分钟）", "Break Duration (min)", "Перерыв (мин)"), yPos: r5, width: 160))
        let breakPresets = [5, 10, 15]
        var bpx: CGFloat = 190
        for preset in breakPresets {
            let btn = ModPillButton(
                title: "\(preset)",
                frame: NSRect(x: bpx, y: r5 + 9, width: 34, height: 23),
                fontSize: 11,
                selected: settings.breakMinutes == preset
            ) { [weak self] in
                self?.updateDurations(breakMinutes: preset)
                onRebuildSettings()
            }
            card.addSubview(btn)
            bpx += 38
        }
        addStepperControls(
            to: card, yPos: r5, cardW: cardW,
            value: settings.breakMinutes, minVal: 1, maxVal: 60, unit: L("分", "m", "м")
        ) { [weak self] newVal in
            self?.updateDurations(breakMinutes: newVal)
            onRebuildSettings()
        }
        ModSettingsRowBuilder.addDivider(to: card, yPos: r5 + rowH, cardW: cardW)

        // Row 6: Cycles
        let r6 = r0 + rowH * 6
        card.addSubview(ModSettingsRowBuilder.makeLabel(L("循环轮次", "Cycles", "Циклы"), yPos: r6, width: 140))
        let cyclePresets = [1, 2, 4, 6]
        var cpx: CGFloat = 166
        for preset in cyclePresets {
            let btn = ModPillButton(
                title: "\(preset)",
                frame: NSRect(x: cpx, y: r6 + 9, width: 32, height: 23),
                fontSize: 11,
                selected: settings.totalCycles == preset
            ) { [weak self] in
                self?.updateDurations(totalCycles: preset)
                onRebuildSettings()
            }
            card.addSubview(btn)
            cpx += 36
        }
        addStepperControls(
            to: card, yPos: r6, cardW: cardW,
            value: settings.totalCycles, minVal: 1, maxVal: 12, unit: L("轮", "×", "×")
        ) { [weak self] newVal in
            self?.updateDurations(totalCycles: newVal)
            onRebuildSettings()
        }
        ModSettingsRowBuilder.addDivider(to: card, yPos: r6 + rowH, cardW: cardW)

        // Row 7: Auto-advance + Sound/Toast
        let r7 = r0 + rowH * 7
        card.addSubview(ModSettingsRowBuilder.makeLabel(
            L("自动衔接下一阶段（专注 ↔ 休息）", "Auto-Advance Next Phase", "Автопереход между этапами"),
            yPos: r7, width: 320
        ))
        card.addSubview(ModSettingsRowBuilder.makeSwitch(settings.autoAdvance, yPos: r7, rowH: rowH, cardW: cardW) { [weak self] on in
            self?.settings.autoAdvance = on
        })
        ModSettingsRowBuilder.addDivider(to: card, yPos: r7 + rowH, cardW: cardW)

        // Row 8: Cat Toast Alert (independent toggle)
        let r8 = r0 + rowH * 8
        card.addSubview(ModSettingsRowBuilder.makeLabel(
            L("到点小猫气泡提醒", "Cat Head Toast Alert", "Уведомление над котиком"),
            yPos: r8, width: 320
        ))
        card.addSubview(ModSettingsRowBuilder.makeSwitch(settings.showCatToast, yPos: r8, rowH: rowH, cardW: cardW) { [weak self] on in
            self?.settings.showCatToast = on
        })
        ModSettingsRowBuilder.addDivider(to: card, yPos: r8 + rowH, cardW: cardW)

        // Row 9: Sound Style + Preview button (independent setting)
        let r9 = r0 + rowH * 9
        let soundEnabled = settings.soundStyle != .off
        card.addSubview(ModSettingsRowBuilder.makeLabel(L("到点提示音", "Alert Sound", "Звук таймера"), yPos: r9, width: 120))

        let previewBtn = ModPillButton(
            title: L("试听", "Test", "Тест"),
            frame: NSRect(x: cardW - 16 - 56, y: r9 + 8, width: 56, height: 24),
            fontSize: 11.5
        ) { [weak self] in
            self?.previewAlertSound()
        }
        previewBtn.isEnabled = soundEnabled
        card.addSubview(previewBtn)

        let volLabel = NSTextField(labelWithString: "\(settings.soundVolume)%")
        let volSlider = NSSlider(value: Double(settings.soundVolume), minValue: 0, maxValue: 100, target: nil, action: nil)

        let soundPopup = NSPopUpButton(frame: NSRect(x: 152, y: r9 + 8, width: cardW - 152 - 16 - 56 - 8, height: 24), pullsDown: false)
        soundPopup.addItems(withTitles: PomodoroSoundStyle.allCases.map { $0.localizedTitle })
        soundPopup.selectItem(at: settings.soundStyle.rawValue)
        soundPopup.setModAction { [weak self] sender in
            guard let p = sender as? NSPopUpButton, let style = PomodoroSoundStyle(rawValue: p.indexOfSelectedItem) else { return }
            self?.settings.soundStyle = style
            let enabled = (style != .off)
            previewBtn.isEnabled = enabled
            volSlider.isEnabled = enabled
            if enabled { self?.previewAlertSound() }
        }
        card.addSubview(soundPopup)
        ModSettingsRowBuilder.addDivider(to: card, yPos: r9 + rowH, cardW: cardW)

        // Row 10: Alert Volume slider (0-100%, previews on mouse up)
        let r10 = r0 + rowH * 10
        card.addSubview(ModSettingsRowBuilder.makeLabel(L("提示音量", "Alert Volume", "Громкость звука"), yPos: r10, width: 120))
        volLabel.font = .monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        volLabel.textColor = ModUITheme.secondaryInk
        volLabel.alignment = .right
        volLabel.frame = NSRect(x: cardW - 16 - 42, y: r10 + 12, width: 42, height: 17)
        card.addSubview(volLabel)

        volSlider.frame = NSRect(x: 152, y: r10 + 10, width: cardW - 152 - 66, height: 20)
        volSlider.isEnabled = soundEnabled
        volSlider.isContinuous = true
        volSlider.setModAction { [weak self] sender in
            guard let sl = sender as? NSSlider else { return }
            let vol = Int(sl.doubleValue.rounded())
            self?.settings.soundVolume = vol
            volLabel.stringValue = "\(vol)%"
            if NSApp.currentEvent?.type == .leftMouseUp {
                self?.previewAlertSound()
            }
        }
        card.addSubview(volSlider)
        ModSettingsRowBuilder.addDivider(to: card, yPos: r10 + rowH, cardW: cardW)

        // Row 11: All Desktops / Spaces
        let r11 = r0 + rowH * 11
        card.addSubview(ModSettingsRowBuilder.makeLabel(L("像小猫一样显示在所有桌面", "Show on All Desktops (Spaces)", "Показывать на всех рабочих столах"), yPos: r11, width: 320))
        card.addSubview(ModSettingsRowBuilder.makeSwitch(settings.allSpaces, yPos: r11, rowH: rowH, cardW: cardW) { [weak self] on in
            self?.settings.allSpaces = on
            self?.applyPanelAppearanceAndSize()
        })

        doc.addSubview(card)
        y += cardH + 14
        return y
    }

    private func addStepperControls(to card: NSView, yPos: CGFloat, cardW: CGFloat,
                                    value: Int, minVal: Int, maxVal: Int, unit: String,
                                    onChange: @escaping (Int) -> Void) {
        let valLabel = NSTextField(labelWithString: "\(value) \(unit)")
        valLabel.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .semibold)
        valLabel.textColor = ModUITheme.ink
        valLabel.alignment = .right
        valLabel.frame = NSRect(x: cardW - 16 - 78, y: yPos + 11, width: 52, height: 18)
        card.addSubview(valLabel)

        let stepper = NSStepper(frame: NSRect(x: cardW - 16 - 20, y: yPos + 8, width: 19, height: 24))
        stepper.minValue = Double(minVal)
        stepper.maxValue = Double(maxVal)
        stepper.increment = 1
        stepper.integerValue = value
        stepper.valueWraps = false
        stepper.setModAction { sender in
            guard let st = sender as? NSStepper else { return }
            let nv = min(maxVal, max(minVal, st.integerValue))
            valLabel.stringValue = "\(nv) \(unit)"
            onChange(nv)
        }
        card.addSubview(stepper)
    }
}

// MARK: - Floating Capsule Panel & Custom Vector View

private final class PomodoroCapsulePanel: NSPanel {
    let capsuleView: PomodoroCapsuleView

    init(mod: PomodoroMod) {
        let size = PomodoroSettings.shared.capsuleStyle.size
        capsuleView = PomodoroCapsuleView(frame: NSRect(origin: .zero, size: size), mod: mod)
        super.init(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        isMovable = false
        hidesOnDeactivate = false
        becomesKeyOnlyIfNeeded = true
        acceptsMouseMovedEvents = true
        sharingType = .readOnly

        capsuleView.autoresizingMask = [.width, .height]
        contentView = capsuleView
    }
}

private final class PomodoroCapsuleView: NSView {
    private enum ButtonKind: Int {
        case playPause = 0
        case skip      = 1
        case reset     = 2
        case gear      = 3
    }

    private unowned let mod: PomodoroMod
    private var isHovered = false { didSet { needsDisplay = true } }
    private var hoveredButton: ButtonKind? = nil { didSet { needsDisplay = true } }
    private var trackingAreaRef: NSTrackingArea?

    // Drag tracking
    private var mouseDownScreenPt: CGPoint = .zero
    private var mouseDownWindowOrigin: CGPoint = .zero
    private var mouseDownButton: ButtonKind? = nil
    private var didDrag = false

    override var isFlipped: Bool { true }

    init(frame: NSRect, mod: PomodoroMod) {
        self.mod = mod
        super.init(frame: frame)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let t = trackingAreaRef { removeTrackingArea(t) }
        let t = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(t)
        trackingAreaRef = t
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }

    override func mouseEntered(with event: NSEvent) {
        isHovered = true
        updateHoveredButton(for: event)
    }

    override func mouseMoved(with event: NSEvent) {
        updateHoveredButton(for: event)
    }

    override func mouseExited(with event: NSEvent) {
        isHovered = false
        hoveredButton = nil
    }

    private func updateHoveredButton(for event: NSEvent) {
        let pt = convert(event.locationInWindow, from: nil)
        hoveredButton = buttonHit(at: pt)
    }

    private func actionButtonsLayout() -> [(ButtonKind, NSRect)] {
        let style = PomodoroSettings.shared.capsuleStyle
        let h = bounds.height
        switch style {
        case .miniChip:
            guard isHovered else { return [] }
            let btnSize: CGFloat = 18
            let y = (h - btnSize) * 0.5
            return [
                (.playPause, NSRect(x: 6, y: y, width: btnSize, height: btnSize)),
                (.gear,      NSRect(x: bounds.width - btnSize - 6, y: y, width: btnSize, height: btnSize))
            ]
        case .compactPill:
            guard isHovered else { return [] }
            let btnW: CGFloat = 19
            let btnH: CGFloat = 20
            let y = (h - btnH) * 0.5
            let gap: CGFloat = 2
            let rightEdge = bounds.width - 7
            let xGear  = rightEdge - btnW
            let xReset = xGear - gap - btnW
            let xSkip  = xReset - gap - btnW
            let xPlay  = xSkip - gap - btnW
            return [
                (.playPause, NSRect(x: xPlay,  y: y, width: btnW, height: btnH)),
                (.skip,      NSRect(x: xSkip,  y: y, width: btnW, height: btnH)),
                (.reset,     NSRect(x: xReset, y: y, width: btnW, height: btnH)),
                (.gear,      NSRect(x: xGear,  y: y, width: btnW, height: btnH))
            ]
        case .standardBar:
            let btnW: CGFloat = 20
            let btnH: CGFloat = 20
            let y = (h - btnH) * 0.5
            let gap: CGFloat = 2
            let rightEdge = bounds.width - 8
            let xGear  = rightEdge - btnW
            let xReset = xGear - gap - btnW
            let xSkip  = xReset - gap - btnW
            let xPlay  = xSkip - gap - btnW
            return [
                (.playPause, NSRect(x: xPlay,  y: y, width: btnW, height: btnH)),
                (.skip,      NSRect(x: xSkip,  y: y, width: btnW, height: btnH)),
                (.reset,     NSRect(x: xReset, y: y, width: btnW, height: btnH)),
                (.gear,      NSRect(x: xGear,  y: y, width: btnW, height: btnH))
            ]
        }
    }

    private func buttonHit(at pt: NSPoint) -> ButtonKind? {
        for (kind, rect) in actionButtonsLayout() {
            if rect.insetBy(dx: -1, dy: -2).contains(pt) { return kind }
        }
        return nil
    }

    override func mouseDown(with event: NSEvent) {
        guard let win = window else { return }
        let pt = convert(event.locationInWindow, from: nil)
        mouseDownButton = buttonHit(at: pt)
        mouseDownScreenPt = NSEvent.mouseLocation
        mouseDownWindowOrigin = win.frame.origin
        didDrag = false
    }

    override func mouseDragged(with event: NSEvent) {
        guard mouseDownButton == nil else { return }
        let cur = NSEvent.mouseLocation
        let dx = cur.x - mouseDownScreenPt.x
        let dy = cur.y - mouseDownScreenPt.y
        if !didDrag && hypot(dx, dy) < 3.5 { return }
        didDrag = true
        let newOrigin = CGPoint(x: mouseDownWindowOrigin.x + dx, y: mouseDownWindowOrigin.y + dy)
        mod.userDraggedPanel(to: newOrigin)
    }

    override func mouseUp(with event: NSEvent) {
        defer {
            mouseDownButton = nil
            didDrag = false
        }
        guard !didDrag else { return }
        let pt = convert(event.locationInWindow, from: nil)
        if let downBtn = mouseDownButton {
            if buttonHit(at: pt) == downBtn {
                triggerButton(downBtn)
            }
            return
        }
        // Clicking anywhere on the capsule body toggles Start/Pause
        mod.toggleStartPause()
    }

    override func rightMouseDown(with event: NSEvent) {
        let menu = mod.buildCapsuleContextMenu()
        NSMenu.popUpContextMenu(menu, with: event, for: self)
    }

    private func triggerButton(_ kind: ButtonKind) {
        switch kind {
        case .playPause: mod.toggleStartPause()
        case .skip:      mod.skipPhase()
        case .reset:     mod.reset()
        case .gear:      mod.toggleQuickPopover(from: self)
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        let style = PomodoroSettings.shared.capsuleStyle
        let dark = PomodoroSettings.shared.appearance.resolvesToDark(for: self)

        let bgColor: NSColor = dark
            ? NSColor(srgbRed: 0.10, green: 0.10, blue: 0.12, alpha: 0.88)
            : NSColor(srgbRed: 0.99, green: 0.99, blue: 0.99, alpha: 0.92)
        let strokeColor: NSColor = dark
            ? NSColor(white: 1.0, alpha: 0.16)
            : NSColor(white: 0.0, alpha: 0.12)
        let primaryText: NSColor = dark
            ? NSColor(white: 0.97, alpha: 1.0)
            : NSColor(white: 0.10, alpha: 1.0)
        let secondaryText: NSColor = dark
            ? NSColor(white: 0.65, alpha: 1.0)
            : NSColor(white: 0.45, alpha: 1.0)
        let hoverFill: NSColor = dark
            ? NSColor(white: 1.0, alpha: 0.15)
            : NSColor(white: 0.0, alpha: 0.08)

        let accentColor: NSColor = {
            switch mod.phase {
            case .focus:      return ModUITheme.tomato
            case .shortBreak: return ModUITheme.mint
            case .completed:  return NSColor(srgbRed: 0.96, green: 0.72, blue: 0.22, alpha: 1)
            case .idle:       return secondaryText.withAlphaComponent(0.75)
            }
        }()

        let rect = bounds.insetBy(dx: 0.75, dy: 0.75)
        let radius = rect.height * 0.5
        let capsulePath = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)

        bgColor.setFill()
        capsulePath.fill()

        // Thin clipped bottom progress track
        let progress = mod.progressFraction
        if progress > 0.002 {
            NSGraphicsContext.saveGraphicsState()
            capsulePath.addClip()
            let barH: CGFloat = 2.4
            let barRect = NSRect(x: rect.minX, y: rect.maxY - barH, width: rect.width * progress, height: barH)
            accentColor.withAlphaComponent(0.92).setFill()
            NSBezierPath(rect: barRect).fill()
            NSGraphicsContext.restoreGraphicsState()
        }

        strokeColor.setStroke()
        capsulePath.lineWidth = 1.0
        capsulePath.stroke()

        // Draw content based on style
        let timeStr = mod.formattedTime as NSString
        let timeFont = NSFont.monospacedDigitSystemFont(
            ofSize: style == .miniChip ? 12.5 : 13.5,
            weight: .semibold
        )
        let timeAttrs: [NSAttributedString.Key: Any] = [
            .font: timeFont,
            .foregroundColor: primaryText
        ]
        let timeSize = timeStr.size(withAttributes: timeAttrs)

        switch style {
        case .miniChip:
            if isHovered {
                timeStr.draw(
                    at: NSPoint(x: bounds.midX - timeSize.width * 0.5, y: bounds.midY - timeSize.height * 0.5 - 0.5),
                    withAttributes: timeAttrs
                )
            } else {
                let dotD: CGFloat = 7
                let totalW = dotD + 6 + timeSize.width
                let startX = bounds.midX - totalW * 0.5
                drawStatusDot(at: NSPoint(x: startX, y: bounds.midY - dotD * 0.5), diameter: dotD, color: accentColor)
                timeStr.draw(
                    at: NSPoint(x: startX + dotD + 6, y: bounds.midY - timeSize.height * 0.5 - 0.5),
                    withAttributes: timeAttrs
                )
            }

        case .compactPill:
            let dotD: CGFloat = 7.5
            let dotX: CGFloat = 11
            drawStatusDot(at: NSPoint(x: dotX, y: bounds.midY - dotD * 0.5), diameter: dotD, color: accentColor)
            let timeX = dotX + dotD + 7
            timeStr.draw(
                at: NSPoint(x: timeX, y: bounds.midY - timeSize.height * 0.5 - 0.5),
                withAttributes: timeAttrs
            )
            if !isHovered {
                let badge = (mod.phase == .completed ? "✓" : mod.cycleText) as NSString
                let badgeAttrs: [NSAttributedString.Key: Any] = [
                    .font: NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .medium),
                    .foregroundColor: secondaryText
                ]
                let bsz = badge.size(withAttributes: badgeAttrs)
                let pillRect = NSRect(
                    x: bounds.width - 10 - max(28, bsz.width + 10),
                    y: bounds.midY - 9,
                    width: max(28, bsz.width + 10),
                    height: 18
                )
                let pillBg = dark ? NSColor(white: 1.0, alpha: 0.08) : NSColor(white: 0.0, alpha: 0.05)
                pillBg.setFill()
                NSBezierPath(roundedRect: pillRect, xRadius: 9, yRadius: 9).fill()
                badge.draw(
                    at: NSPoint(x: pillRect.midX - bsz.width * 0.5, y: pillRect.midY - bsz.height * 0.5 - 0.5),
                    withAttributes: badgeAttrs
                )
            }

        case .standardBar:
            let dotD: CGFloat = 7.5
            let dotX: CGFloat = 11
            drawStatusDot(at: NSPoint(x: dotX, y: bounds.midY - dotD * 0.5), diameter: dotD, color: accentColor)
            let timeX = dotX + dotD + 7
            timeStr.draw(
                at: NSPoint(x: timeX, y: bounds.midY - timeSize.height * 0.5 - 0.5),
                withAttributes: timeAttrs
            )
            let badge = (mod.phase == .completed ? "✓" : mod.cycleText) as NSString
            let badgeAttrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.monospacedDigitSystemFont(ofSize: 10.5, weight: .medium),
                .foregroundColor: secondaryText
            ]
            let bsz = badge.size(withAttributes: badgeAttrs)
            badge.draw(
                at: NSPoint(x: timeX + timeSize.width + 6, y: bounds.midY - bsz.height * 0.5 - 0.5),
                withAttributes: badgeAttrs
            )
        }

        // Draw action buttons if visible
        for (kind, btnRect) in actionButtonsLayout() {
            if hoveredButton == kind {
                hoverFill.setFill()
                NSBezierPath(roundedRect: btnRect, xRadius: btnRect.height * 0.5, yRadius: btnRect.height * 0.5).fill()
            }
            drawIcon(kind, in: btnRect, color: hoveredButton == kind ? primaryText : secondaryText)
        }
    }

    private func drawStatusDot(at origin: NSPoint, diameter: CGFloat, color: NSColor) {
        let dotRect = NSRect(origin: origin, size: NSSize(width: diameter, height: diameter))
        if mod.isRunning {
            color.withAlphaComponent(0.28).setFill()
            NSBezierPath(ovalIn: dotRect.insetBy(dx: -2, dy: -2)).fill()
        }
        color.setFill()
        NSBezierPath(ovalIn: dotRect).fill()
    }

    private func drawIcon(_ kind: ButtonKind, in rect: NSRect, color: NSColor) {
        let cx = rect.midX
        let cy = rect.midY
        color.setFill()
        color.setStroke()

        switch kind {
        case .playPause:
            if mod.isRunning {
                NSBezierPath(roundedRect: NSRect(x: cx - 3.3, y: cy - 4.0, width: 2.3, height: 8.0), xRadius: 0.7, yRadius: 0.7).fill()
                NSBezierPath(roundedRect: NSRect(x: cx + 1.0, y: cy - 4.0, width: 2.3, height: 8.0), xRadius: 0.7, yRadius: 0.7).fill()
            } else {
                let p = NSBezierPath()
                p.move(to: NSPoint(x: cx - 2.6, y: cy - 4.2))
                p.line(to: NSPoint(x: cx + 4.2, y: cy))
                p.line(to: NSPoint(x: cx - 2.6, y: cy + 4.2))
                p.close()
                p.fill()
            }

        case .skip:
            let p = NSBezierPath()
            p.move(to: NSPoint(x: cx - 4.0, y: cy - 3.6))
            p.line(to: NSPoint(x: cx + 1.2, y: cy))
            p.line(to: NSPoint(x: cx - 4.0, y: cy + 3.6))
            p.close()
            p.fill()
            NSBezierPath(roundedRect: NSRect(x: cx + 2.0, y: cy - 3.6, width: 1.8, height: 7.2), xRadius: 0.5, yRadius: 0.5).fill()

        case .reset:
            let p = NSBezierPath()
            p.appendArc(withCenter: NSPoint(x: cx, y: cy), radius: 3.9, startAngle: 35, endAngle: 325, clockwise: false)
            p.lineWidth = 1.35
            p.lineCapStyle = .round
            p.stroke()
            let tip = NSBezierPath()
            tip.move(to: NSPoint(x: cx + 1.6, y: cy - 4.8))
            tip.line(to: NSPoint(x: cx + 4.6, y: cy - 2.5))
            tip.line(to: NSPoint(x: cx + 1.4, y: cy - 1.3))
            tip.close()
            tip.fill()

        case .gear:
            let outer = NSBezierPath()
            outer.appendArc(withCenter: NSPoint(x: cx, y: cy), radius: 3.3, startAngle: 0, endAngle: 360)
            outer.lineWidth = 1.4
            outer.stroke()
            for i in 0..<6 {
                let angle = CGFloat(i) * .pi / 3.0
                let x1 = cx + cos(angle) * 3.4
                let y1 = cy + sin(angle) * 3.4
                let x2 = cx + cos(angle) * 4.9
                let y2 = cy + sin(angle) * 4.9
                let tooth = NSBezierPath()
                tooth.move(to: NSPoint(x: x1, y: y1))
                tooth.line(to: NSPoint(x: x2, y: y2))
                tooth.lineWidth = 1.4
                tooth.lineCapStyle = .round
                tooth.stroke()
            }
        }
    }
}

// MARK: - Quick Settings Popover (opened from capsule gear icon)

private final class PomodoroQuickPopoverController: NSViewController {
    private unowned let mod: PomodoroMod
    private let onOpenFullSettings: () -> Void

    init(mod: PomodoroMod, onOpenFullSettings: @escaping () -> Void) {
        self.mod = mod
        self.onOpenFullSettings = onOpenFullSettings
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func loadView() {
        let root = ModFlippedView(frame: NSRect(x: 0, y: 0, width: 236, height: 210))
        self.view = root
        rebuild()
    }

    private func rebuild() {
        view.subviews.forEach { $0.removeFromSuperview() }
        let s = PomodoroSettings.shared
        let pad: CGFloat = 14
        let w = view.bounds.width

        let title = NSTextField(labelWithString: L("🍅 番茄钟快速设置", "🍅 Quick Timer Setup", "🍅 Быстрая настройка"))
        title.font = .systemFont(ofSize: 12.5, weight: .semibold)
        title.textColor = ModUITheme.ink
        title.frame = NSRect(x: pad, y: 12, width: w - pad * 2, height: 18)
        view.addSubview(title)

        // Focus presets
        var px = pad
        for preset in [15, 25, 45, 50] {
            let btn = ModPillButton(
                title: "\(preset)m",
                frame: NSRect(x: px, y: 36, width: 48, height: 22),
                fontSize: 11,
                selected: s.focusMinutes == preset
            ) { [weak self] in
                self?.mod.updateDurations(focusMinutes: preset)
                self?.rebuild()
            }
            view.addSubview(btn)
            px += 52
        }

        addRow(label: L("专注", "Focus", "Фокус"), value: s.focusMinutes, unit: L("分", "m", "м"),
               minVal: 1, maxVal: 180, y: 68) { [weak self] v in
            self?.mod.updateDurations(focusMinutes: v)
            self?.rebuild()
        }
        addRow(label: L("休息", "Break", "Перерыв"), value: s.breakMinutes, unit: L("分", "m", "м"),
               minVal: 1, maxVal: 60, y: 100) { [weak self] v in
            self?.mod.updateDurations(breakMinutes: v)
            self?.rebuild()
        }
        addRow(label: L("循环", "Cycles", "Циклы"), value: s.totalCycles, unit: L("轮", "×", "×"),
               minVal: 1, maxVal: 12, y: 132) { [weak self] v in
            self?.mod.updateDurations(totalCycles: v)
            self?.rebuild()
        }

        let div = NSView(frame: NSRect(x: pad, y: 166, width: w - pad * 2, height: 1))
        div.wantsLayer = true
        div.layer?.backgroundColor = ModUITheme.divider.cgColor
        view.addSubview(div)

        let moreBtn = ModPillButton(
            title: L("更多外观与选项…", "More Options…", "Все настройки…"),
            frame: NSRect(x: pad, y: 175, width: w - pad * 2, height: 24),
            fontSize: 11.5
        ) { [weak self] in
            self?.onOpenFullSettings()
        }
        view.addSubview(moreBtn)
    }

    private func addRow(label: String, value: Int, unit: String, minVal: Int, maxVal: Int, y: CGFloat, onChange: @escaping (Int) -> Void) {
        let pad: CGFloat = 14
        let w = view.bounds.width
        let lbl = NSTextField(labelWithString: label)
        lbl.font = .systemFont(ofSize: 12.5)
        lbl.textColor = ModUITheme.ink
        lbl.frame = NSRect(x: pad, y: y + 4, width: 80, height: 18)
        view.addSubview(lbl)

        let minus = ModPillButton(title: "−", frame: NSRect(x: w - pad - 96, y: y + 2, width: 24, height: 22), fontSize: 13) {
            let step = NSEvent.modifierFlags.contains(.shift) ? 5 : 1
            onChange(max(minVal, value - step))
        }
        view.addSubview(minus)

        let valLbl = NSTextField(labelWithString: "\(value)\(unit)")
        valLbl.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .semibold)
        valLbl.textColor = ModUITheme.ink
        valLbl.alignment = .center
        valLbl.frame = NSRect(x: w - pad - 70, y: y + 4, width: 44, height: 18)
        view.addSubview(valLbl)

        let plus = ModPillButton(title: "+", frame: NSRect(x: w - pad - 24, y: y + 2, width: 24, height: 22), fontSize: 13) {
            let step = NSEvent.modifierFlags.contains(.shift) ? 5 : 1
            onChange(min(maxVal, value + step))
        }
        view.addSubview(plus)
    }
}
