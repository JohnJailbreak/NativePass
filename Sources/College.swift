import Foundation

func bound(_ n: Int, _ lo: Int = 0, _ hi: Int = 100) -> Int { min(hi,max(lo,n)) }

struct School: Identifiable {
    let id: Int, name: String, abbr: String, conference: String, level: String, state: String
    let mascot: String, color: Int, trim: Int, offense: Int, defense: Int, rival: Int
    let kits: [[Int]]
    var power: Int { max(1,(offense+defense+1)/2) }
    var stars: Int { min(5,(power+1)/2) }
    var high: Bool { level == "HS" }

    init(_ a: [String], hs: Bool) {
        id = (Int(a[0]) ?? 0) + (hs ? 10000 : 0)
        name = a[1]
        abbr = hs ? String(a[1].prefix(3)).uppercased() : a[2].uppercased()
        conference = hs ? a[7] : a[3]
        level = hs ? "HS" : a[4]
        state = hs ? a[2] : a[5]
        mascot = hs ? a[3] : a[6]
        color = Int(a[hs ? 4 : 7],radix:16) ?? 0x0b3069
        trim = Int(a[hs ? 5 : 8],radix:16) ?? 0xffffff
        offense = hs ? 3 + (id*17)%7 : bound(Int(a[9]) ?? 5,1,10)
        defense = hs ? 3 + (id*31)%7 : bound(Int(a[10]) ?? 5,1,10)
        rival = hs ? 0 : Int(a[11]) ?? 0
        let p = color, t = trim, white = 0xffffff
        if hs {
            kits = [[p,p,t,t,p,p],[p,white,p,p,t,white],[t,t,p,p,t,t],[t,white,t,white,p,p]]
        } else {
            kits = a[12...15].map { raw in
                let chars = Array(raw.padding(toLength:36,withPad:"0",startingAt:0))
                return stride(from:0,to:36,by:6).map { Int(String(chars[$0..<($0+6)]),radix:16) ?? p }
            }
        }
    }
}

struct Athlete: Codable, Identifiable {
    var id = UUID()
    var name: String, position: String, year: Int, traits: [Int], ceiling: [Int]
    var energy = 100, morale = 78, gpa = 30, xp = 0, injury = 0
    var rating: Int { (traits.reduce(0,+)+2)/4 }
    var grade: String { ["FR","SO","JR","SR","GR"][bound(year-1,0,4)] }
    var eligible: Bool { gpa >= 20 && injury == 0 }
}

struct Dice {
    var value: UInt64
    mutating func draw(_ limit: Int) -> Int {
        value = value &* 6364136223846793005 &+ 1442695040888963407
        return Int((value >> 24) % UInt64(max(1,limit)))
    }
}

enum Campus {
    static let positions = ["QB","RB","WR","WR","WR","TE","OL","OL","OL","OL","OL","DL","DL","DL","DL","OLB","OLB","MLB","DB","DB","S","S","K","P"]
    static func rows(_ data: Data) -> [[String]] {
        String(decoding:data,as:UTF8.self).split(separator:"\n").map { line in
            line.split(separator:"\t",omittingEmptySubsequences:false).map(String.init)
        }
    }
    static let colleges = rows(Pack.colleges).map { School($0,hs:false) }
    static let schools = rows(Pack.highSchools).map { School($0,hs:true) }
    static let collegeIndex = Dictionary(uniqueKeysWithValues:colleges.map { ($0.id,$0) })
    static let highIndex = Dictionary(uniqueKeysWithValues:schools.map { ($0.id,$0) })
    static let players = Dictionary(grouping:rows(Pack.players)) { Int($0[0]) ?? 0 }
    static let schedules = Dictionary(grouping:rows(Pack.fixtures).map { $0.map { Int($0) ?? 0 } }) { $0[0] }
    static func team(_ id: Int) -> School { (id > 10000 ? highIndex[id] : collegeIndex[id]) ?? colleges[0] }

    static func create(_ position: String, _ quality: Int, _ year: Int, _ dice: inout Dice) -> Athlete {
        let pool = players[141] ?? []
        let first = ["Alex","Max","Cameron","Isaiah","Jaylen","Devin","Joe","Cole","Josh","Will","Kai","John","Aiden","Luke","Marcus","Aaron"]
        let last = ["Lewis","West","King","Davis","Reed","Burke","May","Watkins","Young","Moss","Evans","Clark","Wells","Frost","Moore","Baker","Swift","Starr"]
        let family = dice.draw(4)==0 && !pool.isEmpty ? String(pool[dice.draw(pool.count)][1].split(separator:" ").last ?? "Hill") : last[dice.draw(last.count)]
        let name = first[dice.draw(first.count)] + " " + family
        let traits = (0..<4).map { i in bound(quality+dice.draw(5)-2 + (i==2 && position=="WR" ? 1:0),1,10) }
        let maxes = traits.map { min(10,$0+dice.draw(4)) }
        return Athlete(name:name,position:position,year:year,traits:traits,ceiling:maxes)
    }

    static func roster(_ uid: Int) -> [Athlete] {
        var dice = Dice(value:UInt64(max(1,uid)))
        let school = team(uid)
        var rows = players[uid] ?? []
        return positions.map { pos in
            let yr = 1+dice.draw(4)
            var p = create(pos,school.power,yr,&dice)
            if let index = rows.firstIndex(where:{ $0[3] == pos }) {
                let row = rows.remove(at:index)
                p.name = row[1]; p.year = bound(Int(row[2]) ?? yr,1,5)
                for j in 0..<4 {
                    p.traits[j] = bound(Int(row[j+4]) ?? p.traits[j],1,10)
                    p.ceiling[j] = bound(Int(row[j+8]) ?? p.ceiling[j],p.traits[j],10)
                }
            }
            return p
        }
    }
}

struct Fixture: Codable, Identifiable {
    var id = UUID()
    var week: Int, away: Int, home: Int, title: String = ""
    var a = -1, h = -1
    var played: Bool { a >= 0 }
    var winner: Int { a > h ? away : home }
    func involves(_ id: Int) -> Bool { away == id || home == id }
    func other(_ id: Int) -> Int { away == id ? home : away }
    func score(_ id: Int) -> String {
        if !played { return "" }
        return (winner == id ? "W " : "L ") + (id == away ? "\(a)-\(h)" : "\(h)-\(a)")
    }
    mutating func sim() {
        let x = Campus.team(away), y = Campus.team(home)
        a = max(0, Int.random(in:7...38) + (x.offense-y.defense)*2)
        h = max(0, Int.random(in:9...40) + (y.offense-x.defense)*2)
        if a == h { h += 3 }
    }
}

struct Prospect: Codable, Identifiable {
    let player: Athlete
    var id: UUID { player.id }
    var interest: Int, hours = 0, board = false, signed = false, visited = false
    var transfer: Bool { player.year > 1 }
}

struct Program: Codable {
    var school: Int, coach: String
    var year = 1, week = 1, roster: [Athlete]
    var credits = 15, fans = 52, security = 65, stadium = 2, training = 2, rehab = 2
    var staff = [2,2], intensity = 1, automatic = false
    var prospects = [Prospect](), phase = 0, news = [String]()
    var games = [Fixture](), wins = [Int:Int](), losses = [Int:Int]()
    var totals = LineStats(), last = LineStats(), history = [String]()
    var grades = [Double](), interest = [Int:Int](), offers = [Int]()
    var visits = [Int](), lastVisit = 0, signed = 0, favorite = 64, ability = 3
    var pool = [Int](), seeds = [Int](), bracket = [Int]()
    var team: School { Campus.team(school) }
    var career: Bool { school > 10000 }
    var schools: [School] { career ? Campus.schools.filter { $0.state == team.state } : Campus.colleges.filter { $0.level == team.level } }
    var seasonEnd: Int { career ? 10 : (team.level == "D2" ? 11:14) }
    var remaining: Int { 30 + training*5 - prospects.reduce(0){$0+$1.hours} }
    var schedule: [Fixture] { games.filter { $0.involves(school) } }
    var next: Fixture? { games.first { $0.week==week && $0.involves(school) && !$0.played } }
    var record: String { "\(wins[school,default:0])-\(losses[school,default:0])" }
    var grade: Double {
        var weight = 0.0, sum = 0.0
        for (i,g) in grades.enumerated() { let w = 1+0.5*Double(i); weight += w; sum += g*w }
        return sum/max(1,weight)
    }
    var rankings: [Int] {
        var points = [Int:Int]()
        for uid in pool {
            points[uid] = 12*wins[uid,default:0] - 8*losses[uid,default:0] + 2*Campus.team(uid).power
        }
        return pool.sorted { points[$0,default:0] > points[$1,default:0] }
    }
    var stageTitle: String {
        if career && phase > 0 { return signed == 0 ? "SIGNING DAY" : "COMMITTED" }
        if phase > 0 { return ["","PORTAL 1","PORTAL 2","OFFER 1","OFFER 2","SIGNING DAY"][phase] }
        return next?.title.isEmpty == false ? next!.title : "WEEK \(week)"
    }
    init(school: Int, name: String, stars: Int = 3, favorite: Int = 64) {
        self.school = school; coach = name; roster = Campus.roster(school)
        ability = stars; self.favorite = favorite
        if career { roster[0].name = coach; roster[0].traits = Array(repeating:min(10,stars+4),count:4) }
        startYear()
    }
    mutating func startYear() {
        games = []; wins = [:]; losses = [:]; week = 1; phase = 0; bracket = []; seeds = []
        totals = LineStats(); last = LineStats(); prospects = []
        let clubs = schools
        pool = clubs.map(\.id)
        if career {
            let local = clubs.filter { $0.id != school && $0.conference == team.conference }.shuffled()
            let rest = clubs.filter { $0.id != school && $0.conference != team.conference }.shuffled()
            let rivals = local + rest
            for w in 1...10 {
                let other = rivals.isEmpty ? (school==10001 ? 10002:10001) : rivals[(w-1)%rivals.count].id
                games.append(Fixture(week:w,away:w%2==0 ? school:other,home:w%2==0 ? other:school))
            }
            return
        }
        if team.level == "D2" {
            for w in 1...11 {
                var pending = clubs.shuffled()
                while let t = pending.popLast(), !pending.isEmpty {
                    let options = pending.indices.filter { i in !games.contains { $0.involves(t.id) && $0.involves(pending[i].id) } }
                    let j = options.first { pending[$0].conference == t.conference } ?? options.first ?? 0
                    let other = pending.remove(at:j)
                    games.append(Fixture(week:w,away:t.id,home:other.id))
                }
            }
        } else {
            for row in Campus.schedules[(year-1)%16+1] ?? [] where row.count == 4 && row[1] > 0 {
                games.append(Fixture(week:row[1],away:row[2],home:row[3]))
            }
        }
        addProspects(transfers:false)
    }
    mutating func addProspects(transfers: Bool) {
        var random = Dice(value:UInt64(year*100000+school+(transfers ? 55000 : 0)))
        for i in 0..<(transfers ? 16 : 48) {
            let rating = 3 + random.draw(6)
            let age = transfers ? 2+random.draw(3) : 1
            let p = Campus.create(Campus.positions[i%24],rating,age,&random)
            prospects.append(Prospect(player:p,interest:bound(26+team.power*3-rating*3+random.draw(20))))
        }
    }
    mutating func recruit() {
        if automatic {
            let choices = prospects.indices.filter { !prospects[$0].signed }.sorted { prospects[$0].interest > prospects[$1].interest }
            for i in choices.prefix(6) where remaining >= 5 {
                prospects[i].board = true; prospects[i].hours += min(10,remaining)
            }
        }
        var count = prospects.filter(\.signed).count
        for i in prospects.indices where prospects[i].board && !prospects[i].signed {
            var p = prospects[i]
            p.interest = bound(p.interest + p.hours + (p.hours > 0 ? training : -2))
            p.hours = 0
            if week >= 6 && p.interest >= (phase > 2 ? 65:88) && count < 8 {
                count += 1; p.signed = true
                news.insert(p.player.name+" committed",at:0)
            }
            prospects[i] = p
        }
    }
    mutating func addResult(_ i: Int) {
        let g = games[i]
        wins[g.winner,default:0] += 1; losses[g.other(g.winner),default:0] += 1
    }
    mutating func finish(_ match: Match?) {
        guard phase == 0 else { return }
        let current = next
        if let m = match { last = m.stats[0]; totals.add(last) }
        for i in games.indices where games[i].week == week && !games[i].played {
            if let m = match, games[i].involves(school) {
                games[i].a = m.score[games[i].away == school ? 0:1]
                games[i].h = m.score[games[i].home == school ? 0:1]
            } else { games[i].sim() }
            addResult(i)
        }
        let won = current != nil && (match?.score[0] ?? 0) > (match?.score[1] ?? 0)
        if let f = current {
            let opponent = Campus.team(f.other(school))
            news.insert("W\(week)  " + opponent.name + "  " + (games.first { $0.id==f.id }?.score(school) ?? ""),at:0)
            if career { seniorGame(won) }
            else {
                fans = bound(fans+(won ? 6:-5)); security = bound(security+(won ? 4:-6))
                credits += (won ? 3:1) + fans/40 + stadium/4
            }
        }
        if !career {
            recruit()
            for i in roster.indices {
                var p = roster[i]
                let active = current != nil && i < 24 && p.eligible
                p.energy = bound(p.energy+rehab*2+9-(active ? 10+intensity*5:0))
                p.morale = bound(p.morale+(active ? (won ? 4:-3):-1))
                p.injury = max(0,p.injury-1)
                if active {
                    p.xp += training+3+intensity*3
                    p.gpa = bound(p.gpa+Int.random(in:-2...1),10,40)
                    if p.energy < 45 && Int.random(in:0..<8)==0 { p.injury = 2 }
                }
                roster[i] = p
            }
        }
        if career && week == 10 {
            phase = 5
            if offers.isEmpty { offers = Array(interest.keys.sorted{interest[$0]! > interest[$1]!}.prefix(3)) }
        } else if !career && week >= seasonEnd { postseason() }
        week += 1
    }
    mutating func postseason() {
        if week == seasonEnd {
            let ranked = rankings
            let count = team.level == "FBS" ? 12 : (team.level == "FCS" ? 24:32)
            seeds = Array(ranked.prefix(count))
            bracket = seeds
            if !seeds.contains(school), team.level == "FBS", wins[school,default:0] >= 6,
               let other = ranked.dropFirst(count).first(where:{$0 != school}) {
                games.append(Fixture(week:week+1,away:school,home:other,title:"BOWL GAME"))
            }
        } else {
            let results = games.filter { $0.week == week && $0.title != "BOWL GAME" }
            bracket = bracket.filter { uid in results.first(where:{$0.involves(uid)})?.winner == uid || !results.contains(where:{$0.involves(uid)}) }
        }
        if bracket.count < 2 {
            let title = bracket.first == school
            history.insert("Y\(year)  \(team.abbr)  \(record)  " + (title ? "NATIONAL CHAMPIONS" : (seeds.contains(school) ? "PLAYOFF":"SEASON")),at:0)
            if title { credits += 30; security = 100 }
            phase = 1; addProspects(transfers:true); return
        }
        let skip = bracket.count == 12 ? 4 : (bracket.count == 24 ? 8:0)
        for i in 0..<((bracket.count-skip)/2) {
            let title = bracket.count == 2 ? "NATIONAL TITLE" : (bracket.count == 4 ? "SEMIFINAL":"PLAYOFF")
            games.append(Fixture(week:week+1,away:bracket[bracket.count-1-i],home:bracket[skip+i],title:title))
        }
    }
    mutating func offseason(job: Int? = nil) {
        guard !career && phase > 0 else { return }
        if phase < 5 { recruit(); phase += 1; return }
        if let job = job, job != school {
            school = job; roster = Campus.roster(job); security = 65; fans = 50
            training = 2; stadium = 2; rehab = 2; staff = [2,2]
        } else {
            roster.removeAll { $0.year >= 5 || ($0.year >= 3 && $0.rating >= 9 && Double.random(in:0..<1)<0.35) }
            for i in roster.indices {
                roster[i].year += 1; roster[i].energy = 100; roster[i].injury = 0
            }
            roster += prospects.filter(\.signed).map(\.player)
            var start = [Athlete]()
            let depth = Campus.roster(school)
            for (i,pos) in Campus.positions.enumerated() {
                let best = roster.indices.filter { roster[$0].position == pos }.max { roster[$0].rating < roster[$1].rating }
                if let index = best { start.append(roster.remove(at:index)) }
                else { var p = depth[i]; p.year = 1; p.name = "Walk-on \(i+1)"; start.append(p) }
            }
            roster = start + Array(roster.prefix(6))
        }
        year += 1; startYear()
    }
    mutating func seniorGame(_ won: Bool) {
        let g = last.qbGrade
        grades.append(g + (won ? 2:0))
        let before = ability
        if g >= 11 && ability < 5 { ability += 1 }
        if g < 4 && ability > 1 { ability -= 1 }
        let push = (g+(won ? 2:0)-9)*2.5
        let scout = interest.keys.randomElement()
        for uid in Array(interest.keys) {
            let d = push*(uid == scout ? 2:1) + Double((ability-before)*8) + Double.random(in:-3...3)
            interest[uid] = bound((interest[uid] ?? 0)+Int(d.rounded()))
        }
        let choices = Campus.colleges.filter { interest[$0.id] == nil && $0.stars <= ability+2 }.shuffled()
        for school in choices.prefix(3) { interest[school.id] = bound(41 + (ability-school.stars)*9 + Int(push)) }
        if week == 1 { interest[favorite] = 38 }
        checkOffers()
    }
    mutating func checkOffers() {
        for (uid,n) in interest where !offers.contains(uid) {
            if n >= (Campus.team(uid).stars - ability > 1 ? 92:60) { offers.append(uid) }
        }
    }
    mutating func visit(_ uid: Int) {
        if !career || visits.count >= 3 || lastVisit == week || visits.contains(uid) || phase > 0 { return }
        visits.append(uid); lastVisit = week
        interest[uid] = bound((interest[uid] ?? 0)+10+(uid == favorite ? 12:6))
        checkOffers()
    }
}
