import UIKit
import SpriteKit

extension Desk {
    func eligible(_ roster: [Athlete]) -> [Athlete] {
        var remaining = roster
        return ["WR","WR","TE","WR","RB"].map { position in
            if let i = remaining.firstIndex(where:{$0.position==position && $0.eligible}) {
                return remaining.remove(at:i)
            }
            var substitute = roster[0]
            substitute.name = "Backup "+position
            substitute.traits = [3,3,4,4]
            return substitute
        }
    }
    func pickRoute() {
        screen(); header("PASSING CONCEPTS") { self.practice() }
        let list = scroll(box(9,33,462,189),(Playbook.templates.count+2)/3,30)
        for (i,play) in Playbook.templates.enumerated() {
            let color = [0x1f6953,0x245b9b,0x813951][play.group]
            key(play.name.uppercased(),box(4+CGFloat(i%3)*153,CGFloat(i/3)*30,146,25),i==concept ? gold:color,8,list) {
                self.concept = i; self.practice()
            }
        }
        for (i,name) in ["QUICK","INTERMEDIATE","DEEP"].enumerated() {
            text(name,box(63+CGFloat(i)*132,236,126,21),8).backgroundColor = rgba([0x1f6953,0x245b9b,0x813951][i])
        }
    }
    func practice() {
        screen(); drill = true; linked = false
        header("PASSING PRACTICE") { self.home(1) }
        frame("SETUP",box(53,58,374,108))
        key("ROUTE\n"+PassingDrill.playNames[concept].uppercased(),box(65,80,118,52)) {
            self.pickRoute()
        }
        key("ARM\n\(arm) / 10",box(193,80,87,52)) { self.arm = self.arm%10+1; self.practice() }
        key("STYLE\n"+(prefs.extended ? "EXTENDED":"ORIGINAL"),box(290,80,118,52)) {
            self.prefs.extended.toggle(); self.savePrefs(); self.practice()
        }
        text("PULL LEFT TO SNAP  ·  RELEASE TO THROW",box(50,139,380,19),8,dim)
        for (i,title) in ["DRILLS","LIVE"].enumerated() {
            key(title,box(100+CGFloat(i)*150,190,130,38),sand,11) {
                self.scene.art = FieldArt(); self.scene.concept = self.concept
                self.scene.strength = self.arm; self.scene.extended = self.prefs.extended
                self.scene.start(live:i==1); self.liveHUD()
            }
        }
    }
    func newGame(_ resume: Match? = nil,sim: Bool = false) {
        drill = false
        match = resume ?? Match(minutes:prefs.minutes,receive:linked && stadiumID==0 ? 1:0)
        calls = 3; coverage = 0
        scene.art = uniforms()
        let id = teams[stadiumID]
        scene.stadium(Campus.team(id),mark(id),weather:prefs.weather)
        if sim || !humans.contains(true) { simulateAll() }
        else { advance() }
    }
    func simulateOne() {
        let side = match.side
        let a = Campus.team(teams[side])
        let d = Campus.team(teams[1-side])
        let line = rosters[side].prefix(11).map { $0.eligible ? $0.rating:3 }.reduce(0,+)/11
        let bonus = linked ? (side==0 ? program.staff[0]/4 : -program.staff[1]/4) : 0
        match.simulateSnap(attack:bound((a.offense+line)/2+bonus,1,10),defense:d.defense)
    }
    func simulateAll() {
        for _ in 0..<500 {
            if match.stage == .final { break }
            simulateOne()
        }
        if match.stage == .final { finalScore() }
        else { advance() }
    }
    func advance() {
        if linked { save(match) }
        if match.stage == .final { finalScore(); return }
        let cpu = !humans[match.side]
        defensive = cpu && prefs.defense && !(linked && program.career)
        if cpu && (!defensive || match.stage != .scrimmage && match.stage != .two || (match.downs==4 && match.distance>2)) {
            let old = match.side
            let prev = match.score
            for _ in 0..<120 {
                simulateOne()
                if match.stage == .final || match.side != old || defensive { break }
            }
            if match.stage == .final { finalScore(); return }
            if linked { save(match) }
            screen()
            text(Campus.team(teams[old]).name.uppercased(),box(16,33,448,30),16,gold)
            text(match.score[old] > prev[old] ? "SCORE  +\(match.score[old]-prev[old])":"GAME UPDATE",box(20,73,440,23),12)
            for (i,line) in match.log.prefix(4).enumerated() { text(line,box(20,104+CGFloat(i)*19,440,18),8,dim) }
            key("CONTINUE",box(158,192,164,31),sand) { self.advance() }
            scoreBug(); return
        }
        if match.stage == .receive {
            if !prefs.returns { match.series(25); advance(); return }
            screen(); text("GET READY!",box(50,38,380,30),15,gold)
            logo(teams[match.side],box(205,76,70,66))
            key("RECEIVE",box(85,169,141,35),sand,10) {
                self.match.series(3); self.match.stage = .receive; self.snap(returning:true)
            }
            key("TOUCHBACK",box(246,169,148,35),navy,10) {
                self.match.record("TOUCHBACK"); self.match.series(25); self.advance()
            }
            scoreBug(); return
        }
        if match.stage == .conversion || (match.downs==4 && !cpu && !match.tryPlay) {
            let pat = match.stage == .conversion
            screen()
            text(pat ? "TOUCHDOWN!" : "FOURTH DOWN",box(20,37,440,31),17,gold)
            text(Campus.team(teams[match.side]).name.uppercased()+"   "+match.down,box(20,78,440,25),10)
            key(pat ? "TWO POINTS":"GO FOR IT",box(32,126,129,42),sand,10) {
                if pat { self.match.stage = .two }
                self.snap()
            }
            key(pat ? "KICK PAT":"KICK\n\(117-match.ball) YDS",box(175,126,129,42),blue,10) { self.kick(false) }
            if !pat && !match.ot { key("PUNT",box(319,126,129,42),blue,10) { self.kick(true) } }
            scoreBug(); return
        }
        snap()
    }
    func snap(returning: Bool = false,change: Bool = true) {
        if change { concept = Playbook.choose(down:match.downs,need:match.distance,yard:match.ball,avoiding:concept) }
        let formation = change ? Int.random(in:0..<10):scene.result.formation
        let side = match.side
        let offense = rosters[side]
        let qb = offense.first { $0.position == "QB" && $0.eligible }
        let ratings = qb?.traits ?? [3,4,4,3]
        let receivers = eligible(offense)
        let shortNames = receivers.map { p in p.name.split(separator:" ").prefix(2).map { String($0.prefix(1)) }.joined(separator:".") }
        let pace = receivers.map { $0.traits[2] }.reduce(0,+)/receivers.count
        let staff = linked ? (side==0 ? program.staff[0]/2 : -program.staff[1]/2):0
        let edge = Campus.team(teams[side]).offense - Campus.team(teams[1-side]).defense + staff
        let difficulty = defensive ? 3-prefs.difficulty:prefs.difficulty
        let pattern = defensive ? coverage : Int.random(in:0...2)
        var model = PassingDrill(concept:concept,strength:ratings[1],live:true,extended:prefs.extended,
                                 yard:match.ball,contest:true,difficulty:difficulty,scheme:pattern,
                                 accuracy:ratings[0],speed:pace,edge:edge,formation:formation,flipped:match.downs%2==0)
        if returning { model.giveBall(returnKick:true) }
        passed = false
        scene.play(model,side:side,defense:defensive,line:match.line,labels:prefs.labels ? shortNames:[],steer:prefs.steer)
        liveHUD()
    }
    func scoreBug() {
        let strip = panel(box(135,246,210,24),0x202124)
        strip.isUserInteractionEnabled = false
        for i in 0...1 {
            let t = Campus.team(teams[i]), x: CGFloat = i==0 ? 0:126
            let block = panel(box(x,0,84,24),t.color,1,strip)
            panel(block.bounds,0,0.24,block)
            text(t.name,box(3,0,77,9),6,white,block,i==0 ? .left:.right)
            logo(t.id,box(i==0 ? 4:65,9,15,14),block)
            text("\(match.score[i])",box(i==0 ? 54:2,7,27,16),12,white,block)
            let timeouts = String(repeating:"=",count:bound(match.timeouts[i],0,3))
            text(timeouts,box(27,9,27,13),7,dim,block)
            if i == match.side { panel(box(0,22,84,2),gold,1,block) }
        }
        text(match.down,box(82,0,46,8),6,white,strip)
        scoreLabel = text(match.time,box(84,7,42,10),7,white,strip)
        text(match.period,box(84,16,42,8),6,white,strip)
    }
    func liveHUD() {
        screen(navy,field:true); playing = true
        pitch.isUserInteractionEnabled = true
        pitch.preferredFramesPerSecond = 60
        scene.timeScale = prefs.slow ? 0.73:1
        key("II",box(442,6,30,22),ink,10) { self.pausePage() }
        if drill { return }
        scoreBug()
        if defensive {
            key("SWITCH",box(6,238,75,24),ink) { self.scene.switchPlayer() }
            key("DIVE",box(404,238,69,24),ink) { self.scene.tackle() }
        }
        if scene.preSnap {
            let bar = panel(box(0,0,420,33),0,0)
            // Avoid covering the field with a transparent hit target.
            bar.isUserInteractionEnabled = false; snapBar = bar
            let name = defensive ? ["ZONE","MAN","DEEP","BLITZ"][coverage] : "AUDIBLE \(calls)"
            phaseButton = key(defensive ? "CALL · "+name:name,box(7,7,108,21),ink,7) {
                guard self.scene.preSnap else { return }
                if self.defensive { self.coverage = (self.coverage+1)%4 }
                else if self.calls>0 { self.calls -= 1; self.concept = Playbook.choose(down:self.match.downs,need:self.match.distance,yard:self.match.ball,avoiding:self.concept) }
                else { return }
                Audio.shared.cue("audible")
                self.snap(change:false)
            }
            let hint = defensive ? "TAP A DEFENDER TO SNAP":(humans[0] && humans[1] ? "PLAYER \(match.side+1)  ·  OFFENSE":(Playbook.formations[scene.result.formation]+" · "+PassingDrill.playNames[concept]).uppercased())
            text(hint,box(120,5,241,22),8,white,bar).backgroundColor = UIColor.black.withAlphaComponent(0.58)
        }
        timer = Timer.scheduledTimer(withTimeInterval:0.045,repeats:true) { [weak self] _ in self?.watchPlay() }
    }
    func watchPlay() {
        if scene.replaying { return }
        if !passed && scene.result.flight != nil {
            passed = true
            Audio.shared.cue("throw")
        }
        if !scene.preSnap { snapBar?.removeFromSuperview(); phaseButton?.removeFromSuperview() }
        if !match.ot && !match.tryPlay {
            let t = max(0,match.clock-scene.elapsed)
            scoreLabel?.text = String(format:"%d:%02d",t/60,t%60)
        }
        if scene.endPlay {
            timer?.invalidate(); timer = nil
            if prefs.vibration { UIImpactFeedbackGenerator(style:.light).impactOccurred() }
            let play = scene.result
            if play.result == .touchdown { Audio.shared.cue("audience_fg",0.62) }
            else if play.result == .pick || play.result == .miss { Audio.shared.cue("audience_dis",0.32) }
            else if play.carrier != nil || play.result == .sack { Audio.shared.cue("tackle",0.76) }
            postPlay()
        }
    }
    func postPlay() {
        screen(navy,field:true); pitch.isUserInteractionEnabled = false
        let p = scene.result
        let result = p.result == .keeper && p.handoff ? (p.returning ? "KICK RETURN":"RUSH") : (p.result?.rawValue ?? "DOWN")
        let yards = p.carrier != nil || p.result == .sack ? "   \(p.gained) YD":""
        let b = panel(box(108,12,264,28),0,0.83)
        text(result+yards,b.bounds,11,gold,b)
        key("NEXT",box(377,225,92,34),ink,10) {
            let side = self.match.side
            let quarter = self.match.quarter
            self.match.resolve(p)
            if side != self.match.side || self.match.quarter != quarter { self.calls = 3 }
            self.advance()
        }
        if prefs.replay {
            key("REPLAY",box(9,225,93,34),ink,9) {
                self.scene.replay(); self.screen(navy,field:true)
                self.key("SKIP",box(380,225,91,32),ink) { self.scene.stopReplay(); self.postPlay() }
                self.timer = Timer.scheduledTimer(withTimeInterval:0.1,repeats:true) { [weak self] _ in
                    guard let self = self else { return }
                    if !self.scene.replaying { self.postPlay() }
                }
            }
        }
        scoreBug()
    }
    func pausePage() {
        Audio.shared.cue("timeout",0.35)
        scene.pauseGame(); screen(); text("TIMEOUT",box(20,23,440,30),16,gold)
        key("RESUME",box(146,68,188,30),sand) { self.scene.resumeGame(); self.liveHUD() }
        if drill { key("PRACTICE",box(146,115,188,30)) { self.practice() }; return }
        key("BOX SCORE",box(35,111,194,29)) { self.boxScore(false) }
        key("SIM TO END",box(251,111,194,29)) { self.simulateAll() }
        key("CONTROLS",box(35,155,194,29)) { self.guide(0) { self.pausePage() } }
        key(linked ? "SAVE AND EXIT":"EXIT GAME",box(251,155,194,29)) {
            if self.linked { self.save(self.match); self.home() } else { self.exhibition() }
        }
        let i = defensive ? 1-match.side:match.side
        if scene.preSnap && match.timeouts[i]>0 {
            key("CALL TIMEOUT   \(match.timeouts[i])",box(115,205,250,29),blue) {
                self.match.timeouts[i] -= 1; self.calls = 3; self.snap()
            }
        }
    }
    func kick(_ punt: Bool) {
        screen()
        let pat = match.stage == .conversion
        text(punt ? "PUNT":(pat ? "EXTRA POINT":"\(117-match.ball) YARD FIELD GOAL"),box(12,35,456,31),15,gold)
        let hint = text("TAP AT FULL POWER",box(12,75,456,30),10)
        for i in 0..<40 {
            panel(box(60+CGFloat(i)*9,125,8,28),i<24 ? 0xbd493a:(i<34 ? sand:0x37a154))
        }
        let target = panel(box(227,119,26,40),white,0.7); target.isHidden = true
        let marker = panel(box(60,117,4,44),white)
        power = nil; meterStart = CACurrentMediaTime()
        timer = Timer.scheduledTimer(withTimeInterval:1/60.0,repeats:true) { [weak self,weak marker] _ in
            guard let self = self else { return }
            let t = CACurrentMediaTime()-self.meterStart
            let fraction = self.power == nil ? abs(sin(2.2*t)):(0.5+0.5*sin(3.5*t-1.57))
            marker?.frame.origin.x = 60+356*fraction
        }
        key("TAP",box(142,184,196,37),blue,12) {
            let value = Double(marker.frame.minX-60)/356
            if let strength = self.power {
                self.timer?.invalidate()
                Audio.shared.cue("kick")
                let accuracy = abs(value-0.5)
                let pos = punt ? "P":"K"
                let skill = self.rosters[self.match.side].first { $0.position==pos }?.rating ?? 5
                if punt {
                    self.match.punt(max(9,Int((44+Double(skill))*strength-accuracy*19)))
                } else {
                    let distance = pat ? 20 : 117-self.match.ball
                    let good = strength*Double(49+skill*2) >= Double(distance) && accuracy < max(0.065,0.29-Double(distance)/300)
                    self.match.kick(good:good)
                }
                self.screen()
                self.text(self.match.log.first ?? "KICK",box(15,80,450,35),12,gold)
                self.key("CONTINUE",box(155,153,170,33),sand) { self.advance() }
                self.scoreBug()
            } else {
                self.power = value; self.meterStart = CACurrentMediaTime()
                hint.text = "TAP IN THE CENTER"; target.isHidden = false
            }
        }
    }
    func finalScore() {
        Audio.shared.cue("success")
        if linked { save(match) }
        boxScore(true)
    }
    func boxScore(_ final: Bool) {
        screen()
        text(final ? "FINAL":"BOX SCORE",box(10,6,460,25),15,gold)
        let categories = ["PASS YDS","COMP / ATT","RUSH YDS","FIRST DOWNS","INT","SACKS"]
        for i in 0...1 {
            let x: CGFloat = i==0 ? 17:293
            let s = match.stats[i]
            logo(teams[i],box(x+5,35,39,38))
            text(Campus.team(teams[i]).name.uppercased(),box(x+48,33,124,18),9)
            text(String(match.score[i]),box(x+49,53,120,22),15,gold)
            let values = [String(s.yards),"\(s.completions) / \(s.attempts)",String(s.rush),String(s.firstDowns),String(s.picks),String(s.sacks)]
            for j in values.indices {
                let y = 84+CGFloat(j)*22
                if i==0 { text(categories[j],box(165,y,150,18),8,dim) }
                text(values[j],box(x,y,166,18),9)
            }
        }
        key("PLAY LOG",box(60,230,153,30)) { self.playLog(final) }
        key(final ? "CONTINUE":"BACK",box(254,230,161,30),sand) {
            if !final { self.pausePage(); return }
            if self.linked {
                self.program.finish(self.match)
                self.save(); self.hub()
            } else { self.exhibition() }
        }
    }
    func playLog(_ final: Bool) {
        screen(); header("PLAY LOG") { self.boxScore(final) }
        let list = scroll(box(17,37,446,184),match.log.count)
        for (i,l) in match.log.enumerated() { text(l,box(0,CGFloat(i)*26,440,24),9,i%2==0 ? white:dim,list) }
    }
}

#if DEBUG
extension Desk {
    // Runs on a fresh simulator only. It never touches user slots.
    func smoke() {
        #if targetEnvironment(simulator)
        DispatchQueue.main.asyncAfter(deadline:.now()+0.8) {
            guard UIFont(name:"PixelOperator8-Bold",size:8) != nil else { fatalError("Pixel font missing") }
            let root = FileManager.default.urls(for:.documentDirectory,in:.userDomainMask)[0]
            func grab(_ name: String) {
                precondition(self.board.subviews.count > 3)
                self.view.layoutIfNeeded()
                let size = self.view.bounds.size
                let format = UIGraphicsImageRendererFormat()
                format.scale = 1
                let img = UIGraphicsImageRenderer(size:size,format:format).image { _ in
                    self.view.drawHierarchy(in:self.view.bounds,afterScreenUpdates:true)
                }
                let bytes = img.pngData()!
                precondition(bytes.count > 2400)
                try! bytes.write(to:root.appendingPathComponent(name+".png"))
            }
            grab("01-title"); self.home(); grab("02-home")
            self.exhibition(true); grab("03-matchup")
            self.options({}); grab("04-options")
            self.pick(false,"SCHOOLS",back:{},done:{ _ in }); grab("05-picker")
            self.program = Program(school:141,name:"Test")
            self.hub(); grab("06-dynasty")
            self.rosterPage(0,true); grab("07-roster")
            self.recruits(); grab("08-recruiting")
            self.office(); self.statsPage(); self.league(); self.schedulePage()
            self.program = Program(school:10001,name:"Test")
            self.hub(); self.offers(); grab("09-career")
            self.exhibition(true); self.newGame(); self.match.series(25); self.snap()
            DispatchQueue.main.asyncAfter(deadline:.now()+0.7) {
                precondition(self.scene.preSnap && self.playing)
                grab("10-field")
                self.scene.play(PassingDrill(live:true,yard:25,contest:true),side:1,defense:true,line:35,labels:[],steer:true)
                self.scene.switchPlayer()
                self.pausePage()
                self.boxScore(false)
                self.practice(); self.home()
                try! Data("screens passed".utf8).write(to:root.appendingPathComponent("smoke-ok.txt"))
            }
        }
        #endif
    }
}
#endif
