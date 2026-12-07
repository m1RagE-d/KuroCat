import Foundation
import AppKit

// MARK: - Notes & To-Do Data Model & Settings

enum NotesLayoutMode: Int, CaseIterable {
    case tabs  = 0  // Compact tabbed view (To-Do / Notes)
    case split = 1  // Stacked split view (To-Do top + Notes bottom)

    var localizedTitle: String {
        switch self {
        case .tabs:  return L("标签切换（最省占地）", "Tabs (Most Compact)", "Вкладки (компактно)")
        case .split: return L("上下分栏（同屏显示）", "Split View (Both Visible)", "Разделённый экран")
        }
    }
}

struct ModTodoItem: Codable, Equatable {
    let id: UUID
    var text: String
    var isDone: Bool
    var createdAt: Date

    init(id: UUID = UUID(), text: String, isDone: Bool = false, createdAt: Date = Date()) {
        self.id = id
        self.text = text
        self.isDone = isDone
        self.createdAt = createdAt
    }
}

struct ModNotesPayload: Codable {
    var todos: [ModTodoItem]
    var noteText: String
}

final class NotesSettings {
    static let shared = NotesSettings()
    private let d = UserDefaults.standard

    private enum Keys {
        static let isOpen     = "KuroCatMod.Notes.IsOpen"
        static let layoutMode = "KuroCatMod.Notes.LayoutMode"
        static let activeTab  = "KuroCatMod.Notes.ActiveTab"
        static let appearance = "KuroCatMod.Notes.Appearance"
        static let allSpaces  = "KuroCatMod.Notes.AllSpaces"
        static let opacity    = "KuroCatMod.Notes.Opacity"
        static let frameX     = "KuroCatMod.Notes.FrameX"
        static let frameY     = "KuroCatMod.Notes.FrameY"
        static let frameW     = "KuroCatMod.Notes.FrameW"
        static let frameH     = "KuroCatMod.Notes.FrameH"
    }

    var isOpen: Bool {
        get { d.bool(forKey: Keys.isOpen) }
        set { d.set(newValue, forKey: Keys.isOpen) }
    }

    var layoutMode: NotesLayoutMode {
        get { NotesLayoutMode(rawValue: d.integer(forKey: Keys.layoutMode)) ?? .tabs }
        set { d.set(newValue.rawValue, forKey: Keys.layoutMode) }
    }

    /// 0 = To-Do, 1 = Notes (used in .tabs mode)
    var activeTab: Int {
        get { min(1, max(0, d.integer(forKey: Keys.activeTab))) }
        set { d.set(min(1, max(0, newValue)), forKey: Keys.activeTab) }
    }

    var appearance: ModAppearanceMode {
        get { ModAppearanceMode(rawValue: d.integer(forKey: Keys.appearance)) ?? .auto }
        set { d.set(newValue.rawValue, forKey: Keys.appearance) }
    }

    var allSpaces: Bool {
        get {
            if d.object(forKey: Keys.allSpaces) == nil { return true }
            return d.bool(forKey: Keys.allSpaces)
        }
        set { d.set(newValue, forKey: Keys.allSpaces) }
    }

    var opacity: CGFloat {
        get {
            guard d.object(forKey: Keys.opacity) != nil else { return 0.95 }
            return CGFloat(min(1.0, max(0.72, d.double(forKey: Keys.opacity))))
        }
        set { d.set(Double(min(1.0, max(0.72, newValue))), forKey: Keys.opacity) }
    }

    var savedFrame: NSRect? {
        get {
            guard d.object(forKey: Keys.frameX) != nil,
                  d.object(forKey: Keys.frameY) != nil,
                  d.object(forKey: Keys.frameW) != nil,
                  d.object(forKey: Keys.frameH) != nil else { return nil }
            let w = max(204, min(480, d.double(forKey: Keys.frameW)))
            let h = max(172, min(640, d.double(forKey: Keys.frameH)))
            return NSRect(x: d.double(forKey: Keys.frameX), y: d.double(forKey: Keys.frameY), width: w, height: h)
        }
        set {
            if let r = newValue {
                d.set(Double(r.origin.x), forKey: Keys.frameX)
                d.set(Double(r.origin.y), forKey: Keys.frameY)
                d.set(Double(r.size.width), forKey: Keys.frameW)
                d.set(Double(r.size.height), forKey: Keys.frameH)
            } else {
                d.removeObject(forKey: Keys.frameX)
                d.removeObject(forKey: Keys.frameY)
                d.removeObject(forKey: Keys.frameW)
                d.removeObject(forKey: Keys.frameH)
            }
        }
    }
}

// MARK: - Notes & To-Do Mod Controller

final class NotesMod: NSObject, KuroMod, NSWindowDelegate {
    static let shared = NotesMod()
    let modId = "notes"

    private let settings = NotesSettings.shared
    private weak var context: ModContext?

    private(set) var todos: [ModTodoItem] = []
    private(set) var noteText: String = ""
    private var saveWorkItem: DispatchWorkItem?
    private let dataFileURL = ModDataStore.fileURL(named: "notes.json")

    private var panel: NotesFloatingPanel?
    private var hiddenByFullscreen = false
    private var fullScreenOverlay = false

    private override init() {
        super.init()
        loadData()
    }

    var pendingTodoCount: Int {
        todos.reduce(0) { $0 + ($1.isDone ? 0 : 1) }
    }

    var completedTodoCount: Int {
        todos.reduce(0) { $0 + ($1.isDone ? 1 : 0) }
    }

    // MARK: - KuroMod Lifecycle

    func attach(context: ModContext) {
        self.context = context
        if settings.isOpen {
            showPanel(activateForTyping: false)
        }
    }

    func willTerminate() {
        flushSaveImmediately()
        panel?.orderOut(nil)
        panel = nil
    }

    func appendMenuItems(to menu: NSMenu) {
        let countSuffix = pendingTodoCount > 0 ? " (\(pendingTodoCount))" : ""
        let title = "📝 " + L("便签 & 待办", "Notes & To-Do", "Заметки и задачи") + countSuffix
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
        panel.alphaValue = hiddenByFullscreen ? 0.0 : settings.opacity
        panel.ignoresMouseEvents = hiddenByFullscreen
        if settings.isOpen && !hiddenByFullscreen {
            panel.orderFrontRegardless()
        }
    }

    func handleOverlayFrameChanged() {
        guard let panel, settings.isOpen else { return }
        let clamped = ModWindowBehavior.clampFrameToVisibleScreen(panel.frame)
        if clamped != panel.frame {
            panel.setFrame(clamped, display: true)
            settings.savedFrame = clamped
        }
    }

    // MARK: - Open / Close (Persistent State)

    func setOpen(_ open: Bool, activateForTyping: Bool = true) {
        settings.isOpen = open
        if open {
            showPanel(activateForTyping: activateForTyping)
        } else {
            flushSaveImmediately()
            panel?.orderOut(nil)
        }
        context?.refreshSettingsUI()
    }

    func toggleOpen() {
        setOpen(!settings.isOpen)
    }

    func resetWindowPosition() {
        settings.savedFrame = nil
        if let panel {
            let def = defaultWindowFrame()
            panel.setFrame(def, display: true)
            settings.savedFrame = def
        }
    }

    func applyPanelAppearance() {
        guard let panel else { return }
        panel.appearance = settings.appearance.nsAppearance
        ModWindowBehavior.apply(to: panel, allSpaces: settings.allSpaces, fullScreenOverlay: fullScreenOverlay)
        panel.alphaValue = hiddenByFullscreen ? 0.0 : settings.opacity
        panel.rootView.applyThemeAndLayout()
    }

    private func defaultWindowFrame() -> NSRect {
        let size = NSSize(width: 242, height: 266)
        if let overlay = context?.overlayWindow {
            let phys = overlay.physicsFrameInScreen
            let candidate = NSRect(
                x: phys.minX - size.width - 14,
                y: phys.minY + 12,
                width: size.width,
                height: size.height
            )
            return ModWindowBehavior.clampFrameToVisibleScreen(candidate)
        }
        let vis = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        return NSRect(x: vis.maxX - size.width - 36, y: vis.minY + 340, width: size.width, height: size.height)
    }

    private func showPanel(activateForTyping: Bool) {
        if panel == nil {
            let initialFrame = settings.savedFrame.map(ModWindowBehavior.clampFrameToVisibleScreen) ?? defaultWindowFrame()
            let p = NotesFloatingPanel(contentRect: initialFrame, mod: self)
            p.delegate = self
            panel = p
        }
        guard let panel else { return }
        applyPanelAppearance()
        panel.ignoresMouseEvents = hiddenByFullscreen
        if !hiddenByFullscreen {
            if activateForTyping {
                NSApp.activate(ignoringOtherApps: true)
                panel.makeKeyAndOrderFront(nil)
            } else {
                panel.orderFrontRegardless()
            }
        }
    }

    func openSettings() {
        context?.openModsSettings()
    }

    func refreshSettingsUI() {
        context?.refreshSettingsUI()
    }

    // MARK: - NSWindowDelegate

    func windowDidMove(_ notification: Notification) {
        guard let panel, settings.isOpen else { return }
        settings.savedFrame = panel.frame
    }

    func windowDidResize(_ notification: Notification) {
        guard let panel, settings.isOpen else { return }
        settings.savedFrame = panel.frame
    }

    // MARK: - Data Mutations & Persistence

    func addTodo(_ rawText: String) {
        let trimmed = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        todos.insert(ModTodoItem(text: trimmed), at: 0)
        sortTodos()
        saveImmediately()
        panel?.rootView.reloadTodos()
    }

    func toggleTodo(id: UUID) {
        guard let idx = todos.firstIndex(where: { $0.id == id }) else { return }
        todos[idx].isDone.toggle()
        sortTodos()
        saveImmediately()
        panel?.rootView.reloadTodos()
    }

    func renameTodo(id: UUID, to rawText: String) {
        let trimmed = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let idx = todos.firstIndex(where: { $0.id == id }) else { return }
        if trimmed.isEmpty {
            todos.remove(at: idx)
        } else {
            todos[idx].text = trimmed
        }
        saveImmediately()
        panel?.rootView.reloadTodos()
    }

    func deleteTodo(id: UUID) {
        todos.removeAll { $0.id == id }
        saveImmediately()
        panel?.rootView.reloadTodos()
    }

    func clearCompletedTodos() {
        todos.removeAll { $0.isDone }
        saveImmediately()
        panel?.rootView.reloadTodos()
    }

    func updateNoteText(_ text: String) {
        guard text != noteText else { return }
        noteText = text
        scheduleDebouncedSave()
    }

    private func sortTodos() {
        // Keep active items at top, completed items grouped neatly below (preserving relative order within each group)
        let active = todos.filter { !$0.isDone }
        let done = todos.filter { $0.isDone }
        todos = active + done
    }

    private func loadData() {
        guard let data = try? Data(contentsOf: dataFileURL) else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let payload = try? decoder.decode(ModNotesPayload.self, from: data) {
            todos = payload.todos
            noteText = payload.noteText
            sortTodos()
        }
    }

    private func scheduleDebouncedSave() {
        saveWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.saveImmediately()
        }
        saveWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: work)
    }

    func flushSaveImmediately() {
        saveWorkItem?.cancel()
        saveWorkItem = nil
        saveImmediately()
    }

    private func saveImmediately() {
        let payload = ModNotesPayload(todos: todos, noteText: noteText)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(payload) else { return }
        try? data.write(to: dataFileURL, options: .atomic)
    }

    // MARK: - Settings Tab UI

    func buildSettingsSection(in doc: NSView, padX: CGFloat, cardW: CGFloat, startY: CGFloat, onRebuildSettings: @escaping () -> Void) -> CGFloat {
        var y = startY
        doc.addSubview(ModSettingsRowBuilder.makeSectionHeader(
            L("📝 极简便签 & 待办 (NOTES & TO-DO)", "📝 NOTES & TO-DO", "📝 ЗАМЕТКИ И ЗАДАЧИ"),
            x: padX, y: y, width: cardW
        ))
        y += 20

        let rowH: CGFloat = 41
        let rows = 6
        let cardH = CGFloat(rows) * rowH + 6
        let card = ModCardView(frame: NSRect(x: padX, y: y, width: cardW, height: cardH))

        // Row 0: Open / Close
        let r0: CGFloat = 3
        card.addSubview(ModSettingsRowBuilder.makeLabel(
            L("打开便签 & 待办窗口（点开常驻，关上隐藏）", "Open Notes & To-Do Window", "Открыть окно заметок и задач"),
            yPos: r0, width: 340
        ))
        card.addSubview(ModSettingsRowBuilder.makeSwitch(settings.isOpen, yPos: r0, rowH: rowH, cardW: cardW) { [weak self] on in
            self?.setOpen(on, activateForTyping: false)
        })
        ModSettingsRowBuilder.addDivider(to: card, yPos: r0 + rowH, cardW: cardW)

        // Row 1: Layout mode
        let r1 = r0 + rowH
        card.addSubview(ModSettingsRowBuilder.makeLabel(L("显示布局", "Layout Mode", "Макет"), yPos: r1, width: 150))
        let layoutPopup = NSPopUpButton(frame: NSRect(x: cardW - 16 - 230, y: r1 + 8, width: 230, height: 24), pullsDown: false)
        layoutPopup.addItems(withTitles: NotesLayoutMode.allCases.map { $0.localizedTitle })
        layoutPopup.selectItem(at: settings.layoutMode.rawValue)
        layoutPopup.setModAction { [weak self] sender in
            guard let p = sender as? NSPopUpButton, let mode = NotesLayoutMode(rawValue: p.indexOfSelectedItem) else { return }
            self?.settings.layoutMode = mode
            self?.panel?.rootView.applyThemeAndLayout()
        }
        card.addSubview(layoutPopup)
        ModSettingsRowBuilder.addDivider(to: card, yPos: r1 + rowH, cardW: cardW)

        // Row 2: Appearance
        let r2 = r0 + rowH * 2
        card.addSubview(ModSettingsRowBuilder.makeLabel(L("窗口主题", "Theme", "Тема"), yPos: r2, width: 150))
        let appPopup = NSPopUpButton(frame: NSRect(x: cardW - 16 - 230, y: r2 + 8, width: 230, height: 24), pullsDown: false)
        appPopup.addItems(withTitles: ModAppearanceMode.allCases.map { $0.localizedTitle })
        appPopup.selectItem(at: settings.appearance.rawValue)
        appPopup.setModAction { [weak self] sender in
            guard let p = sender as? NSPopUpButton, let mode = ModAppearanceMode(rawValue: p.indexOfSelectedItem) else { return }
            self?.settings.appearance = mode
            self?.applyPanelAppearance()
        }
        card.addSubview(appPopup)
        ModSettingsRowBuilder.addDivider(to: card, yPos: r2 + rowH, cardW: cardW)

        // Row 3: All Desktops / Spaces
        let r3 = r0 + rowH * 3
        card.addSubview(ModSettingsRowBuilder.makeLabel(
            L("像小猫一样显示在所有桌面", "Show on All Desktops (Spaces)", "Показывать на всех рабочих столах"),
            yPos: r3, width: 320
        ))
        card.addSubview(ModSettingsRowBuilder.makeSwitch(settings.allSpaces, yPos: r3, rowH: rowH, cardW: cardW) { [weak self] on in
            self?.settings.allSpaces = on
            self?.applyPanelAppearance()
        })
        ModSettingsRowBuilder.addDivider(to: card, yPos: r3 + rowH, cardW: cardW)

        // Row 4: Opacity slider
        let r4 = r0 + rowH * 4
        card.addSubview(ModSettingsRowBuilder.makeLabel(L("窗口不透明度", "Window Opacity", "Непрозрачность"), yPos: r4, width: 140))
        let pctLabel = NSTextField(labelWithString: "\(Int((settings.opacity * 100).rounded()))%")
        pctLabel.font = .monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        pctLabel.textColor = ModUITheme.secondaryInk
        pctLabel.alignment = .right
        pctLabel.frame = NSRect(x: cardW - 16 - 42, y: r4 + 12, width: 42, height: 17)
        card.addSubview(pctLabel)

        let slider = NSSlider(value: Double(settings.opacity), minValue: 0.72, maxValue: 1.0, target: nil, action: nil)
        slider.frame = NSRect(x: 170, y: r4 + 10, width: cardW - 170 - 66, height: 20)
        slider.setModAction { [weak self] sender in
            guard let sl = sender as? NSSlider else { return }
            let val = CGFloat(sl.doubleValue)
            self?.settings.opacity = val
            pctLabel.stringValue = "\(Int((val * 100).rounded()))%"
            self?.applyPanelAppearance()
        }
        card.addSubview(slider)
        ModSettingsRowBuilder.addDivider(to: card, yPos: r4 + rowH, cardW: cardW)

        // Row 5: Reset Position
        let r5 = r0 + rowH * 5
        card.addSubview(ModSettingsRowBuilder.makeLabel(L("重置窗口位置与大小", "Reset Window Position & Size", "Сбросить позицию и размер"), yPos: r5, width: 260))
        let resetBtn = ModPillButton(
            title: L("重置位置", "Reset", "Сбросить"),
            frame: NSRect(x: cardW - 16 - 92, y: r5 + 8, width: 92, height: 25),
            fontSize: 11.5
        ) { [weak self] in
            self?.resetWindowPosition()
        }
        card.addSubview(resetBtn)

        doc.addSubview(card)
        y += cardH + 14
        return y
    }
}

// MARK: - Floating Borderless Resizable Panel (Supports Full Typing + IME)

private final class NotesFloatingPanel: NSPanel {
    let rootView: NotesRootView

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    init(contentRect: NSRect, mod: NotesMod) {
        rootView = NotesRootView(frame: NSRect(origin: .zero, size: contentRect.size), mod: mod)
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless, .resizable],
            backing: .buffered,
            defer: false
        )
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        isMovable = false
        hidesOnDeactivate = false
        minSize = NSSize(width: 204, height: 172)
        maxSize = NSSize(width: 480, height: 640)
        sharingType = .readOnly

        rootView.autoresizingMask = [.width, .height]
        contentView = rootView
    }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .leftMouseDown {
            if !NSApp.isActive {
                NSApp.activate(ignoringOtherApps: true)
            }
            if !isKeyWindow {
                makeKeyAndOrderFront(nil)
            }
        }
        super.sendEvent(event)
    }
}

// MARK: - Notes Root View (Header + To-Do + Notes)

private final class NotesRootView: NSView, NSTextFieldDelegate, NSTextViewDelegate {
    private unowned let mod: NotesMod
    private let headerBar = NotesHeaderView()
    private let bodyContainer = ModFlippedView()

    // To-Do subviews
    private let todoContainer = ModFlippedView()
    private let addInputBox = NSView()
    private let addTextField = NSTextField()
    private let todoScroll = NSScrollView()
    private let todoListDoc = ModFlippedView()
    private let todoFooter = ModFlippedView()
    private let todoFooterLabel = NSTextField(labelWithString: "")
    private let clearDoneBtn = NotesIconTextButton()

    // Split divider
    private let splitDivider = NSView()

    // Notes subviews
    private let notesContainer = ModFlippedView()
    private let notesScroll = NSScrollView()
    private let notesTextView = NotesEditorTextView()
    private let notesPlaceholder = NSTextField(labelWithString: "")

    override var isFlipped: Bool { true }

    init(frame: NSRect, mod: NotesMod) {
        self.mod = mod
        super.init(frame: frame)
        wantsLayer = true
        layer?.cornerRadius = 12
        layer?.masksToBounds = true
        layer?.borderWidth = 1.0

        setupHeader()
        setupTodoArea()
        setupNotesArea()

        splitDivider.wantsLayer = true
        bodyContainer.addSubview(todoContainer)
        bodyContainer.addSubview(splitDivider)
        bodyContainer.addSubview(notesContainer)

        addSubview(headerBar)
        addSubview(bodyContainer)

        applyThemeAndLayout()
        reloadTodos()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func setupHeader() {
        headerBar.onSelectTab = { [weak self] tab in
            NotesSettings.shared.activeTab = tab
            self?.applyThemeAndLayout()
        }
        headerBar.onToggleLayout = { [weak self] in
            let next: NotesLayoutMode = (NotesSettings.shared.layoutMode == .tabs) ? .split : .tabs
            NotesSettings.shared.layoutMode = next
            self?.applyThemeAndLayout()
            self?.mod.refreshSettingsUI()
        }
        headerBar.onOpenSettings = { [weak self] in
            self?.mod.openSettings()
        }
        headerBar.onClose = { [weak self] in
            self?.mod.setOpen(false)
        }
    }

    private func setupTodoArea() {
        addInputBox.wantsLayer = true
        addInputBox.layer?.cornerRadius = 7
        addInputBox.layer?.borderWidth = 0.8

        addTextField.isBordered = false
        addTextField.drawsBackground = false
        addTextField.focusRingType = .none
        addTextField.font = .systemFont(ofSize: 12)
        addTextField.placeholderString = L("+ 添加待办，回车确认…", "+ Add task, press Return…", "+ Добавить задачу…")
        addTextField.delegate = self
        addInputBox.addSubview(addTextField)
        todoContainer.addSubview(addInputBox)

        todoScroll.hasVerticalScroller = true
        todoScroll.autohidesScrollers = true
        todoScroll.drawsBackground = false
        todoScroll.borderType = .noBorder
        todoScroll.documentView = todoListDoc
        todoContainer.addSubview(todoScroll)

        todoFooterLabel.font = .systemFont(ofSize: 10.5)
        clearDoneBtn.titleText = L("清除已完成", "Clear done", "Очистить")
        clearDoneBtn.onTap = { [weak self] in
            self?.mod.clearCompletedTodos()
        }
        todoFooter.addSubview(todoFooterLabel)
        todoFooter.addSubview(clearDoneBtn)
        todoContainer.addSubview(todoFooter)
    }

    private func setupNotesArea() {
        notesScroll.hasVerticalScroller = true
        notesScroll.autohidesScrollers = true
        notesScroll.drawsBackground = false
        notesScroll.borderType = .noBorder

        notesTextView.isRichText = false
        notesTextView.allowsUndo = true
        notesTextView.drawsBackground = false
        notesTextView.font = .systemFont(ofSize: 12.5)
        notesTextView.textContainerInset = NSSize(width: 8, height: 8)
        notesTextView.isAutomaticQuoteSubstitutionEnabled = false
        notesTextView.isAutomaticDashSubstitutionEnabled = false
        notesTextView.isAutomaticSpellingCorrectionEnabled = false
        notesTextView.isVerticallyResizable = true
        notesTextView.isHorizontallyResizable = false
        notesTextView.autoresizingMask = [.width]
        notesTextView.textContainer?.widthTracksTextView = true
        notesTextView.string = mod.noteText
        notesTextView.delegate = self

        notesScroll.documentView = notesTextView
        notesContainer.addSubview(notesScroll)

        notesPlaceholder.stringValue = L("随手记点什么…", "Jot down quick notes…", "Быстрые заметки…")
        notesPlaceholder.font = .systemFont(ofSize: 12.5)
        notesPlaceholder.isSelectable = false
        notesPlaceholder.isEditable = false
        notesContainer.addSubview(notesPlaceholder)
        updatePlaceholderVisibility()
    }

    override func layout() {
        super.layout()
        layoutSubviewsManual()
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        applyThemeAndLayout()
    }

    func applyThemeAndLayout() {
        let dark = NotesSettings.shared.appearance.resolvesToDark(for: self)
        let bg = dark
            ? NSColor(srgbRed: 0.11, green: 0.11, blue: 0.13, alpha: 0.96)
            : NSColor(srgbRed: 0.99, green: 0.99, blue: 0.985, alpha: 0.98)
        let border = dark
            ? NSColor(white: 1.0, alpha: 0.15)
            : NSColor(white: 0.0, alpha: 0.12)
        let inputBg = dark
            ? NSColor(white: 1.0, alpha: 0.06)
            : NSColor(white: 0.0, alpha: 0.04)
        let inputBorder = dark
            ? NSColor(white: 1.0, alpha: 0.12)
            : NSColor(white: 0.0, alpha: 0.10)
        let ink = dark
            ? NSColor(white: 0.95, alpha: 1.0)
            : NSColor(white: 0.11, alpha: 1.0)
        let subInk = dark
            ? NSColor(white: 0.56, alpha: 1.0)
            : NSColor(white: 0.46, alpha: 1.0)
        let divColor = dark
            ? NSColor(white: 1.0, alpha: 0.10)
            : NSColor(white: 0.0, alpha: 0.08)

        layer?.backgroundColor = bg.cgColor
        layer?.borderColor = border.cgColor

        addInputBox.layer?.backgroundColor = inputBg.cgColor
        addInputBox.layer?.borderColor = inputBorder.cgColor
        addTextField.textColor = ink
        todoFooterLabel.textColor = subInk
        clearDoneBtn.textColor = subInk
        clearDoneBtn.hoverColor = ink

        splitDivider.layer?.backgroundColor = divColor.cgColor

        notesTextView.textColor = ink
        notesTextView.insertionPointColor = ink
        notesPlaceholder.textColor = subInk.withAlphaComponent(0.75)

        headerBar.configure(
            dark: dark,
            layoutMode: NotesSettings.shared.layoutMode,
            activeTab: NotesSettings.shared.activeTab,
            pendingCount: mod.pendingTodoCount
        )

        layoutSubviewsManual()
        reloadTodos()
    }

    private func layoutSubviewsManual() {
        let w = bounds.width
        let h = bounds.height
        let headerH: CGFloat = 30
        headerBar.frame = NSRect(x: 0, y: 0, width: w, height: headerH)
        bodyContainer.frame = NSRect(x: 0, y: headerH, width: w, height: max(0, h - headerH))

        let bh = bodyContainer.bounds.height
        let mode = NotesSettings.shared.layoutMode

        switch mode {
        case .tabs:
            let showTodo = (NotesSettings.shared.activeTab == 0)
            todoContainer.isHidden = !showTodo
            splitDivider.isHidden = true
            notesContainer.isHidden = showTodo
            todoContainer.frame = NSRect(x: 0, y: 0, width: w, height: bh)
            notesContainer.frame = NSRect(x: 0, y: 0, width: w, height: bh)
        case .split:
            todoContainer.isHidden = false
            splitDivider.isHidden = false
            notesContainer.isHidden = false
            let todoH = floor(bh * 0.54)
            todoContainer.frame = NSRect(x: 0, y: 0, width: w, height: todoH)
            splitDivider.frame = NSRect(x: 10, y: todoH, width: max(0, w - 20), height: 1)
            notesContainer.frame = NSRect(x: 0, y: todoH + 1, width: w, height: max(0, bh - todoH - 1))
        }

        layoutTodoArea()
        layoutNotesArea()
    }

    private func layoutTodoArea() {
        let w = todoContainer.bounds.width
        let h = todoContainer.bounds.height
        let pad: CGFloat = 9
        let inputH: CGFloat = 26
        addInputBox.frame = NSRect(x: pad, y: 6, width: max(0, w - pad * 2), height: inputH)
        addTextField.frame = NSRect(x: 8, y: 5, width: max(0, addInputBox.bounds.width - 16), height: 17)

        let hasCompleted = mod.completedTodoCount > 0
        let footerH: CGFloat = hasCompleted ? 24 : 0
        todoFooter.isHidden = !hasCompleted
        if hasCompleted {
            todoFooter.frame = NSRect(x: 0, y: h - footerH, width: w, height: footerH)
            todoFooterLabel.stringValue = L(
                "已完成 \(mod.completedTodoCount) 项",
                "\(mod.completedTodoCount) completed",
                "Выполнено: \(mod.completedTodoCount)"
            )
            todoFooterLabel.frame = NSRect(x: 11, y: 4, width: max(0, w - 92), height: 15)
            clearDoneBtn.frame = NSRect(x: max(0, w - 78), y: 2, width: 70, height: 19)
        }

        let listY = addInputBox.frame.maxY + 6
        let listH = max(0, h - listY - footerH - 4)
        todoScroll.frame = NSRect(x: 0, y: listY, width: w, height: listH)
        layoutTodoRows()
    }

    private func layoutNotesArea() {
        let w = notesContainer.bounds.width
        let h = notesContainer.bounds.height
        notesScroll.frame = NSRect(x: 2, y: 2, width: max(0, w - 4), height: max(0, h - 4))
        let contentW = max(120, notesScroll.contentSize.width)
        let contentH = max(40, notesScroll.contentSize.height)
        notesTextView.minSize = NSSize(width: contentW, height: contentH)
        notesTextView.maxSize = NSSize(width: contentW, height: CGFloat.greatestFiniteMagnitude)
        notesTextView.frame = NSRect(x: 0, y: 0, width: contentW, height: max(contentH, notesTextView.frame.height))
        notesTextView.textContainer?.containerSize = NSSize(width: max(40, contentW - 16), height: CGFloat.greatestFiniteMagnitude)
        notesPlaceholder.frame = NSRect(x: 14, y: 10, width: max(0, w - 28), height: 18)
    }

    func reloadTodos() {
        let dark = NotesSettings.shared.appearance.resolvesToDark(for: self)
        todoListDoc.subviews.forEach { $0.removeFromSuperview() }

        let w = max(180, todoScroll.bounds.width)
        if mod.todos.isEmpty {
            let empty = NSTextField(labelWithString: L("暂无待办，在上方输入回车添加", "No tasks yet — type above & hit Return", "Задач пока нет"))
            empty.font = .systemFont(ofSize: 11.5)
            empty.textColor = dark ? NSColor(white: 0.48, alpha: 1) : NSColor(white: 0.56, alpha: 1)
            empty.alignment = .center
            empty.frame = NSRect(x: 12, y: 22, width: w - 24, height: 18)
            todoListDoc.addSubview(empty)
            todoListDoc.frame = NSRect(x: 0, y: 0, width: w, height: 52)
        } else {
            let rowH: CGFloat = 27
            var y: CGFloat = 2
            for item in mod.todos {
                let row = TodoRowView(
                    frame: NSRect(x: 6, y: y, width: w - 12, height: rowH),
                    item: item,
                    dark: dark,
                    onToggle: { [weak self] in self?.mod.toggleTodo(id: item.id) },
                    onRename: { [weak self] newText in self?.mod.renameTodo(id: item.id, to: newText) },
                    onDelete: { [weak self] in self?.mod.deleteTodo(id: item.id) }
                )
                todoListDoc.addSubview(row)
                y += rowH
            }
            todoListDoc.frame = NSRect(x: 0, y: 0, width: w, height: max(todoScroll.bounds.height, y + 6))
        }

        headerBar.configure(
            dark: dark,
            layoutMode: NotesSettings.shared.layoutMode,
            activeTab: NotesSettings.shared.activeTab,
            pendingCount: mod.pendingTodoCount
        )
        layoutTodoArea()
    }

    private func layoutTodoRows() {
        let w = max(180, todoScroll.bounds.width)
        var y: CGFloat = 2
        for sub in todoListDoc.subviews {
            if sub is TodoRowView {
                sub.frame = NSRect(x: 6, y: y, width: w - 12, height: 27)
                y += 27
            } else {
                sub.frame = NSRect(x: 12, y: 22, width: w - 24, height: 18)
            }
        }
        todoListDoc.frame = NSRect(x: 0, y: 0, width: w, height: max(todoScroll.bounds.height, max(52, y + 6)))
    }

    // MARK: - NSTextFieldDelegate (Add To-Do Input)

    func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        if control === addTextField, commandSelector == #selector(NSResponder.insertNewline(_:)) {
            let text = addTextField.stringValue
            addTextField.stringValue = ""
            mod.addTodo(text)
            return true
        }
        return false
    }

    // MARK: - NSTextViewDelegate (Quick Notes)

    func textDidChange(_ notification: Notification) {
        updatePlaceholderVisibility()
        mod.updateNoteText(notesTextView.string)
    }

    private func updatePlaceholderVisibility() {
        notesPlaceholder.isHidden = !notesTextView.string.isEmpty
    }
}

// MARK: - Header Bar (Draggable + Tab Toggle + Layout + Close)

private final class NotesHeaderView: NSView {
    var onSelectTab: ((Int) -> Void)?
    var onToggleLayout: (() -> Void)?
    var onOpenSettings: (() -> Void)?
    var onClose: (() -> Void)?

    private var dark = false
    private var layoutMode: NotesLayoutMode = .tabs
    private var activeTab = 0
    private var pendingCount = 0

    private var hoveredBtn: Int? = nil { didSet { needsDisplay = true } }
    private var trackingAreaRef: NSTrackingArea?
    private var dragStartMouse: CGPoint = .zero
    private var dragStartOrigin: CGPoint = .zero
    private var draggingWindow = false
    private var mouseDownHit: Int? = nil

    // Hit IDs: 0 = tab0, 1 = tab1, 10 = layout, 11 = gear, 12 = close
    override var isFlipped: Bool { true }

    func configure(dark: Bool, layoutMode: NotesLayoutMode, activeTab: Int, pendingCount: Int) {
        self.dark = dark
        self.layoutMode = layoutMode
        self.activeTab = activeTab
        self.pendingCount = pendingCount
        needsDisplay = true
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let t = trackingAreaRef { removeTrackingArea(t) }
        let t = NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways, .inVisibleRect], owner: self, userInfo: nil)
        addTrackingArea(t)
        trackingAreaRef = t
    }

    override func mouseMoved(with event: NSEvent) {
        let pt = convert(event.locationInWindow, from: nil)
        hoveredBtn = hitTestItem(at: pt)
    }

    override func mouseExited(with event: NSEvent) {
        hoveredBtn = nil
    }

    private func tabRects() -> (NSRect, NSRect) {
        let y: CGFloat = 5
        let h: CGFloat = 20
        let t0W: CGFloat = pendingCount > 0 ? 58 : 44
        let t1W: CGFloat = 44
        return (
            NSRect(x: 9, y: y, width: t0W, height: h),
            NSRect(x: 9 + t0W + 4, y: y, width: t1W, height: h)
        )
    }

    private func rightButtonRects() -> [(Int, NSRect)] {
        let sz: CGFloat = 20
        let y: CGFloat = 5
        let closeX = bounds.width - 7 - sz
        let gearX = closeX - 2 - sz
        let layoutX = gearX - 2 - sz
        return [
            (10, NSRect(x: layoutX, y: y, width: sz, height: sz)),
            (11, NSRect(x: gearX,   y: y, width: sz, height: sz)),
            (12, NSRect(x: closeX,  y: y, width: sz, height: sz))
        ]
    }

    private func hitTestItem(at pt: NSPoint) -> Int? {
        if layoutMode == .tabs {
            let (r0, r1) = tabRects()
            if r0.contains(pt) { return 0 }
            if r1.contains(pt) { return 1 }
        }
        for (id, r) in rightButtonRects() {
            if r.contains(pt) { return id }
        }
        return nil
    }

    override func mouseDown(with event: NSEvent) {
        guard let win = window else { return }
        let pt = convert(event.locationInWindow, from: nil)
        mouseDownHit = hitTestItem(at: pt)
        if mouseDownHit == nil {
            draggingWindow = true
            dragStartMouse = NSEvent.mouseLocation
            dragStartOrigin = win.frame.origin
        }
    }

    override func mouseDragged(with event: NSEvent) {
        guard draggingWindow, let win = window else { return }
        let cur = NSEvent.mouseLocation
        let next = CGPoint(
            x: dragStartOrigin.x + (cur.x - dragStartMouse.x),
            y: dragStartOrigin.y + (cur.y - dragStartMouse.y)
        )
        let clamped = ModWindowBehavior.clampFrameToVisibleScreen(NSRect(origin: next, size: win.frame.size))
        win.setFrameOrigin(clamped.origin)
    }

    override func mouseUp(with event: NSEvent) {
        defer {
            draggingWindow = false
            mouseDownHit = nil
        }
        guard !draggingWindow, let hit = mouseDownHit else { return }
        let pt = convert(event.locationInWindow, from: nil)
        guard hitTestItem(at: pt) == hit else { return }
        switch hit {
        case 0:  onSelectTab?(0)
        case 1:  onSelectTab?(1)
        case 10: onToggleLayout?()
        case 11: onOpenSettings?()
        case 12: onClose?()
        default: break
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        let ink = dark ? NSColor(white: 0.94, alpha: 1) : NSColor(white: 0.12, alpha: 1)
        let sub = dark ? NSColor(white: 0.56, alpha: 1) : NSColor(white: 0.48, alpha: 1)
        let pillBg = dark ? NSColor(white: 1.0, alpha: 0.14) : NSColor(white: 0.0, alpha: 0.08)
        let hoverBg = dark ? NSColor(white: 1.0, alpha: 0.10) : NSColor(white: 0.0, alpha: 0.06)
        let div = dark ? NSColor(white: 1.0, alpha: 0.08) : NSColor(white: 0.0, alpha: 0.07)

        // Subtle header divider
        div.setFill()
        NSBezierPath(rect: NSRect(x: 0, y: bounds.height - 1, width: bounds.width, height: 1)).fill()

        if layoutMode == .tabs {
            let (r0, r1) = tabRects()
            let todoTitle = pendingCount > 0
                ? L("待办 \(pendingCount)", "To-Do \(pendingCount)", "Дела \(pendingCount)")
                : L("待办", "To-Do", "Дела")
            let noteTitle = L("便签", "Notes", "Заметки")
            drawTab(title: todoTitle, rect: r0, selected: activeTab == 0, hovered: hoveredBtn == 0, ink: ink, sub: sub, pillBg: pillBg, hoverBg: hoverBg)
            drawTab(title: noteTitle, rect: r1, selected: activeTab == 1, hovered: hoveredBtn == 1, ink: ink, sub: sub, pillBg: pillBg, hoverBg: hoverBg)
        } else {
            let title = pendingCount > 0
                ? L("待办 (\(pendingCount)) · 便签", "To-Do (\(pendingCount)) · Notes", "Дела (\(pendingCount)) · Заметки")
                : L("待办 · 便签", "To-Do · Notes", "Дела · Заметки")
            let attrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 11.5, weight: .semibold),
                .foregroundColor: ink
            ]
            (title as NSString).draw(at: NSPoint(x: 11, y: 7), withAttributes: attrs)
        }

        for (id, r) in rightButtonRects() {
            if hoveredBtn == id {
                hoverBg.setFill()
                NSBezierPath(roundedRect: r, xRadius: 5, yRadius: 5).fill()
            }
            let c = (hoveredBtn == id) ? ink : sub
            c.setStroke()
            c.setFill()
            let cx = r.midX, cy = r.midY

            switch id {
            case 10: // Layout icon (split vs single card)
                let box = NSBezierPath(roundedRect: NSRect(x: cx - 5, y: cy - 4.5, width: 10, height: 9), xRadius: 1.5, yRadius: 1.5)
                box.lineWidth = 1.15
                box.stroke()
                let mid = NSBezierPath()
                if layoutMode == .tabs {
                    mid.move(to: NSPoint(x: cx - 4.5, y: cy))
                    mid.line(to: NSPoint(x: cx + 4.5, y: cy))
                } else {
                    mid.move(to: NSPoint(x: cx, y: cy - 4))
                    mid.line(to: NSPoint(x: cx, y: cy + 4))
                }
                mid.lineWidth = 1.0
                mid.stroke()

            case 11: // Gear icon
                let ring = NSBezierPath()
                ring.appendArc(withCenter: NSPoint(x: cx, y: cy), radius: 2.8, startAngle: 0, endAngle: 360)
                ring.lineWidth = 1.2
                ring.stroke()
                for i in 0..<6 {
                    let a = CGFloat(i) * .pi / 3.0
                    let t = NSBezierPath()
                    t.move(to: NSPoint(x: cx + cos(a) * 2.9, y: cy + sin(a) * 2.9))
                    t.line(to: NSPoint(x: cx + cos(a) * 4.3, y: cy + sin(a) * 4.3))
                    t.lineWidth = 1.2
                    t.lineCapStyle = .round
                    t.stroke()
                }

            case 12: // Close ×
                let p = NSBezierPath()
                p.move(to: NSPoint(x: cx - 3.6, y: cy - 3.6))
                p.line(to: NSPoint(x: cx + 3.6, y: cy + 3.6))
                p.move(to: NSPoint(x: cx + 3.6, y: cy - 3.6))
                p.line(to: NSPoint(x: cx - 3.6, y: cy + 3.6))
                p.lineWidth = 1.35
                p.lineCapStyle = .round
                p.stroke()
            default: break
            }
        }
    }

    private func drawTab(title: String, rect: NSRect, selected: Bool, hovered: Bool,
                         ink: NSColor, sub: NSColor, pillBg: NSColor, hoverBg: NSColor) {
        if selected {
            pillBg.setFill()
            NSBezierPath(roundedRect: rect, xRadius: 6, yRadius: 6).fill()
        } else if hovered {
            hoverBg.setFill()
            NSBezierPath(roundedRect: rect, xRadius: 6, yRadius: 6).fill()
        }
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 11.5, weight: selected ? .semibold : .regular),
            .foregroundColor: selected ? ink : sub
        ]
        let sz = (title as NSString).size(withAttributes: attrs)
        (title as NSString).draw(at: NSPoint(x: rect.midX - sz.width * 0.5, y: rect.midY - sz.height * 0.5 - 0.5), withAttributes: attrs)
    }
}

// MARK: - Single To-Do Row (Checkbox + Inline Editable Label + Hover Delete)

private final class TodoRowView: NSView, NSTextFieldDelegate {
    private let item: ModTodoItem
    private let dark: Bool
    private let onToggle: () -> Void
    private let onRename: (String) -> Void
    private let onDelete: () -> Void

    private var hovered = false { didSet { needsDisplay = true } }
    private var editingField: NSTextField?
    private var trackingAreaRef: NSTrackingArea?

    override var isFlipped: Bool { true }

    init(frame: NSRect, item: ModTodoItem, dark: Bool,
         onToggle: @escaping () -> Void,
         onRename: @escaping (String) -> Void,
         onDelete: @escaping () -> Void) {
        self.item = item
        self.dark = dark
        self.onToggle = onToggle
        self.onRename = onRename
        self.onDelete = onDelete
        super.init(frame: frame)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private var checkRect: NSRect { NSRect(x: 6, y: 6, width: 15, height: 15) }
    private var deleteRect: NSRect { NSRect(x: bounds.width - 22, y: 4.5, width: 18, height: 18) }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let t = trackingAreaRef { removeTrackingArea(t) }
        let t = NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self, userInfo: nil)
        addTrackingArea(t)
        trackingAreaRef = t
    }

    override func mouseEntered(with event: NSEvent) { hovered = true }
    override func mouseExited(with event: NSEvent) { hovered = false }

    override func mouseDown(with event: NSEvent) {
        let pt = convert(event.locationInWindow, from: nil)
        if checkRect.insetBy(dx: -4, dy: -4).contains(pt) {
            onToggle()
            return
        }
        if hovered && deleteRect.insetBy(dx: -2, dy: -2).contains(pt) {
            onDelete()
            return
        }
        if event.clickCount == 2 {
            beginInlineEdit()
        }
    }

    private func beginInlineEdit() {
        guard editingField == nil else { return }
        let tf = NSTextField(frame: NSRect(x: 26, y: 4, width: max(40, bounds.width - 48), height: 19))
        tf.stringValue = item.text
        tf.font = .systemFont(ofSize: 12)
        tf.isBordered = false
        tf.drawsBackground = true
        tf.backgroundColor = dark ? NSColor(white: 0.20, alpha: 1) : NSColor(white: 0.94, alpha: 1)
        tf.textColor = dark ? NSColor(white: 0.96, alpha: 1) : NSColor(white: 0.10, alpha: 1)
        tf.focusRingType = .none
        tf.delegate = self
        addSubview(tf)
        editingField = tf
        window?.makeFirstResponder(tf)
        tf.currentEditor()?.selectAll(nil)
        needsDisplay = true
    }

    func controlTextDidEndEditing(_ obj: Notification) {
        guard let tf = editingField else { return }
        let newText = tf.stringValue
        tf.removeFromSuperview()
        editingField = nil
        if newText != item.text {
            onRename(newText)
        } else {
            needsDisplay = true
        }
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        if commandSelector == #selector(NSResponder.cancelOperation(_:)) {
            editingField?.removeFromSuperview()
            editingField = nil
            needsDisplay = true
            return true
        }
        return false
    }

    override func draw(_ dirtyRect: NSRect) {
        if hovered {
            let bg = dark ? NSColor(white: 1.0, alpha: 0.06) : NSColor(white: 0.0, alpha: 0.04)
            bg.setFill()
            NSBezierPath(roundedRect: bounds, xRadius: 6, yRadius: 6).fill()
        }

        // Checkbox
        let cbPath = NSBezierPath(roundedRect: checkRect, xRadius: 4.5, yRadius: 4.5)
        if item.isDone {
            ModUITheme.mint.setFill()
            cbPath.fill()
            let check = NSBezierPath()
            check.move(to: NSPoint(x: checkRect.minX + 3.6, y: checkRect.midY + 0.3))
            check.line(to: NSPoint(x: checkRect.minX + 6.4, y: checkRect.maxY - 3.9))
            check.line(to: NSPoint(x: checkRect.maxX - 3.2, y: checkRect.minY + 4.1))
            NSColor.white.setStroke()
            check.lineWidth = 1.6
            check.lineCapStyle = .round
            check.lineJoinStyle = .round
            check.stroke()
        } else {
            let border = dark ? NSColor(white: 1.0, alpha: 0.34) : NSColor(white: 0.0, alpha: 0.28)
            border.setStroke()
            cbPath.lineWidth = 1.25
            cbPath.stroke()
        }

        // Item label
        if editingField == nil {
            let textColor: NSColor
            if item.isDone {
                textColor = dark ? NSColor(white: 0.46, alpha: 1) : NSColor(white: 0.56, alpha: 1)
            } else {
                textColor = dark ? NSColor(white: 0.94, alpha: 1) : NSColor(white: 0.12, alpha: 1)
            }
            let para = NSMutableParagraphStyle()
            para.lineBreakMode = .byTruncatingTail
            var attrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 12),
                .foregroundColor: textColor,
                .paragraphStyle: para
            ]
            if item.isDone {
                attrs[.strikethroughStyle] = NSUnderlineStyle.single.rawValue
            }
            let maxTextW = max(20, bounds.width - (hovered ? 52 : 34))
            (item.text as NSString).draw(in: NSRect(x: 27, y: 5.5, width: maxTextW, height: 17), withAttributes: attrs)
        }

        // Hover delete ×
        if hovered && editingField == nil {
            let delColor = dark ? NSColor(white: 0.60, alpha: 1) : NSColor(white: 0.45, alpha: 1)
            delColor.setStroke()
            let cx = deleteRect.midX, cy = deleteRect.midY
            let p = NSBezierPath()
            p.move(to: NSPoint(x: cx - 3.2, y: cy - 3.2))
            p.line(to: NSPoint(x: cx + 3.2, y: cy + 3.2))
            p.move(to: NSPoint(x: cx + 3.2, y: cy - 3.2))
            p.line(to: NSPoint(x: cx - 3.2, y: cy + 3.2))
            p.lineWidth = 1.3
            p.lineCapStyle = .round
            p.stroke()
        }
    }
}

private final class NotesIconTextButton: NSView {
    var titleText: String = "" { didSet { needsDisplay = true } }
    var textColor: NSColor = ModUITheme.secondaryInk { didSet { needsDisplay = true } }
    var hoverColor: NSColor = ModUITheme.ink { didSet { needsDisplay = true } }
    var onTap: (() -> Void)?
    private var hovered = false { didSet { needsDisplay = true } }
    private var trackingAreaRef: NSTrackingArea?

    override var isFlipped: Bool { true }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .pointingHand)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let t = trackingAreaRef { removeTrackingArea(t) }
        let t = NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self, userInfo: nil)
        addTrackingArea(t)
        trackingAreaRef = t
    }

    override func mouseEntered(with event: NSEvent) { hovered = true }
    override func mouseExited(with event: NSEvent) { hovered = false }
    override func mouseUp(with event: NSEvent) {
        if bounds.contains(convert(event.locationInWindow, from: nil)) {
            onTap?()
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 10.5, weight: hovered ? .medium : .regular),
            .foregroundColor: hovered ? hoverColor : textColor
        ]
        let sz = (titleText as NSString).size(withAttributes: attrs)
        (titleText as NSString).draw(at: NSPoint(x: bounds.width - sz.width - 4, y: bounds.midY - sz.height * 0.5), withAttributes: attrs)
    }
}

private final class NotesEditorTextView: NSTextView {
    override func mouseDown(with event: NSEvent) {
        // Ensure clicking into Notes activates the floating panel smoothly in accessory mode
        if !NSApp.isActive {
            NSApp.activate(ignoringOtherApps: true)
        }
        window?.makeKeyAndOrderFront(nil)
        super.mouseDown(with: event)
    }
}
