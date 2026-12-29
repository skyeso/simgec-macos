@main
enum LoginTests {
    static func main() async throws {
        for mask in 0..<16 {
            let policy = LoginPolicy(startedByLogin: mask & 1 != 0, optedIn: mask & 2 != 0,
                                     serviceEnabled: mask & 4 != 0, hasOriginal: mask & 8 != 0)
            precondition(policy.shouldApply == (mask == 15))
        }
        print("Login policy: 16/16 passed")
        try await checkDelay(readyAt:.zero, expected:.zero)
        try await checkDelay(readyAt:.milliseconds(250), expected:.milliseconds(250))
        try await checkDelay(readyAt:.seconds(60), expected:.seconds(4))
        let cancelled = Task {
            try await LoginTiming.waitForMenu(ready:{ false }, elapsed:{ .zero },
                                               pause:{ try await Task.sleep(for:$0) })
        }
        cancelled.cancel()
        do {
            try await cancelled.value
            preconditionFailure("Cancelled login continued")
        } catch is CancellationError {}
        precondition(LoginTiming.refreshInterval(automatic:true) == 0.15)
        precondition(LoginTiming.refreshInterval(automatic:false) == 1.5)
        print("Login timing: ready, delayed, deadline, cancellation, manual and automatic cases passed")
    }

    @MainActor static func checkDelay(readyAt:Duration, expected:Duration) async throws {
        var elapsed: Duration = .zero
        try await LoginTiming.waitForMenu(
            ready:{ elapsed >= readyAt }, elapsed:{ elapsed }, pause:{ elapsed += $0 }
        )
        precondition(elapsed == expected)
    }
}
