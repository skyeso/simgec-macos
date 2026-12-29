// The app must never infer consent from a manual launch or a pre-existing login item.
struct LoginPolicy: Equatable {
    let startedByLogin: Bool
    let optedIn: Bool
    let serviceEnabled: Bool
    let hasOriginal: Bool

    var shouldApply: Bool {
        startedByLogin && optedIn && serviceEnabled && hasOriginal
    }
}

// A normal login should incur no delay when the menu is ready. If the
// system has not started its menu services yet, wait only for readiness.
// A deadline prevents a missing service on a newer OS from blocking startup.
enum LoginTiming {
    static let limit: Duration = .seconds(4)
    static let poll: Duration = .milliseconds(50)
    @MainActor static func waitForMenu(
        ready: () -> Bool,
        elapsed: () -> Duration,
        pause: (Duration) async throws -> Void
    ) async throws {
        while !ready() && elapsed() < limit {
            try Task.checkCancellation()
            try await pause(poll)
        }
        try Task.checkCancellation()
    }

    static func refreshInterval(automatic: Bool) -> Double {
        automatic ? 0.15 : 1.5
    }
}
