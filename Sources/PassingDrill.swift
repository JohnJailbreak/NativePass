import Foundation

// A drag is in 270-high GUI units. Football coordinates use the 2600 × 540
// room, 20 units per yard. Y increases up in SpriteKit, down in the web game.
struct Point: Equatable {
    var x: Double
    var y: Double
    init(_ x: Double, _ y: Double) { self.x = x; self.y = y }
    static let zero = Point(0, 0)
    static func + (l: Point, r: Point) -> Point { Point(l.x + r.x, l.y + r.y) }
    static func - (l: Point, r: Point) -> Point { Point(l.x - r.x, l.y - r.y) }
    static func * (p: Point, m: Double) -> Point { Point(p.x * m, p.y * m) }
    var length: Double { hypot(x, y) }
    var unit: Point { length > 0 ? self * (1 / length) : .zero }
    func rotated(degrees: Double) -> Point {
        let a = degrees * .pi / 180
        return Point(x * cos(a) - y * sin(a), x * sin(a) + y * cos(a))
    }
}

enum PassMode: String {
    case normal = "NORMAL", bullet = "BULLET", lob = "LOB"
    func cycled(extended: Bool) -> PassMode {
        switch self {
        case .normal: return .bullet
        case .bullet: return extended ? .lob : .normal
        case .lob: return .normal
        }
    }
}

// Port of the non-kicking movement loop. One tick is exactly 1/60 s.
// The same step advances the visible ball, predicts catches and draws aim dots.
struct Flight {
    var ground: Point
    var heading: Point
    var speed: Double
    var vertical: Double
    var height: Double
    var tick = 0

    mutating func step() {
        speed *= 0.986
        vertical -= 0.08
        height += vertical
        ground = ground + heading * speed
        tick += 1
    }

    static func distance(_ speed: Double, _ vz: Double, _ height: Double) -> Double {
        var v = speed, z = vz, h = height, distance = 0.0
        for _ in 0..<300 {
            if h <= 0 { break }
            v *= 0.986
            z -= 0.08
            h += z
            distance += v
        }
        return distance
    }

    var projectedCatch: Point {
        var f = self
        while f.height > 0 && f.tick < 300 {
            f.step()
            if f.vertical < 0 && f.height < 12 { break }
        }
        return f.ground
    }

    func dots(skill: Int) -> [Flight] {
        var f = self
        var result = [Flight]()
        let limit = -0.15 * Double(skill)
        while f.height > 0 && f.tick < 300 && result.count < 10 + skill {
            f.step()
            if f.vertical <= limit { break }
            if f.tick.isMultiple(of: 3) { result.append(f) }
        }
        return result
    }
}

struct Arm {
    let strength: Int
    let skill: Int
    let fullSpeed: Double
    let maxRange: Double
    let lobRange: Double
    // Standing QB hand position, 7 sprite pixels at 2x.
    static let hand = 14.0

    init(strength: Int, skill: Int = 8) {
        let s = min(10, max(1, strength))
        self.strength = s
        self.skill = min(10, max(1, skill))
        let excess = max(0, Double(s - 6))
        let rating = min(Double(s), 6) + excess / (1 + 0.75 * excess)
        let range = 360 + 360 * (rating - 1) / 6
        let power = Self.solve(distance: range, arc: 0.35, height: 1)
        let cap = min(720, Flight.distance(power, power * 0.35, 1))
        fullSpeed = power
        maxRange = cap
        lobRange = cap + 40 + 60 * Double(s - 1) / 9
    }

    private static func solve(distance: Double, arc: Double, height: Double) -> Double {
        var low = 0.0, high = 30.0
        for _ in 0..<30 {
            let mid = (low + high) / 2
            if Flight.distance(mid, mid * arc, height) > distance { high = mid }
            else { low = mid }
        }
        return low
    }

    func launch(from origin: Point, pull: Point, mode: PassMode, error: Double = 0) -> Flight {
        let drag = min(100, pull.length)
        let speed = drag * (fullSpeed / 100)
        let hand = Self.hand
        var v = speed, z = v * 0.35
        if mode == .bullet {
            v *= 1.2
            z = v * 0.35 * 0.5
        } else if mode == .lob {
            let standard = Flight.distance(speed, speed * 0.35, hand)
            let full = Flight.distance(fullSpeed, fullSpeed * 0.35, hand)
            let ratio = drag >= 100 ? 1 : min(1, standard / max(1, full))
            v = Self.solve(distance: lobRange * ratio, arc: 0.52, height: hand)
            z = v * 0.52
        }
        let cap = mode == .lob ? lobRange : maxRange
        if Flight.distance(v, z, hand) > cap {
            var low = 0.0, high = 1.0
            for _ in 0..<24 {
                let mid = (low + high) / 2
                if Flight.distance(v * mid, z * mid, hand) > cap { high = mid }
                else { low = mid }
            }
            v *= low
            z *= low
        }
        return Flight(ground: origin, heading: pull.unit.rotated(degrees: error),
                      speed: v, vertical: z, height: hand)
    }
}

// Input remains in screen space throughout the dropback and camera pan.
struct Pull {
    let anchor: Point
    private(set) var vector = Point.zero
    private(set) var armed = false
    private(set) var mode = PassMode.normal
    init(at p: Point) { anchor = p }

    mutating func move(_ touch: Point) {
        vector = anchor - touch
        if vector.length > 20 { armed = true }
    }
    mutating func cycle(extended: Bool) {
        if armed { mode = mode.cycled(extended: extended) }
    }
    var keeper: Bool {
        vector.length < 20 || vector.unit.x < cos(100 * Double.pi / 180)
    }
    mutating func lift(_ touch: Point) {
        // When there was no held aim, the lift itself supplies the flick.
        // Otherwise keep the previously held point, even if lift rolled forward.
        if !armed { move(touch) }
    }
}

struct Route {
    var points: [Point]
    var continuesDownfield: Bool
}

struct Runner {
    var pos: Point
    var velocity = Point.zero
    var waypoint = 1
    var facing = 1.0
    var stride = 0.0
    init(_ p: Point, facing: Double = 1) { pos = p; self.facing = facing }

    mutating func chase(_ target: Point, acceleration: Double, adjustingToBall: Bool = false) {
        let d = target - pos
        let fraction = adjustingToBall ? min(1, max(0.25, d.length / 40)) : min(1, d.length / 16)
        let force = d.unit * (acceleration * fraction)
        velocity = (velocity + Point(force.x, force.y * 0.75)) * 0.94
        pos = pos + velocity
        stride += velocity.length
        if abs(velocity.x) > 0.18 { facing = velocity.x > 0 ? 1 : -1 }
    }

    mutating func follow(_ route: Route, acceleration: Double) {
        while waypoint < route.points.count && (route.points[waypoint] - pos).length < 13 {
            waypoint += 1
        }
        if waypoint < route.points.count {
            chase(route.points[waypoint], acceleration: acceleration)
        } else if let end = route.points.last {
            chase(route.continuesDownfield ? Point(2440, end.y) : end, acceleration: acceleration)
        }
    }
}

struct PassingDrill {
    enum Phase { case ready, aiming, inFlight, running, dead }
    enum Outcome: String {
        case complete = "COMPLETE", touchdown = "TOUCHDOWN", pick = "INTERCEPTED"
        case miss = "INCOMPLETE", sack = "SACK", keeper = "QB RUN", out = "OUT OF BOUNDS"
    }
    static let playNames = ["Verticals", "Post dig", "Flood", "Slants", "Drive"]
    static let line = 1800.0
    static let snap = Point(1740, 240)
    static let goal = 2300.0
    static let step = 1.0 / 60
    static let routeSpeeds = [0.147, 0.138, 0.124, 0.147, 0.142]
    let scrimmage: Double
    let pressure: Int
    let pace: Double
    let contested: Bool
    let scheme: Int
    var defender: Int?
    private var manual = Point.zero
    private var dive = 0, evade = 0, freeze = 0, leap = 0
    private var fatigue = 0
    var handoff = false
    var returning = false
    var outOfBounds = false
    var tackling: Bool { leap > 0 }
    var diving: Bool { dive > 0 }
    var takeoff: Point { Point(scrimmage - 60, 240) }

    let arm: Arm
    let live: Bool
    let extended: Bool
    let concept: Int
    let routes: [Route]
    private(set) var phase = Phase.ready
    private(set) var result: Outcome?
    private(set) var qb = Runner(PassingDrill.snap)
    private(set) var receivers: [Runner]
    private(set) var coverage: [Runner]
    private(set) var pull: Pull?
    private(set) var flight: Flight?
    private(set) var aim: Flight?
    private(set) var dots = [Flight]()
    private(set) var landing = Point.zero
    private(set) var ticks = 0
    private(set) var releasedAt = 0
    private(set) var carrier: Int? // -1 is the quarterback, 0...3 are eligible receivers.
    private(set) var gained = 0
    private var runAge = 0
    private var runHeading = Point(1, 0)
    private var leftover = 0.0
    private var cachedVector = Point.zero
    private var cachedMode = PassMode.normal
    var mode: PassMode { pull?.mode ?? .normal }
    var ballSpot: Point {
        if let c = carrier { return c == -1 ? qb.pos : receivers[c].pos }
        return flight?.ground ?? qb.pos
    }

    init(concept: Int = 0, strength: Int = 8, live: Bool = false, extended: Bool = false,
         yard: Int = 75, contest: Bool = false, difficulty: Int = 1, scheme: Int = 0,
         accuracy: Int = 8, speed: Int = 7, edge: Int = 0) {
        self.live = live
        self.extended = extended
        self.contested = contest
        self.scheme = scheme
        let line = 300 + 20 * Double(yard)
        scrimmage = line
        qb = Runner(Point(line - 60, 240))
        pressure = contest ? max(124, 325 - difficulty*32 - (scheme == 3 ? 60 : 0) + edge*6) : 300
        pace = contest ? 0.88 + Double(speed)*0.018 : 1
        arm = Arm(strength: strength, skill: accuracy)
        self.concept = concept
        var paths = Self.play(concept, line: line)
        if contest {
            paths.append(Route(points: [Point(line-135,240),Point(line-55,240),Point(line-25,150),Point(line+72,96)], continuesDownfield: true))
        }
        routes = paths
        receivers = paths.map { Runner($0.points[0]) }
        coverage = live ? [Runner(Point(line+90,352), facing: -1), Runner(Point(line+90,129), facing: -1),
                           Runner(Point(line+180,242), facing: -1), Runner(Point(line+310,280), facing: -1)] : []
        if contest && live {
            coverage += [Runner(Point(line+80,298),facing:-1),Runner(Point(line+80,185),facing:-1)]
        }
    }

    mutating func giveBall(returnKick: Bool = false) {
        guard phase == .ready, receivers.count == 5 else { return }
        handoff = true
        returning = returnKick
        carrier = 4
        if returnKick {
            receivers[4] = Runner(Point(scrimmage,240))
            for i in coverage.indices {
                coverage[i] = Runner(Point(scrimmage + 550 + Double(i%2)*110, 98 + 54*Double(i)), facing: -1)
            }
        }
        phase = .running
    }

    mutating func select(_ i: Int) {
        guard coverage.indices.contains(i) else { return }
        defender = i
        manual = .zero
    }
    mutating func switchPlayer() {
        if let i = coverage.indices.filter({ $0 != defender }).min(by: {
            (coverage[$0].pos-ballSpot).length < (coverage[$1].pos-ballSpot).length
        }) { select(i) }
    }
    mutating func control(_ dir: Point) { manual = dir.unit }
    mutating func tackle() {
        if leap == 0 && freeze == 0 { leap = 17 }
    }
    mutating func moveRunner(_ flick: Point) {
        guard phase == .running && dive == 0 else { return }
        var impulse = Point.zero
        if abs(flick.y) > abs(flick.x) {
            let power = max(1.4, 4.8 - Double(fatigue)/15)
            impulse = Point(0, flick.y < 0 ? -power : power)
            evade = 9
            fatigue = 50
        } else if flick.x > 0 {
            dive = 18
            impulse = Point(3,0)
        } else {
            impulse = Point(-2.8,0)
        }
        if let i = carrier {
            if i < 0 { qb.velocity = impulse }
            else { receivers[i].velocity = impulse }
        }
        runHeading = Point(1,0)
    }

    // A CPU read projects each route to the likely catch tick, then chooses
    // the most open receiver and solves for the needed pull.
    mutating func snapCPU(run: Bool) {
        if run { giveBall(); return }
        touchDown(Point(300,140))
        drag(Point(245,140))
    }
    mutating func throwCPU() {
        guard phase == .aiming else { return }
        var best = -Double.infinity
        var aimPoint = Point(135,60)
        for i in receivers.indices {
            var runner = receivers[i]
            for _ in 0..<47 { runner.follow(routes[i], acceleration: Self.routeSpeeds[i]*pace) }
            let target = Point(min(2390,runner.pos.x), min(395,max(85,runner.pos.y)))
            let d = target - qb.pos
            let space = coverage.map { ($0.pos-target).length }.min() ?? 120
            let score = min(150,space) + min(270,d.x)*0.18 - max(0,d.length-arm.maxRange)
            if score > best && d.x > 20 { best = score; aimPoint = d }
        }
        var low = 20.01, high = 100.0
        for _ in 0..<9 {
            let mid = (low+high)/2
            let trial = arm.launch(from: .zero, pull: Point(mid,0), mode: .normal)
            if trial.projectedCatch.x < aimPoint.length { low = mid } else { high = mid }
        }
        let touch = Point(300,140) - aimPoint.unit*high
        drag(touch)
        lift(touch)
    }

    // Four releases. Depth is measured from the line in yards, lateral cuts
    // in room units. The first point is the receiver's alignment.
    private static func play(_ index: Int, line: Double) -> [Route] {
        let plays = [
            ["go","seam","seam","go"], ["post","dig","slant","flat"],
            ["go","out","flat","drag"], ["quick","quick","quick","quick"],
            ["deepDig","drag","go","flat"]
        ]
        let ys = [365.0, 300, 187, 115]
        return (0..<4).map { i -> Route in
            let y = ys[i], side = y > 240 ? -1.0 : 1.0
            let far = side < 0 ? 95.0 : 385.0
            var path = [Point(line - (i == 1 || i == 2 ? 33 : 12), y)]
            func add(_ depth: Double, _ yy: Double) {
                path.append(Point(line + depth * 20, min(396, max(84, yy))))
            }
            var keepsGoing = false
            let name = plays[index][i]
            switch name {
            case "go", "seam":
                add(name == "go" ? 16 : 12, y); keepsGoing = true
            case "post": add(4.5, y); add(12, y + side * 110); keepsGoing = true
            case "slant", "quick":
                let depth = name == "slant" ? 4.0 : 3.0
                add(name == "slant" ? 1.25 : 0.75, y)
                add(depth, y + side * 78); add(depth + 2, far)
            case "dig", "deepDig":
                let depth = name == "dig" ? 3.75 : 5.75
                add(depth, y); add(depth, far)
            case "flat": add(1, y - side * 18); add(2, y - side * 70)
            case "out": add(7, y); add(7, y - side * 65)
            default: add(1.75, y + side * 32); add(1.75, far)
            }
            return Route(points: path, continuesDownfield: keepsGoing)
        }
    }

    mutating func touchDown(_ point: Point) {
        guard phase == .ready else { return }
        pull = Pull(at: point)
    }

    mutating func drag(_ point: Point) {
        guard phase == .ready || phase == .aiming else { return }
        pull?.move(point)
        if pull?.armed == true { phase = .aiming; refreshGuide() }
    }

    mutating func secondFinger() {
        guard phase == .aiming else { return }
        pull?.cycle(extended: extended)
        refreshGuide()
    }

    private mutating func refreshGuide() {
        guard let p = pull, p.vector.length >= 20 else {
            aim = nil; dots = []; return
        }
        if aim != nil && p.vector == cachedVector && p.mode == cachedMode { return }
        cachedVector = p.vector
        cachedMode = p.mode
        let f = arm.launch(from: .zero, pull: p.vector, mode: p.mode)
        aim = f
        // Dot positions are relative to the QB, so the dropback moves the arc.
        dots = f.dots(skill: arm.skill)
    }

    mutating func lift(_ point: Point, errorOverride: Double? = nil) {
        guard phase == .ready || phase == .aiming, var p = pull else { return }
        p.lift(point)
        guard p.armed else { pull = nil; return }
        pull = p
        dots = []
        aim = nil
        releasedAt = ticks
        if p.keeper {
            carrier = -1
            phase = .running
            qb.velocity = .zero
            return
        }
        var error = 0.0
        if let specified = errorOverride {
            error = specified
        } else if live && Double.random(in: 0..<1) < (p.mode == .lob ? 0.31 : 0.08) {
            error = (Bool.random() ? 1.0 : -1.0) * Double.random(in: 1.2...2.8)
        }
        let f = arm.launch(from: qb.pos, pull: p.vector, mode: p.mode, error: error)
        flight = f
        landing = f.projectedCatch
        phase = .inFlight
    }

    mutating func steer(_ direction: Point) {
        if phase == .running && direction.length > 5 { runHeading = direction.unit }
    }

    mutating func cancelGesture() {
        guard phase == .aiming || phase == .ready else { return }
        if contested {
            pull = nil
            dots = []
            aim = nil
            if phase == .aiming { carrier = -1; phase = .running }
        } else {
            self = PassingDrill(concept: concept, strength: arm.strength, live: live, extended: extended)
        }
    }

    mutating func advance(_ dt: Double) {
        guard dt.isFinite && dt > 0 && phase != .ready && phase != .dead else { return }
        leftover += dt
        while leftover + 1e-10 >= Self.step && phase != .dead {
            leftover -= Self.step
            tick()
        }
    }

    private mutating func tick() {
        ticks += 1
        if phase == .aiming {
            qb.chase(Point(takeoff.x - 64, takeoff.y), acceleration: 0.104)
            qb.facing = 1
            if live && ticks >= pressure { end(.sack, at: qb.pos); return }
        }
        if phase == .running {
            runAge += 1
            if fatigue > 0 { fatigue -= 1 }
            if evade > 0 { evade -= 1 }
            if dive > 0 {
                dive -= 1
                if dive == 0 { end(handoff || carrier == -1 ? .keeper : .complete, at: ballSpot); return }
            }
            if let i = carrier {
                let destination = ballSpot + runHeading * 100
                if i == -1 { qb.chase(destination, acceleration: 0.107) }
                else { receivers[i].chase(destination, acceleration: 0.138 * pace) }
            }
        }
        let air = phase == .inFlight
        for i in receivers.indices where carrier != i {
            let d = (landing - receivers[i].pos).length
            if air && d < 100 {
                receivers[i].chase(landing, acceleration: Self.routeSpeeds[i]*pace, adjustingToBall: true)
            } else {
                receivers[i].follow(routes[i], acceleration: Self.routeSpeeds[i]*pace)
            }
        }
        for i in coverage.indices {
            let pos = coverage[i].pos
            let target: Point
            if defender == i && freeze > 0 { continue }
            if defender == i && leap > 0 {
                target = air ? landing : ballSpot
            } else if defender == i && manual.length > 0.01 {
                target = pos + manual * 70
            } else if phase == .running { target = ballSpot }
            else if air && (landing - pos).length < 148 { target = landing }
            else if scheme == 1 && i < 5 {
                target = receivers[i].pos + Point(14,0)
            } else if scheme == 2 && i < 4 {
                target = Point(scrimmage+220,105+Double(i)*88)
            } else if scheme == 3 && i == 2 {
                target = qb.pos
                if (pos-qb.pos).length < 17 && !air { end(.sack, at:qb.pos); return }
            } else if i > 3 {
                target = receivers[i-3].pos + Point(35,0)
            } else if i < 2 {
                let receiver = receivers[i == 0 ? 0 : 3].pos
                target = Point(max(scrimmage + 52, receiver.x + 25), receiver.y + (i == 0 ? -19 : 19))
            } else if i == 2 {
                target = Point(scrimmage + 130 + 20 * sin(Double(ticks) / 48), 240 + 45 * sin(Double(ticks) / 42))
            } else {
                target = Point(scrimmage + 310 + min(180, Double(ticks) * 0.65), 252 + 59 * cos(Double(ticks) / 60))
            }
            let base = i == 2 ? 0.103 : 0.127
            let boost = defender == i ? (leap > 0 ? 1.9 : 1.15) : (contested ? min(1.2, 0.80 + 60/Double(pressure)) : 1)
            coverage[i].chase(target, acceleration: base*boost)
            coverage[i].pos.y = max(69,min(411,coverage[i].pos.y))
        }
        if freeze > 0 { freeze -= 1 }
        if leap > 0 {
            leap -= 1
            if leap == 0 && !air { freeze = 40 }

        }
        if phase == .running {
            let pos = ballSpot
            if pos.x >= Self.goal { end(.touchdown, at: pos); return }
            let tackled = runAge > 7 && evade == 0 && coverage.indices.contains {
                if defender == $0 && freeze > 0 { return false }
                return (coverage[$0].pos - pos).length < (defender == $0 && leap > 0 ? 31 : 17)
            }
            outOfBounds = pos.y < 72 || pos.y > 408
            if pos.y < 72 || pos.y > 408 || tackled || pos.x < 110 || runAge >= (contested ? 1200 : (live ? 300 : 66)) {
                end(handoff || carrier == -1 ? .keeper : .complete, at: pos)
            }
            return
        }
        guard air, var f = flight else { return }
        f.step()
        flight = f
        let ball = f.ground
        if ball.y < 72 || ball.y > 408 || ball.x > 2500 { end(.out); return }
        if coverage.indices.contains(where: {
            let jumping = defender == $0 && leap > 0
            return f.height <= (jumping ? 47 : 30) && (coverage[$0].pos - ball).length < (jumping ? 26 : 14.5)
        }) {
            end(.pick, at:ball); return
        }
        // Detect a catch during flight, including a low bullet on the way past.
        // The landing window rejects a receiver far in front of a deep pass.
        if f.vertical < 0 && f.height <= 30 {
            for i in receivers.indices {
                let pos = receivers[i].pos
                if (pos - ball).length <= 19 && (pos - landing).length <= 100 {
                    carrier = i
                    if pos.x >= Self.goal { end(.touchdown, at: pos) }
                    else { phase = .running }
                    return
                }
            }
        }
        if f.height <= 1 || f.tick >= 300 { end(.miss) }
    }

    private mutating func end(_ outcome: Outcome, at pos: Point? = nil) {
        phase = .dead
        result = outcome
        if let p = pos { gained = Int(((min(Self.goal, p.x) - scrimmage) / 20).rounded()) }
        dots = []
    }
}
