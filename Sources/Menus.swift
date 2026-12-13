import UIKit
import SpriteKit
import UniformTypeIdentifiers

extension Desk {
    func options(_ back: @escaping ()->Void) {
        screen(); header("OPTIONS",back)
        let titles = ["QUARTER","DIFFICULTY","DEFENSE","PASS STYLE","DRAG TO RUN","KICK RETURNS","WEATHER","NAMES","REPLAYS","VIBRATION","GAME SPEED","HELP"]
        let yn = { (b: Bool) in b ? "ON":"OFF" }
        let values = ["\(prefs.minutes) MIN",["EASY","NORMAL","HARD","EXTREME"][prefs.difficulty],yn(prefs.defense),prefs.extended ? "EXTENDED":"ORIGINAL",yn(prefs.steer),yn(prefs.returns),["CLEAR","RAIN","SNOW","NIGHT"][prefs.weather],yn(prefs.labels),yn(prefs.replay),yn(prefs.vibration),prefs.slow ? "SLOW":"NORMAL","CONTROLS"]
        for i in titles.indices {
            let x = CGFloat(i/6)*224+17, y = CGFloat(i%6)*31+33
            text(titles[i],box(x,y,110,24),8,white,nil,.left)
            key(values[i],box(x+115,y,93,24),blue) {
                switch i {
                case 0: self.prefs.minutes = self.prefs.minutes%3+1
                case 1: self.prefs.difficulty = (self.prefs.difficulty+1)%4
                case 2: self.prefs.defense.toggle()
                case 3: self.prefs.extended.toggle()
                case 4: self.prefs.steer.toggle()
                case 5: self.prefs.returns.toggle()
                case 6: self.prefs.weather = (self.prefs.weather+1)%4
                case 7: self.prefs.labels.toggle()
                case 8: self.prefs.replay.toggle()
                case 9: self.prefs.vibration.toggle()
                case 10: self.prefs.slow.toggle()
                default: self.guide(0) { self.options(back) }; return
                }
                self.savePrefs(); self.options(back)
            }
        }
        text("SETTINGS SAVE ON THIS DEVICE",box(55,231,390,28),8,dim)
    }
    func guide(_ page: Int,_ back: (() -> Void)? = nil) {
        let topics = ["PASSING","RUNNING","DEFENSE","KICKING","DYNASTY","QB CAREER"]
        let copy = [
            ["Pull left anywhere on the field to snap.","Pull farther for a deeper pass.","Aim below your finger to throw upfield.","Tap a second finger for a bullet or lob.","Release to throw. Lead your receiver.","Return to your starting point to keep it."],
            ["Tap the circled back to hand off.","Drag to steer. Lift to keep running.","Flick up or down to juke.","Flick back to hesitate.","Flick forward or double tap to dive.","Consecutive jukes lose power."],
            ["Use CALL to cycle coverages.","Tap a defender to start the play.","Drag to steer your player.","Double tap to dive or jump for a pass.","SWITCH takes the closest other defender.","Turn off defense for simulated CPU drives."],
            ["On fourth down choose go, kick or punt.","Tap once for power. Aim for full power.","Tap again as the marker crosses center.","Short kicks tolerate a wider miss.","After a touchdown try one or two.","Kick returns use the running controls."],
            ["Play or simulate one week at a time.","Recruit weekly. Higher interest helps.","Host a visit at home from week five.","Train players and watch their GPA.","Upgrade facilities with coaching credits.","Use the portal before Signing Day."],
            ["Create a high school quarterback.","Play ten senior games to draw attention.","Yards, scores and accuracy raise grades.","Visit up to three colleges, one per week.","A strong game helps you earn offers.","Choose your school on Signing Day."]]
        screen(); header("HOW TO PLAY") { if let back = back { back() } else { self.home(3) } }
        frame(topics[page],box(27,43,426,170))
        for (j,line) in copy[page].enumerated() { text(line,box(33,54+CGFloat(j)*25,414,20),9) }
        key("PREV",box(100,230,80,29)) { self.guide((page+5)%6,back) }
        text("\(page+1) / 6",box(193,232,94,24))
        key("NEXT",box(300,230,80,29)) { self.guide((page+1)%6,back) }
    }
    func credits() {
        screen(); header("CREDITS") { self.home(self.activeTab) }
        frame("RBC 27",box(22,40,436,87))
        text("OWEN C (TFM)  ·  CREATOR & PROJECT LEAD\nKEE WHI  ·  DEVELOPER\nTFM AND JJ  ·  SCOREBOARDS\nRBC 27 FIELD AND COMMUNITY ROSTER TEAMS",box(30,48,420,72),9)
        frame("RETRO BOWL COLLEGE",box(22,144,436,71))
        text("NEW STAR GAMES  ·  SIMON READ\nART BY @PIXELNFL  ·  MUSIC BY HEATLEY BROS\nFIVE ACES PUBLISHING AND JOHN HOLDEN",box(30,151,420,57),9)
        text("NATIVEPASS 0.3  ·  UNOFFICIAL SWIFT PORT",box(54,234,412,24),8,gold)
    }
    func trophies() {
        screen(); header("TROPHY ROOM") { self.home(3) }
        var rows = [String]()
        for (i,slot) in slots.enumerated() {
            guard let p = slot?.program else { continue }
            rows.append("SLOT \(i+1)   \(p.team.name)   \(p.record)   \(p.totals.yards) PASS YDS")
            rows += p.history
            if p.signed != 0 { rows.append("SIGNED WITH "+Campus.team(p.signed).name) }
        }
        if rows.isEmpty { text("START A DYNASTY OR CAREER TO SET RECORDS",box(20,100,440,52),9,dim) }
        let list = scroll(box(16,38,448,181),rows.count)
        for (i,r) in rows.enumerated() { text(r,box(0,26*CGFloat(i),445,25),9,r.contains("CHAMPIONS") ? gold:white,list) }
    }
    func slotPage(_ senior: Bool,_ manage: Bool = false) {
        screen(); header(manage ? "SAVES & BACKUPS" : (senior ? "QB CAREER":"DYNASTY")) { self.home(self.activeTab) }
        key("DYNASTY",box(80,31,150,23),senior ? navy:sand) { self.slotPage(false,manage) }
        key("CAREER",box(246,31,150,23),senior ? sand:navy) { self.slotPage(true,manage) }
        for row in 0..<5 {
            let i = row+(senior ? 5:0), y = CGFloat(row)*32+62
            let p = slots[i]?.program
            let desc = p.map { "\($0.team.name.uppercased())  \($0.record)  Y\($0.year)  \($0.stageTitle)" } ?? "EMPTY  ·  NEW GAME"
            let b = key("",box(19,y,manage ? 284:440,26),i==current ? blue:nil) { self.openSlot(i) }
            text("\(i+1)",box(4,0,24,26),9,gold,b)
            if let program = p { logo(program.school,box(32,3,20,20),b) }
            text(desc,box(57,0,b.bounds.width-65,26),8,white,b,.left)
            if manage {
                if p != nil {
                    key("EXPORT",box(310,y,76,26)) { self.exportSave(i) }
                    key("RESET",box(393,y,67,26),0x983134) {
                        self.notify("Reset slot \(i+1)?","This erases this NativePass save on this device.","Reset") {
                            do {
                                try FileManager.default.removeItem(at:Storage.url(i)); self.slots[i] = nil; self.slotPage(senior,true)
                            } catch { self.notify("RESET FAILED",error.localizedDescription) }
                        }
                    }
                } else {
                    key("IMPORT",box(310,y,150,26)) { self.importIndex = i; self.importCareer = senior; self.loadPicker() }
                }
            }
        }
        if manage { text("NATIVEPASS JSON  ·  IMPORT INTO AN EMPTY SLOT",box(51,231,421,30),8,dim) }
        else { key("SAVES & BACKUPS",box(149,231,185,29)) { self.slotPage(senior,true) } }
    }
    func exportSave(_ i: Int) {
        let u = Storage.url(i)
        let picker = UIDocumentPickerViewController(forExporting:[u],asCopy:true)
        present(picker,animated:true)
    }
    func loadPicker() {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes:[.json],asCopy:true)
        picker.delegate = self; present(picker,animated:true)
    }
    func documentPicker(_ controller: UIDocumentPickerViewController,didPickDocumentsAt urls: [URL]) {
        guard let url = urls.first, slots[importIndex] == nil else { return }
        do {
            let slot = try Storage.decode(Data(contentsOf:url),career:importCareer)
            try Storage.write(slot,importIndex); slots[importIndex] = slot; slotPage(importCareer,true)
        } catch { notify("IMPORT FAILED","Choose a NativePass JSON save for the selected mode.") }
    }
    func openSlot(_ i: Int) {
        current = i; prefs.slot = i; savePrefs()
        if let slot = slots[i] {
            program = slot.program
            if let game = slot.match, program.next != nil { loadGame(resume:game) }
            else { hub() }
        } else {
            isSenior = i >= 5; setupName = isSenior ? "Alex King":"Coach"; starCount = 3
            newSchool = isSenior ? 10001:141; favorite = 64; setupProgram()
        }
    }
    func setupProgram() {
        let t = Campus.team(newSchool)
        screen(); header(isSenior ? "CREATE YOUR QB":"NEW DYNASTY") { self.slotPage(self.isSenior) }
        frame(isSenior ? "QUARTERBACK":"HEAD COACH",box(23,45,207,146))
        key(setupName,box(39,65,175,33),blue,10) {
            let d = UIAlertController(title:self.isSenior ? "Quarterback name":"Coach name",message:nil,preferredStyle:.alert)
            d.addTextField { $0.text = self.setupName; $0.autocapitalizationType = .words }
            d.addAction(UIAlertAction(title:"Cancel",style:.cancel))
            d.addAction(UIAlertAction(title:"Save",style:.default) { _ in
                let n = String((d.textFields?.first?.text ?? "").prefix(26)).trimmingCharacters(in:.whitespaces)
                if !n.isEmpty { self.setupName = n }; self.setupProgram()
            }); self.present(d,animated:true)
        }
        if isSenior {
            key("STARS   \(starCount)",box(39,109,175,27),sand) { self.starCount = self.starCount%5+1; self.setupProgram() }
            key("DREAM  "+Campus.team(favorite).name,box(39,145,175,27)) {
                self.pick(false,"DREAM SCHOOL",back:self.setupProgram) { self.favorite = $0; self.setupProgram() }
            }
        } else { text("BUILD YOUR PROGRAM\nRECRUIT A CLASS\nWIN THE NATIONAL TITLE",box(30,106,193,69),8,dim) }
        frame(isSenior ? "HIGH SCHOOL":"SCHOOL",box(248,45,207,146))
        logo(t.id,box(325,55,52,50))
        text(t.name.uppercased(),box(257,106,190,20),11)
        text(t.state+" · "+(isSenior ? t.mascot:t.conference),box(253,125,198,14),8,dim)
        key("CHANGE TEAM",box(272,147,159,28)) {
            self.pick(self.isSenior,"SELECT SCHOOL",back:self.setupProgram) { self.newSchool = $0; self.setupProgram() }
        }
        key("START",box(154,218,172,34),sand,12) {
            self.program = Program(school:self.newSchool,name:self.setupName,stars:self.starCount,favorite:self.favorite)
            self.save(); self.hub()
        }
    }
    func pick(_ hs: Bool,_ title: String,level: String = "FBS",back: @escaping () -> Void,done: @escaping (Int)->Void) {
        screen(); header(title,back)
        let all = hs ? Campus.schools:Campus.colleges.filter { $0.level==level }
        if !hs {
            for (i,div) in ["FBS","FCS","D2"].enumerated() {
                key(div,box(82+CGFloat(i)*110,32,101,31),level==div ? sand:nil) {
                    self.pick(false,title,level:div,back:back,done:done)
                }
            }
        }
        var groups = [String]()
        for t in all {
            let name = hs ? t.state:t.conference
            if !groups.contains(name) { groups.append(name) }
        }
        if hs { groups.sort() }
        let cols = hs ? 8:4
        let w: CGFloat = hs ? 56:110, h: CGFloat = hs ? 26:36
        let y: CGFloat = hs ? 34:75
        let list = scroll(box(8,y,464,225-y),(groups.count+cols-1)/cols,h)
        for (i,g) in groups.enumerated() {
            let row = i/cols, n = min(cols,groups.count-row*cols)
            let x = (464-w*CGFloat(n))/2+CGFloat(i%cols)*w
            key(g,box(x+3,CGFloat(row)*h,w-6,h-5),nil,8,list) {
                let members = all.filter { hs ? $0.state == g:$0.conference == g }
                self.pickList(members,g,0,back:{ self.pick(hs,title,level:level,back:back,done:done) },done:done)
            }
        }
        key("SEARCH ALL",box(155,232,163,28)) {
            let a = UIAlertController(title:"Find a school",message:nil,preferredStyle:.alert)
            a.addTextField { $0.placeholder = "School or mascot" }
            a.addAction(UIAlertAction(title:"Cancel",style:.cancel))
            a.addAction(UIAlertAction(title:"Search",style:.default) { _ in
                let query = a.textFields?.first?.text ?? ""
                let found = (hs ? Campus.schools:Campus.colleges).filter { ($0.name+" "+$0.mascot+" "+$0.abbr).localizedCaseInsensitiveContains(query) }
                self.pickList(found,"SEARCH",0,back:{self.pick(hs,title,level:level,back:back,done:done)},done:done)
            })
            self.present(a,animated:true)
        }
        key("RANDOM",box(367,232,98,28),sand) { if let s = all.randomElement() { done(s.id) } }
    }
    func pickList(_ all: [School],_ group: String,_ page: Int,back: @escaping () -> Void,done: @escaping (Int)->Void) {
        screen(); header(group,back)
        let filtered = all.sorted { $0.name < $1.name }
        if all.isEmpty { text("NO SCHOOLS FOUND",box(25,100,430,48)) }
        for (i,t) in filtered.dropFirst(page*12).prefix(12).enumerated() {
            let r = box(13+CGFloat(i%3)*153,34+CGFloat(i/3)*48,146,41)
            let b = key("",r,nil,8,nil) { done(t.id) }
            logo(t.id,box(6,6,29,29),b)
            text(t.name.uppercased(),box(39,5,100,16),8,white,b)
            text(t.high ? t.state+" "+t.mascot : "OFF \(t.offense) DEF \(t.defense)",box(38,22,102,13),7,dim,b)
            b.accessibilityLabel = t.name
        }
        if page>0 { key("PREV",box(80,232,85,28)) { self.pickList(all,group,page-1,back:back,done:done) } }
        text("\(page+1) / \(max(1,(all.count+11)/12))",box(182,232,116,27))
        if (page+1)*12<all.count { key("NEXT",box(317,232,85,28)) { self.pickList(all,group,page+1,back:back,done:done) } }
    }
    func exhibition(_ fresh: Bool = false) {
        if fresh {
            linked = false; highMode = false; teams = [141,35]; kits = [1,0]
            humans = [true,false]; rosters = teams.map(Campus.roster); stadiumID = 1; ballKind = 0
        }
        screen()
        text("EXHIBITION GAME",box(60,4,360,25),15)
        let art = uniforms()
        for i in 0...1 {
            let x: CGFloat = i == 0 ? 10:407
            text("P\(i+1)",box(x,33,63,15))
            key(humans[i] ? "HUMAN":"CPU",box(x,49,63,31)) { self.humans[i].toggle(); self.exhibition() }
            key("CHANGE\nTEAM",box(x,89,63,31)) {
                self.pick(self.highMode,"EXHIBITION GAME",back:{ self.exhibition() }) { id in
                    self.teams[i] = id; self.rosters[i] = Campus.roster(id); self.exhibition()
                }
            }
            key("ROSTER",box(x,129,63,31)) { self.rosterPage(i,false) }
            let t = Campus.team(teams[i])
            photo(art.previews[i],box(i==0 ? 70:297,41,113,117),flip:i==1)
            let left: CGFloat = i==0 ? 13:249
            text(t.name.uppercased(),box(left,164,218,23),14)
            text("OFFENSE  "+String(repeating:"★",count:max(1,(t.offense+1)/2)),box(left,187,218,13),8,0x79c6ff)
            text("DEFENSE  "+String(repeating:"★",count:max(1,(t.defense+1)/2)),box(left,201,218,13),8,0xff8282)
        }
        frame("UNIFORMS",box(184,41,112,56))
        for i in 0...1 {
            key(["HOME","AWAY","ALT1","ALT2"][kits[i]],box(190+CGFloat(i)*52,50,47,31)) {
                self.kits[i] = (self.kits[i]+1)%4; self.exhibition()
            }
        }
        frame("BALL \(ballKind+1)",box(196,112,88,48))
        let ball = key("",box(204,121,72,31)) { self.ballKind = (self.ballKind+1)%4; self.exhibition() }
        let oval = panel(box(24,10,24,11),[0x742019,0xf9fbfd,0xffbe20,0x28c5fe][ballKind],1,ball)
        oval.layer.cornerRadius = 5; oval.isUserInteractionEnabled = false
        symbol("xmark",9,232) { self.home(self.activeTab) }
        symbol("wrench.fill",49,232) { self.options { self.exhibition() } }
        key("STADIUM\n"+(stadiumID==0 ? "AWAY":"HOME"),box(185,232,104,31)) { self.stadiumID = 1-self.stadiumID; self.exhibition() }
        key("SWITCH TO\n"+(highMode ? "COLLEGES":"HIGH SCHOOLS"),box(298,232,110,31)) {
            self.highMode.toggle(); self.teams = self.highMode ? [10001,10002]:[141,35]
            self.rosters = self.teams.map(Campus.roster); self.exhibition()
        }
        symbol("arrow.right",439,232) { self.newGame() }
    }
    func uniforms() -> FieldArt {
        let colors = [0,0xffffff,0xffbe20,0x28c5fe]
        let sets = (0...1).map { Campus.team(teams[$0]).kits[kits[$0]] }
        return FieldArt(kits:sets,ballColor:colors[ballKind])
    }
}
