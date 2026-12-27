# Changelog

Every release is listed here, newest first. The version comes from `Config/Version.xcconfig`
and is changed with `./version.sh`. See "Versions and releases" in the README.

## 1.8.0 (not released yet)

### New

- **Permissions page.** Every macOS permission the app uses is on one page, with its state, an Allow or Manage button, and the switches of the features that use it. The same permission row shows on the pages of those features.
- **Allow Window Control in the menu bar icon.** Shows while Window Manager is on and macOS does not allow it yet.

### Fixed

- **Request Access did nothing you could see.** macOS stays silent when it holds an earlier refusal, and does not tell the app. The button is now called Allow. It always opens the right list in System Settings, and this app shows its own small window with the steps, which changes to Done once access is on.
- On macOS 27.3 and later, access to only some apps is shown as "Some apps only" and no longer as allowed.
- The green button option stops watching clicks if the Accessibility permission is taken away while the app runs.

### Notes

- Only you can turn a permission on or off, in System Settings. macOS lets no app do that for itself.
- If the Accessibility switch already looks on and windows still do not move, turn it off and on again. The approval can belong to an older copy of the app.

## 1.7.1 (2026-12-25)

### Fixed

- **Copy Path and Copy Path with File Name now show on external drives, disk images, and network shares.** In 1.7.0 they showed only on the Mac's own disk. A disk or share connected later is picked up by itself.

### New

- **Copy Path in cloud folders.** Finder hides the right-click lines of other apps inside iCloud Drive, OneDrive, and similar folders. For those there are two more lines, Copy Path (Cloud) and Copy Path with File Name (Cloud). Finder lists them with its services: at the bottom of the right-click menu, or in its Services submenu when there are many. Files that are only in the cloud are not downloaded.

### Notes

- The two cloud lines show for every file and folder, not only in cloud folders, because macOS cannot limit a service to some folders. Turn them off in System Settings > Keyboard > Keyboard Shortcuts > Services > Files and Folders.
- The cloud lines need this app. macOS opens it if it is not running.
- Finder draws one plain drive picture in its sidebar for every disk these lines work on, so a Time Machine disk shows that picture and not its clock. If a disk shows the app's icon after updating from a test version, restart Finder.
- In a cloud folder, a right-click on the empty part of the window has no Copy Path line.

## 1.7.0 (2026-12-23)

### New

- **Copy Path in Finder's right-click menu.** Right-click a file or folder in Finder for Copy Path (the folder it is in) and Copy Path with File Name (the full path). Right-click the empty part of a Finder window to copy that folder's path. A switch in Finder Enhancements turns both off.
- **Search.** Right-click Finder on the taskbar and choose Search, or use Search in the menu bar icon. Type a few letters of an app, a file, or a folder. Return opens it, Command-Return shows it in Finder, Escape closes the window.
- **Clear Finder's Recent Folders.** Finder keeps a growing list of folders in the menu of its icon in the Apple Dock. Clear Now empties it, and Keep Finder's Recent Folders Cleared does so once a day while the app runs. The switch is off until you turn it on. It also empties Go > Recent Folders in Finder, because it is the same list, and it can't be undone. The folders themselves are not touched. Needs the Accessibility permission.
- **Check for Updates.** In General Settings, the menu bar icon, and the app menu. The app asks GitHub for the newest release and, after you say yes, downloads it, checks that it is genuine, installs it, and opens again. It also looks by itself at most once a day, which a switch turns off.

### Changed

- **The app now makes one network connection: the update check.** It goes to this project's releases on GitHub. No account, no telemetry, and nothing about you or your settings is sent. Earlier versions made no network connections at all.

### Fixed

- The macOS Dock no longer comes back when the app is quit and opened again within a few seconds.

### Notes

- Version 1.6.2 and earlier cannot update themselves. Install 1.7.0 by hand once. Later versions can come through Check for Updates.
- macOS decides where the Copy Path lines sit in Finder's menu. If they are missing, turn on the CNERD Mac Utilities extension in System Settings.
- The Recent Folders switch is part of an exported settings file.

## 1.6.2 (2026-11-29)

### Fixed

- **The white border around the app icon in the Dock.** macOS 26 and later put an icon in the older format on a light plate. The icon is now in Apple's new icon format, so the Dock, Finder, and the app switcher show it edge to edge, the way the taskbar always did. The artwork is the same.

### Notes

- macOS 14 and 15 get the classic icon from the same artwork.
- If the Dock still shows the old icon after updating, quit the app and open it again. macOS keeps icons in a cache.

## 1.6.1 (2026-11-29)

### Changed

- **Each style remembers its own settings.** Change anything while Windows Taskbar is chosen and it stays with Windows Taskbar. The same goes for Apple Dock and Custom. Choosing a style brings back what you set for it, also after a restart. Moving a slider no longer switches you to Custom.
- **Reset resets only the chosen style.** The button now reads Reset Windows Taskbar, Reset Apple Dock, or Reset Custom, and leaves the other styles alone. Custom resets to the Windows numbers.
- **What a style remembers:** Bar Length, Alignment, the five spacing sliders, the Applications button, Show App Names, and Glass Background. Icon size, position, and the apps themselves belong to no style.

### Notes

- Nothing changes on update. The look you have now becomes what your current style remembers. Custom starts as a copy of the look in use the first time you choose it.
- What each style remembers travels in a settings file.

## 1.6.0 (2026-11-28)

### New

- **Look and Spacing.** A new section in Taskbar & Dock with five sliders: Icon Spacing, Bar Padding, End Padding, Edge Gap, and Corner Radius. The taskbar follows each slider as you drag it. Reset Spacing puts the Windows numbers back.
- **Two ready-made looks.** Windows Taskbar runs edge to edge, the way the taskbar always has. Apple Dock is short, centered, rounded, and floats a few points off the edge, with names on hover and no Applications button. Moving a slider makes the look Custom.
- **Fit to Icons.** The bar can be only as long as what is on it, and it grows and shrinks as apps open and quit, like the Dock. Full Width is still there.
- **Alignment.** Left, center, or right (top, center, or bottom on a side bar). With Full Width, Center puts the buttons and apps together in the middle.
- **Turn off the Applications button.** A switch under Apps on the Taskbar. Every app's right-click menu now ends with Taskbar & Dock Settings, so the settings stay one right-click away.
- **App names on hover.** Point at an icon and its name shows beside the taskbar, like the Dock. It works while another app is in front. A switch turns it off.
- **Icons bounce when an app needs you.** When an app bounces in the Dock to ask for you, such as a finished download or a question in the background, its taskbar icon bounces for as long as the Dock's does, and stops when you go to the app.

### Notes

- Nothing changes on update. A taskbar set to Square Edges keeps the Windows look, and one set to Rounded Edges keeps its 6 point gap and 14 point corners, now as slider values. The Edges picker is gone.
- The new settings travel in a settings file. A file from 1.5.0 still imports, and a file from 1.6.0 still opens in 1.5.0 with the closest shape.
- Bouncing along with the Dock needs the Accessibility permission, like the badges. The Dock does not announce a bounce, so the taskbar asks the Dock where its running apps' icons are about twice a second while a taskbar shows. That took the app's idle use from 0.1% to 0.3% of one core on the test Mac. Turn off Bounce Icons to stop it.
- With Fit to Icons, a taskbar never changes size while an app is being dragged across it. It takes its new length once the mouse button is up.
- Windows keep clear of the whole edge the taskbar is on, even when the bar is short, the way they keep clear of the Dock.
- The Apple Dock look is close to the real Dock, not identical: the Dock draws its own glass, and the taskbar has no hover magnification.

## 1.5.0 (2026-11-28)

### New

- **Icons bounce, like in the Dock.** An app's icon bounces while the app opens. It bounces three times when the app has something new for you, which the taskbar tells from the app's badge going up. This app's own icon bounces while one of its windows waits for an answer behind another app. The icon leaves the bar the way it leaves the Dock: up from a bottom bar, down from a top bar, sideways from a side bar.
- **Badges.** The taskbar shows the red badge the Dock shows on an app, such as the number of unread messages. Badges also show in the Hidden Apps and More pop-ups.
- **Two new switches** in Taskbar & Dock, under Apps on the Taskbar: Bounce Icons and Show Badges. Both are on at first, and both travel in a settings file.

### Fixed

- **The app quit when an app was dragged out of Hidden Apps onto the taskbar.** The taskbar's windows let SwiftUI resize them in the middle of the drag, which macOS does not allow. The taskbar now sizes its windows itself. Dragging the last hidden app out, which closes the pop-up under the pointer, is safe too.
- **Add Icons opened behind other windows.** The chooser now opens in front of the windows of whatever app is in front. The same goes for Add Folder in Finder's menu and for the Empty Trash question.
- **The rest of the app stood still while a chooser was open.** A chooser opened from a taskbar menu no longer holds up the taskbar's own housekeeping.
- **The Mac could be left with no taskbar and no Dock.** The Show Taskbar switch turned the taskbar off without bringing back a Dock that was turned off. It now goes through the same switch as Bar in Use. The Dock also comes back whenever no taskbar is showing, for example with Other Displays Only and the other display unplugged. Turn Off the macOS Dock is only available while a taskbar shows.
- **The Dock comes back after a crash or Force Quit.** Before, only a normal quit brought it back. A small guard process now does it when the app stops any other way, including Xcode's Stop button.

### Notes

- Badges are read from the Dock through the Accessibility permission. Without it, no badges show and icons only bounce while an app opens.
- macOS does not tell other apps when an app asks for attention, so an app that bounces in the Dock without changing its badge does not bounce on the taskbar.
- The Dock is asked for its badges every two seconds, and only while the taskbar shows.

## 1.4.0 (2026-11-15)

### New

- **Quick folders in Finder's right-click menu.** Right-click Finder on the taskbar and the menu starts with your quick folders: Home, Documents, Downloads, Desktop, and Applications. One click opens the folder in Finder.
- **Add your own folders.** Choose Add Folder in that menu, or in Finder Enhancements, and pick any folder, or several at once. Remove them again in Finder Enhancements. Removing only takes the folder off the list.
- Your added folders are part of a settings file, so they move to another Mac with Export and Import.

### Notes

- The folders show in Finder's menu only while Finder Enhancements is on.
- The app never looks inside your folders. Finder opens them.

## 1.3.0 (2026-11-15)

### New

- **Export and import your settings.** General Settings has a new Back Up and Transfer section. Export saves your whole setup to one file: the taskbar with its apps and groups, the per-display setup, the keyboard shortcuts, and every switch. Import that file on another Mac to get the same setup. Your current settings are saved first, and Undo Last Import puts them back.
- **The CNERD AI logo** is on the Dashboard, in About, and at the bottom of the sidebar. It has a dark version for light appearance and a white version for dark appearance.
- **Names and Trademarks.** About now ends with a short note, and a button opens the full one.

### License

- **The source code is now under the Apache License 2.0.** Versions 1.0.0 through 1.2.1 were released under the MIT license and stay that way. You can still use, change, and share the code.
- **The artwork is not open source.** The CNERD AI logo, the app icon, and the other images are copyright CNERD AI, all rights reserved. See `Artwork/LICENSE.md`. A changed version of the app needs its own name and its own artwork.
- New `NOTICE` file, and an updated `TRADEMARKS.md`.

### Notes

- Permissions and Launch at Login are not part of a settings file. macOS asks for those on each Mac.
- A settings file never says whether the Dock was turned off, so an import cannot leave a Mac without a Dock.

## 1.2.1 (2026-11-15)

### Taskbar

- **The Trash shows full or empty.** With something in the Trash, the taskbar shows a full Trash, the same as the Dock. Empty it and the picture goes back to an empty Trash. The app reads the Dock's own note of the Trash, which needs no permission. Once the app is allowed to control Finder (the first time you use Empty Trash or Copy Path), it also asks Finder for the exact count. It never asks for a new permission for this.

## 1.2.0 (2026-11-14)

### Taskbar

- **Drag the taskbar to another edge.** Press and hold an empty part of the taskbar and drag toward the left, right, top, or bottom of the screen. An outline shows where it will land.
- **Right-click an empty part of the taskbar** for its menu: Add Icons, Add from Apple Dock, Position on Screen, Taskbar & Dock Settings, App Icon Controls, and Switch to Apple Dock. The Applications button has the same menu.
- **Add Icons.** Pick apps in a file chooser to keep them on the taskbar.
- **Add from Apple Dock.** Brings over the apps kept in the Apple Dock, one at a time or all at once.
- **Drop apps from Finder** onto the taskbar to keep them there. Dropped between two apps, they land in that spot.

### Safer

- If this app turned the macOS Dock off, the Dock now comes back when the app quits, and goes off again at the next launch. Quitting can no longer leave a Mac with no Dock and no taskbar.
- The README says how to remove the app and how to bring the Dock back by hand.

## 1.1.0 (2026-11-14)

Not published on its own. Everything in it is part of 1.2.0.

### Taskbar

- **Apps chosen per display.** In App Icon Controls, each display's taskbar can follow Show Apps On or show only the apps you choose for it. Chosen apps show whether they are running or not. Add them with Add App, by dragging, or with Show on Display in the right-click menu. A switch brings back the Applications, Hidden Apps, and Trash buttons on that bar.
- **Show Apps On.** With a taskbar on more than one display, each taskbar can show every app, or only the apps that have a window on its display.
- **Auto-fit.** When the apps do not fit, the taskbar hides the names, then shrinks the icons, then puts the rest behind a "+N" button with a pop-up.
- **App groups.** Apps can sit in groups with a line between them. They are sorted by topic the first time, and you can rename, add, delete, and reorder groups.
- **App Icon Controls.** A new screen to set the icon size, arrange apps and groups by dragging, and add apps.
- **Hidden apps.** Tuck running apps behind a Hidden Apps button that shows how many are running.
- **Apple Dock or taskbar.** One switch goes between this app's taskbar and the Apple Dock, and back.
- **Icon size slider** from 16 to 72 points, in place of small, medium, and large.
- **Right-click menus** on the Applications button (settings, switch to the Apple Dock) and on the Trash (open, empty, eject disks).

### Fixed

- Right-click menus on a display above the main display flashed and closed. macOS was moving the menu off the screen. The taskbar now shows its own menus, just beside the bar, on every display.
- This app's icon no longer shows a light border on the taskbar.
- Switches in the settings keep their color while the window is in the background.

### Other

- App logo above the CNERD AI link in the sidebar, an I Have Donated switch, and a trademark notice.
- The sidebar shows the version with its build number.
- Versioning: one version file, `./version.sh`, a build number that goes up on every build, and a release script that will not reuse a version.

## 1.0.0 (2026-11-12)

First public release. Free and open source under the MIT license.

- **Window Manager:** Windows-style maximize and restore, left half, right half, center, global keyboard shortcuts, and an optional green button maximize (beta).
- **Taskbar & Dock:** a taskbar on all displays, the main display, or the other displays, on any edge. Reorder apps, keep apps, Trash, Dock-style right-click menu, and switches for the real Dock.
- **Finder Enhancements:** show hidden files, copy the path of the Finder selection, quick folders.
- **Desktop Manager:** read-only Desktop file list and display information.
