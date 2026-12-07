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

enum NotesChipAnchorMode: Int, CaseIterable {
    case dockBelowCat = 0
    case dockAboveCat = 1
    case freeFloat    = 2

    var localizedTitle: String {
        switch self {
        case .dockBelowCat: return L("吸附小猫下方", "Dock Below Cat", "Под котиком")
        case .dockAboveCat: return L("吸附小猫上方", "Dock Above Cat", "Над котиком")
        case .freeFloat:    return L("自由悬浮（记住位置）", "Free Float (Saved Position)", "Свободно на экране")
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

struct ModNotePage: Codable, Equatable {
    let id: UUID
    /// Empty string means auto-localized title ("便签 1" / "Note 1" / "Заметка 1").
    var title: String
    var content: String
    var updatedAt: Date

    init(id: UUID = UUID(), title: String = "", content: String = "", updatedAt: Date = Date()) {
        self.id = id
        self.title = title
        self.content = content
        self.updatedAt = updatedAt
    }
}

struct ModNotesPayload: Codable {
    var todos: [ModTodoItem]
    var notes: [ModNotePage]?
    var activeNoteId: UUID?
    /// Legacy single-note field kept optional for seamless migration from older notes.json files.
    var noteText: String?
}

final class NotesSettings {
    static let shared = NotesSettings()
    private let d = UserDefaults.standard

    private enum Keys {
        static let isOpen         = "KuroCatMod.Notes.IsOpen"
        static let showChip       = "KuroCatMod.Notes.ShowChip"
        static let chipAnchorMode = "KuroCatMod.Notes.ChipAnchorMode"
        static let chipPosX       = "KuroCatMod.Notes.ChipPosX"
        static let chipPosY       = "KuroCatMod.Notes.ChipPosY"
        static let layoutMode     = "KuroCatMod.Notes.LayoutMode"
        static let activeTab      = "KuroCatMod.Notes.ActiveTab"
        static let appearance     = "KuroCatMod.Notes.Appearance"
        static let allSpaces      = "KuroCatMod.Notes.AllSpaces"
        static let opacity        = "KuroCatMod.Notes.Opacity"
        static let frameX         = "KuroCatMod.Notes.FrameX"
        static let frameY         = "KuroCatMod.Notes.FrameY"
        static let frameW         = "KuroCatMod.Notes.FrameW"
        static let frameH         = "KuroCatMod.Notes.FrameH"
    }

    var isOpen: Bool {
        get { d.bool(forKey: Keys.isOpen) }
        set { d.set(newValue, forKey: Keys.isOpen) }
    }

    var showChip: Bool {
        get { d.bool(forKey: Keys.showChip) }
        set { d.set(newValue, forKey: Keys.showChip) }
    }

    var chipAnchorMode: NotesChipAnchorMode {
        get { NotesChipAnchorMode(rawValue: d.integer(forKey: Keys.chipAnchorMode)) ?? .dockBelowCat }
        set { d.set(newValue.rawValue, forKey: Keys.chipAnchorMode) }
    }

    var savedChipOrigin: CGPoint? {
        get {
            guard d.object(forKey: Keys.chipPosX) != nil, d.object(forKey: Keys.chipPosY) != nil else { return nil }
            return CGPoint(x: d.double(forKey: Keys.chipPosX), y: d.double(forKey: Keys.chipPosY))
        }
        set {
            if let pt = newValue {
                d.set(Double(pt.x), forKey: Keys.chipPosX)
                d.set(Double(pt.y), forKey: Keys.chipPosY)
            } else {
                d.removeObject(forKey: Keys.chipPosX)
                d.removeObject(forKey: Keys.chipPosY)
            }
        }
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
            let w = max(214, min(520, d.double(forKey: Keys.frameW)))
            let h = max(184, min(660, d.double(forKey: Keys.frameH)))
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
    private(set) var notes: [ModNotePage] = []
    private(set) var activeNoteId: UUID = UUID()
    private var saveWorkItem: DispatchWorkItem?
    private let dataFileURL = ModDataStore.fileURL(named: "notes.json")

    private var panel: NotesFloatingPanel?
    private var chipPanel: NotesChipPanel?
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

    var activeNoteIndex: Int {
        notes.firstIndex(where: { $0.id == activeNoteId }) ?? 0
    }

    var activeNoteContent: String {
        guard !notes.isEmpty else { return "" }
        return notes[activeNoteIndex].content
    }

    func displayTitle(for index: Int) -> String {
        guard index >= 0 && index < notes.count else { return "" }
        let custom = notes[index].title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !custom.isEmpty { return custom }
        return L("便签 \(index + 1)", "Note \(index + 1)", "Заметка \(index + 1)")
    }

    // MARK: - KuroMod Lifecycle

    func attach(context: ModContext) {
        self.context = context
        if settings.showChip {
            showChipPanel()
        }
        if settings.isOpen {
            showPanel(activateForTyping: false)
        }
    }

    func willTerminate() {
        flushSaveImmediately()
        panel?.orderOut(nil)
        panel = nil
        chipPanel?.orderOut(nil)
        chipPanel = nil
    }

    func appendMenuItems(to menu: NSMenu) {
        let countSuffix = pendingTodoCount > 0 ? " (\(pendingTodoCount))" : ""
        let title = "📝 " + L("便签 & 待办", "Notes & To-Do", "Заметки и задачи") + countSuffix
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.state = (settings.isOpen || settings.showChip) ? .on : .off
        item.setModAction { [weak self] in
            guard let self else { return }
            if !self.settings.showChip && !self.settings.isOpen {
                // First activation: show both the desktop quick-toggle chip and expand the window
                self.setChipVisible(true)
                self.setOpen(true, activateForTyping: true)
            } else {
                self.toggleOpen()
            }
        }
        menu.addItem(item)
    }

    func syncWindowBehavior(fullScreenOverlay: Bool, hiddenByFullscreen: Bool) {
        self.fullScreenOverlay = fullScreenOverlay
        self.hiddenByFullscreen = hiddenByFullscreen

        if let chipPanel {
            ModWindowBehavior.apply(to: chipPanel, allSpaces: settings.allSpaces, fullScreenOverlay: fullScreenOverlay)
            chipPanel.alphaValue = hiddenByFullscreen ? 0.0 : 1.0
            chipPanel.ignoresMouseEvents = hiddenByFullscreen
            if settings.showChip && !hiddenByFullscreen {
                chipPanel.orderFrontRegardless()
            }
        }

        if let panel {
            ModWindowBehavior.apply(to: panel, allSpaces: settings.allSpaces, fullScreenOverlay: fullScreenOverlay)
            panel.alphaValue = hiddenByFullscreen ? 0.0 : settings.opacity
            panel.ignoresMouseEvents = hiddenByFullscreen
            if settings.isOpen && !hiddenByFullscreen {
                panel.orderFrontRegardless()
            }
        }
    }

    func handleOverlayFrameChanged() {
        repositionChipPanel()
        if let panel, settings.isOpen {
            let clamped = ModWindowBehavior.clampFrameToVisibleScreen(panel.frame)
            if clamped != panel.frame {
                panel.setFrame(clamped, display: true)
                settings.savedFrame = clamped
            }
        }
    }

    func handleLanguageChanged() {
        panel?.rootView.refreshLocalizedStrings()
        panel?.rootView.applyThemeAndLayout()
        updateChipGeometryAndDisplay()
    }

    // MARK: - Desktop Quick-Toggle Chip

    func setChipVisible(_ visible: Bool) {
        settings.showChip = visible
        if visible {
            showChipPanel()
        } else {
            chipPanel?.orderOut(nil)
        }
        context?.refreshSettingsUI()
    }

    private func desiredChipSize() -> NSSize {
        let label = L("便签", "Notes", "Заметки")
        let labelAttrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 12, weight: .medium)]
        let labelW = ceil((label as NSString).size(withAttributes: labelAttrs).width)
        let badgeExtra: CGFloat = pendingTodoCount > 0 ? 22 : 0
        // Left icon + spacing + label + optional badge + chevron + right padding
        let width = max(78, 10 + 13 + 6 + labelW + badgeExtra + 16 + 8)
        return NSSize(width: width, height: 26)
    }

    private func showChipPanel() {
        if chipPanel == nil {
            chipPanel = NotesChipPanel(mod: self)
        }
        guard let chipPanel else { return }
        chipPanel.appearance = settings.appearance.nsAppearance
        ModWindowBehavior.apply(to: chipPanel, allSpaces: settings.allSpaces, fullScreenOverlay: fullScreenOverlay)
        chipPanel.alphaValue = hiddenByFullscreen ? 0.0 : 1.0
        chipPanel.ignoresMouseEvents = hiddenByFullscreen
        updateChipGeometryAndDisplay()
        chipPanel.orderFrontRegardless()
    }

    func updateChipGeometryAndDisplay() {
        guard let chipPanel else { return }
        let target = desiredChipSize()
        if chipPanel.frame.size != target {
            let old = chipPanel.frame
            let nextOrigin = CGPoint(x: old.midX - target.width * 0.5, y: old.origin.y)
            chipPanel.setFrame(ModWindowBehavior.clampFrameToVisibleScreen(NSRect(origin: nextOrigin, size: target)), display: true)
        }
        repositionChipPanel()
        chipPanel.chipView.needsDisplay = true
    }

    func repositionChipPanel() {
        guard let chipPanel, settings.showChip else { return }
        let size = desiredChipSize()

        switch settings.chipAnchorMode {
        case .dockBelowCat, .dockAboveCat:
            if let overlay = context?.overlayWindow {
                let phys = overlay.physicsFrameInScreen
                let scale = max(0.35, phys.width / CatPhysics.canvasSize.width)
                let origin: CGPoint
                if settings.chipAnchorMode == .dockBelowCat {
                    origin = CGPoint(x: phys.midX - size.width * 0.5, y: phys.minY - size.height - 4.0)
                } else {
                    // If Pomodoro is already docked above the cat, sit neatly beside it without overlapping
                    if let pomoFrame = PomodoroMod.shared.activeDockedAboveFrame {
                        origin = CGPoint(x: pomoFrame.maxX + 8.0, y: pomoFrame.midY - size.height * 0.5)
                    } else {
                        origin = CGPoint(x: phys.midX - size.width * 0.5, y: phys.maxY - 22.0 * scale)
                    }
                }
                let clamped = ModWindowBehavior.clampFrameToVisibleScreen(NSRect(origin: origin, size: size))
                chipPanel.setFrame(clamped, display: true)
                return
            }
            fallthrough
        case .freeFloat:
            let origin: CGPoint
            if let saved = settings.savedChipOrigin {
                origin = saved
            } else if let overlay = context?.overlayWindow {
                let phys = overlay.physicsFrameInScreen
                origin = CGPoint(x: phys.midX - size.width * 0.5, y: phys.minY - size.height - 6.0)
            } else {
                let vis = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
                origin = CGPoint(x: vis.maxX - size.width - 40, y: vis.minY + 300)
            }
            let clamped = ModWindowBehavior.clampFrameToVisibleScreen(NSRect(origin: origin, size: size))
            chipPanel.setFrame(clamped, display: true)
        }
    }

    fileprivate func userDraggedChip(to origin: CGPoint) {
        let clamped = ModWindowBehavior.clampFrameToVisibleScreen(NSRect(origin: origin, size: desiredChipSize()))
        chipPanel?.setFrameOrigin(clamped.origin)
        settings.savedChipOrigin = clamped.origin
        if settings.chipAnchorMode != .freeFloat {
            settings.chipAnchorMode = .freeFloat
            context?.refreshSettingsUI()
        }
    }

    func buildChipContextMenu() -> NSMenu {
        let menu = NSMenu()
        let toggleTitle = settings.isOpen
            ? L("收起便签窗口", "Collapse Notes Window", "Свернуть заметки")
            : L("展开便签窗口", "Expand Notes Window", "Открыть заметки")
        let toggleItem = NSMenuItem(title: toggleTitle, action: nil, keyEquivalent: "")
        toggleItem.setModAction { [weak self] in self?.toggleOpen() }
        menu.addItem(toggleItem)

        menu.addItem(.separator())

        let layoutMenu = NSMenu()
        for mode in NotesLayoutMode.allCases {
            let it = NSMenuItem(title: mode.localizedTitle, action: nil, keyEquivalent: "")
            it.state = settings.layoutMode == mode ? .on : .off
            it.setModAction { [weak self] in
                self?.settings.layoutMode = mode
                self?.panel?.rootView.applyThemeAndLayout()
                self?.context?.refreshSettingsUI()
            }
            layoutMenu.addItem(it)
        }
        let layoutParent = NSMenuItem(title: L("显示布局", "Layout", "Макет"), action: nil, keyEquivalent: "")
        layoutParent.submenu = layoutMenu
        menu.addItem(layoutParent)

        let anchorMenu = NSMenu()
        for anchor in NotesChipAnchorMode.allCases {
            let it = NSMenuItem(title: anchor.localizedTitle, action: nil, keyEquivalent: "")
            it.state = settings.chipAnchorMode == anchor ? .on : .off
            it.setModAction { [weak self] in
                self?.settings.chipAnchorMode = anchor
                self?.repositionChipPanel()
                self?.context?.refreshSettingsUI()
            }
            anchorMenu.addItem(it)
        }
        let anchorParent = NSMenuItem(title: L("快捷胶囊位置", "Chip Position", "Позиция кнопки"), action: nil, keyEquivalent: "")
        anchorParent.submenu = anchorMenu
        menu.addItem(anchorParent)

        let themeMenu = NSMenu()
        for mode in ModAppearanceMode.allCases {
            let it = NSMenuItem(title: mode.localizedTitle, action: nil, keyEquivalent: "")
            it.state = settings.appearance == mode ? .on : .off
            it.setModAction { [weak self] in
                self?.settings.appearance = mode
                self?.applyPanelAppearance()
                self?.context?.refreshSettingsUI()
            }
            themeMenu.addItem(it)
        }
        let themeParent = NSMenuItem(title: L("外观主题", "Theme", "Тема"), action: nil, keyEquivalent: "")
        themeParent.submenu = themeMenu
        menu.addItem(themeParent)

        menu.addItem(.separator())

        let settingsItem = NSMenuItem(title: L("⚙️ 打开扩展设置…", "⚙️ Mod Settings…", "⚙️ Настройки модов…"), action: nil, keyEquivalent: "")
        settingsItem.setModAction { [weak self] in self?.openSettings() }
        menu.addItem(settingsItem)

        let hideChipItem = NSMenuItem(title: L("隐藏桌面快捷胶囊", "Hide Quick Chip", "Скрыть кнопку"), action: nil, keyEquivalent: "")
        hideChipItem.setModAction { [weak self] in self?.setChipVisible(false) }
        menu.addItem(hideChipItem)

        return menu
    }

    // MARK: - Notes Window Open / Close (Persistent State)

    func setOpen(_ open: Bool, activateForTyping: Bool = true) {
        settings.isOpen = open
        if open {
            showPanel(activateForTyping: activateForTyping)
        } else {
            flushSaveImmediately()
            panel?.orderOut(nil)
        }
        chipPanel?.chipView.needsDisplay = true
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
        if let chipPanel {
            chipPanel.appearance = settings.appearance.nsAppearance
            ModWindowBehavior.apply(to: chipPanel, allSpaces: settings.allSpaces, fullScreenOverlay: fullScreenOverlay)
            chipPanel.chipView.needsDisplay = true
        }
        if let panel {
            panel.appearance = settings.appearance.nsAppearance
            ModWindowBehavior.apply(to: panel, allSpaces: settings.allSpaces, fullScreenOverlay: fullScreenOverlay)
            panel.alphaValue = hiddenByFullscreen ? 0.0 : settings.opacity
            panel.rootView.applyThemeAndLayout()
        }
    }

    private func defaultWindowFrame() -> NSRect {
        let size = NSSize(width: 248, height: 274)
        if let chip = chipPanel, settings.showChip {
            let cf = chip.frame
            let candidate = NSRect(
                x: cf.midX - size.width * 0.5,
                y: cf.maxY + 8,
                width: size.width,
                height: size.height
            )
            return ModWindowBehavior.clampFrameToVisibleScreen(candidate)
        }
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

    // MARK: - To-Do Mutations

    func addTodo(_ rawText: String) {
        let trimmed = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        todos.insert(ModTodoItem(text: trimmed), at: 0)
        sortTodos()
        saveImmediately()
        panel?.rootView.reloadTodos()
        updateChipGeometryAndDisplay()
    }

    func toggleTodo(id: UUID) {
        guard let idx = todos.firstIndex(where: { $0.id == id }) else { return }
        todos[idx].isDone.toggle()
        sortTodos()
        saveImmediately()
        panel?.rootView.reloadTodos()
        updateChipGeometryAndDisplay()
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
        updateChipGeometryAndDisplay()
    }

    func deleteTodo(id: UUID) {
        todos.removeAll { $0.id == id }
        saveImmediately()
        panel?.rootView.reloadTodos()
        updateChipGeometryAndDisplay()
    }

    func clearCompletedTodos() {
        todos.removeAll { $0.isDone }
        saveImmediately()
        panel?.rootView.reloadTodos()
        updateChipGeometryAndDisplay()
    }

    // MARK: - Multi-Note Page Mutations

    func selectNote(id: UUID) {
        guard notes.contains(where: { $0.id == id }) else { return }
        guard activeNoteId != id else { return }
        activeNoteId = id
        saveImmediately()
        panel?.rootView.reloadNotesPages(focusEditor: false)
    }

    func addNotePage() {
        let page = ModNotePage()
        notes.append(page)
        activeNoteId = page.id
        saveImmediately()
        panel?.rootView.reloadNotesPages(focusEditor: true)
    }

    func renameNotePage(id: UUID, to rawTitle: String) {
        guard let idx = notes.firstIndex(where: { $0.id == id }) else { return }
        notes[idx].title = rawTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        notes[idx].updatedAt = Date()
        saveImmediately()
        panel?.rootView.reloadNotesPages(focusEditor: false)
    }

    func deleteNotePage(id: UUID) {
        guard notes.count > 1, let idx = notes.firstIndex(where: { $0.id == id }) else { return }
        notes.remove(at: idx)
        if activeNoteId == id {
            let nextIdx = min(idx, notes.count - 1)
            activeNoteId = notes[nextIdx].id
        }
        saveImmediately()
        panel?.rootView.reloadNotesPages(focusEditor: false)
    }

    func updateActiveNoteContent(_ text: String) {
        let idx = activeNoteIndex
        guard idx >= 0 && idx < notes.count else { return }
        guard notes[idx].content != text else { return }
        notes[idx].content = text
        notes[idx].updatedAt = Date()
        scheduleDebouncedSave()
    }

    // MARK: - Persistence (JSON with Legacy Migration)

    private func sortTodos() {
        let active = todos.filter { !$0.isDone }
        let done = todos.filter { $0.isDone }
        todos = active + done
    }

    private func ensureDefaultNotes(migratedText: String? = nil) {
        if notes.isEmpty {
            let first = ModNotePage(content: migratedText ?? "")
            let second = ModNotePage()
            let third = ModNotePage()
            notes = [first, second, third]
            activeNoteId = first.id
        } else if !notes.contains(where: { $0.id == activeNoteId }) {
            activeNoteId = notes[0].id
        }
    }

    private func loadData() {
        if let data = try? Data(contentsOf: dataFileURL) {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            if let payload = try? decoder.decode(ModNotesPayload.self, from: data) {
                todos = payload.todos
                sortTodos()
                if let savedNotes = payload.notes, !savedNotes.isEmpty {
                    notes = savedNotes
                    activeNoteId = payload.activeNoteId ?? savedNotes[0].id
                } else {
                    ensureDefaultNotes(migratedText: payload.noteText)
                }
            }
        }
        ensureDefaultNotes()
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
        let payload = ModNotesPayload(todos: todos, notes: notes, activeNoteId: activeNoteId, noteText: nil)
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
        let rows = 8
        let cardH = CGFloat(rows) * rowH + 6
        let card = ModCardView(frame: NSRect(x: padX, y: y, width: cardW, height: cardH))

        // Row 0: Show Desktop Quick-Toggle Chip
        let r0: CGFloat = 3
        card.addSubview(ModSettingsRowBuilder.makeLabel(
            L("显示桌面便签快捷胶囊（点开/收起）", "Show Desktop Quick-Toggle Chip", "Показать кнопку заметок на рабочем столе"),
            yPos: r0, width: 340
        ))
        card.addSubview(ModSettingsRowBuilder.makeSwitch(settings.showChip, yPos: r0, rowH: rowH, cardW: cardW) { [weak self] on in
            self?.setChipVisible(on)
        })
        ModSettingsRowBuilder.addDivider(to: card, yPos: r0 + rowH, cardW: cardW)

        // Row 1: Chip Position
        let r1 = r0 + rowH
        card.addSubview(ModSettingsRowBuilder.makeLabel(L("快捷胶囊位置", "Quick Chip Position", "Позиция кнопки"), yPos: r1, width: 150))
        let anchorPopup = NSPopUpButton(frame: NSRect(x: cardW - 16 - 230, y: r1 + 8, width: 230, height: 24), pullsDown: false)
        anchorPopup.addItems(withTitles: NotesChipAnchorMode.allCases.map { $0.localizedTitle })
        anchorPopup.selectItem(at: settings.chipAnchorMode.rawValue)
        anchorPopup.setModAction { [weak self] sender in
            guard let p = sender as? NSPopUpButton, let mode = NotesChipAnchorMode(rawValue: p.indexOfSelectedItem) else { return }
            self?.settings.chipAnchorMode = mode
            self?.repositionChipPanel()
        }
        card.addSubview(anchorPopup)
        ModSettingsRowBuilder.addDivider(to: card, yPos: r1 + rowH, cardW: cardW)

        // Row 2: Open / Close Notes Window
        let r2 = r0 + rowH * 2
        card.addSubview(ModSettingsRowBuilder.makeLabel(
            L("展开便签 & 待办窗口（点开常驻，关上隐藏）", "Expand Notes & To-Do Window", "Открыть окно заметок и задач"),
            yPos: r2, width: 340
        ))
        card.addSubview(ModSettingsRowBuilder.makeSwitch(settings.isOpen, yPos: r2, rowH: rowH, cardW: cardW) { [weak self] on in
            self?.setOpen(on, activateForTyping: false)
        })
        ModSettingsRowBuilder.addDivider(to: card, yPos: r2 + rowH, cardW: cardW)

        // Row 3: Layout mode
        let r3 = r0 + rowH * 3
        card.addSubview(ModSettingsRowBuilder.makeLabel(L("显示布局", "Layout Mode", "Макет"), yPos: r3, width: 150))
        let layoutPopup = NSPopUpButton(frame: NSRect(x: cardW - 16 - 230, y: r3 + 8, width: 230, height: 24), pullsDown: false)
        layoutPopup.addItems(withTitles: NotesLayoutMode.allCases.map { $0.localizedTitle })
        layoutPopup.selectItem(at: settings.layoutMode.rawValue)
        layoutPopup.setModAction { [weak self] sender in
            guard let p = sender as? NSPopUpButton, let mode = NotesLayoutMode(rawValue: p.indexOfSelectedItem) else { return }
            self?.settings.layoutMode = mode
            self?.panel?.rootView.applyThemeAndLayout()
        }
        card.addSubview(layoutPopup)
        ModSettingsRowBuilder.addDivider(to: card, yPos: r3 + rowH, cardW: cardW)

        // Row 4: Appearance
        let r4 = r0 + rowH * 4
        card.addSubview(ModSettingsRowBuilder.makeLabel(L("窗口与胶囊主题", "Theme", "Тема"), yPos: r4, width: 150))
        let appPopup = NSPopUpButton(frame: NSRect(x: cardW - 16 - 230, y: r4 + 8, width: 230, height: 24), pullsDown: false)
        appPopup.addItems(withTitles: ModAppearanceMode.allCases.map { $0.localizedTitle })
        appPopup.selectItem(at: settings.appearance.rawValue)
        appPopup.setModAction { [weak self] sender in
            guard let p = sender as? NSPopUpButton, let mode = ModAppearanceMode(rawValue: p.indexOfSelectedItem) else { return }
            self?.settings.appearance = mode
            self?.applyPanelAppearance()
        }
        card.addSubview(appPopup)
        ModSettingsRowBuilder.addDivider(to: card, yPos: r4 + rowH, cardW: cardW)

        // Row 5: All Desktops / Spaces
        let r5 = r0 + rowH * 5
        card.addSubview(ModSettingsRowBuilder.makeLabel(
            L("像小猫一样显示在所有桌面", "Show on All Desktops (Spaces)", "Показывать на всех рабочих столах"),
            yPos: r5, width: 320
        ))
        card.addSubview(ModSettingsRowBuilder.makeSwitch(settings.allSpaces, yPos: r5, rowH: rowH, cardW: cardW) { [weak self] on in
            self?.settings.allSpaces = on
            self?.applyPanelAppearance()
        })
        ModSettingsRowBuilder.addDivider(to: card, yPos: r5 + rowH, cardW: cardW)

        // Row 6: Opacity slider
        let r6 = r0 + rowH * 6
        card.addSubview(ModSettingsRowBuilder.makeLabel(L("窗口不透明度", "Window Opacity", "Непрозрачность"), yPos: r6, width: 140))
        let pctLabel = NSTextField(labelWithString: "\(Int((settings.opacity * 100).rounded()))%")
        pctLabel.font = .monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        pctLabel.textColor = ModUITheme.secondaryInk
        pctLabel.alignment = .right
        pctLabel.frame = NSRect(x: cardW - 16 - 42, y: r6 + 12, width: 42, height: 17)
        card.addSubview(pctLabel)

        let slider = NSSlider(value: Double(settings.opacity), minValue: 0.72, maxValue: 1.0, target: nil, action: nil)
        slider.frame = NSRect(x: 170, y: r6 + 10, width: cardW - 170 - 66, height: 20)
        slider.setModAction { [weak self] sender in
            guard let sl = sender as? NSSlider else { return }
            let val = CGFloat(sl.doubleValue)
            self?.settings.opacity = val
            pctLabel.stringValue = "\(Int((val * 100).rounded()))%"
            self?.applyPanelAppearance()
        }
        card.addSubview(slider)
        ModSettingsRowBuilder.addDivider(to: card, yPos: r6 + rowH, cardW: cardW)

        // Row 7: Reset Position
        let r7 = r0 + rowH * 7
        card.addSubview(ModSettingsRowBuilder.makeLabel(L("重置窗口位置与大小", "Reset Window Position & Size", "Сбросить позицию и размер"), yPos: r7, width: 260))
        let resetBtn = ModPillButton(
            title: L("重置位置", "Reset", "Сбросить"),
            frame: NSRect(x: cardW - 16 - 92, y: r7 + 8, width: 92, height: 25),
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

// MARK: - Desktop Quick-Toggle Capsule (Click to Expand / Collapse Notes)

private final class NotesChipPanel: NSPanel {
    let chipView: NotesChipView

    init(mod: NotesMod) {
        let initialSize = NSSize(width: 88, height: 26)
        chipView = NotesChipView(frame: NSRect(origin: .zero, size: initialSize), mod: mod)
        super.init(
            contentRect: NSRect(origin: .zero, size: initialSize),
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

        chipView.autoresizingMask = [.width, .height]
        contentView = chipView
    }
}

private final class NotesChipView: NSView {
    private unowned let mod: NotesMod
    private var hovered = false { didSet { needsDisplay = true } }
    private var trackingAreaRef: NSTrackingArea?
    private var mouseDownScreenPt: CGPoint = .zero
    private var mouseDownWindowOrigin: CGPoint = .zero
    private var didDrag = false

    override var isFlipped: Bool { true }

    init(frame: NSRect, mod: NotesMod) {
        self.mod = mod
        super.init(frame: frame)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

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

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }

    override func mouseEntered(with event: NSEvent) { hovered = true }
    override func mouseExited(with event: NSEvent) { hovered = false }

    override func mouseDown(with event: NSEvent) {
        guard let win = window else { return }
        mouseDownScreenPt = NSEvent.mouseLocation
        mouseDownWindowOrigin = win.frame.origin
        didDrag = false
    }

    override func mouseDragged(with event: NSEvent) {
        let cur = NSEvent.mouseLocation
        let dx = cur.x - mouseDownScreenPt.x
        let dy = cur.y - mouseDownScreenPt.y
        if !didDrag && hypot(dx, dy) < 3.5 { return }
        didDrag = true
        mod.userDraggedChip(to: CGPoint(x: mouseDownWindowOrigin.x + dx, y: mouseDownWindowOrigin.y + dy))
    }

    override func mouseUp(with event: NSEvent) {
        defer { didDrag = false }
        guard !didDrag else { return }
        mod.toggleOpen()
    }

    override func rightMouseDown(with event: NSEvent) {
        let menu = mod.buildChipContextMenu()
        NSMenu.popUpContextMenu(menu, with: event, for: self)
    }

    override func draw(_ dirtyRect: NSRect) {
        let dark = NotesSettings.shared.appearance.resolvesToDark(for: self)
        let isOpen = NotesSettings.shared.isOpen

        let bg: NSColor = {
            if dark {
                return NSColor(srgbRed: 0.10, green: 0.10, blue: 0.12, alpha: hovered ? 0.95 : 0.88)
            } else {
                return NSColor(srgbRed: 0.99, green: 0.99, blue: 0.99, alpha: hovered ? 0.98 : 0.92)
            }
        }()
        let border: NSColor = isOpen
            ? ModUITheme.mint.withAlphaComponent(dark ? 0.65 : 0.70)
            : (dark ? NSColor(white: 1.0, alpha: 0.16) : NSColor(white: 0.0, alpha: 0.12))
        let ink = dark ? NSColor(white: 0.96, alpha: 1.0) : NSColor(white: 0.11, alpha: 1.0)
        let sub = dark ? NSColor(white: 0.64, alpha: 1.0) : NSColor(white: 0.45, alpha: 1.0)

        let rect = bounds.insetBy(dx: 0.75, dy: 0.75)
        let path = NSBezierPath(roundedRect: rect, xRadius: rect.height * 0.5, yRadius: rect.height * 0.5)
        bg.setFill()
        path.fill()
        border.setStroke()
        path.lineWidth = 1.0
        path.stroke()

        // Left minimalist note icon
        let iconColor = isOpen ? ModUITheme.mint : sub
        let iconRect = NSRect(x: 10, y: bounds.midY - 5.2, width: 10.5, height: 10.5)
        iconColor.setStroke()
        let box = NSBezierPath(roundedRect: iconRect, xRadius: 2.0, yRadius: 2.0)
        box.lineWidth = 1.2
        box.stroke()
        let lines = NSBezierPath()
        lines.move(to: NSPoint(x: iconRect.minX + 2.5, y: iconRect.minY + 3.6))
        lines.line(to: NSPoint(x: iconRect.maxX - 2.5, y: iconRect.minY + 3.6))
        lines.move(to: NSPoint(x: iconRect.minX + 2.5, y: iconRect.minY + 6.8))
        lines.line(to: NSPoint(x: iconRect.maxX - 4.0, y: iconRect.minY + 6.8))
        lines.lineWidth = 1.1
        lines.lineCapStyle = .round
        lines.stroke()

        // Label ("便签" / "Notes")
        let label = L("便签", "Notes", "Заметки") as NSString
        let labelAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 12, weight: .medium),
            .foregroundColor: ink
        ]
        let lsz = label.size(withAttributes: labelAttrs)
        let labelX = iconRect.maxX + 6
        label.draw(at: NSPoint(x: labelX, y: bounds.midY - lsz.height * 0.5 - 0.5), withAttributes: labelAttrs)

        // Pending To-Do count badge
        let pending = mod.pendingTodoCount
        if pending > 0 {
            let badgeText = "\(pending)" as NSString
            let bAttrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.monospacedDigitSystemFont(ofSize: 10, weight: .semibold),
                .foregroundColor: dark ? NSColor(white: 0.96, alpha: 1) : NSColor(white: 0.14, alpha: 1)
            ]
            let bsz = badgeText.size(withAttributes: bAttrs)
            let pillW = max(16, bsz.width + 7)
            let pillRect = NSRect(x: labelX + lsz.width + 5, y: bounds.midY - 7.5, width: pillW, height: 15)
            let pillBg = dark ? NSColor(white: 1.0, alpha: 0.13) : NSColor(white: 0.0, alpha: 0.07)
            pillBg.setFill()
            NSBezierPath(roundedRect: pillRect, xRadius: 7.5, yRadius: 7.5).fill()
            badgeText.draw(at: NSPoint(x: pillRect.midX - bsz.width * 0.5, y: pillRect.midY - bsz.height * 0.5 - 0.5), withAttributes: bAttrs)
        }

        // Right tiny chevron (up when open, down when closed)
        let cx = bounds.width - 12
        let cy = bounds.midY
        sub.setStroke()
        let chev = NSBezierPath()
        if isOpen {
            chev.move(to: NSPoint(x: cx - 3.0, y: cy + 1.5))
            chev.line(to: NSPoint(x: cx, y: cy - 1.7))
            chev.line(to: NSPoint(x: cx + 3.0, y: cy + 1.5))
        } else {
            chev.move(to: NSPoint(x: cx - 3.0, y: cy - 1.5))
            chev.line(to: NSPoint(x: cx, y: cy + 1.7))
            chev.line(to: NSPoint(x: cx + 3.0, y: cy - 1.5))
        }
        chev.lineWidth = 1.3
        chev.lineCapStyle = .round
        chev.lineJoinStyle = .round
        chev.stroke()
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
        minSize = NSSize(width: 214, height: 184)
        maxSize = NSSize(width: 520, height: 660)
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

// MARK: - Notes Root View (Header + To-Do + Multi-Page Notes)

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

    // Notes subviews (with multi-note page strip)
    private let notesContainer = ModFlippedView()
    private let noteStripScroll = NSScrollView()
    private let noteStripView = NotesPageStripView()
    private let noteStripDivider = NSView()
    private let notesScroll = NSScrollView()
    private let notesTextView = NotesEditorTextView()
    private let notesPlaceholder = NSTextField(labelWithString: "")
    private var suppressTextChangeCallback = false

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

        refreshLocalizedStrings()
        applyThemeAndLayout()
        reloadTodos()
        reloadNotesPages(focusEditor: false)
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
        clearDoneBtn.onTap = { [weak self] in
            self?.mod.clearCompletedTodos()
        }
        todoFooter.addSubview(todoFooterLabel)
        todoFooter.addSubview(clearDoneBtn)
        todoContainer.addSubview(todoFooter)
    }

    private func setupNotesArea() {
        noteStripScroll.hasHorizontalScroller = false
        noteStripScroll.hasVerticalScroller = false
        noteStripScroll.drawsBackground = false
        noteStripScroll.borderType = .noBorder
        noteStripScroll.documentView = noteStripView
        noteStripView.onSelect = { [weak self] id in self?.mod.selectNote(id: id) }
        noteStripView.onAdd = { [weak self] in self?.mod.addNotePage() }
        noteStripView.onRename = { [weak self] id, name in self?.mod.renameNotePage(id: id, to: name) }
        noteStripView.onDelete = { [weak self] id in self?.mod.deleteNotePage(id: id) }
        notesContainer.addSubview(noteStripScroll)

        noteStripDivider.wantsLayer = true
        notesContainer.addSubview(noteStripDivider)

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
        notesTextView.delegate = self

        notesScroll.documentView = notesTextView
        notesContainer.addSubview(notesScroll)

        notesPlaceholder.font = .systemFont(ofSize: 12.5)
        notesPlaceholder.isSelectable = false
        notesPlaceholder.isEditable = false
        notesContainer.addSubview(notesPlaceholder)
    }

    func refreshLocalizedStrings() {
        addTextField.placeholderString = L("+ 添加待办，回车确认…", "+ Add task, press Return…", "+ Добавить задачу…")
        clearDoneBtn.titleText = L("清除已完成", "Clear done", "Очистить")
        notesPlaceholder.stringValue = L("随手记点什么…", "Jot down quick notes…", "Быстрые заметки…")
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
        noteStripDivider.layer?.backgroundColor = divColor.cgColor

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
        reloadNotesPages(focusEditor: false)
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
            let todoH = floor(bh * 0.48)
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
        let stripH: CGFloat = 26
        noteStripScroll.frame = NSRect(x: 0, y: 0, width: w, height: stripH)
        noteStripView.updateLayout(minWidth: w, height: stripH)
        noteStripDivider.frame = NSRect(x: 8, y: stripH, width: max(0, w - 16), height: 1)

        let editorY = stripH + 1
        let editorH = max(0, h - editorY)
        notesScroll.frame = NSRect(x: 2, y: editorY + 1, width: max(0, w - 4), height: max(0, editorH - 3))
        let contentW = max(120, notesScroll.contentSize.width)
        let contentH = max(40, notesScroll.contentSize.height)
        notesTextView.minSize = NSSize(width: contentW, height: contentH)
        notesTextView.maxSize = NSSize(width: contentW, height: CGFloat.greatestFiniteMagnitude)
        notesTextView.frame = NSRect(x: 0, y: 0, width: contentW, height: max(contentH, notesTextView.frame.height))
        notesTextView.textContainer?.containerSize = NSSize(width: max(40, contentW - 16), height: CGFloat.greatestFiniteMagnitude)
        notesPlaceholder.frame = NSRect(x: 14, y: editorY + 9, width: max(0, w - 28), height: 18)
    }

    func reloadNotesPages(focusEditor: Bool) {
        let dark = NotesSettings.shared.appearance.resolvesToDark(for: self)
        let entries = mod.notes.enumerated().map { idx, page in
            NotesPageStripView.PageEntry(id: page.id, title: mod.displayTitle(for: idx), isCustomTitle: !page.title.isEmpty)
        }
        noteStripView.configure(entries: entries, activeId: mod.activeNoteId, dark: dark)
        noteStripView.updateLayout(minWidth: max(180, notesContainer.bounds.width), height: 26)
        if let activeRect = noteStripView.rectForPage(id: mod.activeNoteId) {
            noteStripView.scrollToVisible(activeRect.insetBy(dx: -8, dy: 0))
        }

        let targetContent = mod.activeNoteContent
        if notesTextView.string != targetContent {
            suppressTextChangeCallback = true
            notesTextView.string = targetContent
            notesTextView.undoManager?.removeAllActions()
            suppressTextChangeCallback = false
        }
        updatePlaceholderVisibility()
        if focusEditor {
            window?.makeFirstResponder(notesTextView)
        }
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
        guard !suppressTextChangeCallback else { return }
        updatePlaceholderVisibility()
        mod.updateActiveNoteContent(notesTextView.string)
    }

    private func updatePlaceholderVisibility() {
        notesPlaceholder.isHidden = !notesTextView.string.isEmpty
    }
}

// MARK: - Multi-Note Horizontal Page Strip (Note 1 / 2 / 3 / +)

private final class NotesPageStripView: NSView, NSTextFieldDelegate {
    struct PageEntry {
        let id: UUID
        let title: String
        let isCustomTitle: Bool
    }

    var onSelect: ((UUID) -> Void)?
    var onAdd: (() -> Void)?
    var onRename: ((UUID, String) -> Void)?
    var onDelete: ((UUID) -> Void)?

    private var entries: [PageEntry] = []
    private var activeId: UUID?
    private var dark = false
    private var itemRects: [(UUID, NSRect, NSRect?)] = [] // (id, pillRect, optionalCloseRect)
    private var addRect: NSRect = .zero
    private var hoveredId: UUID? = nil { didSet { needsDisplay = true } }
    private var hoveredCloseId: UUID? = nil { didSet { needsDisplay = true } }
    private var hoveredAdd = false { didSet { needsDisplay = true } }
    private var trackingAreaRef: NSTrackingArea?

    private var editingId: UUID?
    private var editingField: NSTextField?

    override var isFlipped: Bool { true }

    func configure(entries: [PageEntry], activeId: UUID, dark: Bool) {
        self.entries = entries
        self.activeId = activeId
        self.dark = dark
        needsDisplay = true
    }

    func updateLayout(minWidth: CGFloat, height: CGFloat) {
        var x: CGFloat = 8
        let y: CGFloat = 3
        let h: CGFloat = max(18, height - 6)
        let font = NSFont.systemFont(ofSize: 11, weight: .medium)
        let canDelete = entries.count > 1

        var rects: [(UUID, NSRect, NSRect?)] = []
        for e in entries {
            let textW = min(92, ceil((e.title as NSString).size(withAttributes: [.font: font]).width))
            let isSelected = (e.id == activeId)
            let showCloseSlot = canDelete && isSelected
            let pillW = max(44, textW + (showCloseSlot ? 24 : 14))
            let pillRect = NSRect(x: x, y: y, width: pillW, height: h)
            let closeRect: NSRect? = showCloseSlot
                ? NSRect(x: pillRect.maxX - 15, y: pillRect.midY - 6, width: 12, height: 12)
                : nil
            rects.append((e.id, pillRect, closeRect))
            x += pillW + 4
        }
        itemRects = rects
        addRect = NSRect(x: x, y: y, width: 20, height: h)
        let totalW = max(minWidth, addRect.maxX + 8)
        frame = NSRect(x: 0, y: 0, width: totalW, height: height)
        needsDisplay = true
    }

    func rectForPage(id: UUID) -> NSRect? {
        itemRects.first(where: { $0.0 == id })?.1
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
        hoveredAdd = addRect.contains(pt)
        hoveredId = nil
        hoveredCloseId = nil
        for (id, r, closeR) in itemRects {
            if r.contains(pt) {
                hoveredId = id
                if let cr = closeR, cr.insetBy(dx: -2, dy: -2).contains(pt) {
                    hoveredCloseId = id
                }
                break
            }
        }
    }

    override func mouseExited(with event: NSEvent) {
        hoveredId = nil
        hoveredCloseId = nil
        hoveredAdd = false
    }

    override func scrollWheel(with event: NSEvent) {
        if abs(event.scrollingDeltaX) > 0.01 {
            super.scrollWheel(with: event)
        } else if abs(event.scrollingDeltaY) > 0.01, let clip = enclosingScrollView?.contentView {
            let maxX = max(0, bounds.width - clip.bounds.width)
            let nextX = min(maxX, max(0, clip.bounds.origin.x - event.scrollingDeltaY * 4))
            clip.scroll(to: NSPoint(x: nextX, y: 0))
            enclosingScrollView?.reflectScrolledClipView(clip)
        }
    }

    override func mouseDown(with event: NSEvent) {
        let pt = convert(event.locationInWindow, from: nil)
        if addRect.contains(pt) {
            onAdd?()
            return
        }
        for (id, r, closeR) in itemRects {
            if r.contains(pt) {
                if let cr = closeR, cr.insetBy(dx: -2, dy: -2).contains(pt) {
                    onDelete?(id)
                    return
                }
                if event.clickCount == 2 {
                    beginInlineRename(id: id, rect: r)
                } else {
                    onSelect?(id)
                }
                return
            }
        }
    }

    override func rightMouseDown(with event: NSEvent) {
        let pt = convert(event.locationInWindow, from: nil)
        guard let hit = itemRects.first(where: { $0.1.contains(pt) }) else { return }
        let id = hit.0
        let rect = hit.1
        let menu = NSMenu()
        let renameItem = NSMenuItem(title: L("重命名便签", "Rename Note", "Переименовать"), action: nil, keyEquivalent: "")
        renameItem.setModAction { [weak self] in self?.beginInlineRename(id: id, rect: rect) }
        menu.addItem(renameItem)

        let newItem = NSMenuItem(title: L("新建便签", "New Note", "Новая заметка"), action: nil, keyEquivalent: "")
        newItem.setModAction { [weak self] in self?.onAdd?() }
        menu.addItem(newItem)

        if entries.count > 1 {
            menu.addItem(.separator())
            let delItem = NSMenuItem(title: L("删除此便签", "Delete Note", "Удалить заметку"), action: nil, keyEquivalent: "")
            delItem.setModAction { [weak self] in self?.onDelete?(id) }
            menu.addItem(delItem)
        }
        NSMenu.popUpContextMenu(menu, with: event, for: self)
    }

    private func beginInlineRename(id: UUID, rect: NSRect) {
        editingField?.removeFromSuperview()
        editingField = nil
        guard let entry = entries.first(where: { $0.id == id }) else { return }
        let tf = NSTextField(frame: NSRect(x: rect.minX, y: rect.minY + 1, width: max(68, rect.width + 12), height: rect.height - 2))
        tf.stringValue = entry.isCustomTitle ? entry.title : ""
        tf.placeholderString = entry.title
        tf.font = .systemFont(ofSize: 11)
        tf.isBordered = false
        tf.drawsBackground = true
        tf.backgroundColor = dark ? NSColor(white: 0.22, alpha: 1) : NSColor(white: 0.93, alpha: 1)
        tf.textColor = dark ? NSColor(white: 0.96, alpha: 1) : NSColor(white: 0.10, alpha: 1)
        tf.focusRingType = .none
        tf.delegate = self
        addSubview(tf)
        editingId = id
        editingField = tf
        window?.makeFirstResponder(tf)
        tf.currentEditor()?.selectAll(nil)
    }

    func controlTextDidEndEditing(_ obj: Notification) {
        guard let id = editingId, let tf = editingField else { return }
        let val = tf.stringValue
        tf.removeFromSuperview()
        editingField = nil
        editingId = nil
        onRename?(id, val)
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        if commandSelector == #selector(NSResponder.cancelOperation(_:)) {
            editingField?.removeFromSuperview()
            editingField = nil
            editingId = nil
            return true
        }
        return false
    }

    override func draw(_ dirtyRect: NSRect) {
        let ink = dark ? NSColor(white: 0.94, alpha: 1) : NSColor(white: 0.12, alpha: 1)
        let sub = dark ? NSColor(white: 0.56, alpha: 1) : NSColor(white: 0.48, alpha: 1)
        let activeBg = dark ? NSColor(white: 1.0, alpha: 0.14) : NSColor(white: 0.0, alpha: 0.08)
        let hoverBg = dark ? NSColor(white: 1.0, alpha: 0.08) : NSColor(white: 0.0, alpha: 0.05)

        let para = NSMutableParagraphStyle()
        para.lineBreakMode = .byTruncatingTail
        para.alignment = .center

        for (index, entry) in entries.enumerated() {
            guard index < itemRects.count else { break }
            let (_, r, closeR) = itemRects[index]
            let isSelected = (entry.id == activeId)
            let isHovered = (entry.id == hoveredId)

            if isSelected {
                activeBg.setFill()
                NSBezierPath(roundedRect: r, xRadius: 5.5, yRadius: 5.5).fill()
            } else if isHovered {
                hoverBg.setFill()
                NSBezierPath(roundedRect: r, xRadius: 5.5, yRadius: 5.5).fill()
            }

            let attrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 11, weight: isSelected ? .semibold : .regular),
                .foregroundColor: isSelected ? ink : sub,
                .paragraphStyle: para
            ]
            let textRightInset: CGFloat = (closeR != nil) ? 16 : 5
            let textRect = NSRect(x: r.minX + 5, y: r.midY - 7, width: max(12, r.width - 5 - textRightInset), height: 14)
            (entry.title as NSString).draw(in: textRect, withAttributes: attrs)

            if let cr = closeR, isHovered {
                let c = (hoveredCloseId == entry.id) ? ink : sub
                c.setStroke()
                let p = NSBezierPath()
                p.move(to: NSPoint(x: cr.midX - 2.6, y: cr.midY - 2.6))
                p.line(to: NSPoint(x: cr.midX + 2.6, y: cr.midY + 2.6))
                p.move(to: NSPoint(x: cr.midX + 2.6, y: cr.midY - 2.6))
                p.line(to: NSPoint(x: cr.midX - 2.6, y: cr.midY + 2.6))
                p.lineWidth = 1.2
                p.lineCapStyle = .round
                p.stroke()
            }
        }

        // "+" button
        if hoveredAdd {
            hoverBg.setFill()
            NSBezierPath(roundedRect: addRect, xRadius: 5.5, yRadius: 5.5).fill()
        }
        let plusColor = hoveredAdd ? ink : sub
        plusColor.setStroke()
        let cx = addRect.midX, cy = addRect.midY
        let plus = NSBezierPath()
        plus.move(to: NSPoint(x: cx - 3.5, y: cy))
        plus.line(to: NSPoint(x: cx + 3.5, y: cy))
        plus.move(to: NSPoint(x: cx, y: cy - 3.5))
        plus.line(to: NSPoint(x: cx, y: cy + 3.5))
        plus.lineWidth = 1.3
        plus.lineCapStyle = .round
        plus.stroke()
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

    private func tabTitles() -> (String, String) {
        let todoTitle = pendingCount > 0
            ? L("待办 \(pendingCount)", "To-Do \(pendingCount)", "Дела \(pendingCount)")
            : L("待办", "To-Do", "Дела")
        let noteTitle = L("便签", "Notes", "Заметки")
        return (todoTitle, noteTitle)
    }

    private func tabRects() -> (NSRect, NSRect) {
        let y: CGFloat = 5
        let h: CGFloat = 20
        let font = NSFont.systemFont(ofSize: 11.5, weight: .semibold)
        let (t0, t1) = tabTitles()
        let w0 = max(44, ceil((t0 as NSString).size(withAttributes: [.font: font]).width) + 14)
        let w1 = max(44, ceil((t1 as NSString).size(withAttributes: [.font: font]).width) + 14)
        return (
            NSRect(x: 9, y: y, width: w0, height: h),
            NSRect(x: 9 + w0 + 4, y: y, width: w1, height: h)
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

        div.setFill()
        NSBezierPath(rect: NSRect(x: 0, y: bounds.height - 1, width: bounds.width, height: 1)).fill()

        if layoutMode == .tabs {
            let (r0, r1) = tabRects()
            let (todoTitle, noteTitle) = tabTitles()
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
            case 10:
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

            case 11:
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

            case 12:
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
        if !NSApp.isActive {
            NSApp.activate(ignoringOtherApps: true)
        }
        window?.makeKeyAndOrderFront(nil)
        super.mouseDown(with: event)
    }
}
