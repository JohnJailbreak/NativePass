import Foundation

/// The simulation has no UI, file system, or network dependencies.
/// Positions use a 480 by 270 field with the origin at the bottom left.
struct Point: Equatable {
    var x: Double
    var y: Double

    init(_ x: Double, _ y: Double) {
        self.x = x
        self.y = y
    }

    func distance(to other: Point) -> Double {
        hypot(x - other.x, y - other.y)
    }

    func towards(_ other: Point, fraction t: Double) -> Point {
        Point(x + (other.x - x) * t, y + (other.y - y) * t)
    }

    var onField: Point {
        Point(min(450, max(102, x)), min(217, max(53, y)))
    }
}

struct PassingDrill {
    enum Phase { case ready, aiming, inFlight, dead }
    enum Result: String {
        case complete = "Complete"
        case touchdown = "Touchdown"
        case interception = "Intercepted"
        case miss = "Incomplete"
        case sack = "Sacked"
    }
    static let passer = Point(73, 135)
    static let goalLine = 399.0
    static let attempts = 5
    static let pocket = 4.8
    private(set) var phase = Phase.ready
    private(set) var outcome: Result?
    private(set) var points = 0
    private(set) var gained = 0
    private(set) var attempt = 1
    private(set) var completions = 0
    private(set) var clock = 0.0
    private(set) var target = Point(228, 184)
    private var airTime = 0.0
    private var flightDuration = 1.0

    var fraction: Double { min(1, airTime / flightDuration) }
    var ball: Point { Self.passer.towards(target, fraction: fraction) }
    var height: Double { 4 * fraction * (1 - fraction) * 34 }
    var finalPlay: Bool { attempt == Self.attempts }

    func receivers(at time: Double) -> [Point] {
        let swap = attempt.isMultiple(of: 2) ? -1.0 : 1.0
        let x = min(437, 121 + 73 * time)
        let cut = min(1.0, max(0, (time - 1.3) / 1.25))
        let inside = min(1.0, max(0, (time - 2.1) / 1.5))
        return [Point(x, 135 + swap * (47 + 23 * cut)),
                Point(min(436, 123 + 65 * time), 135 - swap * (56 - 43 * inside))]
    }

    func defenders(at time: Double) -> [Point] {
        let shift = Double(attempt - 1) * 1.26
        return [Point(206, 135 + 72 * sin(time * 2.15 + shift)),
                Point(310, 135 - 70 * sin(time * 1.84 + shift)),
                Point(415, 135 + 71 * cos(time * 1.57 + shift))]
    }

    mutating func aim(at p: Point) {
        guard phase == .ready || phase == .aiming else { return }
        phase = .aiming
        target = p.onField
    }

    mutating func release(at p: Point) {
        guard phase == .aiming else { return }
        target = p.onField
        flightDuration = 0.16 + Self.passer.distance(to: target) / 410
        airTime = 0
        phase = .inFlight
    }

    /// Small steps keep interception checks stable across frame rates.
    mutating func advance(_ delta: Double) {
        guard delta.isFinite && delta > 0 else { return }
        var remaining = delta
        while remaining > 0 && (phase == .aiming || phase == .inFlight) {
            let step = min(remaining, 1.0 / 120)
            remaining -= step
            clock += step
            if phase == .aiming {
                if clock >= Self.pocket { finish(.sack) }
                continue
            }
            airTime += step
            if height < 13 && defenders(at: clock).contains(where: { $0.distance(to: ball) < 12 }) {
                finish(.interception)
            } else if fraction >= 1 {
                let nearest = receivers(at: clock).min { $0.distance(to: ball) < $1.distance(to: ball) }
                if let receiver = nearest, receiver.distance(to: ball) <= 21 {
                    let td = receiver.x >= Self.goalLine
                    let yards = Int((min(Self.goalLine, receiver.x) - Self.passer.x) / 8.15)
                    finish(td ? .touchdown : .complete, award: td ? 60 : max(1, yards))
                } else {
                    finish(.miss)
                }
            }
        }
    }

    private mutating func finish(_ result: Result, award: Int = 0) {
        outcome = result
        phase = .dead
        gained = award
        points += award
        if award > 0 { completions += 1 }
    }

    /// A cancelled gesture replays the same snap, preserving earlier stats.
    mutating func resetSnap() {
        guard phase != .dead else { return }
        phase = .ready
        airTime = 0
        clock = 0
    }

    mutating func nextPlay() {
        guard phase == .dead && !finalPlay else { return }
        attempt += 1
        phase = .ready
        outcome = nil
        gained = 0
        resetSnap()
    }
}
