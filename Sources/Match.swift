import Foundation

struct LineStats: Codable {
    var attempts = 0, completions = 0, yards = 0, touchdowns = 0, picks = 0
    var rush = 0, rushingTD = 0, sacks = 0, carries = 0, firstDowns = 0
    var qbRush = 0, qbTD = 0
    var receiving = [Int](repeating: 0, count: 5)
    var catches = [Int](repeating: 0, count: 5)
    var scores = [Int](repeating: 0, count: 5)

    var qbGrade: Double {
        var g = 2 + Double(yards)/42 + 1.7*Double(touchdowns)
        g += Double(qbRush)/32 + 2*Double(qbTD) - 2*Double(picks) - 0.35*Double(sacks)
        if attempts >= 5 { g += (100*Double(completions)/Double(attempts)-60)/18 }
        return max(1,min(20,g))
    }
    mutating func add(_ b: LineStats) {
        attempts += b.attempts; completions += b.completions; yards += b.yards
        touchdowns += b.touchdowns; picks += b.picks; sacks += b.sacks
        rush += b.rush; rushingTD += b.rushingTD; carries += b.carries
        qbRush += b.qbRush; qbTD += b.qbTD; firstDowns += b.firstDowns
        for i in 0..<5 {
            receiving[i] += b.receiving[i]; catches[i] += b.catches[i]; scores[i] += b.scores[i]
        }
    }
}

struct Match: Codable {
    enum Stage: String, Codable { case receive, scrimmage, conversion, two, final }
    var stage = Stage.receive
    var side = 0, quarter = 1, clock = 120, duration = 120
    var score = [0,0], downs = 1, ball = 25, line = 35
    var timeouts = [3,3]
    var stats = [LineStats(), LineStats()]
    var log = [String]()
    var otHalf = 0
    var first = 0
    var ot: Bool { quarter > 4 }
    var distance: Int { line-ball }
    var tryPlay: Bool { stage == .conversion || stage == .two }
    var period: String { ot ? "OT \(quarter-4)" : ["1st","2nd","3rd","4th"][quarter-1] }
    var time: String { ot ? "OT" : String(format:"%d:%02d",clock/60,clock%60) }
    var down: String {
        if stage == .receive { return "KICKOFF" }
        if stage == .final { return "FINAL" }
        if tryPlay { return "CONVERSION" }
        let toGo = line == 100 ? "G" : String(distance)
        return ["1st","2nd","3rd","4th"][downs-1] + " & " + toGo
    }

    init(minutes: Int = 2, receive: Int = 0) {
        duration = 60*minutes; clock = duration; side = receive; first = receive
    }

    mutating func record(_ note: String) {
        log.insert("\(period)  \(time)   P\(side+1)   " + note, at: 0)
        if log.count > 120 { log.removeLast() }
    }
    mutating func series(_ spot: Int) {
        stage = .scrimmage; ball = min(99,max(1,spot)); line = min(100,ball+10); downs = 1
    }
    mutating func change(_ spot: Int, kickoff: Bool = false) {
        if ot {
            otHalf += 1
            if otHalf == 2 {
                if score[0] != score[1] { stage = .final; return }
                quarter += 1; otHalf = 0; timeouts = [1,1]
            } else { side = 1-side }
            series(75)
            if quarter >= 7 { stage = .two; ball = 97; line = 100 }
        } else {
            side = 1-side; series(spot)
            if kickoff { stage = .receive }
        }
    }
    mutating func finishClock() {
        guard clock <= 0 && !ot && !tryPlay && stage != .final else { return }
        if quarter == 4 && score[0] != score[1] { stage = .final; return }
        quarter += 1
        clock = duration
        if quarter == 3 { timeouts = [3,3]; side = 1-first; series(25); stage = .receive }
        if quarter == 5 { side = first; series(75); timeouts = [1,1] }
    }
    mutating func runClock(_ seconds: Int) {
        if !ot && !tryPlay { clock = max(0,clock-seconds) }
    }
    mutating func touchdown() {
        score[side] += 6
        stage = quarter >= 6 ? .two : .conversion
        ball = 97; line = 100; downs = 1
    }
    mutating func kick(good: Bool) {
        let pat = stage == .conversion
        let value = pat ? 1 : 3
        record((pat ? "PAT" : "\(117-ball) YD FG") + (good ? " GOOD" : " MISSED"))
        runClock(4)
        if good { score[side] += value }
        change(good || pat ? 25 : max(20,100-ball),kickoff:good || pat)
        finishClock()
    }
    mutating func punt(_ yards: Int) {
        record("PUNT  \(yards) YD")
        runClock(6)
        let next = 100 - ball - yards
        change(next <= 0 ? 20 : next); finishClock()
    }
    mutating func resolve(_ play: PassingDrill) {
        guard let result = play.result else { return }
        let y = play.gained
        let isTD = result == .touchdown || (play.carrier != nil && ball+y >= 100)
        let wasTry = tryPlay
        let prior = stage
        let index = side
        let note = isTD ? (wasTry ? "TWO POINTS" : "TOUCHDOWN") : result.rawValue
        record(note + (play.carrier != nil || result == .sack ? "  \(y) YD" : ""))
        if wasTry {
            if isTD { score[side] += 2 }
            change(25,kickoff:true); finishClock(); return
        }
        let elapsed = max(1,(play.ticks+30)/60)
        runClock(elapsed + (play.returning ? 3 : 0))
        if prior == .receive {
            if isTD { touchdown() } else { series(y+ball <= 0 ? 25 : ball+y) }
            finishClock(); return
        }
        if result == .sack { stats[index].sacks += 1; stats[index].rush += y }
        else if play.handoff || play.carrier == -1 {
            stats[index].carries += 1; stats[index].rush += y
            if isTD { stats[index].rushingTD += 1 }
            if play.carrier == -1 {
                stats[index].qbRush += y
                if isTD { stats[index].qbTD += 1 }
            }
        } else {
            stats[index].attempts += 1
            if let i = play.carrier, i >= 0 {
                stats[index].completions += 1; stats[index].yards += y
                stats[index].receiving[i] += y; stats[index].catches[i] += 1
                if isTD { stats[index].touchdowns += 1; stats[index].scores[i] += 1 }
            }
            if result == .pick { stats[index].picks += 1 }
        }
        if result == .pick { change(ball+y >= 100 ? 20 : 100-ball-y) }
        else if isTD { touchdown() }
        else {
            ball += y
            if ball <= 0 {
                score[1-index] += 2; record("SAFETY"); change(35,kickoff:true)
            } else if ball >= line {
                stats[index].firstDowns += 1; series(ball)
            } else if downs == 4 {
                record("TURNOVER ON DOWNS"); change(100-ball)
            } else {
                downs += 1
                if (play.carrier != nil || result == .sack) && !play.outOfBounds && clock > 20 { runClock(5) }
            }
        }
        finishClock()
    }

    // Fast play uses the same plays, goal lines and possession rules.
    mutating func simulateSnap(attack: Int, defense: Int) {
        if stage == .final { return }
        if stage == .receive { series(25); return }
        if stage == .conversion { kick(good:Int.random(in:0..<100)<96); return }
        if downs == 4 && !tryPlay && distance > 2 && !(quarter == 4 && clock < 40 && score[side] < score[1-side]) {
            if ball > 59 { kick(good:Int.random(in:0..<100)<ball+5) }
            else if !ot { punt(Int.random(in:33...53)) }
            else { change(75) }
            return
        }
        let play = Playbook.choose(down:downs,need:distance,yard:ball)
        var p = PassingDrill(concept:play,strength:attack,live:true,extended:true,
                             yard:ball,contest:true,speed:attack,edge:attack-defense,
                             formation:Int.random(in:0..<10),flipped:Bool.random())
        p.snapCPU(run:Int.random(in:0..<100)<32)
        p.advance(Double.random(in:1.1...2.35))
        p.throwCPU()
        p.advance(25)
        resolve(p)
    }
}
