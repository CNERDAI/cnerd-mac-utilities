import Darwin
import Foundation

/// Brings the macOS Dock back if this app stops without quitting normally.
///
/// When this app turns the Dock off and then quits, `applicationWillTerminate` brings the Dock
/// back. A crash, Force Quit, a `kill`, or Xcode's Stop button skips that step, and the Mac was
/// left with no taskbar and no Dock. This starts a tiny shell script in its own session, so it
/// outlives this app. It checks every few seconds whether this app is still running. Once it is
/// gone, and the Dock is still turned off, the script runs the same commands the README lists for
/// bringing the Dock back by hand, and notes that the Dock should go off again at the next launch.
/// After a normal quit the Dock is already back, so the script does nothing.
enum DockGuard {
    /// The script. $1 is this app's process number, $2 its preferences domain, $3 its process name.
    /// If the app is already running again, as after an update, the new copy has its own guard and
    /// looks after the Dock itself, so this one leaves the Dock alone.
    /// The keys match `AppSettings.Key.dockAutoHideBeforeOff` and `.dockOffAgainAtLaunch`.
    private static let script = """
    pid="$1"; domain="$2"; name="$3"
    while /bin/kill -0 "$pid" 2>/dev/null; do /bin/sleep 3; done
    /usr/bin/pgrep -x -U "$(/usr/bin/id -u)" "$name" >/dev/null && exit 0
    delay=$(/usr/bin/defaults read com.apple.dock autohide-delay 2>/dev/null) || exit 0
    /usr/bin/awk -v d="$delay" 'BEGIN { exit !(d + 0 >= 100) }' || exit 0
    hide=false
    [ "$(/usr/bin/defaults read "$domain" dock.autoHideBeforeOff 2>/dev/null)" = "1" ] && hide=true
    /usr/bin/defaults delete com.apple.dock autohide-delay
    /usr/bin/defaults write com.apple.dock autohide -bool "$hide"
    /usr/bin/defaults write "$domain" dock.offAgainAtLaunch -bool true
    /usr/bin/killall Dock
    """

    /// Starts the guard once, as the app starts.
    static func start() {
        guard !AppInfo.isRunningTests, let domain = Bundle.main.bundleIdentifier else { return }
        let args = ["/bin/sh", "-c", script, "cnerd-dock-guard", String(getpid()), domain, ProcessInfo.processInfo.processName]

        var attributes: posix_spawnattr_t?
        posix_spawnattr_init(&attributes)
        defer { posix_spawnattr_destroy(&attributes) }
        // Its own session, so it is not stopped together with this app, and it inherits no open files.
        posix_spawnattr_setflags(&attributes, Int16(POSIX_SPAWN_SETSID | POSIX_SPAWN_CLOEXEC_DEFAULT))

        var actions: posix_spawn_file_actions_t?
        posix_spawn_file_actions_init(&actions)
        defer { posix_spawn_file_actions_destroy(&actions) }
        for fd in [STDIN_FILENO, STDOUT_FILENO, STDERR_FILENO] {
            posix_spawn_file_actions_addopen(&actions, fd, "/dev/null", fd == STDIN_FILENO ? O_RDONLY : O_WRONLY, 0)
        }

        let cArgs = args.map { strdup($0) } + [nil]
        defer { cArgs.forEach { free($0) } }
        var pid: pid_t = 0
        posix_spawn(&pid, "/bin/sh", &actions, &attributes, cArgs, environ)
    }
}
