// NotchNote — a single note that lives in the MacBook notch.
// Hover the notch to expand it, click to type, move away to collapse.

import AppKit
import ServiceManagement
import SwiftUI

// MARK: - Persistence

final class NoteStore: ObservableObject {
    @Published var text: String { didSet { scheduleSave() } }

    private let url: URL
    private var pendingSave: DispatchWorkItem?

    init() {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("NotchNote", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        url = dir.appendingPathComponent("note.md")
        text = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
    }

    private func scheduleSave() {
        pendingSave?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.save() }
        pendingSave = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: work)
    }

    func save() {
        pendingSave?.cancel()
        try? text.write(to: url, atomically: true, encoding: .utf8)
    }
}

// MARK: - UI state

final class NotchState: ObservableObject {
    @Published var expanded = false
    @Published var pinned = false
    @Published var notchSize = CGSize(width: 180, height: 32)
    @Published var hasNotch = false
    @Published var launchAtLogin = SMAppService.mainApp.status == .enabled
}

enum Layout {
    static let expanded = CGSize(width: 540, height: 320)  // includes the notch strip at the top
    static let flare: CGFloat = 12                           // concave "ears" at the top corners
    static let shadowRoom: CGFloat = 24
    static var window: CGSize {
        CGSize(width: expanded.width + flare * 2 + shadowRoom * 2, height: expanded.height + shadowRoom)
    }
}

// MARK: - Notch shape (flat top, concave top corners, rounded bottom)

struct NotchShape: Shape {
    var topRadius: CGFloat
    var bottomRadius: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(topRadius, bottomRadius) }
        set { topRadius = newValue.first; bottomRadius = newValue.second }
    }

    func path(in r: CGRect) -> Path {
        let w = r.width, h = r.height, tr = topRadius, br = min(bottomRadius, (h - tr) / 2)
        var p = Path()
        p.move(to: CGPoint(x: 0, y: 0))
        p.addQuadCurve(to: CGPoint(x: tr, y: tr), control: CGPoint(x: tr, y: 0))
        p.addLine(to: CGPoint(x: tr, y: h - br))
        p.addQuadCurve(to: CGPoint(x: tr + br, y: h), control: CGPoint(x: tr, y: h))
        p.addLine(to: CGPoint(x: w - tr - br, y: h))
        p.addQuadCurve(to: CGPoint(x: w - tr, y: h - br), control: CGPoint(x: w - tr, y: h))
        p.addLine(to: CGPoint(x: w - tr, y: tr))
        p.addQuadCurve(to: CGPoint(x: w, y: 0), control: CGPoint(x: w - tr, y: 0))
        p.closeSubpath()
        return p.offsetBy(dx: r.minX, dy: r.minY)
    }
}

// MARK: - View

struct NotchView: View {
    @ObservedObject var state: NotchState
    @ObservedObject var store: NoteStore
    var onQuit: () -> Void
    var onToggleLogin: () -> Void

    private var topRadius: CGFloat { state.expanded ? Layout.flare : (state.hasNotch ? 0 : 6) }
    private var bottomRadius: CGFloat { state.expanded ? 24 : 9 }

    private var bodySize: CGSize {
        if state.expanded { return Layout.expanded }
        // Collapsed: sit just inside the physical notch so it is invisible.
        if state.hasNotch { return CGSize(width: state.notchSize.width - 4, height: state.notchSize.height - 2) }
        return state.notchSize
    }

    var body: some View {
        let shape = NotchShape(topRadius: topRadius, bottomRadius: bottomRadius)
        ZStack(alignment: .top) {
            if state.expanded {
                content
                    .frame(width: Layout.expanded.width, height: Layout.expanded.height, alignment: .top)
                    .transition(.opacity.animation(.easeOut(duration: 0.18).delay(0.06)))
            }
        }
        .frame(width: bodySize.width + topRadius * 2, height: bodySize.height, alignment: .top)
        .background(shape.fill(Color.black))
        .clipShape(shape)
        .background(shape.fill(Color.black)
            .shadow(color: .black.opacity(state.expanded ? 0.45 : 0), radius: 14, y: 6))
        .frame(width: Layout.window.width, height: Layout.window.height, alignment: .top)
        .animation(.spring(response: 0.36, dampingFraction: 0.82), value: state.expanded)
    }

    private var content: some View {
        VStack(spacing: 0) {
            // Header in the "ears" either side of the camera notch.
            HStack(spacing: 0) {
                HStack(spacing: 6) {
                    Circle().fill(Color.orange).frame(width: 6, height: 6)
                    Text("Notes")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.75))
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Color.clear.frame(width: state.notchSize.width + 8)

                HStack(spacing: 4) {
                    iconButton(state.pinned ? "pin.fill" : "pin",
                               help: state.pinned ? "Unpin" : "Keep open") { state.pinned.toggle() }
                    Menu {
                        Toggle("Launch at Login", isOn: Binding(get: { state.launchAtLogin },
                                                                set: { _ in onToggleLogin() }))
                        Divider()
                        Button("Quit NotchNote", action: onQuit)
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.6))
                            .frame(width: 24, height: 22)
                            .contentShape(Rectangle())
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .fixedSize()
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .padding(.horizontal, 22)
            .frame(height: max(state.notchSize.height, 30))

            Rectangle().fill(Color.white.opacity(0.08)).frame(height: 1).padding(.horizontal, 22)

            ZStack(alignment: .topLeading) {
                if store.text.isEmpty {
                    Text("Write your note here")
                        .font(.system(size: 15))
                        .lineSpacing(4)
                        .foregroundStyle(.white.opacity(0.28))
                        .padding(.leading, 5)
                        .allowsHitTesting(false)
                }
                TextEditor(text: $store.text)
                    .font(.system(size: 15))
                    .lineSpacing(4)
                    .foregroundStyle(.white.opacity(0.92))
                    .tint(.orange)
                    .scrollContentBackground(.hidden)
                    .scrollIndicators(.never)
                    .background(Color.clear)
            }
            .padding(.horizontal, 22)
            .padding(.top, 10)
            .padding(.bottom, 16)
        }
    }

    private func iconButton(_ name: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: name)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white.opacity(state.pinned && name.hasPrefix("pin") ? 0.95 : 0.6))
                .frame(width: 24, height: 22)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(help)
    }
}

// MARK: - Panel

final class NotchPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    // Accessory apps have no Edit menu, so wire up the standard shortcuts by hand.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        guard flags.contains(.command), let key = event.charactersIgnoringModifiers?.lowercased() else {
            return super.performKeyEquivalent(with: event)
        }
        let action: Selector?
        switch key {
        case "x": action = #selector(NSText.cut(_:))
        case "c": action = #selector(NSText.copy(_:))
        case "v": action = #selector(NSText.paste(_:))
        case "a": action = #selector(NSText.selectAll(_:))
        case "z": action = flags.contains(.shift) ? Selector(("redo:")) : Selector(("undo:"))
        default: action = nil
        }
        if let action, NSApp.sendAction(action, to: nil, from: self) { return true }
        return super.performKeyEquivalent(with: event)
    }
}

// MARK: - App

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var panel: NotchPanel!
    private let state = NotchState()
    private let store = NoteStore()
    private var timer: Timer?
    private var hoverSince: Date?
    private var outsideSince: Date?
    private var waitForExit = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        panel = NotchPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                           backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 3)
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        panel.isMovable = false
        panel.appearance = NSAppearance(named: .darkAqua)
        panel.ignoresMouseEvents = true
        panel.sharingType = .none  // try to keep notes out of screen shares

        let host = NSHostingView(rootView: NotchView(
            state: state, store: store,
            onQuit: { [weak self] in self?.store.save(); NSApp.terminate(nil) },
            onToggleLogin: { [weak self] in self?.toggleLaunchAtLogin() }))
        host.sizingOptions = []
        panel.contentView = host

        positionPanel()
        panel.orderFrontRegardless()

        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main) { [weak self] _ in self?.positionPanel() }

        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.state.expanded, event.keyCode == 53 else { return event }  // Esc
            self.state.pinned = false
            self.collapse(force: true)
            return nil
        }

        timer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in self?.tick() }
    }

    func applicationWillTerminate(_ notification: Notification) { store.save() }

    private var screen: NSScreen {
        NSScreen.screens.first { $0.safeAreaInsets.top > 0 } ?? NSScreen.main ?? NSScreen.screens[0]
    }

    private func positionPanel() {
        let s = screen, f = s.frame
        if s.safeAreaInsets.top > 0, let l = s.auxiliaryTopLeftArea, let r = s.auxiliaryTopRightArea {
            state.notchSize = CGSize(width: f.width - l.width - r.width, height: s.safeAreaInsets.top)
            state.hasNotch = true
        } else {
            state.notchSize = CGSize(width: 180, height: max(f.maxY - s.visibleFrame.maxY, 24))
            state.hasNotch = false
        }
        let w = Layout.window
        panel.setFrame(NSRect(x: f.midX - w.width / 2, y: f.maxY - w.height, width: w.width, height: w.height),
                       display: true)
    }

    private var hoverRect: NSRect {
        let f = screen.frame, n = state.notchSize
        return NSRect(x: f.midX - n.width / 2 - 6, y: f.maxY - n.height - 2, width: n.width + 12, height: n.height + 10)
    }

    private var expandedRect: NSRect {
        let f = screen.frame, e = Layout.expanded
        return NSRect(x: f.midX - e.width / 2, y: f.maxY - e.height, width: e.width, height: e.height + 10)
            .insetBy(dx: -14, dy: -14)
    }

    private func tick() {
        let p = NSEvent.mouseLocation
        let now = Date()

        if !state.expanded {
            let inside = hoverRect.contains(p)
            if waitForExit { if !inside { waitForExit = false }; return }
            if inside {
                if hoverSince == nil { hoverSince = now }
                if now.timeIntervalSince(hoverSince!) > 0.12 { expand() }
            } else {
                hoverSince = nil
            }
        } else {
            if expandedRect.contains(p) || state.pinned {
                outsideSince = nil
            } else {
                if outsideSince == nil { outsideSince = now }
                if now.timeIntervalSince(outsideSince!) > 0.35 { collapse(force: false) }
            }
        }
    }

    private func expand() {
        hoverSince = nil
        outsideSince = nil
        state.expanded = true
        panel.ignoresMouseEvents = false
    }

    private func collapse(force: Bool) {
        outsideSince = nil
        if force { waitForExit = true }
        store.save()
        panel.makeFirstResponder(nil)
        state.expanded = false
        panel.ignoresMouseEvents = true
        // Hand keyboard focus back to whatever app was in front, once the animation is done.
        if panel.isKeyWindow {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
                guard let self, !self.state.expanded else { return }
                self.panel.orderOut(nil)
                self.panel.orderFrontRegardless()
            }
        }
    }

    private func toggleLaunchAtLogin() {
        let service = SMAppService.mainApp
        if service.status == .enabled { try? service.unregister() } else { try? service.register() }
        state.launchAtLogin = service.status == .enabled
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
