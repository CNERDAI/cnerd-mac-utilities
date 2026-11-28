import AppKit
import SwiftUI

/// The borderless window that holds one taskbar. It floats above normal windows, never takes
/// keyboard focus, shows on every desktop Space, and stays out of Full Screen Spaces.
final class TaskbarPanel: NSPanel {
    init(rootView: some View) {
        super.init(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isFloatingPanel = true
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        hidesOnDeactivate = false
        becomesKeyOnlyIfNeeded = true
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        isMovable = false
        isReleasedWhenClosed = false
        animationBehavior = .none
        let hostingView = TaskbarHostingView(rootView: AnyView(
            rootView
                .coordinateSpace(.named(TaskbarMenuRegistry.space))
                .environment(menuRegistry)
                .environment(iconFrames)
        ))
        self.hostingView = hostingView
        let container = hostingView.inContainer()
        contentView = container
        // Follows the pointer even while another app is in front, for the names on hover.
        // SwiftUI's own hover only reports while this app is active, which it rarely is.
        container.addTrackingArea(NSTrackingArea(
            rect: .zero,
            options: [.activeAlways, .mouseMoved, .mouseEnteredAndExited, .inVisibleRect],
            owner: self,
            userInfo: nil
        ))
    }

    /// The view that draws this window's SwiftUI content. It sits inside the content view.
    private(set) var hostingView: TaskbarHostingView?

    /// Where this window's right-click menus are. The views report their own frames.
    let menuRegistry = TaskbarMenuRegistry()
    /// Where the icons that bounce are on this taskbar. See `TaskbarIconFrames`.
    let iconFrames = TaskbarIconFrames()

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    /// What a drag of the empty part of the bar reports. Points are in screen coordinates.
    enum BarDragPhase: Equatable {
        /// The pointer moved with the button held down.
        case moved(NSPoint)
        /// The button was let go.
        case ended(NSPoint)
        /// The drag stopped without a place to land.
        case cancelled
    }

    /// Called while the empty part of this taskbar is dragged toward another edge of the screen.
    /// Set by the taskbar controller. A pop-up has none, so it cannot be dragged.
    var onBarDrag: (@MainActor (BarDragPhase) -> Void)?

    /// Called as the pointer moves over this taskbar, with the name of what is under it and that
    /// part's frame in screen coordinates. Both are nil when there is nothing to name.
    var onHover: (@MainActor (String?, NSRect?) -> Void)?
    /// The part of the bar the last name was for. After a click the name stays away until the
    /// pointer reaches another part, like the Dock.
    private var hoverFrame: CGRect?
    private var isHoverQuiet = false

    /// Where the button went down on the empty part of the bar, in screen coordinates.
    private var barDragStart: NSPoint?
    /// True once the pointer has moved far enough to count as a drag.
    private var isDraggingBar = false

    /// Right-clicks (and Control-clicks) open the taskbar's own menus. A press on the empty part
    /// of a taskbar starts a drag to another edge. Everything else goes on to SwiftUI as usual.
    override func sendEvent(_ event: NSEvent) {
        if [.leftMouseDown, .rightMouseDown, .otherMouseDown].contains(event.type) {
            // A press puts the name away until the pointer moves on to something else.
            isHoverQuiet = true
            onHover?(nil, nil)
        }
        let isMenuClick = event.type == .rightMouseDown
            || (event.type == .leftMouseDown && event.modifierFlags.contains(.control))
        if isMenuClick {
            // A right-click in the middle of a drag calls the drag off.
            cancelBarDrag()
            if showMenu(for: event) { return }
        } else if handleBarDrag(event) {
            return
        }
        super.sendEvent(event)
    }

    /// Follows the left mouse button on the empty part of the bar. Returns true when the event
    /// belongs to that press and must not go on to SwiftUI.
    ///
    /// Nothing on the empty part of the bar takes a click, so the whole press is kept here:
    /// SwiftUI never sees half of a click.
    private func handleBarDrag(_ event: NSEvent) -> Bool {
        guard onBarDrag != nil else { return false }
        switch event.type {
        case .leftMouseDown:
            // A press that never got its release (it should not happen) ends here.
            cancelBarDrag()
            guard let root = contentView else { return false }
            let point = event.locationInWindow
            let fromTop = CGPoint(x: point.x, y: root.bounds.height - point.y)
            guard menuRegistry.isEmptyBar(at: fromTop) else { return false }
            barDragStart = convertPoint(toScreen: point)
            return true
        case .leftMouseDragged:
            guard let start = barDragStart else { return false }
            let now = convertPoint(toScreen: event.locationInWindow)
            if !isDraggingBar {
                guard hypot(now.x - start.x, now.y - start.y) >= TaskbarLayout.barDragThreshold else { return true }
                isDraggingBar = true
            }
            onBarDrag?(.moved(now))
            return true
        case .leftMouseUp:
            guard barDragStart != nil else { return false }
            let wasDragging = isDraggingBar
            barDragStart = nil
            isDraggingBar = false
            if wasDragging { onBarDrag?(.ended(convertPoint(toScreen: event.locationInWindow))) }
            return true
        default:
            return false
        }
    }

    override func mouseMoved(with event: NSEvent) {
        updateHover(at: event.locationInWindow)
    }

    override func mouseEntered(with event: NSEvent) {
        updateHover(at: event.locationInWindow)
    }

    override func mouseExited(with event: NSEvent) {
        hoverFrame = nil
        isHoverQuiet = false
        onHover?(nil, nil)
    }

    /// Names the smallest part of the bar under the pointer, if it has a name.
    private func updateHover(at point: NSPoint) {
        guard onHover != nil, let root = contentView else { return }
        guard barDragStart == nil, NSEvent.pressedMouseButtons == 0 else {
            onHover?(nil, nil)
            return
        }
        let fromTop = CGPoint(x: point.x, y: root.bounds.height - point.y)
        let region = menuRegistry.regions(at: fromTop).first
        if region?.frame != hoverFrame {
            hoverFrame = region?.frame
            isHoverQuiet = false
        }
        guard !isHoverQuiet, let region, let label = region.label, !label.isEmpty else {
            onHover?(nil, nil)
            return
        }
        // The region is measured from the top left of this window. Screen y grows upward.
        let anchor = NSRect(
            x: frame.minX + region.frame.minX,
            y: frame.maxY - region.frame.maxY,
            width: region.frame.width,
            height: region.frame.height
        )
        onHover?(label, anchor)
    }

    /// Stops a drag of the bar without moving the taskbar.
    func cancelBarDrag() {
        let wasDragging = isDraggingBar
        barDragStart = nil
        isDraggingBar = false
        if wasDragging { onBarDrag?(.cancelled) }
    }

    /// Opens the menu for a right-click. The smallest region under the pointer that has a menu
    /// wins: an app before the bar it sits on. Returns false when there is no menu there.
    private func showMenu(for event: NSEvent) -> Bool {
        guard let root = contentView else { return false }
        let point = event.locationInWindow
        // The regions are measured from the top left of the window, with y growing downward.
        let fromTop = CGPoint(x: point.x, y: root.bounds.height - point.y)
        var chosen: (region: TaskbarMenuRegistry.Region, items: [TaskbarMenuItem])?
        for region in menuRegistry.regions(at: fromTop) {
            let items = region.items()
            if !items.isEmpty {
                chosen = (region, items)
                break
            }
        }
        guard let (region, items) = chosen else { return false }

        let menu = TaskbarMenuBuilder.menu(items)
        guard menu.numberOfItems > 0 else { return false }
        if let edge = region.edge {
            // Beside the bar, the way the Dock shows its menus, so the menu never covers the bar.
            let origin = TaskbarLayout.menuTopLeft(
                click: convertPoint(toScreen: point), bar: frame, menuSize: menu.size, position: edge
            )
            menu.popUp(positioning: nil, at: origin, in: nil)
        } else {
            menu.popUp(positioning: nil, at: root.convert(point, from: nil), in: root)
        }
        return true
    }
}

/// The outline that shows where a dragged taskbar will land. It never takes a click.
final class TaskbarDragPreview: NSPanel {
    init() {
        super.init(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isFloatingPanel = true
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        hidesOnDeactivate = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        ignoresMouseEvents = true
        isReleasedWhenClosed = false
        animationBehavior = .none
        let view = NSView()
        view.wantsLayer = true
        contentView = view
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    /// Shows the outline at a frame in screen coordinates, in the accent color.
    func show(frame: NSRect, cornerRadius: CGFloat) {
        if let layer = contentView?.layer {
            let accent = NSColor.controlAccentColor
            layer.backgroundColor = accent.withAlphaComponent(0.28).cgColor
            layer.borderColor = accent.withAlphaComponent(0.9).cgColor
            layer.borderWidth = 2
            layer.cornerRadius = cornerRadius
        }
        if self.frame != frame { setFrame(frame, display: true) }
        if !isVisible { orderFrontRegardless() }
    }
}

/// The small window that shows an app's name beside the taskbar while the pointer is on its icon,
/// the way the Dock does. It never takes a click and draws with AppKit only, so it has no SwiftUI
/// sizing to get in the way (see `TaskbarHostingView`).
final class TaskbarLabelPanel: NSPanel {
    private let bubble = TaskbarLabelBubble()

    init() {
        super.init(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isFloatingPanel = true
        // Above the taskbars and the bouncing icons.
        level = NSWindow.Level(rawValue: NSWindow.Level.floating.rawValue + 2)
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .transient]
        hidesOnDeactivate = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        ignoresMouseEvents = true
        isReleasedWhenClosed = false
        animationBehavior = .none
        contentView = bubble
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    /// Shows a name. `place` gets the size the name needs and returns the frame to show it at.
    func show(_ text: String, place: (CGSize) -> CGRect) {
        bubble.text = text
        let frame = place(bubble.fittingSize)
        if self.frame != frame { setFrame(frame, display: true) }
        if !isVisible { orderFrontRegardless() }
    }
}

/// The rounded box with the name inside. Its colors follow light and dark mode.
private final class TaskbarLabelBubble: NSView {
    private let field = NSTextField(labelWithString: "")
    private static let padding = NSSize(width: 10, height: 4)

    var text: String {
        get { field.stringValue }
        set {
            field.stringValue = newValue
            needsLayout = true
        }
    }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        field.font = .systemFont(ofSize: 13)
        field.textColor = .labelColor
        field.lineBreakMode = .byTruncatingTail
        field.maximumNumberOfLines = 1
        field.translatesAutoresizingMaskIntoConstraints = true
        addSubview(field)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("Not used")
    }

    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        guard let layer else { return }
        layer.cornerRadius = 7
        layer.cornerCurve = .continuous
        layer.borderWidth = 1
        effectiveAppearance.performAsCurrentDrawingAppearance {
            layer.backgroundColor = NSColor.windowBackgroundColor.withAlphaComponent(0.96).cgColor
            layer.borderColor = NSColor.separatorColor.cgColor
        }
    }

    override var fittingSize: NSSize {
        let text = field.fittingSize
        // Long names are cut off, so a name never runs across the whole screen.
        let width = min(text.width, 360)
        return NSSize(width: ceil(width + 2 * Self.padding.width), height: ceil(text.height + 2 * Self.padding.height))
    }

    override func layout() {
        super.layout()
        let text = field.fittingSize
        field.frame = NSRect(
            x: Self.padding.width,
            y: ((bounds.height - text.height) / 2).rounded(),
            width: bounds.width - 2 * Self.padding.width,
            height: text.height
        )
    }
}

/// The window that carries the icons that bounce on one taskbar. It covers the taskbar plus the
/// room the icons need above it, so an icon can leave the bar the way it leaves the Dock.
/// It only shows while an icon bounces, and it never takes a click.
final class TaskbarBouncePanel: NSPanel {
    init(rootView: some View) {
        super.init(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isFloatingPanel = true
        // One step above the taskbars, so the bouncing icon covers the spot it left.
        level = NSWindow.Level(rawValue: NSWindow.Level.floating.rawValue + 1)
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        hidesOnDeactivate = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        ignoresMouseEvents = true
        isReleasedWhenClosed = false
        animationBehavior = .none
        let hostingView = TaskbarHostingView(rootView: AnyView(rootView))
        self.hostingView = hostingView
        contentView = hostingView.inContainer()
    }

    /// The view that draws this window's SwiftUI content. It sits inside the content view.
    private(set) var hostingView: TaskbarHostingView?

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// The SwiftUI content of a taskbar window.
///
/// Version 1.4.0 quit when an app was dragged out of the Hidden Apps pop-up onto the taskbar.
/// What happened (measured on macOS 27.2.1, from the crash reports): a hosting view that is a
/// window's content view also looks after the size of that window. When its SwiftUI content
/// changes size inside an animation, it resizes the window itself, in the middle of AppKit's
/// layout of that window. That resize made SwiftUI ask for another constraints update, which
/// AppKit does not allow at that moment. AppKit raised an exception and the app quit. The drag
/// did exactly this: it took an app out of the pop-up, with an animation, while the pop-up was
/// being resized.
///
/// Three things keep that from happening:
/// - The hosting view is never a window's content view. It sits inside a plain view
///   (`inContainer`), so it leaves the window's size alone. The taskbar sets the frame of each
///   of its windows itself.
/// - It has no sizing options, so it does not work out size limits for the window either.
/// - A request for another constraints update that arrives in the middle of one is held back
///   and made on the next turn, when AppKit allows it.
/// See docs/FEASIBILITY.md.
final class TaskbarHostingView: NSHostingView<AnyView> {
    /// True while AppKit is updating this view's constraints.
    private(set) var isInConstraintsPass = false
    /// True while a held-back request waits for the next turn.
    private(set) var hasHeldBackUpdate = false

    required init(rootView: AnyView) {
        super.init(rootView: rootView)
        sizingOptions = []
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("Not used")
    }

    /// Lets taskbar buttons react to the first click even though the app is in the background.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    /// A plain view that holds this view and keeps it the same size. Use it as the window's
    /// content view, so this view is not the content view itself.
    func inContainer() -> NSView {
        let container = NSView(frame: frame)
        container.autoresizesSubviews = true
        frame = container.bounds
        autoresizingMask = [.width, .height]
        container.addSubview(self)
        return container
    }

    override func updateConstraints() {
        duringConstraintsPass { super.updateConstraints() }
    }

    /// Runs the constraints update. Requests for another one that arrive meanwhile are held back.
    func duringConstraintsPass(_ update: () -> Void) {
        let wasInPass = isInConstraintsPass
        isInConstraintsPass = true
        defer { isInConstraintsPass = wasInPass }
        update()
    }

    override var needsUpdateConstraints: Bool {
        get { super.needsUpdateConstraints }
        set {
            guard newValue, isInConstraintsPass else {
                super.needsUpdateConstraints = newValue
                return
            }
            // Asking now is what made AppKit raise its exception. Ask on the next turn instead.
            guard !hasHeldBackUpdate else { return }
            hasHeldBackUpdate = true
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.hasHeldBackUpdate = false
                self.needsUpdateConstraints = true
            }
        }
    }
}
