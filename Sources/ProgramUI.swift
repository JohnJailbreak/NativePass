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
    // Card coordinates are in the original 480 x 270 menu space.
    func rosterPage(_ side: Int,_ season: Bool,_ requested: Int = 0) {
        let roster = season ? program.roster:rosters[side]
        let chart = DepthChart(roster)
        let pages = max(1,(roster.count+9)/10)
        let page = (requested+pages)%pages
        screen()
        let title = text("ROSTER",box(158,5,164,22),16)
        title.shadowColor = .black; title.shadowOffset = CGSize(width:-2,height:2)
        for x in [CGFloat(146),312] { photo(FieldArt.graphic("badge"),box(x,7,22,22)) }
        text("PLAYERS \(roster.count) / 30",box(138,28,204,14))
        text("\(page+1) / \(pages)",box(311,28,42,14))
        for direction in [-1,1] {
            let go = { [weak self] in self?.rosterPage(side,season,page+direction) }
            let arrow = UIButton(frame:box(direction < 0 ? 267:353,19,38,27))
            arrow.accessibilityLabel = direction < 0 ? "Previous page":"Next page"
            text(direction < 0 ? "<":">",box(0,9,38,14),8,white,arrow)
            arrow.addAction(UIAction { _ in Audio.shared.cue("click",0.18); go() },for:.touchUpInside)
            board.addSubview(arrow)
        }
        let indices = Array(chart.cards.dropFirst(10*page).prefix(10))
        for (n,index) in indices.enumerated() {
            let player = roster[index]
            let count = min(5,indices.count-5*(n/5))
            let x = CGFloat(240-count*36+4+(n%5)*72)
            let y = CGFloat(indices.count <= 5 ? 90:46+88*(n/5))
            let card = key("",box(x,y,64,80),0x555555) { self.player(index,side,season) }
            card.accessibilityLabel = player.position+" "+player.name
            photo(RosterArt.background(player.unit),box(2,2,60,36),card)
            photo(RosterArt.portrait(player),box(16,2,32,36),card)
            text(player.position,box(4,3,20,11),8,white,card,.left)
            photo(RosterArt.year(player.year),box(5,14,14,11),card)
            photo(RosterArt.mood(player.mood),box(50,3,11,11),card)
            panel(box(1,39,62,2),white,1,card).isUserInteractionEnabled = false
            text(String(player.surname.prefix(7)),box(3,42,58,12),8,white,card)
            photo(RosterArt.stars(player.rating,0xffff00),box(12,56,41,9),card)
            let status = chart.status(index,player)
            if status != "STARTER" {
                card.rim = player.eligible ? dim:(player.benched == true ? sand:0xff5555)
                text(status,box(3,66,58,11),7,card.rim,card)
            } else if season && player.xp >= 25 && player.traits != player.ceiling {
                text("LEVEL UP",box(3,66,58,11),7,gold,card)
            }
            card.accessibilityValue = "\(player.grade), \(player.rating) of 10, \(status)"
        }
        symbol("arrow.left",8,232) { if season { self.hub() } else { self.exhibition() } }
        for (j,name) in ["MORALE","OFFENSE","DEFENSE"].enumerated() {
            let x = CGFloat(264+j*72)
            frame(name,box(x,232,64,32))
            if j == 0 {
                let mean = roster.map { bound($0.morale) }.reduce(0,+)/max(1,roster.count)
                text("\(mean)%",box(x+5,241,32,13))
                photo(RosterArt.mood(max(0,(mean-1)/15)),box(x+39,242,11,11))
            } else {
                let stars = RosterArt.stars(chart.rating(offense:j == 1),j == 1 ? 0x60c7ff:0xff4040)
                photo(stars,box(x+11,244,41,9))
            }
        }
    }

    func player(_ i: Int,_ side: Int,_ season: Bool,_ more: Bool = false) {
        let players = season ? program.roster:rosters[side]
        let chart = DepthChart(players)
        guard let offset = chart.cards.firstIndex(of:i) else { return }
        let p = players[i], canEdit = !season || !program.career
        let status = chart.status(i,p)
        let peers = players.indices.filter { players[$0].position == p.position && $0 != i }
        func refresh(_ change: (inout Athlete) -> Void) {
            if season { change(&program.roster[i]); save() }
            else { change(&rosters[side][i]) }
            player(i,side,season,more)
        }
        screen()
        let heading = text(p.position+" - "+p.name.uppercased(),box(14,5,452,22),16)
        heading.shadowColor = .black; heading.shadowOffset = CGSize(width:-2,height:2)
        symbol("arrow.left",8,232) { self.rosterPage(side,season,offset/10) }
        for d in [-1,1] {
            let next = chart.cards[(offset+d+players.count)%players.count]
            let b = UIButton(frame:box(d < 0 ? 0:457,84,23,70))
            b.accessibilityLabel = d < 0 ? "Previous player":"Next player"
            for n in 0..<8 {
                let x = CGFloat(d < 0 ? n+6:16-n)
                panel(box(x,CGFloat(35-n),1,CGFloat(2*n+1)),white,1,b).isUserInteractionEnabled = false
            }
            b.addAction(UIAction { [weak self] _ in self?.player(next,side,season,more) },for:.touchUpInside)
            board.addSubview(b)
        }
        frame(p.role,box(24,40,208,176))
        frame("ATTRIBUTES",box(248,40,208,176))
        let xp = max(0,p.xp)
        if !more {
            let mood = ["TOXIC","BAD","POOR","OK","GOOD","GREAT","EXCELLENT"][p.mood]
            let condition = p.injury > 0 ? "INJURED":p.energy >= 100 ? "PERFECT":p.energy >= 85 ? "GREAT":p.energy >= 65 ? "GOOD":p.energy >= 40 ? "TIRED":"EXHAUSTED"
            let year = ["FRESHMAN","SOPHOMORE","JUNIOR","SENIOR","FIFTH YEAR"][bound(p.year-1,0,4)]
            let lines = ["YEAR: "+year,"MORALE: "+mood,"CONDITION: "+condition,
                         "GPA: "+String(format:"%.1f",Double(p.gpa)/10),"RATING:","POTENTIAL:"]
            for (row,line) in lines.enumerated() {
                let y = CGFloat(51+12*row)
                text(line,box(41,y,170,12),8,row == 2 && p.benched == true ? sand:white,nil,.left)
                if row == 1 { photo(RosterArt.mood(p.mood),box(45+CGFloat(line.count*8),y,11,11)) }
                if row == 2 && (p.benched == true || p.injury > 0) {
                    photo(RosterArt.condition(p.injury > 0 ? 0:3),box(min(215,45+CGFloat(line.count*8)),y,11,11))
                }
            }
            photo(RosterArt.stars(p.rating,sand),box(96,101,41,9))
            photo(RosterArt.potential(p.potential),box(119,113,41,9))
            let state = panel(box(38,145,96,14),backdrop)
            state.layer.borderWidth = 2; state.layer.borderColor = UIColor.white.cgColor
            text(status,state.bounds,8,p.eligible ? white:gold,state)
            key("i",box(211,45,16,16)) {
                self.notify(p.role,"\(p.name)  ·  \(p.grade)\n\(p.energy)% condition  ·  \(p.morale)% morale\n\(xp) XP  ·  \(p.rating) OVR\n\nA GPA below 2.0, injury or benching moves the next eligible player up the depth chart.")
            }
        } else {
            photo(RosterArt.portrait(p),box(36,51,48,54))
            let values = ["\(p.grade)   \(p.rating) OVR","MORALE  \(p.morale)%","CONDITION  \(p.energy)%","XP  \(xp) / 25"]
            for (j,value) in values.enumerated() {
                text(value,box(92,CGFloat(53+13*j),130,12),8,white,nil,.left)
            }
            text(peers.isEmpty ? status:"DEPTH CHART",box(37,111,128,12),8,gold,nil,.left)
            if peers.isEmpty {
                text("NO OTHER "+p.position,box(37,126,130,13),8,dim,nil,.left)
            } else {
                let line = ([i]+peers).sorted().map { String(players[$0].surname.prefix(7)) }.joined(separator:" / ")
                text(line,box(37,126,182,14),8,white,nil,.left)
            }
            text("GPA "+String(format:"%.1f",Double(p.gpa)/10),box(37,148,104,14),8,white,nil,.left)
        }
        key(more ? "BACK":"MORE",box(178,152,39,16)) { self.player(i,side,season,!more) }
        panel(box(25,180,205,2),white)
        text("XP LEVEL \(1+bound(p.upgrades ?? 0,0,1000))",box(89,175,78,12)).backgroundColor = rgba(backdrop)
        panel(box(32,188,192,17),0)
        panel(box(34,190,CGFloat(min(25,xp))*188/25,13),sand)
        for j in 0...3 {
            let y = CGFloat(50+40*j)
            let caption = p.attributes[j]
            text(caption,box(257,y,161,12),8,white,nil,.left)
            let cap = bound(p.ceiling[j],p.traits[j],10)
            panel(box(256,y+14,192,20),0)
            let width = CGFloat(cap)*18.8
            let track = panel(box(258,y+16,width,16),0)
            track.layer.borderColor = rgba(sand).cgColor; track.layer.borderWidth = 1
            panel(box(258,y+16,CGFloat(p.traits[j])*18.8,16),sand)
            if season && xp >= 25 && p.traits[j] < cap {
                key("+",box(426,y-6,23,19),blue,11) {
                    refresh { $0.xp -= 25; $0.traits[j] += 1; $0.upgrades = 1+bound($0.upgrades ?? 0,0,1000) }
                }
            } else {
                key("i",box(434,y-5,16,16)) {
                    self.notify(caption,"\(p.traits[j]) / 10   ·   Potential \(cap) / 10\n\n"+(p.traits[j] == cap ? "Fully developed.":"Upgrade this attribute for 25 XP during a season."))
                }
            }
        }
        if canEdit {
            key(p.benched == true ? "BENCHED":"BENCH",box(98,232,88,31),p.benched == true ? sand:nil) {
                refresh { $0.benched = $0.benched == true ? nil:true }
            }
            if season {
                key("TUTOR\n1 CC",box(196,232,78,31)) {
                    guard self.program.credits > 0 && p.gpa < 40 else { return }
                    self.program.credits -= 1
                    refresh { $0.gpa = min(40,$0.gpa+5) }
                }
                key("REST\n1 CC",box(284,232,78,31)) {
                    guard self.program.credits > 0 && p.energy < 100 else { return }
                    self.program.credits -= 1
                    refresh { $0.energy = 100 }
                }
            }
            if !peers.isEmpty {
                key("SWAP",box(372,232,90,31)) {
                    self.chooseTeammate(i,side,season,peers)
                }
            }
        }
    }
    private func chooseTeammate(_ index: Int,_ side: Int,_ season: Bool,_ peers: [Int]) {
        let roster = season ? program.roster:rosters[side]
        screen()
        header("SWAP "+roster[index].surname.uppercased()) { self.player(index,side,season) }
        let list = scroll(box(86,46,316,176),peers.count,33)
        for (n,j) in peers.enumerated() {
            let other = roster[j]
            key(other.position+"   "+other.name+"   \(other.rating) OVR",box(5,CGFloat(n*33),300,28),nil,8,list) {
                if season { self.program.roster.swapAt(index,j); self.save() }
                else { self.rosters[side].swapAt(index,j) }
                self.player(j,side,season)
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

// A compact lossless atlas from the supplied *_co portrait frames,
// co_year, attitude, condition, star_rating_cb and star_rating_cbn.
// The data table has no face IDs. Select a stable variant per name.
private enum RosterArt {
    static let atlas = UIImage(data:Data(base64Encoded:"""
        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
        """,options:.ignoreUnknownCharacters)!)!.cgImage!
    static func crop(_ x:Int,_ y:Int,_ w:Int,_ h:Int) -> UIImage {
        UIImage(cgImage:atlas.cropping(to:CGRect(x:x,y:y,width:w,height:h))!)
    }
    static func background(_ unit:Int) -> UIImage { crop(192+unit*60,288,60,36) }
    static func year(_ n:Int) -> UIImage { crop(77+bound(n-1,0,3)*14,288,14,11) }
    static func mood(_ n:Int) -> UIImage { crop(bound(n,0,6)*11,288,11,11) }
    static func condition(_ n:Int) -> UIImage { crop(133+n*11,288,11,11) }
    static func portrait(_ player: Athlete) -> UIImage {
        let n = player.name.utf8.reduce(0) { ($0*31+Int($1))%96 }
        return crop(n%12*32,n/12*36,32,36)
    }
    static func potential(_ n:Int) -> UIImage { crop((n%8)*41,318+(n/8)*9,41,9) }
    static func stars(_ rating:Int,_ tint:Int) -> UIImage {
        let n = bound(rating,0,10)
        let src = crop(n%8*41,300+(n/8)*9,41,9)
        let format = UIGraphicsImageRendererFormat(); format.scale = 1
        return UIGraphicsImageRenderer(size:src.size,format:format).image { ctx in
            let rect = CGRect(origin:.zero,size:src.size)
            src.draw(in:rect)
            rgba(tint).setFill()
            ctx.fill(rect,blendMode:.multiply)
            src.draw(in:rect,blendMode:.destinationIn,alpha:1)
        }
    }
}
