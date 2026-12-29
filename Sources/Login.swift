import AppKit
import ServiceManagement

@MainActor
enum Login {
    private static let optInKey = "userRequestedLoginRefresh.v1"
    private static let folderKey = "loginAccess.v1"
    private static let service = SMAppService.mainApp
    private static let preferences = UserDefaults.standard

    static var optedIn: Bool { preferences.bool(forKey: optInKey) }
    static var enabled: Bool { service.status == .enabled }
    static var needsApproval: Bool { service.status == .requiresApproval }
    static var menuReady: Bool {
        ["com.apple.MenuBarAgent", "com.apple.accessibility.AXVisualSupportAgent"].allSatisfy { id in
            NSRunningApplication.runningApplications(withBundleIdentifier:id)
                .contains { $0.isFinishedLaunching && !$0.isTerminated }
        }
    }

    static var launchedBySystem: Bool {
        guard let event = NSAppleEventManager.shared().currentAppleEvent,
              event.eventID == AEEventID(kAEOpenApplication) else { return false }
        return event.paramDescriptor(forKeyword: AEKeyword(keyAEPropData))?.enumCodeValue
            == OSType(keyAELaunchedAsLogInItem)
    }

    static func policy(atLogin: Bool) -> LoginPolicy {
        LoginPolicy(startedByLogin: atLogin, optedIn: optedIn,
                    serviceEnabled: enabled, hasOriginal: MenuPreference.canRestore)
    }

    static func showSettings() { SMAppService.openSystemSettingsLoginItems() }

    static func remember(_ folder: URL) throws {
        guard folder.standardizedFileURL.path == MenuPreference.folder.standardizedFileURL.path else {
            throw MenuFailure.location
        }
        // A non-sandboxed, locally signed build may only support a regular bookmark.
        let data = try (try? folder.bookmarkData(options: .withSecurityScope,
                                                includingResourceValuesForKeys:nil, relativeTo:nil))
            ?? folder.bookmarkData(options: [], includingResourceValuesForKeys:nil, relativeTo:nil)
        preferences.set(data, forKey: folderKey)
    }

    static func recalledFolder() throws -> URL {
        guard let data = preferences.data(forKey: folderKey) else { throw MenuFailure.access }
        var stale = false
        let url = try (try? URL(resolvingBookmarkData:data, options:[.withoutUI,.withoutMounting,.withSecurityScope],
                                relativeTo:nil, bookmarkDataIsStale:&stale))
            ?? URL(resolvingBookmarkData:data, options:[.withoutUI,.withoutMounting],
                   relativeTo:nil, bookmarkDataIsStale:&stale)
        guard url.standardizedFileURL.path == MenuPreference.folder.standardizedFileURL.path else {
            throw MenuFailure.location
        }
        return url
    }

    static func enable(folder: URL) throws {
        guard MenuPreference.canRestore else { throw MenuFailure.backup }
        try remember(folder)
        do {
            if !enabled && !needsApproval { try service.register() }
            guard enabled || needsApproval else { throw MenuFailure.login }
            preferences.set(true, forKey:optInKey)
        } catch {
            if !optedIn { preferences.removeObject(forKey:folderKey) }
            throw error
        }
    }

    static func disable() throws {
        guard optedIn else { return }
        // Stop authorizing writes even if macOS cannot remove the registration right now.
        preferences.removeObject(forKey:optInKey)
        preferences.removeObject(forKey:folderKey)
        if enabled || needsApproval { try service.unregister() }
    }
}
