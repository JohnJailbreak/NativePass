import Foundation
import CoreGraphics
import CoreText
import ImageIO

@main
enum OfflineChecks {
    static func main() throws {
        precondition(CGFont(CGDataProvider(data:Pack.operatorFont as CFData)!) != nil)
        for data in [Pack.cover,Pack.marks] {
            let source = CGImageSourceCreateWithData(data as CFData,nil)!
            precondition(CGImageSourceCreateImageAtIndex(source,0,nil) != nil)
        }
        precondition(Campus.collegeIndex.count == 427 && Campus.highIndex.count == 13579)
        precondition(Campus.players.values.reduce(0){$0+$1.count} == 2954)
        precondition(Campus.schedules.count == 16)
        for t in Campus.colleges {
            precondition(Campus.roster(t.id).count == 24 && t.kits.count == 4)
        }
        print("427 colleges, 13579 high schools, 2954 player overrides, 16 schedules verified")
        precondition(Playbook.templates.count == 103 && Playbook.formations.count == 10)
        var layouts = 0
        for play in Playbook.templates.indices {
            for formation in Playbook.formations.indices {
                for yard in [1,50,99] {
                    for flipped in [false,true] {
                        let snap = PassingDrill(concept:play,live:true,yard:yard,contest:true,formation:formation,flipped:flipped)
                        precondition(snap.routes.count == 5 && snap.coverage.count == 6)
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
