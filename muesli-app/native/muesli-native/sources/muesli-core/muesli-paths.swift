// ───────────────────────────────────────────────────────────────
// MODULE: Muesli Paths
// ───────────────────────────────────────────────────────────────
import Foundation

public enum MuesliPaths {
    public static func defaultSupportDirectoryURL(appName: String = "Muesli") -> URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support", isDirectory: true)
            .appendingPathComponent(appName, isDirectory: true)
    }

    public static func defaultDatabaseURL(appName: String = "Muesli") -> URL {
        defaultSupportDirectoryURL(appName: appName).appendingPathComponent("muesli.db")
    }
}

public enum MuesliNotifications {
    public static let dataDidChange = Notification.Name("com.muesli.dataChanged")

    public static func postDataDidChange() {
        DistributedNotificationCenter.default().post(name: dataDidChange, object: nil)
    }
}

/// The notice a second process (the command line) sends after it wrote the dictionary of
/// config.json, so the running app takes the new words in before its next save of any setting.
public enum DictionaryChanges {
    public static let crossProcessDidChange = Notification.Name("com.muesli.dictionaryChanged")

    public static func postAcrossProcesses() {
        DistributedNotificationCenter.default().post(name: crossProcessDidChange, object: nil)
    }
}
