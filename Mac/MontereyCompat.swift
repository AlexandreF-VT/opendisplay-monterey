import Foundation
import os

// Stand-ins for the macOS 13+ standard-library and os types the sender uses,
// so it can run on macOS 12. A type declared in this module takes precedence
// over an imported one of the same name, so the call sites stay as upstream
// wrote them and later upstream changes merge cleanly.

struct Duration: Comparable, Sendable {
    let nanoseconds: Int64

    var components: (seconds: Int64, attoseconds: Int64) {
        (nanoseconds / 1_000_000_000, nanoseconds % 1_000_000_000 * 1_000_000_000)
    }

    static func seconds(_ value: Int) -> Duration { Duration(nanoseconds: Int64(value) * 1_000_000_000) }
    static func milliseconds(_ value: Int) -> Duration { Duration(nanoseconds: Int64(value) * 1_000_000) }

    static func < (a: Duration, b: Duration) -> Bool { a.nanoseconds < b.nanoseconds }
    static func * (a: Duration, factor: Int) -> Duration { Duration(nanoseconds: a.nanoseconds * Int64(factor)) }
}

/// Monotonic, and it keeps counting while the Mac sleeps, like the original.
enum ContinuousClock {
    struct Instant: Comparable, Sendable {
        let nanoseconds: Int64

        static var now: Instant { ContinuousClock.now }

        static func < (a: Instant, b: Instant) -> Bool { a.nanoseconds < b.nanoseconds }
        static func + (a: Instant, d: Duration) -> Instant { Instant(nanoseconds: a.nanoseconds + d.nanoseconds) }
        static func - (a: Instant, b: Instant) -> Duration { Duration(nanoseconds: a.nanoseconds - b.nanoseconds) }
    }

    static var now: Instant { Instant(nanoseconds: Int64(clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW))) }
}

extension Task where Success == Never, Failure == Never {
    static func sleep(for duration: Duration) async throws {
        try await sleep(nanoseconds: UInt64(max(0, duration.nanoseconds)))
    }
}

final class OSAllocatedUnfairLock<State>: @unchecked Sendable {
    private let lock: UnsafeMutablePointer<os_unfair_lock>
    private var state: State

    init(initialState: State) {
        lock = .allocate(capacity: 1)
        lock.initialize(to: os_unfair_lock())
        state = initialState
    }

    deinit {
        lock.deinitialize(count: 1)
        lock.deallocate()
    }

    func withLock<R>(_ body: (inout State) throws -> R) rethrows -> R {
        os_unfair_lock_lock(lock)
        defer { os_unfair_lock_unlock(lock) }
        return try body(&state)
    }
}
