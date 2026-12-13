import UIKit

extension Desk {
    func hub() {
        let p = program!
        linked = true; screen(p.team.color)
        panel(box(0,0,480,38),0,0.3)
        logo(p.school,box(10,3,32,32))
        text(p.team.name.uppercased(),box(47,3,226,19),13,white,nil,.left)
        text(p.coach.uppercased()+"    "+p.record,box(47,21,225,14),8,dim,nil,.left)
        text(p.career ? "SENIOR YEAR":"YEAR \(p.year)   ·   \(p.credits) CC",box(283,2,189,17),9,gold)
        text(p.stageTitle,box(283,20,189,14),8)
        frame(p.phase>0 ? "OFFSEASON":"THIS WEEK",box(12,52,224,119))
        if let f = p.next {
            logo(f.away,box(30,65,58,53)); logo(f.home,box(158,65,58,53))
            text("VS",box(93,76,62,32),16,gold)
            text(Campus.team(f.away).abbr+"   AT   "+Campus.team(f.home).abbr,box(19,120,210,18),10)
            text((f.home==p.school ? "HOME   ":"AWAY   ")+Campus.team(f.other(p.school)).name,box(22,142,204,17),8,dim)
        } else {
            let summary = p.signed > 0 ? Campus.team(p.signed).name : (p.phase==0 ? "BYE WEEK":p.stageTitle)
            text(summary.uppercased(),box(19,67,210,38),13,gold)
            text(p.career ? "\(p.offers.count) OFFERS" : "\(p.prospects.filter(\.signed).count) COMMITS",box(20,111,208,24),10)
            text(p.history.first ?? p.team.mascot,box(18,142,212,18),8,dim)
        }
        let labels = p.career ? ["HIGH SCHOOL","OFFERS","SCHEDULE","STATS","ROSTER","THE FEED"] : ["ROSTER","RECRUITING","LEAGUE","FRONT OFFICE","SCHEDULE","STATS"]
        for i in labels.indices {
            let x: CGFloat = i%2 == 0 ? 249:360
            key(labels[i],box(x,48+CGFloat(i/2)*42,104,35)) {
                switch labels[i] {
                case "ROSTER": self.rosterPage(0,true)
                case "RECRUITING": self.recruits()
                case "FRONT OFFICE": self.office()
                case "LEAGUE": self.league()
                case "SCHEDULE": self.schedulePage()
                case "OFFERS","HIGH SCHOOL": self.offers()
                case "THE FEED": self.feed()
                default: self.statsPage()
                }
            }
        }
        let status = p.career ? "\(p.ability) STARS    GRADE \(String(format:"%.1f",p.grade))    \(p.offers.count) OFFERS    \(3-p.visits.count) VISITS" : "FANS \(p.fans)%    SECURITY \(p.security)%    #\((p.rankings.firstIndex(of:p.school) ?? 0)+1)    \(p.team.conference)"
        text(status,box(15,178,450,17),8,gold)
        let feedBar = key((p.news.first ?? "WELCOME TO "+p.team.name).uppercased(),box(14,199,450,22),ink,8) { self.feed() }
        feedBar.rim = dim
        symbol("house.fill",9,232) { self.home() }
        symbol("wrench.fill",49,232) { self.options { self.hub() } }
        if p.phase > 0 {
            if p.career {
                key(p.signed==0 ? "SIGNING DAY":"VIEW COMMITMENT",box(245,231,215,31),sand) { self.offers() }
            } else {
                if p.phase==5 { key("JOBS",box(96,231,86,31)) { self.jobs() } }
                key(p.phase==5 ? "SIGN CLASS · NEXT YEAR":"NEXT ROUND",box(210,231,250,31),sand) {
                    self.program.offseason(); self.save(); self.hub()
                }
            }
        } else if p.next == nil {
            key("NEXT WEEK",box(290,231,170,31),sand) { self.program.finish(nil); self.save(); self.hub() }
        } else {
            key("SIM GAME",box(194,231,113,31)) { self.loadGame(sim:true) }
            key("PLAY GAME",box(317,231,147,31),sand,10) { self.loadGame() }
        }
    }
    func loadGame(resume: Match? = nil, sim: Bool = false) {
        guard let g = program.next else { hub(); return }
        linked = true; drill = false; humans = [true,false]
        teams = [program.school,g.other(program.school)]
        stadiumID = g.home==program.school ? 0:1
        kits = [stadiumID,1-stadiumID]; ballKind = 0
        rosters = [program.roster,Campus.roster(teams[1])]
        newGame(resume,sim:sim)
    }
    func rosterPage(_ side: Int,_ season: Bool) {
        let players = season ? program.roster:rosters[side]
        let uid = season ? program.school:teams[side]
        screen(Campus.team(uid).color)
        header(Campus.team(uid).name.uppercased()+"  ·  ROSTER") { if season { self.hub() } else { self.exhibition() } }
        text("POS     PLAYER                   YR   OVR   CON    GPA    XP",box(15,30,450,13),8,dim)
        let list = scroll(box(12,47,456,178),players.count,25)
        for (i,p) in players.enumerated() {
            let b = key("",box(4,CGFloat(i)*25,447,21),p.eligible ? (i>=24 ? muted:ink):0x8a3245,8,list) {
                self.player(i,side,season)
            }
            b.rim = i>=24 ? dim:white
            text(p.position,box(5,1,38,19),8,gold,b)
            text(p.name,box(48,1,154,19),8,white,b,.left)
            text(p.grade,box(203,1,36,19),8,dim,b)
            text(String(p.rating),box(251,1,30,19),8,gold,b)
            text(p.injury>0 ? "OUT \(p.injury)" : "\(p.energy)%",box(287,1,54,19),8,white,b)
            text(String(format:"%.1f",Double(p.gpa)/10),box(350,1,42,19),8,white,b)
            text(String(p.xp),box(400,1,40,19),8,dim,b)
        }
        text("24 ACTIVE    ·    SELECT A PLAYER FOR DETAILS",box(48,230,418,30),8,dim)
    }
    func player(_ i: Int,_ side: Int,_ season: Bool) {
        let p = season ? program.roster[i] : rosters[side][i]
        screen(); header(p.position+"   "+p.name.uppercased()) { self.rosterPage(side,season) }
        let captions = p.position == "QB" ? ["ACCURACY","ARM","SPEED","STAMINA"]:["SKILL","STRENGTH","SPEED","STAMINA"]
        frame("ATTRIBUTES",box(14,48,265,155))
        for j in 0...3 {
            let y = 61+CGFloat(j)*34
            text(captions[j],box(19,y,84,22))
            for c in 0..<10 {
                panel(box(106+CGFloat(c)*12,y+5,10,12),c<p.traits[j] ? gold:(c<p.ceiling[j] ? dim:muted))
            }
            if season && p.xp>=25 && p.traits[j] < p.ceiling[j] {
                key("+",box(238,y,27,22),blue,11) {
                    self.program.roster[i].xp -= 25; self.program.roster[i].traits[j] += 1
                    self.save(); self.player(i,side,season)
                }
            }
        }
        frame("PROFILE",box(293,48,168,155))
        text("\(p.grade)  ·  \(p.rating) OVR\n\nCONDITION  \(p.energy)%\nMORALE  \(p.morale)%\nGPA  \(String(format:"%.1f",Double(p.gpa)/10))\n\nXP  \(p.xp)",box(300,53,154,123),9)
        text(p.eligible ? (i<24 ? "ACTIVE":"RESERVE"):"UNAVAILABLE",box(303,176,147,15),8,gold)
        if season && !program.career {
            key("TUTOR · 1 CC",box(60,231,132,29)) {
                guard self.program.credits>0 && p.gpa<40 else { return }
                self.program.credits -= 1; self.program.roster[i].gpa = min(40,p.gpa+5)
                self.save(); self.player(i,side,season)
            }
            key("REST · 1 CC",box(201,231,117,29)) {
                guard self.program.credits>0 && p.energy<100 else { return }
                self.program.credits -= 1; self.program.roster[i].energy = 100
                self.save(); self.player(i,side,season)
            }
        }
        let source = season ? program.roster:rosters[side]
        if let other = source.indices.first(where:{ source[$0].position==p.position && $0 != i }) {
            key(i>other ? "PROMOTE":"SWAP",box(331,231,128,29),sand) {
                if season { self.program.roster.swapAt(i,other); self.save() }
                else { self.rosters[side].swapAt(i,other) }
                self.rosterPage(side,season)
            }
        }
    }
    func league(_ conf: Bool = false) {
        let p = program!
        screen(p.team.color); header(conf ? p.team.conference+" STANDINGS":"TOP 25") { self.hub() }
        let all = p.rankings
        let ranked = conf ? all.filter { Campus.team($0).conference==p.team.conference }:Array(all.prefix(25))
        let list = scroll(box(24,36,432,185),ranked.count)
        for (i,uid) in ranked.enumerated() {
            let t = Campus.team(uid), y = 26*CGFloat(i)
            panel(box(0,y,427,25),uid==p.school ? blue:ink,0.55,list)
            text("\(i+1)",box(4,y,24,25),8,gold,list)
            logo(uid,box(35,y+2,22,21),list)
            text(t.name.uppercased(),box(64,y,216,25),9,white,list,.left)
            text(t.conference,box(281,y,59,25),8,dim,list)
            text("\(p.wins[uid,default:0])-\(p.losses[uid,default:0])",box(350,y,65,25),9,white,list)
        }
        key(conf ? "TOP 25":"CONFERENCE",box(135,232,207,29)) { self.league(!conf) }
    }
    func schedulePage() {
        let p = program!
        screen(p.team.color); header("SCHEDULE   "+p.record) { self.hub() }
        let games = p.schedule
        let list = scroll(box(19,36,444,187),games.count)
        for (i,f) in games.enumerated() {
            let id = f.other(p.school), y = CGFloat(i)*26
            panel(box(0,y,438,24),f.week==p.week ? blue:ink,0.6,list)
            text("W\(f.week)",box(0,y,46,24),8,gold,list)
            logo(id,box(46,y+1,22,22),list)
            text((f.home==p.school ? "VS  ":"AT  ")+Campus.team(id).name,box(77,y,207,24),8,white,list,.left)
            text(f.title,box(287,y,70,24),7,gold,list)
            text(f.score(p.school),box(358,y,75,24),8,white,list)
        }
        text("YEAR \(p.year)   ·   \(p.team.name.uppercased())",box(59,231,397,31),9,dim)
    }
    func statsPage() {
        let p = program!, total = program.totals
        screen(p.team.color); header("SEASON STATS") { self.hub() }
        frame("OFFENSE",box(14,45,214,158))
        text("\(total.completions)/\(total.attempts) PASSING\n\(total.yards) YARDS\n\(total.touchdowns) TD   \(total.picks) INT\n\(total.sacks) SACKS\n\n\(total.rush) RUSH YARDS\n\(total.rushingTD) RUSH TD",box(22,54,196,140),10)
        frame("RECEIVERS",box(244,45,220,158))
        let targets = eligible(p.roster)
        for i in targets.indices {
            let y = 59+CGFloat(i)*26
            text(targets[i].name,box(250,y,116,21),8,white,nil,.left)
            text("\(total.catches[i]) / \(total.receiving[i]) / \(total.scores[i])",box(367,y,90,21),7,gold)
        }
        text("REC / YDS / TD",box(253,211,200,14),8,dim)
        text("LAST GAME    \(p.last.yards) YDS   \(p.last.touchdowns) TD   \(p.last.picks) INT",box(55,231,406,30),8)
    }
    func feed() {
        screen(); header("THE FEED") { self.hub() }
        let rows = program.news + program.history
        let list = scroll(box(16,38,448,181),rows.count)
        if rows.isEmpty { text("YOUR SEASON STARTS THIS WEEK",box(22,93,436,70),9,dim) }
        for (i,r) in rows.enumerated() { text(r,box(0,26*CGFloat(i),445,25),9,i==0 ? gold:white,list) }
    }
    func office() {
        let p = program!
        screen(); header("FRONT OFFICE    \(p.credits) CC") { self.hub() }
        let labels = ["STADIUM","TRAINING","REHAB","OFF. COACH","DEF. COACH"]
        let paths: [WritableKeyPath<Program,Int>] = [\.stadium,\.training,\.rehab]
        let levels = [p.stadium,p.training,p.rehab]+p.staff
        for i in labels.indices {
            let y = 35+CGFloat(i)*36, price = levels[i]+2
            text(labels[i],box(25,y,120,26),9,white,nil,.left)
            for j in 0..<10 { panel(box(154+14*CGFloat(j),y+6,11,14),j<levels[i] ? gold:muted) }
            key(levels[i]>=10 ? "MAX" : "+ 1   \(price) CC",box(314,y,135,26),p.credits>=price ? blue:muted) {
                guard p.credits>=price && levels[i]<10 else { return }
                self.program.credits -= price
                if i<3 { self.program[keyPath:paths[i]] += 1 } else { self.program.staff[i-3] += 1 }
                self.save(); self.office()
            }
        }
        key("TRAINING  "+["LIGHT","NORMAL","HARD"][p.intensity],box(115,232,250,29),sand) {
            self.program.intensity = (p.intensity+1)%3; self.save(); self.office()
        }
    }
    func recruits(_ mode: Int = 0, _ offset: CGFloat = 0) {
        let p = program!
        screen(); header("RECRUITING   \(p.remaining) HRS") { self.hub() }
        for (i,title) in ["ALL","MY BOARD","PORTAL","COMMITS"].enumerated() {
            key(title,box(14+CGFloat(i)*114,32,106,23),mode==i ? sand:navy) { self.recruits(i) }
        }
        let indices = p.prospects.indices.filter { i in
            let r = p.prospects[i]
            return [!r.transfer,r.board,r.transfer,r.signed][mode]
        }
        if indices.isEmpty { text(mode==2 ? "THE PORTAL OPENS AFTER THE SEASON":"NO PROSPECTS YET",box(12,89,456,50),9,dim) }
        let list = scroll(box(12,64,456,157),indices.count,31)
        for (n,i) in indices.enumerated() {
            let r = p.prospects[i], y = CGFloat(n)*31
            let b = key("",box(3,y,270,26),r.signed ? 0x275f40:(r.board ? blue:ink),8,list) { [weak list] in
                if !r.signed {
                    self.program.prospects[i].board.toggle()
                    self.program.prospects[i].hours = 0
                    self.save(); self.recruits(mode,list?.contentOffset.y ?? 0)
                }
            }
            text(r.player.position,box(5,1,33,24),8,gold,b)
            text(r.player.name,box(41,1,123,24),8,white,b,.left)
            text("OVR \(r.player.rating)  \(r.interest)%",box(166,1,100,24),8,white,b)
            if r.signed { text("SIGNED",box(284,y,149,27),8,gold,list); continue }
            key("\(r.hours)H  +5",box(280,y,78,26),r.hours>=15 ? muted:blue,8,list) { [weak list] in
                guard p.remaining>=5 && r.hours<15 && p.phase != 5 else { return }
                self.program.prospects[i].board = true; self.program.prospects[i].hours += 5
                self.save(); self.recruits(mode,list?.contentOffset.y ?? 0)
            }
            let allowed = p.week>=5 && p.next?.home==p.school && p.lastVisit != p.week && !r.visited
            key(r.visited ? "HOSTED":"VISIT",box(366,y,81,26),allowed ? sand:muted,8,list) { [weak list] in
                if allowed {
                    self.program.prospects[i].interest = bound(r.interest+18)
                    self.program.prospects[i].board = true; self.program.prospects[i].visited = true
                    self.program.lastVisit = p.week; self.save(); self.recruits(mode,list?.contentOffset.y ?? 0)
                } else { self.notify("VISITS","Host one recruit per home week from week five.") }
            }
        }
        list.contentOffset.y = max(0,min(offset,list.contentSize.height-list.bounds.height))
        key("AUTO RECRUIT  "+(p.automatic ? "ON":"OFF"),box(129,232,221,29),p.automatic ? sand:blue) {
            self.program.automatic.toggle(); self.save(); self.recruits(mode)
        }
    }
    func jobs() {
        let p = program!
        screen(); header("COACHING OFFERS") { self.hub() }
        let candidates = Campus.colleges.filter { $0.id != p.school && $0.power <= p.team.power + (p.security-50)/15 }
        let choices = candidates.sorted { $0.power > $1.power }.prefix(6)
        for (i,t) in choices.enumerated() {
            key(t.name.uppercased()+"   "+t.conference,box(70,34+CGFloat(i)*31,340,25)) {
                self.notify("Move to "+t.name+"?","Your current roster stays behind. You will start the next season at the new school.","Accept") {
                    self.program.offseason(job:t.id); self.save(); self.hub()
                }
            }
        }
        text("RETURN TO SIGN YOUR CURRENT CLASS",box(67,230,386,30),8,dim)
    }
    func offers() {
        let p = program!
        screen(); header(p.phase==0 ? "HIGH SCHOOL":"SIGNING DAY") { self.hub() }
        text("GRADE \(String(format:"%.1f",p.grade))   \(p.ability) STARS    \(p.offers.count) OFFERS    \(3-p.visits.count) VISITS",box(7,29,466,20),8,gold)
        let ids = p.interest.keys.sorted { p.interest[$0]! > p.interest[$1]! }
        if p.signed != 0 {
            logo(p.signed,box(192,64,96,92))
            text("COMMITTED TO "+Campus.team(p.signed).name.uppercased(),box(10,163,460,39),13,gold)
            text("END OF THE HIGH SCHOOL DEMO",box(59,224,411,36),8)
            return
        }
        if ids.isEmpty { text("PLAY YOUR FIRST GAME TO ATTRACT SCOUTS",box(10,94,460,60),9,dim) }
        let list = scroll(box(13,51,454,170),ids.count,33)
        for (i,id) in ids.enumerated() {
            let team = Campus.team(id), y = CGFloat(i)*33, offered = p.offers.contains(id)
            logo(id,box(3,y,28,27),list)
            text(team.name,box(36,y,148,27),8,white,list,.left)
            text("\(p.interest[id] ?? 0)%",box(186,y,47,27),8,dim,list)
            text(offered ? "OFFER":"SCOUT",box(234,y,60,27),8,offered ? gold:dim,list)
            if p.phase == 0 {
                key(p.visits.contains(id) ? "VISITED":"VISIT",box(307,y,134,26),blue,8,list) {
                    if p.visits.count>=3 || p.lastVisit==p.week || p.visits.contains(id) { self.notify("VISIT","Three schools total, once per week and once per school."); return }
                    self.program.visit(id); self.save(); self.offers()
                    self.notify(team.name,"\(team.stars) stars · $\(team.stars*250) weekly NIL pitch. Interest rose to \(self.program.interest[id] ?? 0)%.")
                }
            } else if offered {
                key("COMMIT",box(308,y,133,26),sand,8,list) {
                    self.notify("Sign with "+team.name+"?","This completes the senior season demo.","Commit") {
                        self.program.signed = id; self.save(); self.offers()
                    }
                }
            }
        }
        text("OFFERS AT 60%   ·   REACH SCHOOLS AT 92%",box(56,230,407,30),8,dim)
    }
}
