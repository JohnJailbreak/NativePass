import Foundation
import CoreGraphics
import CoreText
import ImageIO

@main
enum OfflineChecks {
    static func checkBallSkills() {
        // Midpoint sampling covers the shipped tables without random failures.
        let expected = [
            [(2000,3600),(3500,2925),(6000,4000)],
            [(1500,3570),(3000,2940),(5400,4370)],
            [(1200,3520),(2500,3000),(4500,4675)],
            [(1000,3420),(2000,3040),(3600,4480)]
        ]
        for level in 0..<4 {
            let rules = BallSkills(level)
            let slack = [10.0,8,7,6][level]
            let extra = [6.0,6,5,5][level]
            for jump in [false,true] {
                let edge = 12 + slack + (jump ? extra:0)
                precondition(rules.closeEnough(mine:edge,theirs:12,jumping:jump))
                precondition(!rules.closeEnough(mine:edge+0.001,theirs:12,jumping:jump))
            }
            for kind in 0..<3 {
                var picks = 0, breakups = 0
                for i in 0..<10000 {
                    let result = rules.result(contested:kind != 2,jumping:kind == 1,roll:(Double(i)+0.5)/10000)
                    if result == .pick { picks += 1 }
                    if result == .breakup { breakups += 1 }
                }
                precondition(picks == expected[level][kind].0 && breakups == expected[level][kind].1)
            }
        }
        print("Checked 120000 defender outcomes and 16 contest boundaries")
    }
    static func specialTeams() {
        var choice = Match()
        choice.series(47); choice.quarter = 2; choice.clock = 1
        precondition(choice.kickChoice == nil)
        choice.downs = 4; precondition(choice.kickChoice == .punt)
        choice.series(48); choice.clock = 21; precondition(choice.kickChoice == nil)
        choice.clock = 20; precondition(choice.kickChoice == .goal)
        choice.quarter = 3; precondition(choice.kickChoice == nil)
        choice.quarter = 4; choice.downs = 2; precondition(choice.kickChoice == .goal)
        choice.quarter = 5; precondition(choice.kickChoice == nil)
        choice.otHalf = 1; precondition(choice.kickChoice == .goal)
        choice.score[1] = 4; precondition(choice.kickChoice == nil)
        choice.touchdown(); precondition(choice.kickChoice == .extraPoint)
        var snow = Wind.weather(2); snow.change(0); precondition(snow.speed == 0)
        var cross = Wind(speed:4,direction:2)
        cross.change(2); precondition(cross.direction == 3)
        cross.change(3); precondition(abs(cross.vector(left:true).y-1) < 0.001)
        var fg = SpecialTeams(punt:false,yard:75,skill:8,strength:9,difficulty:1)
        precondition(fg.phase == .power)
        for _ in 0..<56 { fg.tick() }
        precondition(fg.power >= 50)
        fg.tap(); precondition(fg.phase == .direction); fg.tap()
        var windy = fg
        windy.wind = cross
        for _ in 0..<300 { fg.tick(); windy.tick() }
        precondition(windy.windForce > 0.5 && windy.ball.y > fg.ball.y+20)
        precondition(windy.outcome != .good)
        precondition(fg.outcome == .good)
        precondition(SpecialTeams.atPosts(offset:0,height:59) == .low)
        precondition(SpecialTeams.atPosts(offset:0,height:60) == .good)
        precondition(SpecialTeams.atPosts(offset:34,height:108) == .post)
        precondition(SpecialTeams.atPosts(offset:37,height:160) == .wide)
        var match = Match()
        match.series(75); match.resolveKick(fg)
        precondition(match.side == 1 && match.stage == .receive && match.score == [3,0])
        var low = SpecialTeams(punt:false,yard:58,skill:8,strength:4,difficulty:1)
        for _ in 0..<67 { low.tick() }
        precondition(low.power == 0)
        low.tap(); precondition(low.phase == .snap)
        for _ in 0..<300 { low.tick() }
        precondition(low.outcome == .short)
        for strength in 1...10 {
            var p = SpecialTeams(punt:true,yard:20,skill:10,strength:strength,difficulty:1)
            p.tap(.zero); precondition(p.phase == .coverage)
            let choice = p.coverage[strength%3]
            p.tap(choice); precondition(p.phase == .direction && p.selected == strength%3)
            p.tap(); precondition(p.phase == .power)
            for _ in 0..<51 { p.tick() }
            precondition(p.power == 55)
            p.tap()
            for _ in 0..<39 { p.tick() }
            let expected = 35+Double(strength-1)*20/9
            precondition(abs((p.landing.x-p.line)/20-expected) < 0.01)
            var duration = 0
            while p.phase == .flight && duration < 300 { p.tick(); duration += 1 }
            precondition((219...221).contains(duration) && p.phase == .returning)
            for _ in 0..<750 { p.tick() }
            precondition(p.phase == .done)
        }
        var punt = SpecialTeams(punt:true,yard:53,skill:9,strength:10,difficulty:1,cpu:true)
        for _ in 0..<300 { punt.tick() }
        precondition(punt.outcome == .touchback)
        match.series(53); match.resolveKick(punt)
        precondition(match.side == 0 && match.ball == 20 && match.downs == 1)
        print("Special teams timing, aim, flight, coverage, returns and scoring passed")
    }
    static func main() throws {
        checkBallSkills(); specialTeams()
        precondition(CGFont(CGDataProvider(data:Pack.operatorFont as CFData)!) != nil)
        for data in [Pack.cover,Pack.marks] {
            let source = CGImageSourceCreateWithData(data as CFData,nil)!
            precondition(CGImageSourceCreateImageAtIndex(source,0,nil) != nil)
        }
        precondition(Campus.collegeIndex.count == 427 && Campus.highIndex.count == 13579)
        precondition(Campus.players.values.reduce(0){$0+$1.count} == 2954)
        precondition(Campus.schedules.count == 16)
        for t in Campus.colleges {
            precondition(Campus.roster(t.id).count == 24 && (2...12).contains(t.kits.count) && t.kits.allSatisfy { $0.count == 11 })
        }
        precondition(Campus.colleges.reduce(0){$0+$1.kits.count} == 2986)
        precondition(Campus.team(141).kits.count == 12 && Campus.team(35).kits.count == 7)
        print("427 colleges, 13579 high schools, 2954 player overrides, 16 schedules verified")
        precondition(Playbook.templates.count == 103 && Playbook.formations.count == 10)
        var layouts = 0
        for play in Playbook.templates.indices {
            for formation in Playbook.formations.indices {
                for yard in [1,50,99] {
                    for flipped in [false,true] {
                        let snap = PassingDrill(concept:play,live:true,yard:yard,contest:true,formation:formation,flipped:flipped)
                        precondition(snap.routes.count == 5 && snap.coverage.count == 7)
                        for route in snap.routes {
                            precondition(route.points.count >= 2)
                            precondition(route.points.allSatisfy { (100...2500).contains($0.x) && (72...408).contains($0.y) })
                        }
                        layouts += 1
                    }
                }
            }
        }
        print("Checked \(layouts) layouts for all formations and passing concepts")
        for call in 0...4 {
            for look in [-1,0,2,3] {
                var play = PassingDrill(live:true,yard:41,contest:true,scheme:call,showing:look)
                precondition(play.scheme == call && play.coverage.count == 7)
                if look >= 0 {
                    let shown = PassingDrill(live:true,yard:41,contest:true,scheme:look)
                    precondition(play.coverage.map { $0.pos } == shown.coverage.map { $0.pos })
                }
                play.select(6); play.snapCPU(run:false); play.advance(1.7)
                play.throwCPU(); play.advance(25)
                precondition(play.result != nil)
            }
        }
        var game = Match()
        game.series(25)
        for _ in 0..<4 {
            var p = PassingDrill(yard:game.ball,contest:true)
            p.touchDown(.zero); p.lift(Point(-25,0)); p.advance(25)
            precondition(p.phase == .dead)
            game.resolve(p)
        }
        precondition(game.side == 1 && game.ball == 75 && game.downs == 1)
        game.touchdown(); game.kick(good:true)
        precondition(game.score == [0,7] && game.stage == .receive && game.side == 0)
        game.quarter = 4; game.clock = 0; game.score[0] = 7; game.finishClock()
        precondition(game.ot && game.ball == 75)
        game.kick(good:true); game.kick(good:false)
        precondition(game.stage == .final && game.score == [10,7])
        for id in [141,Campus.colleges.first{$0.level=="FCS"}!.id,299,10001] {
            var program = Program(school:id,name:"Test")
            program.automatic = true
            while program.phase == 0 && program.week < 26 {
                if program.next != nil {
                    var m = Match(minutes:1)
                    for _ in 0..<400 where m.stage != .final {
                        m.simulateSnap(attack:7,defense:6)
                    }
                    precondition(m.stage == .final && m.score[0] != m.score[1])
                    program.finish(m)
                } else { program.finish(nil) }
                if program.week == 4 {
                    let bytes = try JSONEncoder().encode(program)
                    program = try JSONDecoder().decode(Program.self,from:bytes)
                    precondition(program.school == id && program.week == 4)
                }
            }
            precondition(program.phase > 0 && program.schedule.count >= 8)
            print(program.team.level,program.record,program.stageTitle)
            if program.career {
                precondition(program.grades.count == 10 && !program.offers.isEmpty)
            } else {
                precondition(program.bracket.count == 1)
                for _ in 0..<5 { program.offseason() }
                precondition(program.year == 2 && program.week == 1 && (24...30).contains(program.roster.count))
            }
        }
        print("Full season and save checks passed")
    }
}
