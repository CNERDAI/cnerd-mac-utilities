# Architecture

CNERD Mac Utilities is one native macOS app made of independent modules. This page explains how the pieces fit.

## The shape of the app

```
CNERDMacUtilitiesApp (SwiftUI App)
 ├─ Window "main"        MainWindowView: sidebar + one settings screen per module
 ├─ MenuBarExtra         quick actions, works while the main window is closed
 └─ AppEnvironment       creates and owns everything below
     ├─ AppSettings          all preferences, stored in UserDefaults
     ├─ PermissionsService   status, requests, and the instructions window for every macOS permission
     ├─ LoginItemService     launch at login (SMAppService)
     ├─ SettingsTransferService   export, import, and undo of the whole setup
     ├─ UpdateService        Check for Updates, the only network connection
     ├─ RecentFoldersService clears Finder's Recent Folders
     ├─ WindowManagerController
     ├─ TaskbarController
     ├─ FinderController
     └─ DesktopController
```

- **`AppEnvironment`** is the single place where services and modules are created and wired together. Views receive it through the SwiftUI environment.
- **`AppSettings`** is an `@Observable` class. Each property writes itself to UserDefaults and posts `appSettingsDidChange`. Views bind to it directly. Controllers listen for the notification and call their own `refresh()`.
- **Module controllers** own all system work for their module and conform to `UtilityModule`, which gives the Dashboard a status line. Views only read controller state and call controller methods.

## Rules the code follows

- Controllers and services are `@MainActor`. C callbacks (hot keys, the event tap) hop to the main actor with `MainActor.assumeIsolated`, because those callbacks are delivered on the main thread.
- Anything that can be a pure function is one: `ScreenGeometry`, `TaskbarLayout`, `TaskbarOrdering`, `TaskbarGrouping`, `TaskbarFitting`, `TaskbarAppScope`, `TaskbarDisplayRules`, `AppTopicClassifier`, `DockBadges`, `DockBounces`. These have unit tests and no system calls.
- Event driven. The app reacts to workspace, screen, and Dock notifications, and to the release of the mouse button while taskbars show apps per display. The timers: a short, bounded one that waits for the Accessibility permission after the person asks for it, and, while a taskbar shows, the looks at the Dock for badges (every two seconds) and for bouncing icons (about twice a second). macOS announces neither. `UpdateService` and `RecentFoldersService` each compare a stored date with the clock once an hour.

## Window Manager

- **`AccessibilityWindowService`** wraps the Accessibility API (`AXUIElement`): find the focused window, read its frame, set its frame.
- **`ScreenGeometry`** works out target frames. Everything is in Accessibility coordinates (origin at the top left of the main display).
- **`WindowManagerController`** remembers, per window, where it was before the app moved it. Maximize on a window that is still where the app put it restores the earlier frame.
- **`HotKeyService`** registers global shortcuts with the system hot key API. No extra permission, no idle cost.
- **`GreenButtonInterceptor`** (beta, off by default) is a `CGEventTap` on left clicks. If the Accessibility API says the click is on a standard zoom or full screen button, the click is held back and the window is maximized instead. If anything is uncertain the click passes through untouched.

## Taskbar & Dock

- **`TaskbarPanel`** is a borderless, non-activating `NSPanel`. There is one per display that should show a taskbar. Its content is the SwiftUI `TaskbarView`.
- **`TaskbarController`** places the panels, keeps the app list current from workspace notifications, saves the order and the kept apps, and handles clicks and the right-click menu.
- **`TaskbarLayout`** turns the settings (edge, icon size, names, name size, and the spacing) into the bar's thickness and frame. The view uses the same numbers, so content always fits.
- **Look and Spacing.** `TaskbarMetrics` (in `Models/TaskbarLook.swift`) holds the five spacing values, the bar length, and the alignment. `AppSettings.taskbarMetrics` builds it from the settings, and `TaskbarLayout`, `TaskbarFitting`, and `TaskbarView` all take it. `TaskbarMetrics.standard` is exactly the spacing every taskbar had before the sliders, and the layout's older entry points (`floating:`) map to it, so the old tests still check the old numbers. `TaskbarStyle` names the three styles, and `TaskbarStyleProfile` is what each one remembers. `AppSettings` keeps the settings in use equal to the profile of the style in use: every change to one of them calls `rememberLook()`, and `applyStyle` saves the style in use, then loads the chosen style's profile in one step, and `AppSettings.carryOverCornerStyle` turns a 1.5.0 Square or Rounded setting into slider values once.
- **Fit to Icons.** `refresh()` fits the apps to the whole room along each edge and stores each display's free area. `layoutBars()` then gives each panel its frame: the whole room, or, with Fit to Icons, the content's length (`TaskbarBarContent.length`) at the chosen alignment. It runs after anything that changes what a bar shows: a refresh, the app list, and the window places. While an app is being dragged with the mouse button down it holds the new frames and checks a few times a second for the end of the drag, because resizing a taskbar window in the middle of a drag is what crashed version 1.4.0.
- **Names on hover.** `.taskbarMenu(edge:label:items:)` also reports a name for its area. `TaskbarPanel` follows the pointer with an always-on tracking area, finds the smallest area under it, and calls `onHover`. `TaskbarController.hover` shows the name in `TaskbarLabelPanel`, a small AppKit window that never takes a click, placed by `TaskbarLayout.hoverLabelFrame`.
- **Bouncing icons and badges.** `DockBadgeReader` reads the Dock's app icons through the Accessibility API: their badges every two seconds, and, about twice a second, where the icons of running apps are. `DockBounces` tells a bouncing icon from the rest by its outer edge. `TaskbarController` turns both into `TaskbarBounce` values (opening, something new, waiting, or bouncing in the Dock), and `TaskbarBouncePanel` draws the moving copy above the bar (`TaskbarBounceOverlay`).
- **Groups.** `TaskbarGroup` is a name plus a list of bundle identifiers. `TaskbarGrouping` holds the rules for moving apps and groups, and `AppTopicClassifier` decides an app's topic from its bundle identifier and declared category. The controller turns the groups into `TaskbarSection` values, which both the taskbar and the App Icon Controls screen draw. While grouping is on, the flat app order is kept equal to the groups laid end to end.
- **App Icon Controls** (`AppIconsSettingsView`) is a second screen for this module: icon size, group switches, and drag and drop arrangement. It has no controller of its own. It calls `TaskbarController`.
- **Quick folders in Finder's taskbar menu.** `FinderController` owns the list: the built-in folders plus the paths in `AppSettings.finderQuickFolders` (`QuickFolders` holds the pure rules). The taskbar does not know the Finder module. `AppEnvironment` hands it a small set of closures (`FinderFolderActions`), and the app cell for Finder puts the folders at the top of its menu.
- **Export and import.** `AppSettings.snapshot()` gives every setting that can move to another Mac as a `SettingsSnapshot`, and `AppSettings.apply(_:)` takes one over in a single step, announcing the change once. `SettingsBackup` is the file: the snapshot plus the version, the Mac's name, and the connected displays, as readable JSON. `SettingsBackup.placing` is the pure rule that finds each per-display setup its display on the importing Mac. `SettingsTransferService` owns the save and open panels, the question before an import, and the undo copy in Application Support. The taskbar's on and off switch is applied through `TaskbarController.switchBar`, so the Dock comes back when an import turns the taskbar off.
- **Full or empty Trash.** `TrashMonitor` tells the taskbar whether the Trash has anything in it. It watches the Dock's own note of the Trash (the `trash-full` preference, which needs no permission) with key-value observing, and asks Finder for the exact count through an Apple Event sent from a background queue, but only when this app was already allowed to control Finder. It never shows a permission prompt and uses no timer.
- **Trash menu.** Empty Trash goes to Finder through Apple Events after the app's own confirmation. The list of disks to eject comes from `FileManager` and is refreshed by mount and unmount notifications.
- **Opening settings from the taskbar.** The taskbar panel never becomes the front window, so `AppNavigation.show` brings the main window forward on the right screen.
- **Hidden apps.** A list of bundle identifiers in the settings. The controller leaves those apps out of the taskbar's sections and shows them in a second `TaskbarPanel` that holds `TaskbarPopupView`, using the same app cells as the bar. `TaskbarLayout` works out the pop-up's size and place. While the pop-up is open, two `NSEvent` monitors watch for clicks elsewhere and close it.
- **Auto-fit.** `TaskbarFitting.fit` takes a bar's length and what has to go on it, and returns the icon size, whether names show, and how many apps stay on the bar. The steps are: hide names, shrink icons down to 16 points, then keep what fits beside a More button. `TaskbarController.content(for:)` runs it for each display and gives `TaskbarView` a `TaskbarBarContent`: the sections that fit, and the apps that did not. The bar's thickness never changes, only what is drawn on it.
- **More pop-up.** The apps that did not fit sit behind the More button. Its pop-up is `TaskbarPopup.moreApps(display:)`, which shares the panel, the view, and the click-elsewhere monitors with Hidden Apps.
- **Apps per display.** `WindowLocator` (in `Services`) reads the public window list and works out which displays each process has windows on. `TaskbarController.refreshWindowLocations` keeps that in `appDisplays`, remembering the last place of an app with no window showing. `TaskbarAppScope.bars(forAppOn:bars:)` decides which taskbars show an app. macOS sends no notice when another app's window moves, so the controller looks again after the mouse button is released (two `NSEvent` monitors, installed only while apps are shown per display) and after an app starts or comes forward. There is no polling, so a window moved without the mouse is picked up at the next click.
- **Right-click menus.** The taskbar does not use SwiftUI's `contextMenu`, because macOS moves such a menu off the screen on a display above the main one (see `docs/FEASIBILITY.md`). A view marks its area with `.taskbarMenu(edge:items:)`. That measures the view's frame with a `GeometryReader`, in the window's own coordinate space, and reports it to the window's `TaskbarMenuRegistry` together with the menu as a list of `TaskbarMenuItem`. `TaskbarPanel.sendEvent` catches right-clicks and Control-clicks, takes the smallest region under the pointer that has a menu, turns the items into an `NSMenu` (`TaskbarMenuBuilder`), and opens it with `popUp(positioning:at:in:)`. On a bar the menu opens beside the bar (`TaskbarLayout.menuTopLeft`). In a pop-up it opens at the pointer.
- **Dragging the bar to another edge.** The bar itself reports its frame to the `TaskbarMenuRegistry` with `isBar` set. A left press on a point that is on the bar and on nothing smaller (`isEmptyBar`) is kept by `TaskbarPanel.sendEvent` and never reaches SwiftUI. Once the pointer has moved 8 points, the panel reports `BarDragPhase` values to `TaskbarController.handleBarDrag`. `TaskbarLayout.dragEdge` picks the edge of the bar's own display the pointer is closest to, with a small margin so the target does not flicker. `TaskbarDragPreview`, a click-through panel, outlines the bar's frame on that edge. Letting go sets `taskbarPosition`, and the usual refresh moves every taskbar.
- **Getting apps onto the bar.** Add Icons opens a file chooser (`chooseAppsToAdd`). Add from Apple Dock reads the Dock's `persistent-apps` preference (`DockInfo.keptApps`, parsed by `DockApp.apps(fromDockTiles:)`) and offers the apps the taskbar does not keep yet. Files dropped on the bar or on an app go to `addDroppedApps`, which keeps the apps among them and places them next to the app they were dropped on. A drag that starts on the taskbar carries text and a drag from Finder carries file URLs, which is how the drop delegates tell them apart.
- **Apps chosen per display.** `TaskbarDisplayRule` (in `Models/TaskbarDisplays.swift`) holds one display's setup: its mode, its chosen apps, and whether the bar keeps its buttons. `TaskbarDisplayRules` has the pure rules for changing the list. Rules are keyed by the display's UUID, because the display number changes between restarts. `TaskbarController.sections(includingEmpty:display:)` returns the chosen apps for such a display and skips groups, hidden apps, and Show Apps On. `content(for:)` tells the view whether to draw the buttons. The Displays section of App Icon Controls (`DisplayAppsSection`) and the Show on Display menu both call the controller.
- **This app's own icon.** macOS serves the small sizes of this app's icon on a light plate. `TaskbarController.makeOwnIcon` draws the `AppLogo` artwork inside `TaskbarLayout.iconBodyRect`, so it matches the size of the icons macOS supplies for other apps.
- **Apple Dock or taskbar.** `TaskbarController.switchBar` is the one place that changes between the two. The menu bar menu, the Dock icon's menu (`AppDelegate.applicationDockMenu`), the settings screen, and the Applications button's menu all call it.
- **Free screen area.** The taskbar sits inside `NSScreen.usableFrame(dockIsHidden:)`. That is `visibleFrame`, except that when the Dock is hidden only the menu bar is subtracted. See `Services/DockInfo.swift` for why.
- **Dock switches** go through System Events (`dock preferences`). Turning the Dock off writes the Dock's `autohide-delay` preference and restarts the Dock. Both are described in `docs/FEASIBILITY.md`. `AppDelegate.applicationWillTerminate` calls `restoreDockForQuit`, which brings a turned-off Dock back and notes that it should go off again at the next launch.
- **Window Manager tie-in.** `AppEnvironment` gives the Window Manager a closure that returns the space each taskbar takes, so maximize and snap stop at its edge.

## Finder Enhancements and Desktop Manager

- **`FinderController`** reads and writes Finder's hidden files preference, asks Finder for its selection through Apple Events, and opens folders with `NSWorkspace`.
- **`CNERDFinderSync`** is a Finder Sync extension inside the app. It adds the Copy Path lines to Finder's right-click menu and runs without the app. `FinderMenuService` is the app's side of it. Both use the path rules in `Shared/PathText.swift`. `Shared/WatchedFolders.swift` names every mounted disk and share, because "/" covers only the startup disk. Finder draws this app's icon in its sidebar on each disk named that way, so `CFBundleIcons` in the app's Info.plist gives it the `externaldrive` symbol to draw.
- **`FinderServicesProvider`** answers the two (Cloud) lines, which are services (`NSServices` in `project.yml`). Finder shows no Finder extension menus in File Provider folders such as iCloud Drive and OneDrive.
- **Search.** `SearchController` owns the window and the Spotlight query. `SearchRanking` holds the pure rules for what fits and in which order.
- **`RecentFoldersService`** presses Finder's Clear Menu command for Recent Folders through the Accessibility API, off the main thread, then looks again to be sure the list is empty. `RecentFoldersRules` decides which menu line that is, by Finder's command names and never by title, and when the daily clearing is due.
- **`DesktopController`** lists the Desktop folder off the main thread and reads display facts from `NSScreen`. It never changes a file.

## Updates

- **`UpdateService`** asks GitHub's public release list for the newest version, on request or at most once a day, and shows the result.
- **`UpdateRules`** holds the pure rules: comparing versions, which release and download addresses count, the checksum, and the signing requirement.
- **`UpdateInstaller`** downloads the installer after a yes and checks its checksum, signature, notarization, and version. A script then swaps the app once it has quit.

## Tests

`CNERDMacUtilitiesTests` covers geometry, taskbar layout and ordering, the spacing and the ready-made looks, Fit to Icons, the place of names on hover, telling bouncing Dock icons apart, auto-fit, apps per display, apps chosen per display, right-click menu placement and building, window locating, groups and topic sorting, shortcuts, sorting, settings storage, the update rules, search ranking, path texts, finding Finder's Clear Menu command, and that every SF Symbol name used exists. Things that need other apps or permissions are on the manual checklist in `docs/FEASIBILITY.md`.
