import Foundation

/// Fit in the existing display before capture starts. Coordinates are Mac points,
/// already resolved from the device viewport and its optional text scale.
@MainActor
enum StageFit {
    enum Write: Equatable {
        case position(CGPoint)
        case size(CGSize)
    }

    static func place(target: CGRect, display: CGRect,
                      read: () throws -> CGRect, write: (Write) throws -> Void,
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
            try write(.position(target.origin))
            frame = try await settle(frame, until: inside)
        }
        guard inside(frame) else { return frame }

        // A height change can shift the top edge while preserving the bottom.
        // Wait for the requested size before correcting the origin. Keep a
        // constrained result until the user requests Fit or changes the panel.
        if frame.size != target.size {
            try write(.size(target.size))
            frame = try await settle(frame) { $0.size == target.size }
        }
        if frame.origin != target.origin {
            try write(.position(target.origin))
            frame = try await settle(frame) { $0.origin == target.origin }
        }
        return frame
    }
}
