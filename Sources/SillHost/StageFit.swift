import Foundation

/// Fit in the existing display before capture starts. Coordinates are Mac points,
/// already resolved from the device viewport and its optional text scale.
@MainActor
enum StageFit {
    /// A rejected AX write may still have moved the window. Keep fatal
    /// errors (permission loss, dead elements and displays) on the throwing path.
    struct Refused: Error {}

    enum Write: Equatable {
        case position(CGPoint)
        case size(CGSize)
    }

    /// The first restore can commit the cross-display move but leave the
    /// staged size behind. Verify after the move, before starting a new capture.
    static func confirmHome(_ home: CGRect, positionOnly: Bool,
                            read: () -> CGRect?, write: (Write) -> Void,
                            pause: () async -> Void = { try? await Task.sleep(for: .milliseconds(25)) }) async -> CGRect? {
        // Allow the window server to finish the original move and any
        // displacement caused by removing the virtual display.
        for _ in 0..<4 { await pause() }
        guard var frame = read() else { return nil }
        if !positionOnly && frame.size != home.size {
            write(.size(home.size))
            for _ in 0..<40 {
                await pause()
                guard let live = read() else { return nil }
                frame = live
                if frame.size == home.size { break }
            }
        }
        // A height change can displace the top edge, including on Word.
        if frame.origin != home.origin {
            write(.position(home.origin))
            for _ in 0..<20 {
                await pause()
                guard let live = read() else { return nil }
                frame = live
                if frame.origin == home.origin { break }
            }
        }
        return frame
    }

    static func place(target: CGRect, display: CGRect,
                      read: () throws -> CGRect, write: (Write) throws -> Void,
                      canResize: Bool = true, sizeRefused: () -> Void = {},
                      axSize: () -> CGSize? = { nil },
                      report: (CGSize?, CGSize, Bool) -> Void = { _, _, _ in },
                      now: () -> ContinuousClock.Instant = { .now },
                      pause: () async throws -> Void = { try await Task.sleep(for: .milliseconds(25)) }) async throws -> CGRect {
        func inside(_ frame: CGRect) -> Bool {
            let overlap = display.intersection(frame)
            return !overlap.isNull && frame.width > 0 && frame.height > 0 &&
                overlap.width * overlap.height >= 0.9 * min(frame.width, display.width) * min(frame.height, display.height)
        }

        // The window server may keep reporting the pre-write frame or an
        // intermediate animation frame. Give unchanged readings time to settle.
        func settle(_ initial: CGRect, until reached: (CGRect) -> Bool) async throws -> CGRect {
            var last = initial
            var still = 0
            for _ in 0..<20 {
                try await pause()
                let frame = try read()
                still = frame == last ? still + 1 : 0
                if (reached(frame) && still >= 1) || (frame != initial && still >= 8) { return frame }
                last = frame
            }
            return last
        }

        var frame = try read()
        // Moving and resizing in one AX burst can leave Finder against the
        // physical display edge. Never resize there. Retry on this same display.
        for _ in 0..<2 where !inside(frame) {
            do { try write(.position(target.origin)) }
            catch is Refused { /* Verify the actual position below. */ }
            frame = try await settle(frame, until: inside)
        }
        guard inside(frame) else { return frame }

        // A height change can shift the top edge while preserving the bottom.
        // Wait for the requested size before correcting the origin. Keep a
        // constrained result until the user requests Fit or changes the panel.
        if canResize && frame.size != target.size {
            let before = frame.size
            do { try write(.size(target.size)) }
            catch is Refused {
                // Never retry a rejected size on rotation. The caller checks
                // containment again before taking a crop.
                frame = try read()
                if inside(frame) { sizeRefused() }
                return frame
            }
            // As in upstream VirtualStage, AX can acknowledge a new size long
            // before Window Server commits it. Position is a separate phase.
            let ax = axSize()
            let taken = ax.flatMap { $0 != before ? $0 : nil }
            let deadline = now().advanced(by: .milliseconds(taken == nil ? 500 : 1000))
            var last = before
            var same = 0
            var settled = false
            repeat {
                frame = try read()
                let size = frame.size
                same = size == last ? same + 1 : 0
                last = size
                let stillnessCounts = taken == nil || size != before
                // A refusal can settle promptly. Give an intermediate animated
                // size the same eight stable samples as the staged move.
                if size == target.size || size == taken ||
                    (stillnessCounts && same >= (size == before ? 3 : 8)) {
                    settled = true
                    break
                }
                if now() >= deadline { break }
                try await pause()
            } while true
            report(ax, frame.size, !settled)
        }
        if frame.origin != target.origin {
            do { try write(.position(target.origin)) }
            catch is Refused { /* Verify the actual position below. */ }
            frame = try await settle(frame) { $0.origin == target.origin }
        }
        return frame
    }
}

/// One selection only. A new pick (even of the same window) is a fresh attempt.
struct StageFailureHold {
    private var window: UInt32?
    private var process: Int32?

    mutating func record(_ id: UInt32, pid: Int32?) {
        window = id
        process = pid
    }

    func blocks(_ id: UInt32, pid: Int32?) -> Bool {
        window == id && process == pid
    }
}
