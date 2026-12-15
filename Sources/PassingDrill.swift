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

    var projectedCatch: Point { atCatch.ground }

    var atCatch: Flight {
        var f = self
        while f.height > 0 && f.tick < 300 {
            f.step()
            if f.vertical < 0 && f.height < 12 { break }
        }
        return f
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
        updateStride()
    }

    // Run sprites have six frames at 8 fps. GameMaker slows their image
    // clock below walking speed and starts a fresh cycle from a standstill.
    var runFrame: Int { Int(stride * 8 / 60) % 6 }
    mutating func updateStride() {
        let speed = velocity.length
        stride = speed < 0.1 ? 0 : stride + min(1,speed)
        if abs(velocity.x) > 0.1 { facing = velocity.x > 0 ? 1 : -1 }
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

// passConcepts, expandedConceptGroup, formationPoints and customRoutePoints
// in offense-rework.js. Convert the original downward Y axis to SpriteKit.
enum Playbook {
    static let formations = ["Spread Gun","Trips Shotgun","Ace / Singleback","Pistol H-Back",
                             "Spread Empty","Gun Bunch","I-Form Flex","Gun Stack",
                             "Pistol Sniffer","Empty Double Stack"]
    static let templates: [(name:String,group:Int,weight:Int,pattern:String)] = [
        ("Verticals", 2, 7, "streak seam seam streak"),
        ("Post dig", 2, 7, "post dig1 slant flat"),
        ("Flood", 1, 7, "streak out3 flat drag"),
        ("Slants", 0, 7, "quick_slant quick_slant quick_slant quick_slant"),
        ("Drive", 1, 7, "dig2 drag streak flat"),
        ("Stick", 0, 7, "hitch out1 slant flat"),
        ("Bench", 0, 7, "out2 out1 out2 out1"),
        ("Spacing", 0, 7, "spacing_sit spacing_sit spacing_sit flat"),
        ("Mesh", 1, 7, "mesh_low mesh_high out2 corner"),
        ("Quick outs", 0, 2, "out1 out2 slant drag"),
        ("Curl flat", 0, 7, "dig1 flat drag slant"),
        ("Levels", 1, 7, "dig1 dig3 flat drag"),
        ("Comeback", 1, 7, "comeback flat slant drag"),
        ("Vertical mix", 2, 2, "streak post corner dig2"),
        ("Shallow cross", 1, 7, "drag dig2 streak flat"),
        ("Mesh sit", 0, 2, "mesh_low mesh_high hitch out2"),
        ("Slant flat", 0, 7, "quick_slant flat quick_slant hitch"),
        ("Smash", 1, 7, "smash hitch drag flat"),
        ("Scissors", 2, 7, "corner post out1 drag"),
        ("Double move", 1, 2, "sluggo inout drag hitch"),
        ("Snag", 1, 7, "corner short_comeback flat quick_slant"),
        ("Dagger", 2, 7, "seam dig2 drag hitch"),
        ("Whip", 0, 2, "inout quick_slant out1 drag"),
        ("Drive mesh", 1, 2, "mesh_low mesh_high dig1 flat"),
        ("Sail", 1, 7, "streak corner flat drag"),
        ("Quick game", 0, 2, "short_comeback quick_slant out1 drag"),
        ("Quick stick out", 0, 2, "short_comeback out1 flat quick_slant"),
        ("Double speed out", 0, 2, "out1 out1 quick_slant flat"),
        ("Double quick slant", 0, 7, "quick_slant quick_slant out1 drag"),
        ("Short snag", 0, 2, "short_comeback quick_slant out2 flat"),
        ("Slant return", 0, 2, "quick_slant slant inout flat"),
        ("Quick spacing", 0, 7, "spacing_sit spacing_sit spacing_sit out1"),
        ("Angle spacing", 0, 2, "short_comeback angle quick_slant flat"),
        ("Quick cross out", 0, 2, "drag out1 out2 short_comeback"),
        ("Quick cross flat", 0, 2, "drag quick_slant flat dig1"),
        ("Quick drive", 0, 2, "drag slant out1 flat"),
        ("Double flat", 0, 2, "flat flat quick_slant short_comeback"),
        ("Quick bench", 0, 7, "out1 out2 quick_slant flat"),
        ("Quick dig out", 0, 2, "dig1 quick_slant out1 flat"),
        ("Shallow whip", 0, 2, "inout drag flat short_comeback"),
        ("Quick return", 0, 2, "inout short_comeback quick_slant out1"),
        ("Short curl cross", 0, 2, "dig1 short_comeback drag out1"),
        ("Slant out switch", 0, 2, "slant slant2 out1 out2"),
        ("Double short out", 0, 2, "out1 out1 short_comeback drag"),
        ("Quick pivot", 0, 2, "inout out1 flat quick_slant"),
        ("Short cross levels", 0, 2, "drag dig1 short_comeback flat"),
        ("Bench cross", 1, 2, "out2 out3 drag flat"),
        ("Bench return", 1, 2, "out2 out3 short_comeback quick_slant"),
        ("Dig flat", 1, 2, "dig1 dig2 flat short_comeback"),
        ("Dig out", 1, 2, "dig1 dig2 out1 drag"),
        ("Double dig", 1, 2, "dig2 dig2 quick_slant flat"),
        ("Deep levels", 1, 2, "dig3 dig1 dig2 flat"),
        ("Levels cross", 1, 2, "dig2 dig1 drag out2"),
        ("Cross comeback", 1, 2, "comeback drag out1 flat"),
        ("Comeback levels", 1, 2, "comeback dig2 short_comeback flat"),
        ("Curl dig", 1, 2, "dig2 dig1 out2 flat"),
        ("Curl drag", 1, 2, "dig1 dig2 drag out2"),
        ("Corner flat", 1, 2, "corner out1 flat drag"),
        ("Corner curl", 1, 2, "corner dig1 out2 drag"),
        ("Corner slant", 1, 2, "corner slant out2 short_comeback"),
        ("Corner dig", 1, 2, "corner dig1 out1 quick_slant"),
        ("Double corner", 1, 2, "corner corner out1 flat"),
        ("Post flat", 1, 2, "post out2 flat drag"),
        ("Post curl", 1, 2, "post dig1 out1 drag"),
        ("Post cross", 1, 2, "post drag dig1 out2"),
        ("Post out", 1, 2, "post out3 quick_slant flat"),
        ("Sail cross", 1, 2, "corner out3 drag short_comeback"),
        ("Sail return", 1, 2, "smash inout out3 drag"),
        ("Split levels", 1, 2, "dig3 out3 short_comeback drag"),
        ("Split outs", 1, 2, "out3 out2 dig1 quick_slant"),
        ("Return drive", 1, 2, "inout dig1 drag flat"),
        ("Return corner", 1, 2, "inout corner out2 quick_slant"),
        ("Double return", 1, 2, "inout inout dig1 flat"),
        ("Cross switch", 1, 2, "slant2 drag dig2 short_comeback"),
        ("Slant dig switch", 1, 2, "slant2 dig2 out3 flat"),
        ("Staggered cross", 1, 2, "drag dig3 out1 quick_slant"),
        ("Post streak", 2, 2, "post streak out2 flat"),
        ("Deep over", 2, 2, "post dig3 drag flat"),
        ("Deep scissors", 2, 2, "post corner dig1 flat"),
        ("Double post", 2, 7, "post post out2 drag"),
        ("Vertical dig", 2, 2, "streak dig3 out2 short_comeback"),
        ("Vertical out", 2, 2, "streak out3 post flat"),
        ("Sluggo cross", 2, 2, "sluggo dig2 drag flat"),
        ("Sluggo corner", 2, 2, "sluggo corner out1 quick_slant"),
        ("Double move deep", 2, 2, "sluggo corner out2 flat"),
        ("Deep comeback", 2, 2, "streak comeback dig2 drag"),
        ("Y cross", 1, 7, "deep_over streak flat post"),
        ("Yankee", 2, 7, "post deep_over drag flat"),
        ("Hoss", 1, 7, "hitch seam hitch seam"),
        ("Ohio", 1, 7, "streak out2 hitch drag"),
        ("China", 1, 7, "china corner hitch flat"),
        ("Post wheel", 2, 7, "post wheel hitch drag"),
        ("Curl wheel", 1, 7, "dig1 wheel slant flat"),
        ("Slant wheel", 1, 7, "quick_slant wheel hitch drag"),
        ("Switch verts", 2, 7, "switch_inside switch_outside streak seam"),
        ("Divide", 2, 7, "streak bender seam streak"),
        ("Slot fade", 1, 7, "hitch fade quick_slant flat"),
        ("All hitches", 0, 7, "hitch hitch hitch hitch"),
        ("All curls", 0, 7, "dig1 dig2 dig1 dig2"),
        ("Follow", 1, 7, "drag dig1 streak flat"),
        ("Texas", 1, 7, "angle streak out2 hitch"),
        ("Seam comeback", 1, 7, "comeback seam quick_slant flat"),
        ("Hank", 0, 7, "dig1 flat spacing_sit drag"),
    ]

    static func choose(down: Int, need: Int, yard: Int, avoiding: Int = -1) -> Int {
        let mix: [Int]
        if yard >= 92 { mix = [58,42,0] }
        else if down>=3 && need<=2 { mix = [52,38,10] }
        else if down>=3 && need>=8 { mix = [26,48,26] }
        else if down==2 && need<=3 { mix = [38,43,19] }
        else if need<=4 { mix = [45,42,13] }
        else if need>=12 { mix = [30,46,24] }
        else { mix = [40,45,15] }
        let roll = Int.random(in:0..<100)
        let group = roll < mix[0] ? 0 : (roll < mix[0]+mix[1] ? 1:2)
        let choices = templates.indices.filter { templates[$0].group==group && $0 != avoiding }
        var pick = Int.random(in:0..<choices.reduce(0) { $0 + templates[$1].weight })
        for i in choices {
            pick -= templates[i].weight
            if pick<0 { return i }
        }
        return choices[0]
    }

    static func alignment(_ set: Int,_ line: Double,_ flipped: Bool) -> (qb:Point,back:Point,eligible:[Point]) {
        func spot(_ depth: Double,_ across: Double) -> Point {
            Point(line-depth,240 + (flipped ? -across:across))
        }
        var qb = spot(80,0), back = spot(120,58)
        var wr = [spot(20,145),spot(20,95),spot(20,-145)]
        var tight = spot(10,46)
        switch set {
        case 0: tight = spot(10,-46)
        case 1:
            wr = [spot(18,78),spot(25,105),spot(32,132)]
            back = spot(120,-52); tight = spot(10,-64)
        case 2,6:
            qb = spot(28,0); back = spot(140,0)
            if set==6 { tight = spot(60,0) }
        case 3,8:
            qb = spot(60,0); back = spot(140,0)
            if set==8 { tight = spot(30,18) }
        case 4: back = spot(120,-52); tight = spot(34,-48)
        case 5:
            wr = [spot(18,78),spot(31,100),spot(18,122)]; tight = spot(42,-60)
        case 7:
            wr = [spot(15,100),spot(35,100),spot(20,-150)]; tight = spot(10,-46)
        case 9:
            wr = [spot(20,-150),spot(17,120),spot(37,120)]
            back = spot(120,-52); tight = spot(34,54)
        default: break
        }
        let low = wr.map { $0.y }.min()!, high = wr.map { $0.y }.max()!
        let shift = max(0,104-low) + min(0,376-high-max(0,104-low))
        for i in wr.indices { wr[i].y += shift }
        return (qb,back,[wr[0],wr[1],tight,wr[2]])
    }

    static func routes(_ index: Int,_ line: Double,_ starts: [Point]) -> [Route] {
        let roles = templates[index].pattern.split(separator:" ").map(String.init)
        var lanes = [Double]()
        return (0..<4).map { i in
            var points = [starts[i]]
            let name = roles[i], y = starts[i].y
            let inside = y>=240 ? -1.0:1.0, far = y>=240 ? 104.0:376.0
            let near = y>=240 ? 383.0:97.0, room = abs(y-near)
            func inward(_ amount: Double) -> Double { y+inside*min(amount,abs(far-y)) }
            func outside(_ amount: Double) -> Double { y-inside*min(amount,room) }
            func add(_ d: Double,_ yy: Double) {
                let p = Point(min(2485,line+max(0.75,d)*20),min(386,max(94,yy)))
                if (p-points.last!).length >= 3 { points.append(p) }
            }
            var vertical = false
            switch name {
            case "deep_over": add(4.5,y); add(7,inward(52)); add(9.5,far)
            case "wheel": add(1.25,outside(38)); add(3,near); add(12,near); vertical = true
            case "switch_inside","switch_outside":
                let yy = name=="switch_inside" ? inward(42):outside(42)
                add(2,yy); add(12,yy); vertical = true
            case "fade": add(2.5,outside(20)); add(13,outside(40)); vertical = true
            case "angle": add(1,outside(25)); add(3.5,inward(48)); add(6,inward(95))
            case "bender": add(4.5,y); add(11,inward(65))
            case "china": add(2.5,y); add(4.5,inward(65)); add(5.5,inward(110))
            case "spacing_sit": add(2.5,y); add(3.25,inward(60))
            case "flat": add(1,outside(18)); add(2,outside(70))
            case "out1","out2","out3":
                let d = name=="out1" ? 2.75:(name=="out2" ? 4.75:7)
                add(d,y); add(d,room<24 ? inward(36):outside(65))
            case "dig1","dig2","dig3":
                let d = name=="dig1" ? 3.75:(name=="dig2" ? 5.75:8)
                add(d,y); add(d,far)
            case "streak","seam": add(name=="seam" ? 12:16,y); vertical = true
            case "post": add(4.5,y); add(12,inward(110)); vertical = true
            case "corner": add(4,y); add(10,room<24 ? inward(40):outside(90))
            case "comeback","short_comeback":
                let short = name=="short_comeback", distance = name=="short_comeback" ? 26.0:30.0
                add(short ? 3.25:5,y); add(short ? 2.25:3.5,room>=12 ? outside(distance):inward(distance))
            case "hitch": add(2.75,y); add(2.25,inward(45))
            case "inout": add(1.75,y); add(3.25,inward(35)); add(3.75,outside(42))
            case "drag": add(1.75,inward(32)); add(1.75,far)
            case "quick_slant","slant","slant2":
                let a = name=="quick_slant" ? 0.75:(name=="slant" ? 1.25:2)
                let b = name=="quick_slant" ? 3.0:(name=="slant" ? 4:5)
                add(a,y); add(b,inward(78)); add(b+2,far)
            case "sluggo": add(0.75,y); add(3,inward(48)); add(12,inward(48)); vertical = true
            case "smash": add(4,y); add(8,room<24 ? inward(42):outside(74))
            case "mesh_low","mesh_high":
                let d = name=="mesh_low" ? 2.5:4.25
                add(d,inward(26)); add(d,far)
            default: preconditionFailure("Unknown pass route")
            }
            if vertical, let last = points.last {
                if lanes.contains(where:{abs($0-last.y)<18}) {
                    points[points.count-1].y = min(386,max(94,last.y+inside*25))
                }
                lanes.append(points.last!.y)
            }
            return Route(points:points,continuesDownfield:vertical)
        }
    }
}

// catching.js uses one roll per pass. Breakup odds apply only after a
// missed interception. The selected defender has a separate jump window.
struct BallSkills {
    let level: Int
    init(_ level: Int) { self.level = max(0,min(3,level)) }
    func closeEnough(mine: Double, theirs: Double, jumping: Bool) -> Bool {
        let slack = [10.0,8,7,6][level]
        let extra = jumping ? [6.0,6,5,5][level] : 0
        return mine <= theirs + slack + extra
    }
    func result(contested: Bool, jumping: Bool, roll: Double) -> PassingDrill.Outcome? {
        let pick: Double
        let breakup: Double
        if contested {
            pick = jumping ? [0.35,0.30,0.25,0.20][level] : [0.20,0.15,0.12,0.10][level]
            breakup = [0.45,0.42,0.40,0.38][level]
        } else {
            pick = 0.60 * [1.0,0.9,0.75,0.6][level]
            breakup = [1.0,0.95,0.85,0.70][level]
        }
        if roll < pick { return .pick }
        if roll < pick + (1-pick)*breakup { return .breakup }
        return nil
    }
}

// Native kickoff coordinates face toward increasing X for the returner.
// The kick travels from the other team's 35 toward the near end zone.
struct Kickoff {
    static let tee = Point(1600,240)
    let contact: Int
    private(set) var ball = tee
    private(set) var height = 1.0
    private var velocity: Point
    private var vertical: Double
    var blockers = [Runner]()
    var engaged = [Int](repeating:0,count:10)
    var received: Point?
    var leftEndZone = false

    init(strength: Int, skill: Int, power: Int, aim: Int) {
        let rate = 1.4-0.05*Double(max(1,min(10,skill)))
        let target = Double(max(39,min(55,power)))
        // Trigger on crossing the target, even when an increment skips an integer.
        let rise = ceil((target-20)/rate)
        contact = Int(rise)+18
        let speed = (50+min(55,20+rise*rate))*(0.065+0.001235*Double(max(1,min(10,strength))))
        velocity = Point(90-Self.tee.x,Double(aim)).unit*(0.7*speed)
        vertical = 0.4*speed+2.2
        for i in 0..<10 {
            let front = i%2 == 0
            blockers.append(Runner(Point(front ? 1160:850,96+Double(i)*32)))
        }
    }

    mutating func step() {
        velocity = velocity*0.9995
        vertical -= 0.03
        ball = ball+velocity
        height += vertical
    }

    var target: Point {
        var f = self
        repeat { f.step() } while f.height > 24 || f.vertical > 0
        return Point(max(105,f.ball.x),max(74,min(406,f.ball.y)))
    }
    var catchable: Bool { vertical < 0 && height <= 24 }

    // Coverage stays in lanes until the catch. Then gunners lead the runner
    // by up to two frames. Each blocker gets one finite engagement.
    mutating func cover(_ unit: inout [Runner], runner: Runner, ticks: Int, edge: Int) {
        let live = received != nil
        for i in unit.indices {
            if i == 10 {
                if ticks > contact+14 { unit[i].chase(live ? runner.pos:ball,acceleration:0.105) }
                continue
            }
            let p = unit[i].pos
            let lane = Point(120,p.y)
            let lead = min(2,(runner.pos-p).length/130)
            let ahead = runner.pos + runner.velocity*lead
            let chase = Point(ahead.x,min(400,max(80,ahead.y)))
            let contactPoint = p-Point(15,0)
            if engaged[i] == 0 && (blockers[i].pos-p).length < 21 {
                engaged[i] = min(125,max(26,62+edge*4+(i*31)%39))
            }
            if engaged[i] > 0 {
                engaged[i] -= 1
                if engaged[i] == 0 { engaged[i] = -1 }
                unit[i].velocity = unit[i].velocity*0.6
                blockers[i].pos = contactPoint
                blockers[i].velocity = .zero
            } else {
                let force = i == 1 || i == 8 ? 0.15:0.138
                unit[i].chase(live ? chase:lane,acceleration:force)
                if engaged[i] == 0 {
                    let aim = live ? contactPoint:Point(min(p.x-15,730),p.y)
                    blockers[i].chase(aim,acceleration:0.118)
                }
            }
        }
    }
}

// Inputs are sampled in screen space. Gameplay durations use 60 Hz ticks.
enum FieldCamera {
    // s_update_camera uses separate per-frame gains for zoom and tracking.
    static func zoom(_ current: Double, enabled: Bool, aiming: Bool, furthest: Double,
                     seconds: Double, reset: Bool) -> Double {
        guard enabled, !reset else { return 1 }
        let target = aiming ? min(1,max(0.7,furthest*0.003)) : 0.6
        return current+(target-current)*(1-pow(0.975,max(0,seconds)*60))
    }
    // In the normalized rightward world the holder stays at 35% of the
    // viewport. The field transform mirrors the entire view on left drives.
    static func origin(_ current: Double, focus: Double, span: Double, seconds: Double, reset: Bool) -> Double {
        let target = focus - span*0.35
        let gain = reset ? 1 : 1-pow(0.95,max(0,seconds)*60)
        return max(0,min(2600-span,current+(target-current)*gain))
    }
}

struct TouchSequence {
    private var previous: (time: Double, point: Point)?
    // Defensive presses compare view points, offensive taps compare lifts.
    mutating func paired(_ time: Double, at point: Point = .zero) -> Bool {
        if let last = previous, time >= last.time, time-last.time < 0.320, (point-last.point).length < 60 {
            previous = nil
            return true
        }
        previous = (time,point)
        return false
    }
}

struct SkillMove {
    static let stickRadius = 36.0
    static let deadZone = 6.0
    // A drag-to-run flick restores the old heading. In normal play the
    // native manual gesture checks release displacement regardless of age.
    static func flick(_ distance: Double, _ seconds: Double, steering: Bool) -> Bool {
        distance > 20 && seconds >= 0 && (!steering || seconds < 0.160)
    }
    static func fieldInput(_ screenDelta: Point, leftward: Bool) -> Point {
        Point(leftward ? -screenDelta.x:screenDelta.x,screenDelta.y)
    }
    static let stutterTicks = 30 // spr_jockey, four frames at 8 fps
    static let diveTicks = 23    // spr_dive_ball, three frames at 8 fps
    // RBDefense.applySwipe starts with the sample at t=0. The last
    // sample precedes the timeout, including on 30 and 120 Hz displays.
    static let coastTicks = 38     // 620 ms
    static let pursuitTicks = 47   // 780 ms
    static func pursues(_ input: Point, gap: Point) -> Bool {
        let range = gap.length
        guard range > 0, range < 185, input.length > 0 else { return false }
        return (input.x*gap.x + input.y*gap.y)/(input.length*range) > 0.63
    }
    static func stickForce(_ dir: Point, floated: Bool) -> Point {
        // The floating anchor scales any nonzero reversal to full
        // strength before the original six-unit dead zone is applied.
        guard dir.length >= deadZone || (floated && dir.length > 0) else { return .zero }
        let force = floated ? 1.12 : min(1.12,0.85+dir.length/520)
        return dir.unit*(force*(1+0.20*abs(dir.unit.y)))
    }
    static func passChance(_ down: Int, _ yards: Int) -> Double {
        switch down {
        case 1: return yards <= 3 ? 0.47 : 0.78
        case 2: return yards <= 3 ? 0.37 : yards <= 7 ? 0.80 : 0.87
        case 3: return yards <= 3 ? 0.29 : yards <= 6 ? 0.88 : 0.94
        default: return yards <= 3 ? 0.23 : yards <= 6 ? 0.89 : 0.95
        }
    }
    static func truckChance(_ difficulty: Int, _ back: Int, _ tackler: Int) -> Double {
        let base = [0.65,0.55,0.40,0.30][min(3,max(0,difficulty))]
        return min(0.85,max(0.10,base+0.05*Double(back-tackler)))
    }
    static func headOn(_ delta: Point) -> Bool {
        delta.x >= -2 && delta.x <= 30 && abs(delta.y) <= 14
    }
    // defense-rework.js solves |gap + v*t| = speed*t. Use the first
    // future meeting, falling back to a short lead if the back is faster.
    static func pursuit(from p: Point, carrier: Point, velocity v: Point,
                        speed: Double, share: Double) -> Point {
        let gap = carrier-p, distance = gap.length, ahead = gap.x < -5
        let lead = min(ahead ? 7.0:12.0,max(0,(distance-20)/13))
        var aim = carrier+v*lead
        if share > 0 && speed > 0 && distance > 20 && v.length >= 0.3 {
            let a = v.x*v.x+v.y*v.y-speed*speed
            let b = 2*(v.x*gap.x+v.y*gap.y)
            let c = gap.x*gap.x+gap.y*gap.y
            var time = Double.infinity
            if abs(a) < 1e-6 {
                if b < 0 { time = -c/b }
            } else if b*b >= 4*a*c {
                let root = sqrt(b*b-4*a*c)
                let first = (-b-root)/(2*a), second = (-b+root)/(2*a)
                if first > 0 { time = first }
                if second > 0 { time = min(time,second) }
            }
            if time.isFinite {
                var meet = carrier+v*min(90,time)
                meet.y = max(72,min(408,meet.y))
                aim = aim + (meet-aim)*share
            }
        }
        if ahead && distance > 20 {
            let hold = v.x < -0.3 && distance > 40 ? max(8,-gap.x-10) : 8
            aim.x = max(aim.x,carrier.x+hold)
        }
        return aim
    }
    static func lunge(_ motion: Point, toward target: Point, cap: Double) -> Point? {
        var v = motion
        if v.length < 0.3 {
            guard target.length > 0 && target.length <= 45 else { return nil }
            v = target.unit * (0.6*cap)
        } else if target.length > 0 && target.length < 70 &&
                    v.unit.x*target.unit.x + v.unit.y*target.unit.y > 0.64 {
            v = target.unit*v.length
        }
        return Point(v.x*1.9, v.y*1.7)
    }
}

struct DefenderMotion {
    var jump = 0, dive = 0, down = 0
    var missedDive = false
    var busy: Bool { jump+dive+down > 0 }
}

// Each of the four rushers has his own engagement. Only a released
// rusher can pursue. Positions are shared by hit detection and replay.
struct LineBattle {
    var blocker: Runner
    var rusher: Runner
    let lane: Double
    var release: Int
    var free = false
    var beaten = false
    private var drive = 0.0
    private var runTicks = 0
    init(_ i: Int, _ x: Double, _ y: Double, _ pressure: Int, _ concept: Int) {
        lane = [-28.0,-14,14,28][i]
        blocker = Runner(Point(x-17,y+lane))
        rusher = Runner(Point(x+17,y+lane),facing:-1)
        let first = concept%2 == 0 ? 0 : 3
        release = max(58,pressure - (i == first ? 78:12) + (i*7)%13)
    }
    mutating func move(tick: Int, line: Double, center: Double, ball: Point, run: Bool, pass: Bool, rush: Double = 0.116) {
        if !free {
            if run { runTicks += 1 }
            let runLimit = (abs(lane)>20 ? 112:134) + (release%34)
            // Carry the pocket forward from the last contact point on a
            // catch or keeper. A change of possession state is not a new snap.
            if (run && runTicks >= runLimit) || tick >= release {
                free = true
                beaten = !run && !pass
                rusher.velocity = (ball-rusher.pos).unit * 1.1
            } else {
                let phase = Double(tick)*Double.pi/15 + lane/13
                let force = (run ? 0.54 : -0.24) * (1 + 0.16*sin(phase))
                drive = min(64,max(-26,drive+force))
                let lean = sin(phase)*min(1,Double(tick)/12)
                let y = center+lane+2*lean
                blocker.pos = Point(line-17+drive+lean,y)
                rusher.pos = Point(blocker.pos.x+max(18,34-Double(tick)*1.4),y)
            }
        }
        if free {
            rusher.chase(ball,acceleration:rush)
            if !beaten { blocker.chase(ball-Point(20,0),acceleration:0.085) }
        }
    }
}

// gameplay-ratings.js. Store only the seven coverage players and the
// six backs/receivers in scrimmage order. Replays share these immutable
// arrays, without retaining the season or writing adjusted ratings to a save.
struct FieldRatings {
    let acceleration: [Double], stamina: [Double], defending: [Double]
    let tackle: [Int], rush: [Double], matchup: [Int]
    let cpuCatching: Bool
    static func curve(_ raw: Int) -> Double {
        let v = Double(min(10,max(1,raw)))
        let extra = max(0,v-6)
        return min(v,6)+extra/(1+0.23*extra)
    }
    static func band(_ position: String,_ raw: Int) -> Double {
        let speed = curve(raw)
        switch position {
        case "QB": return 0.055+0.006*speed
        case "RB": return 0.072+0.009*speed
        case "TE": return 0.065+0.008*speed
        case "MLB","OLB": return 0.060+0.009*speed
        case "DL": return (0.045+0.006*speed)*0.60
        default: return 0.075+0.009*speed
        }
    }
    static func cpuFactor(_ level: Int, secondary: Bool = false) -> Double {
        let n = min(3,max(0,level))
        let factor = [0.75,1,1.25,1.28][n]
        return secondary ? factor * [1.12,1,0.92,0.953][n]:factor
    }
}

struct PassingDrill {
    enum Phase { case ready, aiming, exchange, inFlight, running, loose, dead }
    enum Outcome: String {
        case complete = "COMPLETE", touchdown = "TOUCHDOWN", pick = "INTERCEPTED", breakup = "BROKEN UP"
        case fumble = "FUMBLE", recovered = "RECOVERED"
        case touchback = "TOUCHBACK", kickOut = "KICK OUT OF BOUNDS"
        case miss = "INCOMPLETE", sack = "SACK", keeper = "QB RUN", out = "OUT OF BOUNDS"
    }
    static let playNames = Playbook.templates.map { $0.name }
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
    private let ballSkills: BallSkills
    private var challenged = false
    var defender: Int?
    private var manual = Point.zero
    private var readAt: Int?
    private var lastRead: Int?
    private var lateDown = false
    private var yardsNeeded = 10
    private var dive = 0, evade = 0
    private(set) var coast = 0
    private var trackingHolder = false
    private var lastJump = -39, lastDive = -39
    private var cycle = [Int](), lastSwitch = -2.0
    private(set) var motion = [DefenderMotion](repeating:DefenderMotion(),count:11)
    private(set) var front = [LineBattle]()
    private(set) var interceptor: Int?
    private(set) var tackler: Int?
    private(set) var centerBlock = Runner(.zero)
    private(set) var pickup = [Int](repeating:-1,count:7)
    private var hold = [Int](repeating:0,count:7)
    var blockRating = 5
    func blocked(_ i: Int) -> Bool { i < hold.count && hold[i] > 0 }
    private(set) var stutter = 0, truck = 0, trucksUsed = 0, truckAt = -100
    private(set) var caughtAt = -100, exchangeAt = -100
    private(set) var spill: Flight?
    private(set) var spillAt = -100
    private(set) var catchHigh = false
    var strengths = [Int](repeating:5,count:6)
    var defenseStrength = 5
    private(set) var athletes: FieldRatings?
    mutating func configure(_ values: FieldRatings) {
        guard phase == .ready, contested, !returning, receivers.count == 5, front.count == 4 else { return }
        athletes = values
        for i in front.indices {
            front[i].release = max(58,front[i].release+values.matchup[i])
        }
    }
    func routeAcceleration(_ i: Int) -> Double {
        athletes?.acceleration[i+1] ?? Self.routeSpeeds[i]*pace
    }
    func coverAcceleration(_ i: Int) -> Double {
        if let rates = athletes?.defending, rates.indices.contains(i) { return rates[i] }
        return i == 2 ? 0.103:0.127
    }
    private func tacklePower(_ i: Int) -> Int {
        if let skills = athletes?.tackle, skills.indices.contains(i) { return skills[i] }
        return defenseStrength
    }
    private func cap(for i: Int?) -> Double {
        let base: Double
        if athletes != nil, let i = i {
            base = coverAcceleration(i)*0.94/0.06
        } else {
            base = 1.58 + Double(max(1,min(10,defenseStrength))-1)*(0.40/9)
        }
        return base*(level == 0 ? 1:1.15)*(1+0.15*assistance)*burst
    }
    var carryStrength: Int { strengths[(carrier ?? -1)+1] }
    let level: Int
    let shownCall: Int
    private var jobs = [0,3,4,1,2,4,1]
    var drive: Point { runHeading }
    var diveFrame: Int { min(2,(SkillMove.diveTicks-dive)*8/60) }
    var caught: Bool { !handoff && (carrier ?? -1) >= 0 }
    private var sidestep = 2.1
    private var cutTick = -1
    var handoff = false
    private(set) var kickoff: Kickoff?
    private var returnEdge = 0
    var returning: Bool { kickoff != nil }
    // Match messages use a 100-tick alarm. In-bounds contact leaves
    // time for the get-up sequence and a late timeout before the next snap.
    var whistleDuration: Double {
        if outOfBounds || pickSix || pickTouchback || returnSafety { return 100.0/60 }
        switch result {
        case .keeper, .complete, .pick, .sack, .recovered: return 2.5
        default: return 100.0/60
        }
    }
    var liveTicks: Int { max(0,ticks-(kickoff?.contact ?? 0)) }
    var clockSeconds: Int {
        let interval = returning ? 60:42
        if phase == .dead { return max(1,(liveTicks+interval/2)/interval) }
        return liveTicks/interval
    }
    var returnYards: Int {
        guard let caught = kickoff?.received else { return 0 }
        return Int(((min(Self.goal,ballSpot.x)-caught.x)/20).rounded())
    }
    var outOfBounds = false
    var tackling: Bool { defender.map { motion[$0].dive > 0 } ?? false }
    var diving: Bool { dive > 0 }
    var jumping: Bool { defender.map { motion[$0].jump > 0 } ?? false }
    let takeoff: Point
    let formation: Int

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
    private(set) var exactGain = 0.0
    private var runAge = 0
    private var runHeading = Point(1, 0)
    private var leftover = 0.0
    private var cachedVector = Point.zero
    private var cachedMode = PassMode.normal
    var mode: PassMode { pull?.mode ?? .normal }
    var ballSpot: Point {
        if let i = interceptor, interceptionSpot != nil { return coverage[i].pos }
        if let f = spill { return f.ground }
        if let c = carrier { return c == -1 ? qb.pos : receivers[c].pos }
        return kickoff?.ball ?? flight?.ground ?? qb.pos
    }

    init(concept: Int = 0, strength: Int = 8, live: Bool = false, extended: Bool = false,
         yard: Int = 75, contest: Bool = false, difficulty: Int = 1, scheme: Int = 2, showing: Int = -1,
         accuracy: Int = 8, speed: Int = 7, edge: Int = 0, formation: Int = 0, flipped: Bool = false, hash: Double = 0,
         fraction: Double = 0) {
        self.live = live
        self.extended = extended
        self.contested = contest
        self.scheme = scheme
        level = max(0,min(3,difficulty))
        shownCall = (0...4).contains(showing) ? showing:min(4,max(0,scheme))
        // The model receives the offensive difficulty. When the player is
        // defending, Desk.snap has already inverted the user's setting.
        ballSkills = BallSkills(3-difficulty)
        let line = 300 + 20 * (Double(yard)+fraction)
        scrimmage = line
        self.formation = formation
        var set = Playbook.alignment(formation, line, flipped)
        let offset = min(60,max(-60,hash))
        set.qb.y += offset; set.back.y += offset
        for i in set.eligible.indices {
            let shift = i == 2 ? offset:offset*0.5
            set.eligible[i].y = min(396,max(84,set.eligible[i].y+shift))
        }
        takeoff = contest ? set.qb : Point(line-60,240)
        qb = Runner(takeoff)
        pressure = contest ? max(124, 325 - difficulty*32 - (scheme == 0 ? 60 : 0) + edge*6) : 300
        pace = contest ? 0.88 + Double(speed)*0.018 : 1
        arm = Arm(strength: strength, skill: accuracy)
        self.concept = concept
        let starts = contest ? set.eligible : [Point(line-12,365),Point(line-33,300),Point(line-33,187),Point(line-12,115)]
        var paths = Playbook.routes(concept,line,starts)
        if contest {
            let lane = set.back.y
            let mesh = Point(min(line-30,set.qb.x),set.qb.y)
            let gap = (formation%3 == 0 ? lane : mesh.y)
            paths.append(Route(points:[set.back,Point(mesh.x,gap),Point(line+20,gap)],continuesDownfield:true))
        }
        routes = paths
        receivers = paths.map { Runner($0.points[0]) }
        coverage = live ? [Runner(Point(line+90,352), facing: -1), Runner(Point(line+90,129), facing: -1),
                           Runner(Point(line+180,242), facing: -1), Runner(Point(line+310,280), facing: -1)] : []
        if contest && live {
            // Four rushers and seven eligible defenders. Set the initial
            // shell independently of the real coverage for a disguised call.
            let shell = shownCall
            let mid = takeoff.y
            let dbDepth = [20.0,40,20,100,210][shell]
            let high = [40.0,220,170,210,280][shell]
            let backer = max(line-set.qb.x <= 35 ? 80.0:40.0,[40.0,40,40,40,70][shell])
            func align(_ depth: Double,_ lane: Double) -> Runner {
                Runner(Point(min(2320,line+depth),max(76,min(404,lane))),facing:-1)
            }
            let wide = [0,1,3].sorted { starts[$0].y > starts[$1].y }
            func corner(_ index: Int, _ bias: Double) -> Runner {
                let r = starts[wide[index]]
                return align(max(12,dbDepth+max(-38,r.x-line)),r.y+bias)
            }
            let slot = shell == 2 ? align(170,340):corner(1,0)
            let safety = align(high,shell == 2 ? 156:(shell == 0 ? 140:240))
            let upper = max(starts[2].y,set.back.y), lower = min(starts[2].y,set.back.y)
            coverage = [corner(0,8),corner(2,-8),align(shell == 0 ? 26:backer,mid),safety,
                        align(backer,upper+9),align(backer,lower-9),slot]
            jobs = [wide[0],wide[2],4,wide[1],starts[2].y >= set.back.y ? 2:4,
                    starts[2].y >= set.back.y ? 4:2,wide[1]]
            // Preserve seven separate touch targets in trips and at the goal line.
            for i in coverage.indices {
                let p = coverage[i].pos
                var best = p, cost = Double.infinity
                for dx in [0.0,38,-38,76] {
                    for dy in [0.0,42,-42,84,-84,126,-126,168,-168] {
                        let candidate = Point(max(line+12,min(2320,p.x+dx)),max(76,min(404,p.y+dy)))
                        if (candidate-p).length >= cost { continue }
                        if coverage[..<i].allSatisfy({ ($0.pos-candidate).length >= 36 }) {
                            best = candidate; cost = (candidate-p).length
                        }
                    }
                }
                if !cost.isFinite {
                    // Inside the two, all depths may clamp to the same X.
                    // Spread the entire shell in lane order instead of
                    // leaving the final DB inside another touch target.
                    let ordered = coverage.indices.sorted { coverage[$0].pos.y < coverage[$1].pos.y }
                    for (slot,j) in ordered.enumerated() { coverage[j].pos.y = 96+48*Double(slot) }
                    break
                }
                coverage[i].pos = best
            }
            centerBlock = Runner(Point(line-17,mid))
            for i in 0..<4 { front.append(LineBattle(i,line,mid,pressure,concept)) }
        }
    }

    mutating func giveBall() {
        guard phase == .ready, receivers.count == 5 else { return }
        handoff = true
        phase = .exchange
    }

    mutating func receiveKick(strength: Int, skill: Int, power: Int, aim: Int, edge: Int = 0) {
        guard phase == .ready, contested, live, receivers.count == 5 else { return }
        let k = Kickoff(strength:strength,skill:skill,power:power,aim:aim)
        kickoff = k; returnEdge = edge; landing = k.target
        receivers[4] = Runner(Point(325,240))
        coverage = (0..<10).map { Runner(Point(1610,96+32*Double($0)),facing:-1) }
        coverage.append(Runner(Point(1660,240),facing:-1))
        phase = .inFlight
    }

    var canKneel: Bool {
        guard let k = kickoff else { return false }
        return phase == .running && !k.leftEndZone && ballSpot.x <= 300
    }
    mutating func kneel() {
        if canKneel { end(.touchback) }
    }

    private mutating func returnTick() {
        guard var k = kickoff else { return }
        if ticks <= k.contact {
            coverage[10].pos.x = Kickoff.tee.x+60*min(1,Double(k.contact-ticks)/18)
            return
        }
        if phase == .inFlight {
            k.step()
            receivers[4].chase(landing,acceleration:0.149,adjustingToBall:true)
            if k.ball.x < 100 { end(.touchback) }
            else if abs(k.ball.y-240) >= 168 { end(k.ball.x < 300 ? .touchback:.kickOut) }
            else if k.catchable && ((receivers[4].pos-k.ball).length <= 24 || k.height <= 1) {
                if k.height <= 1 && k.ball.x < 300 { end(.touchback) }
                else {
                    receivers[4] = Runner(k.ball); k.received = k.ball
                    k.leftEndZone = k.ball.x > 300
                    carrier = 4; handoff = true; phase = .running
                }
            }
        } else {
            if ballSpot.x > 300 { k.leftEndZone = true }
        }
        k.cover(&coverage,runner:receivers[4],ticks:ticks,edge:returnEdge)
        kickoff = k
    }

    mutating func select(_ i: Int) {
        guard coverage.indices.contains(i), motion[i].down == 0 else { return }
        defender = i
        control(.zero); cycle = []
    }
    // Keep all positions in the original pass coordinate system. The camera
    // mirrors that space once, even after possession changes in mid-play.
    private(set) var interceptionSpot: Point?
    private(set) var returnTackler: Int?
    private(set) var chaser: Int?
    private(set) var chaseMotion = [DefenderMotion]()
    private(set) var escorts = [Int:Int]() // escort slot -> former offensive player
    private var leftEndZone = false
    var pickSix: Bool { result == .pick && ballSpot.x <= 300 }
    var pickTouchback: Bool { result == .pick && !leftEndZone && ballSpot.x >= Self.goal }
    var returnSafety: Bool { result == .pick && leftEndZone && ballSpot.x >= Self.goal }
    var pickYards: Int {
        guard let spot = interceptionSpot else { return 0 }
        return Int(((min(spot.x,Self.goal)-max(300,min(Self.goal,ballSpot.x)))/20).rounded())
    }
    // QB, five eligible receivers, four guards/tackles, center. These are
    // the existing bodies and velocities, never a replacement kick unit.
    func pursuer(_ slot: Int) -> Runner {
        switch slot {
        case 0: return qb
        case 1...5: return receivers[slot-1]
        case 6...9: return front[slot-6].blocker
        default: return centerBlock
        }
    }
    private mutating func putPursuer(_ p: Runner, _ slot: Int) {
        switch slot {
        case 0: qb = p
        case 1...5: receivers[slot-1] = p
        case 6...9: front[slot-6].blocker = p
        default: centerBlock = p
        }
    }
    private func closestChasers() -> [Int] {
        let focus = ballSpot
        return chaseMotion.indices.filter { chaseMotion[$0].down == 0 }.sorted {
            let a = (pursuer($0).pos-focus).length, b = (pursuer($1).pos-focus).length
            return a == b ? $0 < $1 : a < b
        }
    }
    mutating func beginInterception(by i: Int, at spot: Point) {
        guard phase == .inFlight, !returning, coverage.indices.contains(i) else { return }
        interceptor = i
        guard contested else { end(.pick,at:spot); return }
        interceptionSpot = spot
        leftEndZone = spot.x < Self.goal
        catchHigh = (flight?.height ?? 0) > 19 || motion[i].jump > 0
        caughtAt = ticks
        flight = nil; carrier = nil; dots = []
        coverage[i].pos = spot
        coverage[i].velocity = coverage[i].velocity*0.5
        coverage[i].facing = -1
        motion[i] = DefenderMotion()
        runHeading = Point(-1,0)
        phase = .running
        pickup = Array(repeating:-1,count:7)
        hold = Array(repeating:0,count:7)
        chaseMotion = Array(repeating:DefenderMotion(),count:11)
        for j in front.indices {
            front[j].free = true
            if front[j].beaten { chaseMotion[6+j].down = max(0,70-(ticks-front[j].release)) }
            front[j].beaten = false
        }
        control(.zero); cycle.removeAll(); lastDive = -39
        if defender != nil { defender = i }
        else { chaser = closestChasers().first }
        if spot.x <= 300 { end(.pick,at:spot) }
    }
    private mutating func chaseDive(_ slot: Int) {
        var p = pursuer(slot)
        guard !chaseMotion[slot].busy, ticks-lastDive >= 39,
              let v = SkillMove.lunge(p.velocity,toward:ballSpot+runnerMotion*4-p.pos,cap:2) else { return }
        lastDive = ticks
        chaseMotion[slot].dive = 23
        p.velocity = v
        putPursuer(p,slot)
    }
    private mutating func returnInterception(_ i: Int) {
        let old = ballSpot
        let braking = stutter > 0 || dive > 0 || cutTick == ticks-1
        let aim = braking ? old : old+runHeading*170
        let rate = coverAcceleration(i)
        coverage[i].chase(aim,acceleration:rate)
        let pos = ballSpot, velocity = runnerMotion
        if stutter > 0 { stutter -= 1 }
        let landed = dive == 1
        if dive > 0 { dive -= 1 }
        if pos.x < Self.goal { leftEndZone = true }
        outOfBounds = pos.y < 72 || pos.y > 408
        if pos.x <= 300 || pos.x >= 2500 || landed || outOfBounds || runAge >= 1200 {
            end(.pick,at:pos); return
        }

        // defense-rework.js sends the other ten players 85 units ahead.
        // One escort can slow one pursuer, only while they are in contact.
        escorts.removeAll(keepingCapacity:true)
        for j in 0..<11 where j != i {
            if j < 7 && advanceMotion(j) { continue }
            var helper = j < 7 ? coverage[j]:front[j-7].rusher
            let lane = pos.y+max(-65,min(65,helper.pos.y-pos.y))
            let lead = Point(pos.x-85,max(76,min(404,lane)))
            let accel = j < 7 ? coverAcceleration(j):(athletes?.rush[j-7] ?? 0.116)
            helper.chase(lead,acceleration:accel*0.9)
            var reach = 18.0
            for k in chaseMotion.indices where !chaseMotion[k].busy && !escorts.values.contains(k) {
                let gap = (pursuer(k).pos-helper.pos).length
                if gap < reach { reach = gap; escorts[j] = k }
            }
            if escorts[j] != nil { helper.velocity = helper.velocity*0.65 }
            if j < 7 { coverage[j] = helper } else { front[j-7].rusher = helper }
        }
        // Mirror pursuit into the normal +X attack frame for the lead
        // calculation only. Touch input already uses the camera's axes.
        func flip(_ p: Point) -> Point { Point(-p.x,p.y) }
        let stick = defenderInput()
        for k in chaseMotion.indices {
            var p = pursuer(k)
            let lunging = chaseMotion[k].dive > 0
            let blocked = escorts.values.contains(k)
            if chaseMotion[k].down > 0 {
                chaseMotion[k].down -= 1
                continue
            } else if lunging {
                chaseMotion[k].dive -= 1
                p.velocity = p.velocity*0.965
                p.pos = p.pos+p.velocity
                if chaseMotion[k].dive == 0 { chaseMotion[k].down = 40 }
            } else if blocked || runAge <= 7 {
                p.velocity = p.velocity*(blocked ? 0.56:0.92)
                p.pos = p.pos+p.velocity
                p.updateStride()
            } else {
                let speed = k == 0 ? (athletes?.acceleration[0] ?? 0.107):(k <= 5 ? routeAcceleration(k-1):0.085)
                let target = flip(SkillMove.pursuit(from:flip(p.pos),carrier:flip(pos),velocity:flip(velocity),
                                                    speed:speed*0.94/0.06,share:0.62))
                if k == chaser && stick != .zero {
                    p.chase(p.pos+stick*100,acceleration:speed*stick.length)
                } else { p.chase(target,acceleration:speed) }
            }
            putPursuer(p,k)
            if runAge > 7 && evade == 0 && !blocked && (p.pos-pos).length <= (lunging ? 22:17) {
                returnTackler = k
                end(.pick,at:pos); return
            }
        }
    }

    mutating func switchPlayer(now: Double? = nil) {
        if interceptor != nil {
            guard let old = chaser, phase == .running else { return }
            let stamp = now ?? Double(ticks)/60
            if cycle.isEmpty || stamp-lastSwitch >= 1.2 || stamp < lastSwitch {
                cycle = closestChasers().filter { $0 != old } + [old]
            }
            guard let j = cycle.firstIndex(where:{ $0 != old && chaseMotion[$0].down == 0 }) else { return }
            chaser = cycle[j]; lastSwitch = stamp
            cycle = Array(cycle.dropFirst(j+1)) + Array(cycle.prefix(j+1))
            if coast > 0 { control(.zero) }
            return
        }
        guard let old = defender, phase != .ready, phase != .dead else { return }
        let stamp = now ?? Double(ticks)/60
        if cycle.isEmpty || stamp - lastSwitch >= 1.2 || stamp < lastSwitch {
            let focus = phase == .inFlight ? landing:ballSpot
            cycle = coverage.indices.filter { $0 != old && motion[$0].down == 0 }
            let positions = coverage
            cycle.sort { a,b in
                let da = (positions[a].pos-focus).length
                let db = (positions[b].pos-focus).length
                return da == db ? a < b : da < db
            }
            cycle.append(old)
        }
        guard let i = cycle.firstIndex(where:{ $0 != old && motion[$0].down == 0 }) else { return }
        let next = cycle[i]
        cycle = Array(cycle.dropFirst(i+1)) + Array(cycle.prefix(i+1))
        defender = next; lastSwitch = stamp
        if coast > 0 { control(.zero) }
    }
    private var holderGap: Point? {
        if let k = chaser { return ballSpot-pursuer(k).pos }
        guard let i = defender, phase == .running || phase == .aiming else { return nil }
        return ballSpot - coverage[i].pos
    }
    mutating func control(_ dir: Point, floated: Bool = false) {
        coast = 0
        trackingHolder = false
        manual = SkillMove.stickForce(dir,floated:floated)
    }
    mutating func releaseControl(_ dir: Point, floated: Bool = false) {
        let input = SkillMove.stickForce(dir,floated:floated)
        guard input != .zero else {
            // Ignore a tap during a previous swipe, but never strand
            // a held direction if the last sample returned to center.
            if coast == 0 { control(.zero) }
            return
        }
        manual = input
        trackingHolder = holderGap.map { SkillMove.pursues(dir,gap:$0) } ?? false
        // The reference stopOnRelease and noPursuit debug toggles default off.
        coast = trackingHolder ? SkillMove.pursuitTicks : SkillMove.coastTicks
    }
    private mutating func defenderInput() -> Point {
        guard let gap = holderGap, gap.length > 0 else { return manual }
        if coast == 0 {
            // A held stick is sampled again each frame. Keep the input
            // vector so that steering away immediately leaves pursuit.
            return SkillMove.pursues(manual,gap:gap) ? gap.unit*manual.length : manual
        }
        // Only the release sample can latch pursuit. When the ball is
        // airborne, keep the last direction instead of following the pass.
        if trackingHolder { manual = gap.unit*manual.length }
        return manual
    }
    mutating func tackle() {
        if interceptor != nil {
            if phase == .running, let k = chaser { chaseDive(k) }
            return
        }
        guard let i = defender, !motion[i].busy, !blocked(i) else { return }
        if phase == .inFlight && flight != nil {
            guard ticks-lastJump >= 39 else { return }
            motion[i].jump = 23; lastJump = ticks
        } else if phase == .running || phase == .aiming || phase == .exchange {
            guard ticks-lastDive >= 39, let v = diveVector(i) else { return }
            motion[i].dive = 23; lastDive = ticks
            coverage[i].velocity = v
        }
    }
    // Difficulty is inverted for the CPU offense. Apply the selected
    // player's help from scratch, so switches never accumulate bonuses.
    private var assistance: Double { Double(3-level)/3 }
    private var burst: Double { phase == .inFlight && !returning ? 1+0.25*assistance : 1 }
    var playerSpeedCap: Double { cap(for:defender) }
    private func diveVector(_ i: Int) -> Point? {
        let runner = carrier.flatMap { $0 >= 0 ? receivers[$0] : nil } ?? qb
        let lead = runner.pos + runner.velocity*4 - coverage[i].pos
        return SkillMove.lunge(coverage[i].velocity,toward:lead,cap:cap(for:i))
    }
    private mutating func runnerVelocity(_ v: Point) {
        if let i = interceptor { coverage[i].velocity = v; return }
        guard let i = carrier else { return }
        if i < 0 { qb.velocity = v }
        else { receivers[i].velocity = v }
    }
    var runnerMotion: Point {
        if let i = interceptor { return coverage[i].velocity }
        if let i = carrier, i >= 0 { return receivers[i].velocity }
        return qb.velocity
    }
    mutating func moveRunner(_ flick: Point, restore: Point? = nil) {
        guard phase == .running, dive == 0, truck == 0, stutter == 0 else { return }
        if let restore = restore { runHeading = restore }
        guard flick.length > 0 else { return }
        let v = runnerMotion
        if abs(flick.y) > 0.85*abs(flick.x) {
            // s_check_human_control brakes longitudinal motion before drag.
            runnerVelocity(Point(v.x*0.1, flick.y < 0 ? -sidestep : sidestep))
            if contested { sidestep *= 0.925 }
            cutTick = ticks; evade = 9
        } else if interceptor == nil ? flick.x > 0 : flick.x < 0 {
            let limit = carryStrength >= 8 ? 2:1
            if contested && !returning && interceptor == nil && defender == nil && trucksUsed < limit &&
                coverage.indices.contains(where: { motion[$0].down == 0 && !blocked($0) && SkillMove.headOn(coverage[$0].pos-ballSpot) }) {
                truck = 20; trucksUsed += 1
            } else {
                if canKneel { kneel(); return }
                dive = SkillMove.diveTicks
                runnerVelocity(Point(v.x*1.9,v.y*1.7))
            }
        } else {
            if canKneel { kneel(); return }
            stutter = SkillMove.stutterTicks
            runnerVelocity(Point(v.x*0.1,v.y))
        }
    }

    // A wrap, dive or knockdown is kept on the player that started it,
    // even if the user switches to a teammate before contact.
    private mutating func advanceMotion(_ i: Int) -> Bool {
        if motion[i].jump > 0 { motion[i].jump -= 1 }
        if motion[i].down > 0 {
            motion[i].down -= 1
            coverage[i].velocity = coverage[i].velocity*0.81
            coverage[i].pos = coverage[i].pos+coverage[i].velocity
            return true
        }
        if motion[i].dive > 0 {
            motion[i].dive -= 1
            coverage[i].velocity = coverage[i].velocity*0.965
            coverage[i].pos = coverage[i].pos+coverage[i].velocity
            if motion[i].dive == 0 { motion[i].down = 40; motion[i].missedDive = true }
            return true
        }
        return false
    }
    private mutating func contact(at pos: Point) -> Bool {
        guard runAge > 7 && evade == 0 else { return false }
        var closest = 100.0, near = 0, who: Int?
        for i in coverage.indices where motion[i].down == 0 && !blocked(i) {
            let d = (coverage[i].pos-pos).length
            if d <= 24 { near += 1 }
            let radius = motion[i].dive > 0 ? 22.0 : (truck > 0 ? 15.0:17.0)
            if d <= radius && d < closest { closest = d; who = i }
        }
        if contested && !returning {
            for i in front.indices where front[i].free {
                let d = (front[i].rusher.pos-pos).length
                if d <= 24 { near += 1 }
                if d < 16 && d < closest { tackler = 7+i; return true }
            }
        }
        guard let i = who else { return false }
        if truck > 0 {
            truck = 0
            let relative = coverage[i].pos-pos
            let chance = SkillMove.truckChance(level,carryStrength,tacklePower(i))
            if relative.x >= 0 && abs(relative.y) <= 14 && near == 1 && Double.random(in:0..<1) < chance {
                motion[i] = DefenderMotion(down:52)
                coverage[i].velocity = Point(1.2,relative.y < 0 ? -1.3:1.3)
                runnerVelocity(runnerMotion*0.6); truckAt = ticks
                return false
            }
        }
        tackler = i
        return true
    }

    mutating func snapCPU(run: Bool, release: Int? = nil, need: Int = 10, down: Int = 1) {
        yardsNeeded = max(1,need)
        lateDown = down >= 3
        readAt = run ? nil : release
        lastRead = readAt.map { $0+38 }
        if run { giveBall(); return }
        touchDown(Point(300,140))
        drag(Point(245,140))
    }
    // Frame of arrival matters only to the decision. Physical contact is
    // resolved separately. A retreating defender cannot hurry a throw.
    private var pocketDistance: Double {
        var nearest = 9999.0
        func measure(_ d: Runner) {
            let u = d.pos-qb.pos, v = d.velocity-qb.velocity
            let dist = max(0.001,u.length)
            nearest = min(nearest,dist)
            let closing = -(u.x*v.x+u.y*v.y)/dist
            if closing > 0.15 {
                let eta = (dist-16)/closing
                if eta < 9 { nearest = min(nearest,17) }
                else if eta < 18 { nearest = min(nearest,44) }
            }
        }
        for i in coverage.indices where motion[i].down == 0 { measure(coverage[i]) }
        for pair in front where pair.free { measure(pair.rusher) }
        return nearest
    }

    // RBDefense.flight, speedForDistance and cpuArcClear. CPU passes
    // target an 18-unit catch height. Human aim still starts at the hand.
    static func cpuFlight(from origin: Point, to target: Point, arc: Double) -> (ball: Flight, ticks: Int) {
        let delta = target-origin, distance = delta.length
        var lo = 1.05, hi = 18.5
        func solve(_ speed: Double) -> (Flight, Int, Double) {
            let launch = Flight(ground:origin,heading:delta.unit,speed:speed,vertical:max(1.85,speed*arc),height:1)
            var f = launch
            repeat { f.step() } while f.tick < 150 && (f.vertical >= 0 || f.height > 18)
            return (launch,f.tick,(f.ground-origin).length)
        }
        for _ in 0..<24 {
            let mid = (lo+hi)/2
            if solve(mid).2 < distance { lo = mid } else { hi = mid }
        }
        let result = solve((lo+hi)/2)
        return (result.0,result.1)
    }
    static func clears(_ f: Flight, distance: Double, defender: Point) -> Bool {
        let p = defender-f.ground
        let along = p.x*f.heading.x+p.y*f.heading.y
        if along < 8 || along > min(160,distance*0.65) { return true }
        let cross = abs(p.x*f.heading.y-p.y*f.heading.x)
        if cross >= 18 && (cross >= 25 || along >= 48) { return true }
        let remaining = 1-along*0.014/(f.speed*0.986)
        if remaining <= 0 { return true }
        let t = log(remaining)/log(0.986)
        return f.height+t*f.vertical-0.04*t*(t+1) >= 38
    }
    private func safeArc(to target: Point, preferred: Double) -> Flight? {
        let distance = (target-qb.pos).length
        guard distance >= 24 else { return nil }
        let arcs = distance > 630 ? [max(0.40,preferred),0.46,0.50]:[max(distance > 260 ? 0.44:0.35,preferred),0.47,0.53,0.59]
        for ratio in arcs {
            let f = Self.cpuFlight(from:qb.pos,to:target,arc:ratio).ball
            func blocks(_ pos: Point) -> Bool { !Self.clears(f,distance:distance,defender:pos) }
            if coverage.indices.contains(where:{ motion[$0].down == 0 && blocks(coverage[$0].pos) }) { continue }
            if front.contains(where:{ $0.free && blocks($0.rusher.pos) }) { continue }
            return f
        }
        return nil
    }
    private mutating func releaseCPU(_ f: Flight) {
        dots = []; aim = nil; pull = nil; readAt = nil
        flight = f; landing = f.projectedCatch; releasedAt = ticks; phase = .inFlight
    }
    private mutating func abandonPass(scramble: Bool) {
        // A throwaway still flies through the game. Try the other sideline
        // before tucking the ball if a free rusher can reach the near arc.
        if !scramble {
            let targets = qb.pos.y >= 240 ? [438.0,42.0]:[42.0,438.0]
            for y in targets {
                if let f = safeArc(to:Point(qb.pos.x+75,y),preferred:0.43) {
                    releaseCPU(f); return
                }
            }
        }
        readAt = nil
        drag(Point(300,140)); lift(Point(300,140))
    }
    // RBDefense.receiverRead and passReadScore. A tight trail is still
    // coverage. Only the late part of an arc counts as a passing lane.
    private func readScore(_ i: Int, target: Point, frames: Int) -> (Double,Bool,Bool) {
        let r = receivers[i].pos, aim = target-qb.pos
        let dist = max(1,aim.length)
        var now = 250.0, future = 250.0, lane = 250.0
        var frontThreat = 0.0, catchThreat = 0.0, fronted = false
        for j in coverage.indices where motion[j].down == 0 {
            let db = coverage[j], offset = db.pos-r
            let gap = (target - (db.pos + db.velocity*(Double(min(95,frames))*0.85))).length
            if offset.x >= -8 && offset.x < 90 && abs(offset.y) < 31 && gap < 43 { fronted = true }
            now = min(now,offset.length)
            future = min(future,gap)
            if offset.x >= -10 && offset.x < 95 && abs(offset.y) < 44 && gap < 68 {
                frontThreat = max(frontThreat,(1-abs(offset.y)/44)*(1-max(0,offset.x-48)/110))
            }
            catchThreat = max(catchThreat,1-gap/46)
            let p = db.pos-qb.pos
            let along = (p.x*aim.x+p.y*aim.y)/(dist*dist)
            if along > 0.52 && along < 1.12 {
                let cross = abs(p.x*aim.y-p.y*aim.x)/dist
                lane = min(lane,cross)
                if cross < 31 && gap < 62 { catchThreat = max(catchThreat,(31-cross)/31*0.65) }
            }
        }
        let safe = dist > 540 ? 46.0 : dist > 340 ? 39 : dist > 200 ? 33 : 27
        let dangerous = (frontThreat > 0.42 && future < 43) || (future < 36 && now < 29) || catchThreat > 0.68
        let open = !dangerous && now >= safe && future >= 34 && (lane >= 18 || future >= 52)
        let need = Double(yardsNeeded), depth = max(0,(target.x-scrimmage)/20)
        let risk = min(130,max(0,50-future)*1.9+max(0,32-now)*0.8+frontThreat*58+catchThreat*62)
        var score = now*0.38+min(future,100)*0.7+min(lane,80)*0.1-risk*1.75
        score += 2.85*min(depth,need)+1.55*min(26,max(0,depth-need))+0.8*min(23,depth)
        score += (depth >= need ? 7:0)-1.45*min(10,max(0,need-depth))
        score -= max(0,dist-280)*0.028+max(0,dist-arm.maxRange)+(i == 4 ? 8:0)
        if shownCall == 0 && ticks < 64 { score += max(0,150-dist*0.6) }
        return (score,open && dist <= arm.maxRange,future >= 27 && !fronted && dist <= arm.maxRange)
    }

    mutating func throwCPU(errorOverride: Double? = nil) {
        guard phase == .aiming else { return }
        let scheduled = readAt != nil, pressure = pocketDistance
        var best = -Double.infinity, open = false
        var choice: Flight?
        for i in receivers.indices {
            if scheduled && i == 4 && ticks < 93 && !(lateDown && yardsNeeded <= 4) &&
                !(pressure < 25 && ticks >= 39) { continue }
            var target = receivers[i].pos
            let ratio = (target-qb.pos).length > 310 ? 0.44:0.35
            var flight = Self.cpuFlight(from:qb.pos,to:target,arc:ratio)
            for _ in 0..<2 {
                var runner = receivers[i]
                for _ in 0..<flight.ticks { runner.follow(routes[i],acceleration:routeAcceleration(i)) }
                target = Point(min(2390,runner.pos.x),min(395,max(85,runner.pos.y)))
                flight = Self.cpuFlight(from:qb.pos,to:target,arc:ratio)
            }
            guard target.x > qb.pos.x+20 else { continue }
            let (score,clear,safe) = readScore(i,target:target,frames:flight.ticks)
            guard (!scheduled || safe) && ((clear && !open) || (clear == open && score > best)) else { continue }
            if scheduled {
                guard let f = safeArc(to:target,preferred:ratio) else { continue }
                choice = f
            } else { choice = flight.ball }
            best = score; open = clear
        }
        if var f = choice {
            let miss = live && Double.random(in:0..<1) < 0.08
            let error = errorOverride ?? (miss ? (Bool.random() ? 1.0 : -1.0)*Double.random(in:1.2...2.8):0)
            f.heading = f.heading.rotated(degrees:error)
            releaseCPU(f)
        } else if let limit = lastRead, ticks < limit && pressure >= 22 {
            // Give the routes one more break before giving up on the play.
            readAt = min(limit,ticks+6)
        } else {
            abandonPass(scramble:pressure < 22 && Double.random(in:0..<1) < 0.40)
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
        if phase == .running && direction.length >= SkillMove.deadZone { runHeading = direction.unit }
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
        defer {
            if coast > 0 {
                coast -= 1
                if coast == 0 { control(.zero) }
            }
        }
        if phase == .loose { chaseSpill(); return }
        if phase == .exchange {
            let gap = receivers[4].pos-qb.pos
            qb.chase(takeoff+Point(-34,0),acceleration:athletes?.acceleration[0] ?? 0.104)
            qb.facing = 1
            receivers[4].chase(qb.pos,acceleration:athletes?.acceleration[5] ?? 0.154)
            if gap.length < 40 || ticks >= 78 {
                carrier = 4; exchangeAt = ticks; phase = .running
                runHeading = Point(1,0)
            }
        } else if phase == .aiming {
            qb.chase(Point(takeoff.x - 64, takeoff.y), acceleration: athletes?.acceleration[0] ?? 0.104)
            qb.facing = 1
            if live && !contested && ticks >= pressure { end(.sack, at: qb.pos); return }
        }
        if phase == .running {
            runAge += 1
            if sidestep < 2.1 { sidestep = min(2.1,sidestep+0.003) }
            if evade > 0 { evade -= 1 }
            if let i = interceptor { returnInterception(i); return }
            if truck > 0 {
                truck -= 1
                if truck == 0 { runnerVelocity(runnerMotion*0.5); stutter = 8 }
            }
            if let i = carrier {
                let braking = stutter > 0 || dive > 0 || cutTick == ticks-1
                let destination = braking ? ballSpot : ballSpot + runHeading * 100
                if i == -1 { qb.chase(destination, acceleration: athletes?.acceleration[0] ?? 0.107) }
                else {
                    // Long sprints gradually lose pace. Recovery on a new
                    // possession resets the cost, including returns.
                    let fresh = athletes.map { 65+Int(10*$0.stamina[i+1]) } ?? 125
                    let cost = contested && !returning ? max(0,runAge-fresh) : 0
                    let stamina = 1-min(0.25,Double(cost)*0.00095)
                    let accel = athletes?.acceleration[i+1] ?? (0.138*pace)
                    receivers[i].chase(destination, acceleration: accel*stamina)
                }
            }
        }
        let air = phase == .inFlight
        if returning {
            returnTick()
            if phase != .running { return }
        } else {
            moveUnits(air:air)
            if phase == .dead { return }
            // Make the decision on the simulation clock, after contact and
            // before the first airborne tick. A real closing rush can hurry it.
            if phase == .aiming, let scheduled = readAt {
                let danger = ticks >= 26 && pocketDistance < 38
                if ticks >= scheduled || danger { throwCPU() }
            }
        }
        // Resolve the play after the runners and coverage have both moved.

        if phase == .running {
            // The last frame of each gesture still integrates velocity and
            // checks the line, boundary and contact before spotting the ball.
            if stutter > 0 { stutter -= 1 }
            let landingDive = dive == 1
            if dive > 0 { dive -= 1 }
            let pos = ballSpot
            if pos.x >= Self.goal { end(.touchdown, at: pos); return }
            let tackled = !landingDive && contact(at:pos)
            if tackled && contested && !returning && !diving && pos.x > 320 && pos.x < 2280 &&
                abs(pos.y-240) < 163 && Double.random(in:0..<1) < (0.019-Double(carryStrength)*0.001) {
                spillBall(sign:Bool.random() ? 1:-1)
                return
            }
            outOfBounds = pos.y < 72 || pos.y > 408
            if landingDive || pos.y < 72 || pos.y > 408 || tackled || pos.x < 110 || runAge >= (contested ? 1200 : (live ? 300 : 66)) {
                end(handoff || carrier == -1 ? .keeper : .complete, at: pos)
            }
            return
        }
        guard air, var f = flight else { return }
        f.step()
        flight = f
        let ball = f.ground
        if ball.y < 72 || ball.y > 408 || ball.x > 2500 { end(.out); return }
        // Resolve the nearest playable receiver and defender in the same tick.
        // The previous first-contact rule always gave a tie to the defense.
        var target: Int?
        var separation = Double.infinity
        if f.vertical < 0 && f.height <= 30 {
            let reach = athletes?.cpuCatching == true ? 28.0 : (defender == nil ? (contested ? 20.0:19.0) : 25.0)
            for i in receivers.indices {
                let pos = receivers[i].pos
                let distance = (pos - ball).length
                if distance <= reach && distance < separation && (pos - landing).length <= 100 {
                    target = i; separation = distance
                }
            }
        }
        if !challenged && (ball-qb.pos).length >= 100 {
            if let i = defender, motion[i].down == 0 && motion[i].dive == 0 {
                let mine = (coverage[i].pos-ball).length
                let jumping = motion[i].jump > 0
                let contest = target != nil && ballSkills.closeEnough(mine:mine,theirs:separation,jumping:jumping)
                let contact = mine <= (jumping ? 20.0:17.0) && f.height <= (jumping ? 60.0:30.0)
                if contest || (target == nil && contact) {
                    challenged = true
                    if let outcome = ballSkills.result(contested:contest,jumping:jumping,roll:Double.random(in:0..<1)) {
                        if outcome == .pick { beginInterception(by:i,at:ball) } else { end(.breakup) }
                        return
                    }
                }
            }
            if !challenged && f.height <= 30, let i = coverage.indices.first(where: {
                $0 != defender && motion[$0].down == 0 && (coverage[$0].pos-ball).length <= 17
            }) {
                // The remaining CPU defenders use a simplified collision.
                if Double.random(in:0..<1) < 0.6 { beginInterception(by:i,at:ball) } else { end(.breakup) }
                return
            }
        }
        if let i = target {
            carrier = i; caughtAt = ticks; catchHigh = f.height > 19
            let pos = receivers[i].pos
            if pos.x >= Self.goal { end(.touchdown, at: pos) }
            else { phase = .running }
            return
        }
        if f.height <= 1 || f.tick >= 300 { end(.miss) }
    }

    // blocking.js re-engages a free defender within 70 room units.
    // Advance the center and eligible receivers into their lanes. Each
    // player can tie up one pursuer, and either side can run past the pair.
    private mutating func runBlocks() -> Set<Int> {
        var assigned = Set<Int>()
        let active = handoff || carrier == -1
        let point = ballSpot
        let rating = 1+Double(blockRating-5)*0.05
        let gain = [1.0,1.2,1.38,1.35][level]
        let drive = max(0,Double(ticks-5))*0.90
        let middle = Point(scrimmage-17+min(drive,132),takeoff.y)
        for i in coverage.indices where hold[i] > 0 {
            hold[i] -= 1
            if hold[i] == 0 {
                pickup[i] = -1
                hold[i] = -1
                continue
            }
            let offset = i%2 == 0 ? 0.21 : -0.21
            let push = Point(0.55*rating,offset)
            let spot = coverage[i].pos + push
            coverage[i].pos = spot; coverage[i].velocity = push
            coverage[i].facing = -1
            let blocker = pickup[i]
            let at = spot-Point(17,0)
            var player = blocker == 5 ? centerBlock : receivers[blocker]
            let gap = at-player.pos
            player.velocity = gap.unit*min(2.25,gap.length)
            player.pos = player.pos+player.velocity
            player.facing = 1
            if blocker == 5 { centerBlock = player } else { receivers[blocker] = player }
        }
        for b in [5,2,0,1,3] where b != carrier && !pickup.contains(b) {
            let start = b == 5 ? centerBlock.pos:receivers[b].pos
            if start.x < point.x-32 || (b == 5 && !active) { continue }
            var choice: Int?
            var best = 70.0
            for i in coverage.indices where hold[i] == 0 && !motion[i].busy {
                let pos = coverage[i].pos
                if pos.x < point.x-6 || pos.x < start.x-20 { continue }
                let gap = (start-pos).length
                if gap < best { choice = i; best = gap }
            }
            guard let i = choice else { continue }
            assigned.insert(b)
            if best <= (i == defender ? 19:28) {
                pickup[i] = b
                let length = 64 + (concept*13 + i*7 + b*23)%39
                hold[i] = Int(Double(length)*gain*rating*(i == defender ? 0.46:1))
            } else {
                let aim = coverage[i].pos-Point(12,0)
                if b == 5 { centerBlock.chase(aim,acceleration:0.15) }
                else { receivers[b].chase(aim,acceleration:0.15) }
            }
        }
        if !pickup.contains(5) && !assigned.contains(5) { centerBlock.chase(middle,acceleration:0.155) }
        return assigned
    }

    private mutating func moveUnits(air: Bool) {
        if contested {
            for i in front.indices {
                front[i].move(tick:ticks,line:scrimmage,center:takeoff.y,ball:ballSpot,
                              run:phase == .running || phase == .exchange,pass:air,rush:athletes?.rush[i] ?? 0.116)
                if front[i].free && phase == .aiming && (front[i].rusher.pos-qb.pos).length < 17 {
                    tackler = i+7; end(.sack,at:qb.pos); return
                }
            }
        }
        let blocking = contested && (phase == .running || phase == .exchange)
        let pursuing = blocking ? runBlocks() : Set<Int>()
        for i in receivers.indices where carrier != i {
            if blocking && (pickup.contains(i) || pursuing.contains(i)) { continue }
            if phase == .exchange && i == 4 { continue }
            let d = (landing - receivers[i].pos).length
            if air && d < 100 {
                receivers[i].chase(landing, acceleration: routeAcceleration(i), adjustingToBall: true)
            } else {
                receivers[i].follow(routes[i], acceleration: routeAcceleration(i))
            }
        }
        for i in coverage.indices {
            let pos = coverage[i].pos
            var target: Point
            if blocked(i) { continue }
            if advanceMotion(i) {
                if phase == .aiming && motion[i].dive > 0 && (coverage[i].pos-qb.pos).length <= 22 {
                    tackler = i; end(.sack,at:qb.pos); return
                }
                continue
            }
            if defender == i && manual.length > 0.01 {
                target = pos + defenderInput() * 70
            } else if phase == .running {
                let delta = ballSpot-pos
                let run = handoff || carrier == -1
                if contested && run && i != defender {
                    let rushing = scheme == 0 && (i == 2 || i == 6)
                    let lb = i == 2 || i == 4 || i == 5
                    let base = handoff ? (lb || rushing ? 14:22):(rushing ? 0:lb ? 22:32)
                    let jitter = (concept*11+i*7+formation)%8
                    let delay = base == 0 ? 0:base+(10-min(10,tacklePower(i)))*2+jitter
                    let factor = defender == nil ? [0.10,0.15,0.75,1.0][level]:1
                    if runAge < Int((Double(delay)*factor).rounded()) {
                        coverage[i].velocity = coverage[i].velocity*0.96
                        coverage[i].pos = pos+coverage[i].velocity
                        continue
                    }
                }
                let mix = run && defender == nil ? [0.7,0.5,0.35,0][level]:0.5
                let speed = coverAcceleration(i)*0.94/0.06
                target = contested ? SkillMove.pursuit(from:pos,carrier:ballSpot,velocity:runnerMotion,
                                                       speed:speed,share:mix):ballSpot
                // A second-level defender must go around an occupied
                // gap. Reopen it when the guard loses his block.
                if handoff && !returning && i != defender && (i == 2 || i == 4 || i == 5) {
                    let dir = pos.y > takeoff.y ? 1.0 : -1.0
                    let guardIndex = dir > 0 ? 2 : 1
                    let pair = front[guardIndex]
                    let edge = pair.blocker.pos.x+24
                    let spacing = [52.0,43,27,18][level]
                    if !pair.free && ballSpot.x < edge && abs(pos.y-takeoff.y) < spacing &&
                        pos.x >= edge-[28.0,25,20,13][level] && pos.x < edge+[76.0,63,46,29][level] {
                        target = Point(edge+4,takeoff.y+dir*(spacing+10))
                    }
                }
                if contested && i != defender && delta.length > 22 && delta.length < 36 &&
                    coverage[i].velocity.length > 1.0 && (ticks+i*5)%17 == 0,
                    let v = diveVector(i) {
                    motion[i].dive = 23; coverage[i].velocity = v
                    continue
                }
            }
            else if air && (landing - pos).length < 148 { target = landing }
            else if contested && scheme == 0 && (i == 2 || i == 6) {
                target = qb.pos
            } else if contested && (scheme == 0 || scheme == 1) {
                if scheme == 1 && i == 3 {
                    target = Point(scrimmage+260,240)
                } else { target = receivers[jobs[i]].pos + Point(14,0) }
            } else if contested && scheme == 4 {
                let lanes = [375.0,105,240,240,311,170,318]
                let depth = [310.0,310,145,410,170,170,292]
                target = Point(min(2485,scrimmage+depth[i]),lanes[i])
            } else if contested && scheme == 3 && (i < 2 || i == 3) {
                let y = i == 3 ? 240.0:(i == 0 ? 357.0:123.0)
                target = Point(min(2485,scrimmage+190+Double(ticks)*1.2),y)
            } else if contested && scheme == 2 && (i == 3 || i == 6) {
                target = Point(min(2485,scrimmage+200+Double(ticks)*0.85),i == 6 ? 338:150)
            } else if i > 3 {
                target = receivers[jobs[i]].pos + Point(35,0)
            } else if i < 2 {
                let receiver = receivers[contested ? jobs[i] : (i == 0 ? 0 : 3)].pos
                target = Point(max(scrimmage + 52, receiver.x + 25), receiver.y + (i == 0 ? -19 : 19))
            } else if i == 2 {
                target = Point(scrimmage + 130 + 20 * sin(Double(ticks) / 48), 240 + 45 * sin(Double(ticks) / 42))
            } else {
                target = Point(scrimmage + 310 + min(180, Double(ticks) * 0.65), 252 + 59 * cos(Double(ticks) / 60))
            }
            let base = coverAcceleration(i)
            let stick = manual.length > 0.01 ? manual.length : 1
            // The CPU multiplier is already included in rated acceleration.
            let cpuBoost = athletes == nil && contested ? min(1.2,0.80+60/Double(pressure)):1
            let boost = defender == i ? (1+0.3*assistance)*burst*stick : cpuBoost
            let scale = athletes == nil && handoff && defender == nil ? [0.75+0.25*min(1,Double(runAge)/60),1,1.25,1.28][level] : 1.0
            coverage[i].chase(target, acceleration: base*boost*scale)
            if defender == i && coverage[i].velocity.length > playerSpeedCap {
                let v = coverage[i].velocity.unit*playerSpeedCap
                coverage[i].velocity = v; coverage[i].pos = pos+v
            }
            coverage[i].pos.y = max(69,min(411,coverage[i].pos.y))
            if contested && phase == .aiming && (coverage[i].pos-qb.pos).length < 17 {
                tackler = i; end(.sack,at:qb.pos); return
            }
        }
    }

    // A loose ball remains live until a recovery or the sideline. Never
    // feed its bounce into the passing or interception paths.
    mutating func spillBall(sign: Double) {
        guard phase == .running && contested && !returning else { return }
        spillAt = ticks
        spill = Flight(ground:ballSpot,heading:Point(0.65,sign).unit,speed:2.6,vertical:0.95,height:9)
        phase = .loose
    }
    private mutating func chaseSpill() {
        guard var f = spill else { return }
        if f.height > 0 { f.step(); f.height = max(0,f.height); spill = f }
        let p = f.ground
        if abs(p.y-240) >= 168 || p.x >= Self.goal {
            outOfBounds = true
            end(.recovered,at:Point(min(Self.goal-20,p.x),p.y))
            return
        }
        var nearest = Double.infinity
        var lost = false
        for i in receivers.indices where i != carrier {
            receivers[i].chase(p,acceleration:0.14)
            nearest = min(nearest,(receivers[i].pos-p).length)
        }
        if carrier != -1 {
            qb.chase(p,acceleration:0.108)
            nearest = min(nearest,(qb.pos-p).length)
        }
        for i in coverage.indices where i != tackler {
            if advanceMotion(i) { continue }
            let aim = i == defender && manual.length > 0.01 ? coverage[i].pos+manual*60:p
            coverage[i].chase(aim,acceleration:0.13)
            let gap = (coverage[i].pos-p).length
            if gap < nearest { lost = true; nearest = gap }
        }
        if (ticks-spillAt >= 17 && f.height <= 12 && nearest < 17) || ticks-spillAt > 130 {
            end(lost ? .fumble:.recovered,at:p)
        }
    }

    private mutating func end(_ outcome: Outcome, at pos: Point? = nil) {
        phase = .dead
        if let k = kickoff, let p = pos, !k.leftEndZone && p.x <= 300 {
            result = .touchback
        } else { result = outcome }
        if let p = pos {
            exactGain = (min(Self.goal,p.x)-scrimmage)/20
            gained = Int(contested && exactGain > 0 && outcome != .touchdown ? exactGain : exactGain.rounded())
        }
        dots = []
    }
}
