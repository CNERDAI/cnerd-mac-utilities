import Foundation

/// The folders the Finder extension asks Finder to show its menu in.
///
/// "/" covers only the startup disk. Finder leaves the menu out on external drives, disk images,
/// and network shares unless each one is named itself. Naming "/Volumes" is not enough.
enum WatchedFolders {
    static func all(volumes: [URL]) -> Set<URL> {
        var folders: Set<URL> = [URL(fileURLWithPath: "/", isDirectory: true)]
        for volume in volumes where volume.isFileURL {
            folders.insert(URL(fileURLWithPath: PathText.path(volume), isDirectory: true))
        }
        return folders
    }
}
