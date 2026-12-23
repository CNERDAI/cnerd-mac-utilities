# Contributing

Thanks for helping. A few rules keep the app small and trustworthy.

## Ground rules

1. **Public APIs only.** No private frameworks, no code injection, nothing that needs System Integrity Protection off.
2. **Write down the gray areas.** If a feature depends on an undocumented preference key, notification, or command-line argument, add it to `docs/FEASIBILITY.md` with the limit and the fallback.
3. **No dependencies.** Swift, SwiftUI, and AppKit cover everything so far.
4. **Every module can be switched off,** and does nothing while off.
5. **Ask for a permission only when a feature needs it,** and only after the person clicks something.
6. **One network connection, no telemetry.** Check for Updates (`UpdateService`, `UpdateInstaller`) asks this project's GitHub releases for the newest version and downloads it after a yes. It sends nothing about the person or the Mac, and the daily check can be turned off. Nothing else may connect to anything.
7. **No timers that poll.** React to notifications and events. The few exceptions are listed under "Behavior rules that apply everywhere" in `docs/FEASIBILITY.md`, each with its reason.

## Code style

- Swift 6 language mode with strict concurrency. Controllers are `@MainActor`.
- Views never call system APIs. They read state from a module controller and call its methods.
- Pure rules (geometry, layout, ordering) live in `Models/` or as static functions, with unit tests.
- Plain comments that explain why, not what.

## Before you open a pull request

```bash
./build.sh test
```

All tests must pass with no compiler warnings. `./build.sh` raises the build number in `Config/Version.xcconfig` on every build. Leave the version itself alone: it is raised with `./version.sh` when a release is made. Add tests for new pure logic. For anything that touches other apps' windows, the Dock, or Finder, say in the pull request what you tried by hand and on which macOS version.

## Adding a module

1. Add a case to `SidebarItem` (title, symbol, tint, summary) and include it in `SidebarItem.modules`.
2. Add its preferences to `AppSettings`.
3. Create a controller in `Modules/<Name>/` that conforms to `UtilityModule`.
4. Create it in `AppEnvironment` and add it to `modules`.
5. Add a screen in `Views/Settings/` and route to it in `MainWindowView.detail(for:)`.
6. Run `xcodegen generate`.

By contributing you agree that your work is released under the Apache License 2.0, the same as the rest of the code. The CNERD AI and CNERD Mac Utilities names, logos, and artwork are not part of that license. See [TRADEMARKS.md](TRADEMARKS.md) and [Artwork/LICENSE.md](Artwork/LICENSE.md).
