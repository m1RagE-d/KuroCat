import Foundation
import AppKit

// MARK: - Mod Appearance & Shared Helpers

enum ModAppearanceMode: Int, CaseIterable {
    case auto = 0
    case dark = 1
    case light = 2

    var localizedTitle: String {
        switch self {
        case .auto:  return L("跟随系统", "Auto (System)", "Как в системе")
        case .dark:  return L("深色极简", "Dark", "Тёмная")
        case .light: return L("浅色极简", "Light", "Светлая")
        }
    }

    var nsAppearance: NSAppearance? {
        switch self {
        case .auto:  return nil
        case .dark:  return NSAppearance(named: .darkAqua)
        case .light: return NSAppearance(named: .aqua)
        }
    }

    func resolvesToDark(for view: NSView?) -> Bool {
        switch self {
        case .dark:  return true
        case .light: return false
        case .auto:
            let match = (view?.effectiveAppearance ?? NSApp.effectiveAppearance)
                .bestMatch(from: [.darkAqua, .aqua])
            return match == .darkAqua
        }
    }
}

enum ModUITheme {
    private static func adaptive(light: NSColor, dark: NSColor) -> NSColor {
        NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
        }
    }

    static let cardBg = adaptive(
        light: NSColor.white,
        dark:  NSColor(srgbRed: 0.133, green: 0.133, blue: 0.149, alpha: 1)
    )
    static let surfaceMuted = adaptive(
        light: NSColor(srgbRed: 0.949, green: 0.949, blue: 0.961, alpha: 1),
        dark:  NSColor(srgbRed: 0.169, green: 0.169, blue: 0.184, alpha: 1)
    )
    static let surfaceHover = adaptive(
        light: NSColor(srgbRed: 0.918, green: 0.918, blue: 0.933, alpha: 1),
        dark:  NSColor(srgbRed: 0.212, green: 0.212, blue: 0.231, alpha: 1)
    )
    static let border = adaptive(
        light: NSColor(srgbRed: 0.902, green: 0.902, blue: 0.922, alpha: 1),
        dark:  NSColor(srgbRed: 0.212, green: 0.212, blue: 0.235, alpha: 1)
    )
    static let divider = adaptive(
        light: NSColor(srgbRed: 0.941, green: 0.941, blue: 0.953, alpha: 1),
        dark:  NSColor(srgbRed: 0.176, green: 0.176, blue: 0.196, alpha: 1)
    )
    static let ink = adaptive(
        light: NSColor(srgbRed: 0.075, green: 0.075, blue: 0.086, alpha: 1),
        dark:  NSColor(srgbRed: 0.961, green: 0.961, blue: 0.969, alpha: 1)
    )
    static let secondaryInk = adaptive(
        light: NSColor(srgbRed: 0.431, green: 0.431, blue: 0.451, alpha: 1),
        dark:  NSColor(srgbRed: 0.596, green: 0.596, blue: 0.624, alpha: 1)
    )
    static let accent = adaptive(
        light: NSColor(srgbRed: 0.094, green: 0.094, blue: 0.106, alpha: 1),
        dark:  NSColor(srgbRed: 0.941, green: 0.941, blue: 0.953, alpha: 1)
    )
    static let accentForeground = adaptive(
        light: NSColor.white,
        dark:  NSColor(srgbRed: 0.075, green: 0.075, blue: 0.086, alpha: 1)
    )
    static let switchOff = adaptive(
        light: NSColor(srgbRed: 0.855, green: 0.855, blue: 0.878, alpha: 1),
        dark:  NSColor(srgbRed: 0.267, green: 0.267, blue: 0.290, alpha: 1)
    )
    static let tomato = NSColor(srgbRed: 0.93, green: 0.36, blue: 0.32, alpha: 1)
    static let mint   = NSColor(srgbRed: 0.23, green: 0.76, blue: 0.47, alpha: 1)
}

final class ModFlippedView: NSView {
    override var isFlipped: Bool { true }
}

final class ModCardView: NSView {
    var cornerRadius: CGFloat = 10
    override var isFlipped: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        let rect = bounds.insetBy(dx: 0.5, dy: 0.5)
        let path = NSBezierPath(roundedRect: rect, xRadius: cornerRadius, yRadius: cornerRadius)
        ModUITheme.cardBg.setFill()
        path.fill()
        ModUITheme.border.setStroke()
        path.lineWidth = 1.0
        path.stroke()
    }
}

final class ModSwitchControl: NSControl {
    var isOn: Bool = false { didSet { needsDisplay = true } }
    var onChange: ((Bool) -> Void)?
    override var isEnabled: Bool { didSet { needsDisplay = true } }
    override var isFlipped: Bool { true }

    init(isOn: Bool, onChange: ((Bool) -> Void)? = nil) {
        self.isOn = isOn
        self.onChange = onChange
        super.init(frame: NSRect(x: 0, y: 0, width: 36, height: 20))
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func resetCursorRects() {
        if isEnabled { addCursorRect(bounds, cursor: .pointingHand) }
    }

    override func mouseDown(with event: NSEvent) {
        guard isEnabled else { return }
        isOn.toggle()
        onChange?(isOn)
    }

    override func draw(_ dirtyRect: NSRect) {
        let track = bounds.insetBy(dx: 0.5, dy: 0.5)
        let path = NSBezierPath(roundedRect: track, xRadius: track.height * 0.5, yRadius: track.height * 0.5)
        let trackColor = isOn ? ModUITheme.accent : ModUITheme.switchOff
        (isEnabled ? trackColor : trackColor.withAlphaComponent(0.45)).setFill()
        path.fill()

        let d: CGFloat = bounds.height - 4
        let knobX = isOn ? (bounds.width - d - 2) : 2
        let knob = NSBezierPath(ovalIn: NSRect(x: knobX, y: 2, width: d, height: d))
        let knobColor = isOn ? ModUITheme.accentForeground : NSColor.white
        knobColor.withAlphaComponent(isEnabled ? 0.98 : 0.72).setFill()
        knob.fill()
    }
}

final class ModPillButton: NSButton {
    var isSelectedPill: Bool = false { didSet { needsDisplay = true } }
    var fontSize: CGFloat = 11.5
    var onTap: (() -> Void)?
    private var hovered = false { didSet { needsDisplay = true } }
    private var trackingAreaRef: NSTrackingArea?

    init(title: String, frame: NSRect, fontSize: CGFloat = 11.5, selected: Bool = false, onTap: (() -> Void)? = nil) {
        self.fontSize = fontSize
        self.isSelectedPill = selected
        self.onTap = onTap
        super.init(frame: frame)
        self.title = title
        self.isBordered = false
        self.target = self
        self.action = #selector(handleClick)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    @objc private func handleClick() {
        onTap?()
    }

    override func resetCursorRects() {
        if isEnabled { addCursorRect(bounds, cursor: .pointingHand) }
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let t = trackingAreaRef { removeTrackingArea(t) }
        let t = NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeAlways], owner: self, userInfo: nil)
        addTrackingArea(t)
        trackingAreaRef = t
    }

    override func mouseEntered(with event: NSEvent) { hovered = true }
    override func mouseExited(with event: NSEvent) { hovered = false }

    override func draw(_ dirtyRect: NSRect) {
        let rect = bounds.insetBy(dx: 0.5, dy: 0.5)
        let path = NSBezierPath(roundedRect: rect, xRadius: 7, yRadius: 7)
        let bg: NSColor = isSelectedPill ? ModUITheme.accent : (hovered ? ModUITheme.surfaceHover : ModUITheme.surfaceMuted)
        let fg: NSColor = isSelectedPill ? ModUITheme.accentForeground : ModUITheme.ink
        bg.setFill()
        path.fill()
        if !isSelectedPill {
            ModUITheme.border.setStroke()
            path.lineWidth = 0.8
            path.stroke()
        }
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: fontSize, weight: isSelectedPill ? .semibold : .medium),
            .foregroundColor: isEnabled ? fg : fg.withAlphaComponent(0.45)
        ]
        let sz = (title as NSString).size(withAttributes: attrs)
        (title as NSString).draw(at: NSPoint(x: bounds.midX - sz.width * 0.5, y: bounds.midY - sz.height * 0.5 - 0.5), withAttributes: attrs)
    }
}

/// Action-closure adapter for AppKit controls (NSPopUpButton, NSSlider, NSStepper) in dynamically rebuilt Settings UI.
final class ModActionTarget: NSObject {
    private let handler: (AnyObject?) -> Void
    init(_ handler: @escaping (AnyObject?) -> Void) { self.handler = handler }
    @objc func invoke(_ sender: AnyObject?) { handler(sender) }
}

private var modActionTargetKey: UInt8 = 0

extension NSControl {
    func setModAction(_ handler: @escaping (AnyObject?) -> Void) {
        let box = ModActionTarget(handler)
        objc_setAssociatedObject(self, &modActionTargetKey, box, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        self.target = box
        self.action = #selector(ModActionTarget.invoke(_:))
    }
}

extension NSMenuItem {
    func setModAction(_ handler: @escaping () -> Void) {
        let box = ModActionTarget { _ in handler() }
        objc_setAssociatedObject(self, &modActionTargetKey, box, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        self.target = box
        self.action = #selector(ModActionTarget.invoke(_:))
    }
}

enum ModSettingsRowBuilder {
    static func addDivider(to card: NSView, yPos: CGFloat, cardW: CGFloat) {
        let div = NSView(frame: NSRect(x: 16, y: yPos, width: cardW - 32, height: 1))
        div.wantsLayer = true
        div.layer?.backgroundColor = ModUITheme.divider.cgColor
        card.addSubview(div)
    }

    static func makeSectionHeader(_ text: String, x: CGFloat, y: CGFloat, width: CGFloat) -> NSTextField {
        let lbl = NSTextField(labelWithString: text)
        lbl.font = .systemFont(ofSize: 11.5, weight: .semibold)
        lbl.textColor = ModUITheme.secondaryInk
        lbl.frame = NSRect(x: x + 4, y: y, width: width - 8, height: 16)
        return lbl
    }

    static func makeLabel(_ text: String, yPos: CGFloat, width: CGFloat = 250) -> NSTextField {
        let lbl = NSTextField(labelWithString: text)
        lbl.font = .systemFont(ofSize: 13, weight: .regular)
        lbl.textColor = ModUITheme.ink
        lbl.frame = NSRect(x: 16, y: yPos + 11, width: width, height: 19)
        return lbl
    }

    static func makeSwitch(_ on: Bool, yPos: CGFloat, rowH: CGFloat, cardW: CGFloat, onChange: @escaping (Bool) -> Void) -> ModSwitchControl {
        let sw = ModSwitchControl(isOn: on, onChange: onChange)
        sw.frame = NSRect(x: cardW - 16 - 36, y: yPos + (rowH - 20) * 0.5, width: 36, height: 20)
        return sw
    }
}

enum ModWindowBehavior {
    static func apply(to panel: NSPanel, allSpaces: Bool, fullScreenOverlay: Bool) {
        if fullScreenOverlay {
            panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.popUpMenuWindow)))
            panel.collectionBehavior = allSpaces
                ? [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
                : [.fullScreenAuxiliary, .stationary, .ignoresCycle]
        } else {
            panel.level = .floating
            panel.collectionBehavior = allSpaces
                ? [.canJoinAllSpaces, .stationary, .ignoresCycle]
                : [.stationary, .ignoresCycle]
        }
        panel.hidesOnDeactivate = false
    }

    /// Clamps a saved window frame onto a visible connected screen so widgets never disappear after unplugging a monitor.
    static func clampFrameToVisibleScreen(_ frame: NSRect) -> NSRect {
        let screens = NSScreen.screens
        guard !screens.isEmpty else { return frame }
        let targetScreen = screens.first(where: { $0.visibleFrame.intersects(frame) }) ?? NSScreen.main ?? screens[0]
        let vis = targetScreen.visibleFrame
        let w = min(frame.width, vis.width)
        let h = min(frame.height, vis.height)
        let x = min(max(frame.origin.x, vis.minX + 6), max(vis.minX + 6, vis.maxX - w - 6))
        let y = min(max(frame.origin.y, vis.minY + 6), max(vis.minY + 6, vis.maxY - h - 6))
        return NSRect(x: x, y: y, width: w, height: h)
    }
}

enum ModDataStore {
    static var directoryURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        let dir = base.appendingPathComponent("KuroCat/mods", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    static func fileURL(named name: String) -> URL {
        directoryURL.appendingPathComponent(name)
    }
}

/// Ensures standard Cmd+C/V/X/A/Z shortcuts work inside Mod text inputs even though KuroCat is an accessory app without a MainMenu.
enum ModEditMenuHelper {
    static func installIfNeeded() {
        guard NSApp.mainMenu == nil else { return }
        let mainMenu = NSMenu()

        let appItem = NSMenuItem()
        mainMenu.addItem(appItem)

        let editItem = NSMenuItem()
        let editMenu = NSMenu(title: "Edit")
        editMenu.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        editMenu.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = editMenu
        mainMenu.addItem(editItem)

        NSApp.mainMenu = mainMenu
    }
}

// MARK: - Mod Protocol & Host Registry

final class ModContext {
    weak var overlayWindow: OverlayWindow?
    let showCatToast: (String) -> Void
    let openModsSettings: () -> Void
    let refreshSettingsUI: () -> Void

    init(overlayWindow: OverlayWindow,
         showCatToast: @escaping (String) -> Void,
         openModsSettings: @escaping () -> Void,
         refreshSettingsUI: @escaping () -> Void) {
        self.overlayWindow = overlayWindow
        self.showCatToast = showCatToast
        self.openModsSettings = openModsSettings
        self.refreshSettingsUI = refreshSettingsUI
    }
}

protocol KuroMod: AnyObject {
    var modId: String { get }
    func attach(context: ModContext)
    func willTerminate()
    func appendMenuItems(to menu: NSMenu)
    func syncWindowBehavior(fullScreenOverlay: Bool, hiddenByFullscreen: Bool)
    func handleOverlayFrameChanged()
    func handleLanguageChanged()
    func buildSettingsSection(in doc: NSView, padX: CGFloat, cardW: CGFloat, startY: CGFloat, onRebuildSettings: @escaping () -> Void) -> CGFloat
}

final class ModRegistry {
    static let shared = ModRegistry()

    private let blockUpdateKey = "KuroCatMod.BlockAutoUpdateOverwrite"
    var blockAutoUpdateOverwrite: Bool {
        get {
            if UserDefaults.standard.object(forKey: blockUpdateKey) == nil { return true }
            return UserDefaults.standard.bool(forKey: blockUpdateKey)
        }
        set { UserDefaults.standard.set(newValue, forKey: blockUpdateKey) }
    }

    private var mods: [KuroMod] = []
    private var context: ModContext?
    private var windowObservers: [NSObjectProtocol] = []
    private var hiddenByFullscreen = false

    private init() {}

    func attach(overlayWindow: OverlayWindow,
                showCatToast: @escaping (String) -> Void,
                openModsSettings: @escaping () -> Void,
                refreshSettingsUI: @escaping () -> Void) {
        guard mods.isEmpty else { return }
        ModEditMenuHelper.installIfNeeded()

        let ctx = ModContext(
            overlayWindow: overlayWindow,
            showCatToast: showCatToast,
            openModsSettings: openModsSettings,
            refreshSettingsUI: refreshSettingsUI
        )
        context = ctx

        let registered: [KuroMod] = [
            PomodoroMod.shared,
            NotesMod.shared
        ]
        mods = registered
        for mod in mods {
            mod.attach(context: ctx)
            mod.syncWindowBehavior(fullScreenOverlay: CatSettings.shared.fullScreenOverlay, hiddenByFullscreen: hiddenByFullscreen)
        }

        let nc = NotificationCenter.default
        let moveObs = nc.addObserver(forName: NSWindow.didMoveNotification, object: overlayWindow, queue: .main) { [weak self] _ in
            self?.notifyOverlayFrameChanged()
        }
        let resizeObs = nc.addObserver(forName: NSWindow.didResizeNotification, object: overlayWindow, queue: .main) { [weak self] _ in
            self?.notifyOverlayFrameChanged()
        }
        let screenObs = nc.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            self?.notifyOverlayFrameChanged()
        }
        windowObservers = [moveObs, resizeObs, screenObs]
    }

    func willTerminate() {
        let nc = NotificationCenter.default
        windowObservers.forEach { nc.removeObserver($0) }
        windowObservers.removeAll()
        mods.forEach { $0.willTerminate() }
    }

    func appendMenuItems(to menu: NSMenu) {
        guard !mods.isEmpty else { return }
        menu.addItem(.separator())
        for mod in mods {
            mod.appendMenuItems(to: menu)
        }
    }

    func syncWindowBehavior(fullScreenOverlay: Bool = CatSettings.shared.fullScreenOverlay) {
        for mod in mods {
            mod.syncWindowBehavior(fullScreenOverlay: fullScreenOverlay, hiddenByFullscreen: hiddenByFullscreen)
        }
    }

    func setHiddenByFullscreen(_ hidden: Bool) {
        guard hidden != hiddenByFullscreen else { return }
        hiddenByFullscreen = hidden
        syncWindowBehavior()
    }

    func notifyOverlayFrameChanged() {
        for mod in mods {
            mod.handleOverlayFrameChanged()
        }
    }

    func notifyLanguageChanged() {
        for mod in mods {
            mod.handleLanguageChanged()
        }
    }

    /// Prevents official upstream auto-updater from overwriting this locally modded KuroCat.app.
    func handleModdedUpdateAttempt(openReleasePage: @escaping () -> Void) -> Bool {
        guard blockAutoUpdateOverwrite else { return false }
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = L(
            "当前为本地 Mod 版本",
            "Modded Build Detected",
            "Обнаружена модифицированная сборка"
        )
        alert.informativeText = L(
            "为防止官方自动更新覆盖 Timer / Notes 扩展，已阻止自动替换应用。\n\n如需同步上游新版并自动重装 Mod，请在仓库目录执行：\nbash scripts/update-and-install-mod.sh",
            "In-app replacement is blocked so your Timer / Notes mods won't be overwritten.\n\nTo sync upstream updates and reinstall your mods in one step, run:\nbash scripts/update-and-install-mod.sh",
            "Автозамена отключена, чтобы не потерять моды Timer / Notes.\n\nЧтобы обновить из upstream и переустановить моды одной командой, выполните:\nbash scripts/update-and-install-mod.sh"
        )
        alert.addButton(withTitle: L("打开 GitHub 发布页", "Open GitHub Releases", "Открыть GitHub Releases"))
        alert.addButton(withTitle: L("知道了", "OK", "Понятно"))
        if alert.runModal() == .alertFirstButtonReturn {
            openReleasePage()
        }
        return true
    }

    /// Populates the 4th tab ("扩展 / Mods") inside KuroCat's native SettingsWindowController.
    func buildSettingsTab(in doc: NSView, padX: CGFloat, cardW: CGFloat, startY: CGFloat, onRebuildSettings: @escaping () -> Void) -> CGFloat {
        var y = startY
        for mod in mods {
            y = mod.buildSettingsSection(in: doc, padX: padX, cardW: cardW, startY: y, onRebuildSettings: onRebuildSettings)
        }

        // Mod protection & data folder card
        doc.addSubview(ModSettingsRowBuilder.makeSectionHeader(
            L("MOD 维护", "MOD MAINTENANCE", "ОБСЛУЖИВАНИЕ МОДОВ"),
            x: padX, y: y, width: cardW
        ))
        y += 20

        let rowH: CGFloat = 41
        let cardH = rowH * 2 + 6
        let card = ModCardView(frame: NSRect(x: padX, y: y, width: cardW, height: cardH))

        card.addSubview(ModSettingsRowBuilder.makeLabel(
            L("阻止官方自动更新覆盖 Mod", "Protect Mods from Auto-Update Overwrite", "Защитить моды от перезаписи автообновлением"),
            yPos: 3, width: 340
        ))
        let protectSw = ModSettingsRowBuilder.makeSwitch(blockAutoUpdateOverwrite, yPos: 3, rowH: rowH, cardW: cardW) { [weak self] on in
            self?.blockAutoUpdateOverwrite = on
        }
        card.addSubview(protectSw)
        ModSettingsRowBuilder.addDivider(to: card, yPos: 3 + rowH, cardW: cardW)

        let r1 = 3 + rowH
        card.addSubview(ModSettingsRowBuilder.makeLabel(
            L("Mod 数据目录（便签与配置）", "Mod Data Folder (Notes & Config)", "Папка данных модов"),
            yPos: r1, width: 280
        ))
        let openDirBtn = ModPillButton(
            title: L("在访达中打开", "Reveal in Finder", "Открыть в Finder"),
            frame: NSRect(x: cardW - 16 - 116, y: r1 + 8, width: 116, height: 25),
            fontSize: 11.5
        ) {
            NSWorkspace.shared.open(ModDataStore.directoryURL)
        }
        card.addSubview(openDirBtn)

        doc.addSubview(card)
        y += cardH + 10
        return y
    }
}
