import Foundation

func throwPass(_ aim: Point, wait: Double, fps: Int = 60) -> PassingDrill {
    var game = PassingDrill()
    game.aim(at: aim)
    game.advance(wait)
    game.release(at: aim)
    for _ in 0..<(fps * 2) { game.advance(1.0 / Double(fps)) }
    return game
}
precondition(Point(600, -1).onField == Point(450, 53))
var drive = PassingDrill()
drive.release(at: Point(100, 90))
precondition(drive.phase == .ready)
drive.aim(at: Point(270, 160))
drive.advance(0.5)
drive.resetSnap()
precondition(drive.clock == 0 && drive.phase == .ready && drive.attempt == 1)
for play in 1...PassingDrill.attempts {
    drive.aim(at: Point(220, 100))
    drive.advance(5)
    precondition(drive.outcome == .sack && drive.points == 0)
    drive.nextPlay()
    precondition(drive.attempt == min(play + 1, PassingDrill.attempts))
}
precondition(drive.finalPlay && drive.phase == .dead)
for fps in [30, 60, 120] {
    var first = throwPass(Point(174, 182), wait: 0.3, fps: fps)
    precondition(first.outcome == .complete && first.points > 0 && first.completions == 1)
    let points = first.points
    first.nextPlay()
    precondition(first.points == points && first.attempt == 2 && first.outcome == nil)
    precondition(throwPass(Point(206,182), wait: 0.65, fps: fps).outcome == .interception)
    let td = throwPass(Point(425,122), wait: 3.6, fps: fps)
    precondition(td.outcome == .touchdown && td.points == 60)
    precondition(throwPass(Point(112,54), wait: 0, fps: fps).outcome == .miss)
}
print("Passing drill checks passed")
