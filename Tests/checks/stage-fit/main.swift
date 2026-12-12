import Foundation

@main
struct StageFitCheck {
    @MainActor
    static func main() async throws {
        let screen = CGRect(x: 2048, y: 0, width: 1664, height: 1694)
        let home = CGRect(x: 857, y: 332, width: 848, height: 530)
        func target(_ json: String) throws -> CGRect {
            let v = try JSONDecoder().decode(Viewport.self, from: Data(json.utf8))
            let size = VirtualDisplaySize.windowSize(panel: CGSize(width: v.width, height: v.height),
                                                      scale: v.scale.map { CGFloat($0) }, own: home.size)
            return CGRect(origin: CGPoint(x: 2048, y: 30), size: size)
        }
        let phone = try target(#"{"width":424,"height":265,"scale":0.5,"fps":120}"#)
        let fold = try target(#"{"width":750,"height":832,"fitWindowID":14574,"fps":120}"#)
        precondition(phone.size == home.size && fold.size == CGSize(width: 750, height: 832))

        var frame = home
        var writes: [StageFit.Write] = []
        // First cross-display move clamped to the physical screen. A second
        // move lands and only then may the window be resized.
        let placed = try await StageFit.place(target: fold, display: screen, read: { frame }, write: { change in
            writes.append(change)
            switch change {
            case .position(let origin): frame.origin = writes.count == 1 ? CGPoint(x: 1200, y: 289) : origin
            case .size(let size):
                precondition(screen.contains(frame))
                frame.size = size
                frame.origin.y = 112
            }
        }, pause: {})
        precondition(placed == fold)
        precondition(writes == [.position(fold.origin), .position(fold.origin), .size(fold.size), .position(fold.origin)])

        // No successful crossing: never resize the real window.
        frame = home
        writes = []
        let refused = try await StageFit.place(target: fold, display: screen, read: { frame },
                                               write: { writes.append($0) }, pause: {})
        precondition(refused == home && writes == [.position(fold.origin), .position(fold.origin)])

        // A delayed resize with intermediate reads preserves the bottom edge.
        frame = CGRect(x: 2048, y: 30, width: 832, height: 750)
        writes = []
        var ticks = 0
        let portrait = try await StageFit.place(target: fold, display: screen, read: { frame }, write: { change in
            writes.append(change)
            if case .position(let origin) = change {
                precondition(frame.size == fold.size)
                frame.origin = origin
            }
        }, pause: {
            ticks += 1
            if ticks == 2 { frame = CGRect(x: 2048, y: 63, width: 784, height: 799) }
            if ticks == 7 { frame = fold.offsetBy(dx: 0, dy: 9) }
        })
        precondition(portrait == fold && writes == [.size(fold.size), .position(fold.origin)])

        // A fixed minimum size is accepted after one size write, also on iPhone.
        for target in [phone, fold] {
            frame = CGRect(x: 2048, y: 30, width: 1000, height: 735)
            writes = []
            let result = try await StageFit.place(target: target, display: screen, read: { frame }, write: {
                writes.append($0)
                frame.size.height = target.height
            }, pause: {})
            precondition(result.width == 1000 && result.height == target.height)
            precondition(writes == [.size(target.size)])
        }
        frame = fold
        let unchanged = try await StageFit.place(target: fold, display: screen, read: { frame },
                                                write: { _ in fatalError("unexpected write") }, pause: {})
        precondition(unchanged == fold)
        // A fixed window accepts a move but never a size, including when an AX
        // position write reports failure despite a successful live move.
        let fixed = CGRect(x: 733, y: 108, width: 900, height: 568)
        for known in [true, false] {
            frame = fixed
            writes = []
            var positionOnly = known
            let staged = try await StageFit.place(target: fold, display: screen, read: { frame }, write: { change in
                writes.append(change)
                if case .position(let point) = change { frame.origin = point }
                throw StageFit.Refused()
            }, canResize: !known, sizeRefused: { positionOnly = true }, pause: {})
            precondition(positionOnly && staged.size == fixed.size && screen.contains(staged))
            precondition(writes == (known ? [.position(fold.origin)] : [.position(fold.origin), .size(fold.size)]))
            for i in 0..<10 {
                let unchanged = try await StageFit.place(target: i.isMultiple(of: 2) ? phone : fold,
                    display: screen, read: { frame }, write: { _ in fatalError("unexpected write on zoom") },
                    canResize: !positionOnly, pause: {})
                precondition(unchanged == staged)
            }
        }
        frame = fixed
        writes = []
        let stayed = try await StageFit.place(target: fold, display: screen, read: { frame }, write: {
            writes.append($0)
            throw StageFit.Refused()
        }, pause: {})
        precondition(stayed == fixed && writes == [.position(fold.origin), .position(fold.origin)])
        var hold = StageFailureHold()
        hold.record(27557, pid: 10)
        for _ in 0..<10 { precondition(hold.blocks(27557, pid: 10)) }
        precondition(!hold.blocks(14574, pid: 11) && !hold.blocks(34250, pid: 12))
        precondition(!hold.blocks(27557, pid: 13))
        hold = StageFailureHold()
        precondition(!hold.blocks(27557, pid: 10))
        // A busy AX service can commit the move after it stops answering.
        frame = fixed
        ticks = 0
        writes = []
        let late = try await StageFit.place(target: fold, display: screen, read: { frame }, write: {
            writes.append($0)
            throw StageFit.Refused()
        }, canResize: false, pause: {
            ticks += 1
            if ticks == 6 { frame.origin = fold.origin }
        })
        precondition(late.origin == fold.origin && writes == [.position(fold.origin)])
        print("StageFit: fixed-size, move refusal, delayed AX, ten zooms and window isolation passed")

        // Word has left the stage but still has the phone size. A delayed
        // height change shifts its top edge before the final position write.
        frame = CGRect(x: 1129, y: 200, width: 750, height: 832)
        writes = []
        ticks = 0
        let returned = await StageFit.confirmHome(home, positionOnly: false, read: { frame }, write: {
            writes.append($0)
            if case .position(let point) = $0 { frame.origin = point }
        }, pause: {
            ticks += 1
            if ticks == 32 { frame.size = home.size; frame.origin.y += 302 }
        })
        precondition(returned == home && writes == [.size(home.size), .position(home.origin)])
        let exact = await StageFit.confirmHome(home, positionOnly: false, read: { home },
                                               write: { _ in fatalError() }, pause: {})
        let gone = await StageFit.confirmHome(home, positionOnly: false, read: { nil },
                                              write: { _ in fatalError() }, pause: {})
        precondition(exact == home && gone == nil)
        frame = CGRect(origin: fold.origin, size: fixed.size)
        writes = []
        let fixedHome = await StageFit.confirmHome(fixed, positionOnly: true, read: { frame }, write: {
            writes.append($0)
            frame.origin = fixed.origin
        }, pause: {})
        precondition(fixedHome == fixed && writes == [.position(fixed.origin)])
        frame = CGRect(origin: home.origin, size: CGSize(width: 1000, height: 832))
        writes = []
        ticks = 0
        let limited = await StageFit.confirmHome(home, positionOnly: false, read: { frame },
                                                write: { writes.append($0) }, pause: { ticks += 1 })
        precondition(limited == frame && ticks <= 44 && writes == [.size(home.size)])

        // Deterministic Window Server clock. The old frame may change its
        // origin without committing the AX size.
        enum Missing: Error { case window }
        for (name, delay, accepted, expected) in [
            ("delayed", 700, Optional(fold.size), 700),
            ("timeout", 1100, fold.size, 1000),
            ("refused", 1100, home.size, 50),
            ("unreadable", 1100, nil, 50),
            ("clamped", 700, CGSize(width: 1000, height: 832), 700),
            ("missing", 100, fold.size, 100)
        ] {
            let start = ContinuousClock.now
            var elapsed = 0
            var reads = 0
            var timeout: Bool?
            writes = []
            frame = phone
            do {
                let result = try await StageFit.place(target: fold, display: screen, read: {
                    if name == "missing" && elapsed >= delay { throw Missing.window }
                    return frame
                }, write: { change in
                    writes.append(change)
                    if case .position(let point) = change { frame.origin = point }
                }, axSize: {
                    precondition(writes == [.size(fold.size)])
                    reads += 1
                    return accepted
                }, report: { _, actual, expired in
                    timeout = expired
                    precondition(elapsed == expected && actual == frame.size, "\(name) at \(elapsed) ms")
                }, now: { start.advanced(by: .milliseconds(elapsed)) }, pause: {
                    elapsed += 25
                    precondition(elapsed <= 1100)
                    if elapsed == 50 && name == "delayed" { frame.origin.y += 10 }
                    if elapsed == delay { frame.size = accepted ?? home.size }
                })
                precondition(name != "missing" && timeout == (name == "timeout"))
                precondition(result.size == (delay <= 1000 ? accepted : home.size))
            } catch Missing.window {
                precondition(name == "missing" && elapsed == expected && timeout == nil)
            }
            precondition(reads == 1 && writes.filter { if case .size = $0 { return true }; return false }.count == 1)
            print("StageFit simulation: \(name) size wait \(expected) ms")
        }
        print("StageFit: passed phone scale, panel, crossing, refusal, delayed rotation, constraints and exact fit")
    }
}
