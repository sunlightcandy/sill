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
        print("StageFit: passed phone scale, panel, crossing, refusal, delayed rotation, constraints and exact fit")
    }
}
