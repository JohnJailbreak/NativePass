import UIKit
import SpriteKit
import UniformTypeIdentifiers

// Original small English bitmap font. Store a single line of glyph cells
// including bearings and baseline so I, W, punctuation and spaces keep their advances.
enum FieldType {
    private static let atlas = UIImage(data:Data(base64Encoded:"iVBORw0KGgoAAAANSUhEUgAAAskAAAAOCAYAAADdR4HIAAAFYklEQVR42u1d627rIAyGqe//yuxPM1Hiy4dtSLL6k460NkCM7zacrbbWSo9aazm+q7WWUkoZx4zjtTHIuBXPuTmz3++kRVrbyqMreH/n5zPy8b7fS3vK8N66nbJ5Ng8ttou8S4qrT5fZ02w5fex3+sGoPf2URCKRSCQSiUQi8YFMkhOJRCKRSCQSiUySE4lEIpFIJBIJGS/m++OSRi3l7z5Ve/9cSyl/n48xKLp7IB/rje/uv3+PPdHSrVn79Ufaxnd2NHM0XI6eJGo/KA8E3hTLc4KmEz+p7SDre+cD67v4DoDVJwvtxj22lfM1GUXpgOBnGrcuopvauoK+NOpZ75u0d1wtO6/9zfIQ4bF3DUA/CqI/ivxFnRNiGewfgueQ/szi04jYGeIPtTil0KzaqtX//wdwfP1P+wPzkBqhDz/BhLd3MDl9ZpS+tDdYKxue9cInHGXR1hmMkZyP7oV6tkMnNR5w/EDnabzV+F0HoOtz8wLpb4PBnL6T9AWwAZVnKO1eGa2aj8rKqgMoj5XgW1faHWoHszqwWnao/XGfV/IyMA6JemnZmzQW8buIf7gzKL2Jlpd3zA77TzxTL62xRuskiwkDlUBIzqK11qS5nIJbEhWJNi6YH4n6GCDGBP4K49N4wAXJVY64p0dLxjWeSc+urIS1Uw6hS8Xq012SiIRPtw65aoX9EwL1TU/QwvzujJwtdkvFRWn+MZzr+kn75fiBzJd0VZvPFVnc3NEfSrQjMp4Zg3byqTh59YkO1/m0zJdkVv7HaVC0zznpWU/TC12nM/KPzwevKIXjureIE+QUf3RmxNwTbVEJinDlZMZYW5TgZxMprXDQns8UOFLQsAZATXeo51rw4WhDxs4E3Bk+IoXIjG5YCxXP+t737yjyVtrdHYucuxT+KJ2a/7fEj2hSqbjoKVY4n8kl4lqiPhuzKL/F8VJbW6Md8W9IQeqJI1JxZOW5Zf4M35A4vEP/uYLQ62fQPMSbP1D8pJ6/rugwaE5BEjCSiEfRp1XoRhpcXfGIrjHi9CI6Kwh/pSQaccrUCYAnUZH2jSbfs8XEikRtortlsh9UxtZEe/Z4bEb3PJ3+Y75kd96THG8Si/AV0Y2rMHbCuEQ5OkGOOgVa3ezw2t1TirodBe8T8YRiNyJRlwpli/8S6OmL3d4/8r8nWbsnjDg27vpFG6BVDhZa0KR3JmE0dm6PzjEyDx3ncohRnbQ7OlXkfjvVSeGKIWKtyvyD+YvwDtG3lfdFdzrSK99r1WH0+N5Dn0e+0p3klXZL+Wzu/4BwQdTrd5+WOEXf97XKGL3Lrcl7hx+PsuOd8YizA3SfVKLovWtrsWFrPjirN3ey41ekg0SvW2hMQDqnlqsG6LFFX1FIV0yoZ11yvKxK1ipJrhPDKe54/CVdZ5C6D5brEKuvW3gSjVWd9B0JpJdHM89n6PXKiNPtKNl7fzvKyr0/Yf6uo16vHNHrfKuTMDSeWe0ZuYIWfTTuteWouO5ZN8KO0GtmHr5pdkjcI1f1Db3uhBS6XMdX2r+Wp2h7nI1l1iTZElyiEss6+jfuPZO0UfPCk1tH0lQtvO6/63loeYe2LmWbhvnI+qRcvOsjXV9J91AZKn9+ltzbxH3qiuh0FI8mdIvlwYwMLftbua6yr6qMqU4aT35JuS7hen+Q/UHzx59ROSHxI8rPOuc0q95G2rO2/sx8Kk4qxYjJ5oAk1GrLVdLDQDt25+GKH0B0gh0H6MNSG0b1BqCRG8vqAxWbt3WSE7KyW4pkq1ATW+QTXVBZg3HiS6AVqYkw3kbwtX4Jz8KTxQ1J6La4IjQKvtaOnybf/It7iUQikUgkEonEgF/l0volhYd8rAAAAABJRU5ErkJggg==")!)!.cgImage!
    private static let widths = [4, 4, 9, 10, 8, 8, 8, 5, 6, 6, 10, 8, 5, 6, 4, 7, 8, 6, 8, 8, 8, 8, 8, 8, 8, 8, 4, 5, 7, 8, 7, 8, 10, 8, 8, 8, 8, 8, 8, 8, 8, 6, 8, 8, 8, 9, 8, 8, 8, 8, 8, 8, 8, 8, 8, 9, 8, 8, 8, 6, 7, 6, 8, 4, 5, 8, 8, 8, 8, 8, 7, 8, 8, 6, 8, 8, 6, 10, 8, 8, 8, 8, 8, 8, 7, 8, 8, 9, 8, 8, 8, 8, 4, 8, 9]
    private static let starts = widths.reduce([0]) { $0+[$0.last!+$1] }

    static func label(_ string: String, shadow: Bool = false) -> UIImageView {
        let glyphs = string.unicodeScalars.map { (32...126).contains($0.value) ? Int($0.value)-32:31 }
        let width = glyphs.reduce(0) { $0+widths[$1] }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let size = CGSize(width:CGFloat(max(1,width)),height:14)
        let image = UIGraphicsImageRenderer(size:size,format:format).image { renderer in
            renderer.cgContext.interpolationQuality = .none
            var x: CGFloat = 0
            for index in glyphs {
                let w = CGFloat(widths[index])
                if let glyph = atlas.cropping(to:box(CGFloat(starts[index]),0,w,14)) {
                    UIImage(cgImage:glyph).draw(at:CGPoint(x:x,y:0))
                }
                x += w
            }
        }
        let v = UIImageView(image:image)
        v.isAccessibilityElement = true; v.accessibilityLabel = string
        v.layer.magnificationFilter = .nearest; v.layer.minificationFilter = .nearest
        if shadow {
            v.layer.shadowColor = UIColor.black.cgColor; v.layer.shadowOpacity = 1
            v.layer.shadowRadius = 0; v.layer.shadowOffset = CGSize(width:-1,height:1)
        }
        return v
    }
}

private enum ExhibitionArt {
    static let title = UIImage(data:Data(base64Encoded:"iVBORw0KGgoAAAANSUhEUgAAAGkAAAATCAYAAACTOyOdAAAA1ElEQVR42u1ZQQ7DIAwj0/7/Ze+yXlBQY5JtTWdfKhUMTY1JEDbeADBYmFmauzN/BfdX8e5wH0O4PCRSAzwdOyJgXZtegbC9LZqYfcCy3Mp4vZicccPzzuPJSQ1gK+Ujq+Pok+G6liL67nIr4/XG2PlXqzY5qVNOEvIAAMb10Xwtkb6dX6ZtL1JASKQPuKnFdseUl3dxBytOpHA6nioc/rVwuKNb2FxTebyQkzodZpnEN6ufOXxWrDYmH5x9e1W8Z32YeeWkTk7SfdJ1uXJSA0ikBngBRhe2NW/npLsAAAAASUVORK5CYII=")!)!
    static let buttons = ["iVBORw0KGgoAAAANSUhEUgAAAEoAAAAiCAYAAAD4d09GAAAAoUlEQVR42u3asQ3DIBRF0fcoPFA2ggUySxaAjTJQGtzEDrZ+YpeRfG8FojuC6mPt6r130ZptS1IC6XeLiSOk6XZHSNLr+VjXaX8IUmyRJCnnzJM7KIF0EgoCoIACCiiggCKggAIKKKCAAoqAAgoooIACioACCqg/ghrHyFdvtPA4AK21ohNk25sbVUpBJUCS3r9ZGKt/r7X2+R+1bChGkqQZ6a0qX/4GEdQAAAAASUVORK5CYII=","iVBORw0KGgoAAAANSUhEUgAAAEoAAAAiCAYAAAD4d09GAAAAg0lEQVR42u3asQ0CMRBFwb8OKIjGqIXGKIjEREirs08iIEHMi+wNR868ifTN6n2Yc04cDaaq+n1A2nc0qT64XG+Ekjwf9+VlDUhrO4uB5bNAgQIFChQoUAIFChQoUKBACRQoUKBAgRIoUKBA/RBU/0b+93YWlVjSOKtvtIzjQCtSkrwARUAdPtZFqXgAAAAASUVORK5CYII=","iVBORw0KGgoAAAANSUhEUgAAACEAAAAiCAYAAADRcLDBAAAAiUlEQVR42u3YsRGAIAwF0P8pHMiNYAFncQHYyIFssBIxR2u4834qOIq8S6oPYarWWuFUJAkAYRag78cRYFm3zwHnsbdzsI8eANsnAECM0XUNtsJswHAdQgghhBBCCCGEEEIIIcSvEX0884qB7MNPztl9CiT5mkRKyR3QUvmsKFhKef4n7ssMAABc+JgqX5DZI1IAAAAASUVORK5CYII=","iVBORw0KGgoAAAANSUhEUgAAACEAAAAiCAYAAADRcLDBAAAAbklEQVR42u3YsQ2AMBBD0fgKBmIxZmExBqI5CoR0hFBiUfyrkjR+itI4rTHn6FpkZtpCJdV9uAGjPNWDaV4+B+zb+riRcALecuIPDxMECBAgQIAAAQIECBAgbIhaz1w18NbK3YW4b+Yxqurur4EDbzYdPhQ1wN8AAAAASUVORK5CYII="].map { UIImage(data:Data(base64Encoded:$0)!)! }
}

extension Desk {
    // rm_options_exh has its own controls. Keep the full settings menu
    // available on the title screen without crowding the exhibition room.
    func exhibitionOptions() {
        screen()
        photo(ExhibitionArt.title,box(187,7,105,19))
        func button(_ x: CGFloat,_ y: CGFloat,_ label: String,_ action: @escaping ()->Void) -> UIButton {
            let i = label.isEmpty ? 2:0
            let art = ExhibitionArt.buttons[i]
            let b = UIButton(type:.custom)
            b.frame = CGRect(origin:CGPoint(x:x,y:y),size:art.size)
            b.setBackgroundImage(art,for:.normal)
            b.setBackgroundImage(ExhibitionArt.buttons[i+1],for:.highlighted)
            b.addAction(UIAction { _ in Audio.shared.cue("click",0.18); action() },for:.touchUpInside)
            board.addSubview(b)
            if label.isEmpty {
                photo(FieldArt.graphic("arrowL"),box(2,0,32,32),b)
            } else {
                let v = FieldType.label(label)
                v.center = CGPoint(x:38,y:16)
                v.isAccessibilityElement = false
                b.addSubview(v)
            }
            return b
        }
        for x in [CGFloat(140),320] { photo(FieldArt.graphic("badge"),box(x,8,20,20)) }
        let weather = bound(prefs.exhibitionWeather ?? 0,0,3)
        let light = bound(prefs.exhibitionLight ?? 0,0,4)
        let rows = ["WEATHER","DRIVE\nDIRECTION","KICKOFF\nRETURNS","QUARTERS","TIME OF\nDAY"]
        let values = [
            ["RANDOM","SUN","RAIN","SNOW"][weather],
            ["RIGHT","LEFT","BOTH"][bound(prefs.scheme,0,2)],
            prefs.returns ? "ON":"OFF",
            String(prefs.minutes)+(prefs.minutes == 1 ? " MIN":" MINS"),
            ["RANDOM","DAY","AFTERNOON","EVENING","NIGHT"][light]
        ]
        for i in rows.indices {
            let x: CGFloat = i < 2 ? 230:231
            let y = CGFloat([46,88,128,170,212][i])
            let lines = rows[i].components(separatedBy:"\n")
            for (j,line) in lines.enumerated() {
                let v = FieldType.label(line)
                v.frame.origin = CGPoint(x:x-10-v.bounds.width,y:y+16+CGFloat(j*14-lines.count*7))
                board.addSubview(v)
            }
            let b = button(x,y,values[i]) {
                switch i {
                case 0: self.prefs.exhibitionWeather = (weather+1)%4
                case 1: self.prefs.scheme = (self.prefs.scheme+1)%3
                case 2: self.prefs.returns.toggle()
                case 3: self.prefs.minutes = self.prefs.minutes%3+1
                default: self.prefs.exhibitionLight = (light+1)%5
                }
                self.savePrefs(); self.exhibitionOptions()
            }
            b.accessibilityLabel = rows[i].replacingOccurrences(of:"\n",with:" ")
            b.accessibilityValue = values[i]
        }
        button(10,232,"") { self.exhibition() }.accessibilityLabel = "arrow.left"
    }
    func options(_ back: @escaping ()->Void) {
        screen(); text("OPTIONS",box(22,4,436,24),15); symbol("arrow.left",8,3,back)
        let titles = ["QUARTER","DIFFICULTY","DEFENSE","PASS STYLE","DRAG TO RUN","KICK RETURNS","WEATHER","NAMES","REPLAYS","VIBRATION","GAME SPEED","HELP"]
        let yn = { (b: Bool) in b ? "ON":"OFF" }
        let values = ["\(prefs.minutes) MIN",["EASY","NORMAL","HARD","EXTREME"][prefs.difficulty],yn(prefs.defense),prefs.extended ? "EXTENDED":"ORIGINAL",yn(prefs.steer),yn(prefs.returns),["CLEAR","RAIN","SNOW","NIGHT"][prefs.weather],yn(prefs.labels),prefs.replayTitle,yn(prefs.vibration),prefs.slow ? "SLOW":"NORMAL","CONTROLS"]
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
                case 8: self.prefs.cycleReplay()
                case 9: self.prefs.vibration.toggle()
                case 10: self.prefs.slow.toggle()
                default: self.guide(0) { self.options(back) }; return
                }
                self.savePrefs(); self.options(back)
            }
        }
        text("DRIVE DIRECTION",box(17,223,110,24),8,white,nil,.left)
        key(["RIGHT","LEFT","BOTH"][bound(prefs.scheme,0,2)],box(132,223,93,24),blue) {
            self.prefs.scheme = (self.prefs.scheme+1)%3
            self.savePrefs(); self.options(back)
        }
        text("STADIUM PULSE",box(241,223,110,24),8,white,nil,.left)
        key(yn(prefs.stadiumPulse != false),box(356,223,93,24),blue) {
            self.prefs.stadiumPulse = self.prefs.stadiumPulse == false
            self.savePrefs(); self.options(back)
        }
    }
    func guide(_ page: Int,_ back: (() -> Void)? = nil) {
        let topics = ["PASSING","RUNNING","BEFORE THE SNAP","COVERAGES","AFTER THE SNAP","KICKING","DYNASTY","QB CAREER"]
        let copy = [
            ["Touch the field to snap and drop back.","Hold and pull against the drive to aim.","Pull farther to lead a deeper route.","Tap a second finger for bullet or lob.","Lift to pass. Pull back to the start","and release for a quarterback keeper."],
            ["Touch the circled back for a handoff.","Your runner goes forward automatically.","Flick up or down to juke, back to stutter.","Flick forward to dive. Time it at contact","to truck a defender in front of you.","Enable DRAG TO RUN in Options to steer."],
            ["Tap CALL to set a coverage.","SHOW cycles through blitz, Cover 2,","Cover 3 and no disguise.","The QB sees the look you show. Your DBs","need time to get back to their real spots.","Tap a circled defender to start the play."],
            ["Cover 0: man coverage and extra rush.","Cover 1: man with one deep safety.","Cover 2: two deep, watch the middle.","Cover 3: three deep, protect the flats.","Prevent: keep the play in front of you.","Tap a call to close the coverage row."],
            ["Drag anywhere to move your defender.","Double tap in flight to jump for the ball.","Double tap to dive at a runner.","A missed dive leaves you on the turf.","Tap SWITCH to cycle nearby defenders.","A second finger can switch as you run."],
            ["On fourth down, play or kick.","For a kick, tap at full power.","Tap again as the marker crosses center.","For a punt, select a coverage player.","Lock direction, then power. Chase the return.","Kick returns use the running controls."],
            ["Play or simulate one week at a time.","Recruit weekly. Higher interest helps.","Host a visit at home from week five.","Train players and watch their GPA.","Upgrade facilities with coaching credits.","Use the portal before Signing Day."],
            ["Create a high school quarterback.","Play ten senior games to draw attention.","Yards, scores and accuracy raise grades.","Visit up to three colleges, one per week.","A strong game helps you earn offers.","Choose your school on Signing Day."]]
        screen(); header("HOW TO PLAY") { if let back = back { back() } else { self.home(3) } }
        frame(topics[page],box(27,43,426,170))
        for (j,line) in copy[page].enumerated() { text(line,box(33,54+CGFloat(j)*25,414,20),9) }
        key("PREV",box(100,230,80,29)) { self.guide((page+topics.count-1)%topics.count,back) }
        text("\(page+1) / \(topics.count)",box(193,232,94,24))
        key("NEXT",box(300,230,80,29)) { self.guide((page+1)%topics.count,back) }
    }
    func credits() {
        screen(); header("CREDITS") { self.home(self.activeTab) }
        frame("RBC 27",box(22,40,436,87))
        text("OWEN C (TFM)  ·  CREATOR & PROJECT LEAD\nKEE WHI  ·  DEVELOPER\nTFM AND JJ  ·  SCOREBOARDS\nRBC 27 FIELD AND COMMUNITY ROSTER TEAMS",box(30,48,420,72),9)
        frame("RETRO BOWL COLLEGE",box(22,144,436,71))
        text("NEW STAR GAMES  ·  SIMON READ\nART BY @PIXELNFL  ·  MUSIC BY HEATLEY BROS\nFIVE ACES PUBLISHING AND JOHN HOLDEN",box(30,151,420,57),9)
        text("HEISMAN 27 \(GameDiagnostics.version)  ·  UNOFFICIAL SWIFT PORT",box(54,234,412,24),8,gold)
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
                        self.notify("Reset slot \(i+1)?","This erases this save on this device.","Reset") {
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
        if manage { text("HEISMAN 27 JSON  ·  IMPORT INTO AN EMPTY SLOT",box(51,231,421,30),8,dim) }
        else { key("SAVES & BACKUPS",box(149,231,185,29)) { self.slotPage(senior,true) } }
    }
    func debugLogPage() {
        screen(); header("EXPORT DEBUG LOG") { self.home(3) }
        let stats = GameDiagnostics.shared.summary()
        frame("THIS SESSION",box(18,43,444,67))
        let counts = [stats.events,stats.plays,stats.slow,stats.errors]
        for (i,label) in ["EVENTS","PLAYS","GAPS > 50 MS","ERRORS"].enumerated() {
            let x = CGFloat(20+i*110)
            text(String(counts[i]),box(x,56,110,24),14,gold)
            text(label,box(x,81,110,16),8,white)
        }
        let status = stats.memoryOnly ? "STORAGE ERROR · SAVE BEFORE QUITTING":"RECENT SESSIONS · SAVED ON THIS DEVICE"
        text(status,box(12,121,456,18),9,stats.memoryOnly ? gold:dim)
        text("Plays, controls, frame timing, settings and device details",box(10,145,460,15),8)
        text("No player names or save files. Nothing is sent automatically.",box(10,164,460,15),8)
        key("SAVE TO FILES",box(124,192,232,34),gold,11) { self.exportDebugLog() }
        key("CLEAR LOG",box(350,235,112,26),muted,8) {
            self.notify("CLEAR DEBUG LOG?","Remove all local log history and restart the counters? Your saves and exported files will stay intact.","Clear") {
                do {
                    try GameDiagnostics.shared.clear()
                    self.removeLogCopy()
                    self.recordEnvironment()
                    self.debugLogPage()
                } catch {
                    GameDiagnostics.shared.failure("log.clear",error)
                    self.notify("CLEAR FAILED","Some log files could not be removed.")
                }
            }
        }
        text("HEISMAN 27 \(GameDiagnostics.version) · BUILD \(GameDiagnostics.build)",box(46,238,298,19),8,dim)
    }
    private var logFolder: URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("NativePassLogExport",isDirectory:true)
    }
    func removeLogCopy() {
        if FileManager.default.fileExists(atPath:logFolder.path) {
            do { try FileManager.default.removeItem(at:logFolder) }
            catch { GameDiagnostics.shared.failure("log.cleanup",error) }
        }
        logPicker = nil
        logFile = nil
    }
    func prepareDebugLog() throws -> UIDocumentPickerViewController {
        removeLogCopy()
        GameDiagnostics.shared.event("EXPORT","format=txt")
        let file = try GameDiagnostics.shared.export(to:logFolder)
        let picker = UIDocumentPickerViewController(forExporting:[file],asCopy:true)
        picker.delegate = self
        logPicker = picker
        logFile = file
        return picker
    }
    func exportDebugLog() {
        guard presentedViewController == nil, logPicker == nil else { return }
        do { present(try prepareDebugLog(),animated:true) }
        catch {
            GameDiagnostics.shared.failure("log.export",error)
            notify("EXPORT FAILED","Check free space on this device and try saving the log again.")
        }
    }
    func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
        if controller === logPicker {
            GameDiagnostics.shared.event("EXPORT","cancelled")
            removeLogCopy()
        }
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
        if controller === logPicker {
            GameDiagnostics.shared.event("EXPORT","copies=\(urls.count)")
            removeLogCopy()
            return
        }
        guard let url = urls.first, slots[importIndex] == nil else { return }
        do {
            let slot = try Storage.decode(Data(contentsOf:url),career:importCareer)
            try Storage.write(slot,importIndex); slots[importIndex] = slot; slotPage(importCareer,true)
        } catch { GameDiagnostics.shared.failure("save.import",error); notify("IMPORT FAILED","Choose a Heisman 27 or NativePass JSON save for the selected mode.") }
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
    private func selectLeague(_ league: ExhibitionLeague) {
        exhibitionLeague = league
        teams = league.matchup
        kits = [1,0]; stadiumID = 1
        rosters = teams.map(Campus.roster)
        let saved = UserDefaults.standard.integer(forKey:league.stadiumKey)
        venue = league.venue(saved,neutralCount:Self.neutralNames.count)
    }

    func exhibition(_ fresh: Bool = false) {
        if fresh {
            linked = false; humans = [true,false]
            selectLeague(.college)
            ballKind = bound(UserDefaults.standard.integer(forKey:"ball"),0,5)
        }
        let nfl = exhibitionLeague == .nfl
        let highMode = exhibitionLeague == .highSchool
        screen()
        text(nfl ? "NFL EXHIBITION":"EXHIBITION GAME",box(60,4,360,25),16)
        if nfl {
            for side in 0...1 {
                logo(teams[side],box(side == 0 ? 78:374,3,28,28))
                let division = Campus.team(teams[side]).conference.uppercased()
                text(division,box(side == 0 ? 77:307,31,96,11),7,dim)
            }
        } else {
            for x in [CGFloat(80),378] { photo(FieldArt.graphic("badge"),box(x,8,21,21)) }
        }
        let art = nfl ? nil:uniforms()
        for i in 0...1 {
            let x: CGFloat = i == 0 ? 11:409
            text("P\(i+1)",box(x,34,63,15))
            key(humans[i] ? "HUMAN":"CPU",box(x,49,63,31)) { self.humans[i].toggle(); self.exhibition() }
            key("CHANGE\nTEAM",box(x,89,63,31)) {
                let choose: (Int) -> Void = { id in
                    self.teams[i] = id; self.kits[i] = 1-i
                    self.rosters[i] = Campus.roster(id); self.exhibition()
                }
                if nfl { self.nflPicker(i,choose) }
                else { self.pick(highMode,"EXHIBITION GAME",back:{ self.exhibition() },done:choose) }
            }
            let roster = key("ROSTER",box(x,129,63,31)) { self.rosterPage(i,false) }
            if !humans[i] {
                roster.isEnabled = false; roster.fill = 0x211f1f; roster.rim = 0x404040
                roster.layer.shadowOpacity = 0
            }
            let t = Campus.team(teams[i])
            let cx: CGFloat = i == 0 ? 124:356
            panel(box(cx-38,140,76,21),0x1b2839)
            panel(box(cx-45,147,90,7),0x1b2839)
            let pose = art?.previews[i] ?? NFLArt.preview(t.id,kits[i])
            photo(pose,box(cx-56,43,111,111),flip:i==1)
            let name = nfl ? NFL.clubs[t.id]!.team.team:t.name
            text(name.uppercased(),box(i==0 ? 9:256,164,218,23),16)
            for row in 0...1 {
                let attack = row != i
                let rating = DepthChart(rosters[i]).rating(offense:attack)
                let y = CGFloat(191+14*row)
                text(attack ? "OFFENSE":"DEFENSE",box(i==0 ? 37:365,y-6,78,13),8,white,nil,i==0 ? .right:.left)
                let stars = FieldArt.graphic("star_rating_b",rating)
                let format = UIGraphicsImageRendererFormat(); format.scale = 1
                let tinted = UIGraphicsImageRenderer(size:stars.size,format:format).image { ctx in
                    let rect = CGRect(origin:.zero,size:stars.size)
                    stars.draw(in:rect)
                    rgba(attack ? 0x60c7ff:0xff4040).setFill()
                    ctx.fill(rect,blendMode:.multiply)
                    stars.draw(in:rect,blendMode:.destinationIn,alpha:1)
                }
                photo(tinted,box(i==0 ? 121:318,y-4,41,9),flip:i==1)
            }
        }
        frame("UNIFORMS",box(184.5,41,111.5,55))
        for i in 0...1 {
            let choices = Campus.team(teams[i]).kits
            let order = (i==0 ? [1,0]:[0,1]) + Array(2..<choices.count)
            let selected = order.firstIndex(of:kits[i]) ?? 0
            let raw = choices[kits[i]]
            let number = raw.count > 10 ? raw[10]:kits[i]
            let name = number == 0 ? "HOME":(number == 1 ? "AWAY":"ALT\(number-1)")
            let x = CGFloat(213+53*i)
            key(name,box(x-19.5,49,39,31)) {
                self.kits[i] = order[(selected+1)%order.count]; self.exhibition()
            }
            for j in order.indices {
                let dx = CGFloat(j)*3 - CGFloat(order.count-1)*1.5
                panel(box(x+dx-0.75,i==0 ? 88:86,1.5,1.5),j==selected ? white:0)
            }
        }
        frame("BALL \(ballKind+1)",box(198,112,87,48))
        let ball = key("",box(208,120,70,31)) {
            self.ballKind = (self.ballKind+1)%6; UserDefaults.standard.set(self.ballKind,forKey:"ball"); self.exhibition()
        }
        photo(FieldArt.graphic("ball"+String(ballKind+1)),box(15,5,40,20),ball)
        symbol("xmark",10,232) { self.home(self.activeTab) }
        symbol("wrench.fill",50,232) { self.exhibitionOptions() }
        let name = neutralName ?? venue.map { Campus.team($0).name } ?? "HOME"
        let city = highMode ? "GENERIC":(name.count>12 ? String(name.prefix(11))+".":name)
        let stadium = key("STADIUM\n"+city.uppercased(),box(191,232,103,31)) {
            self.stadiumPicker(self.neutralName != nil)
        }
        if highMode { stadium.isEnabled = false; stadium.fill = 0x211f1f; stadium.rim = 0x404040; stadium.layer.shadowOpacity = 0 }
        key("SWITCH TO\n"+exhibitionLeague.next.title,box(304,232,110,31)) {
            self.selectLeague(self.exhibitionLeague.next)
            self.exhibition()
        }
        symbol("arrow.right",439,232) { self.newGame() }
    }
    func uniforms() -> FieldArt {
        let sets = (0...1).map { i -> [Int] in
            let choices = Campus.team(teams[i]).kits
            return choices[bound(kits[i],0,choices.count-1)]
        }
        return FieldArt(kits:sets,ballKind:ballKind)
    }
    static let neutralNames = [
        "68 Ventures Bowl",
        "Alamo Bowl",
        "Arizona Bowl",
        "Armed Forces Bowl",
        "Army vs Navy (neutral-site rivalry)",
        "Army-Navy Game",
        "Atlantic Coast Conference Championship Game",
        "Bahamas Bowl",
        "Big 12 Conference Championship Game",
        "Big Ten Conference Championship Game",
        "Birmingham Bowl",
        "Boca Raton Bowl",
        "Cactus Bowl",
        "Camellia Bowl",
        "Celebration Bowl",
        "Cheez-It Bowl",
        "Citrus Bowl",
        "College Football Playoff National Championship",
        "Cotton Bowl Classic",
        "Cure Bowl",
        "Duke's Mayo Bowl",
        "Famous Idaho Potato Bowl",
        "Fenway Bowl",
        "Fiesta Bowl",
        "First Responder Bowl",
        "Florida vs Georgia (neutral-site rivalry)",
        "Frisco Bowl",
        "Frisco Football Classic",
        "Gasparilla Bowl",
        "Gator Bowl",
        "Guaranteed Rate Bowl",
        "Hawaii Bowl",
        "Holiday Bowl",
        "Independence Bowl",
        "LA Bowl",
        "Las Vegas Bowl",
        "LendingTree Bowl",
        "Liberty Bowl",
        "Mid-American Conference Championship Game",
        "Military Bowl",
        "Music City Bowl",
        "Myrtle Beach Bowl",
        "Neutral Site",
        "New Mexico Bowl",
        "New Orleans Bowl",
        "Oklahoma vs Texas (Red River Rivalry)",
        "Orange Bowl",
        "Peach Bowl",
        "Pinstripe Bowl",
        "Poinsettia Bowl",
        "Pop-Tarts Bowl",
        "Puerto Rico Bowl",
        "Quick Lane Bowl",
        "ReliaQuest Bowl",
        "Rose Bowl Game",
        "Southeastern Conference Championship Game",
        "Sugar Bowl",
        "Sun Bowl",
        "Texas Bowl"
    ]
    var neutralName: String? {
        guard let value = venue, value < 0, Self.neutralNames.indices.contains(-value-1) else { return nil }
        return exhibitionLeague == .nfl ? "Super Bowl":Self.neutralNames[-value-1]
    }
    func stadiumPicker(_ neutral: Bool) {
        let nfl = exhibitionLeague == .nfl
        let preference = exhibitionLeague.stadiumKey
        screen(0x0b3069)
        let heading = text(neutral ? "NEUTRAL SITE":"STADIUM",box(12,3,456,32),21)
        heading.layer.shadowColor = UIColor.black.cgColor
        heading.layer.shadowOffset = CGSize(width:1,height:2)
        heading.layer.shadowOpacity = 1; heading.layer.shadowRadius = 0
        let field = UITextField(frame:box(-6,39,142,30))
        field.font = pixel(10); field.textColor = .white; field.backgroundColor = rgba(0x0c3772)
        field.layer.cornerRadius = 3
        field.attributedPlaceholder = NSAttributedString(string:neutral ? "Search venues":(nfl ? "Search NFL teams":"Search schools"),attributes:[.foregroundColor:rgba(0xaac7ed)])
        field.autocorrectionType = .no; field.autocapitalizationType = .none
        field.leftView = UIView(frame:box(0,0,5,12)); field.leftViewMode = .always
        field.layer.borderColor = UIColor.white.cgColor; field.layer.borderWidth = 1.5
        field.clearButtonMode = .whileEditing; field.returnKeyType = .done
        field.addAction(UIAction { [weak field] _ in field?.resignFirstResponder() },for:.editingDidEndOnExit)
        board.addSubview(field)
        func highlight(_ button: Tile,_ selected: Bool) {
            button.fill = selected ? white:0x0b3069
            for case let label as UILabel in button.subviews { label.textColor = rgba(selected ? 0x0b3069:white) }
            button.accessibilityTraits = selected ? [.button,.selected]:.button
            button.setNeedsDisplay()
        }
        let home = key("Home team",box(141,39,88,30),nil,9) {
            self.venue = nil; self.stadiumID = 1; UserDefaults.standard.removeObject(forKey:preference)
            self.exhibition()
        }
        highlight(home,venue == nil)
        let schools = key(nfl ? "Teams":"Schools",box(234,39,70,30),nil,9) { self.stadiumPicker(false) }
        let sites = key("Neutral site",box(310,39,109,30),nil,9) { self.stadiumPicker(true) }
        highlight(schools,!neutral); highlight(sites,neutral)
        key("Done",box(424,39,62,30),nil,9) { self.exhibition() }
        let desc = text("",box(-5,71,490,16),7,0xbdd9f8)
        func hint(_ name: String?,_ site: Bool) -> String {
            let stadium = name.map { "Playing at "+$0+(site ? " (neutral site).":".") } ?? "Playing at the home team's stadium (P2)."
            return stadium + (neutral ? " Pick a neutral venue.":(nfl ? " Pick an NFL team.":" Pick a school."))
        }
        desc.text = hint(neutralName ?? venue.map { Campus.team($0).name },neutralName != nil)
        let list = scroll(box(-7,91,494,157),0)
        list.keyboardDismissMode = .onDrag
        var entries = [(Int,String)]()
        if nfl {
            entries = neutral ? [(-1,"Super Bowl")]:NFL.clubs.values.map {
                ($0.team.teamUid,$0.team.team)
            }.sorted { $0.1 < $1.1 }
        } else if neutral {
            // Change presentation order only. Negative IDs are persisted by
            // the original array index on devices with existing selections.
            entries = Self.neutralNames.enumerated().map { (-$0.offset-1,$0.element) }
            if let i = entries.firstIndex(where:{ $0.1 == "Neutral Site" }) {
                let generic = entries.remove(at:i)
                entries.insert(generic,at:0)
            }
        }
        else { entries = Campus.colleges.map { ($0.id,$0.name) }.sorted { $0.1 < $1.1 } }
        var buttons = [Tile]()
        let empty = text(neutral ? "No matching venues.":(nfl ? "No matching teams.":"No matching schools."),box(10,12,474,27),8,dim,list)
        func filterVenues(_ raw: String) {
            let query = raw.trimmingCharacters(in:.whitespacesAndNewlines)
            var n = 0
            for (i,b) in buttons.enumerated() {
                let entry = entries[i]
                var words = entry.1
                if nfl, let club = NFL.clubs[entry.0] {
                    words += " "+club.team.code+" "+(club.team.stadiumOverride ?? "")
                }
                b.isHidden = !query.isEmpty && !words.localizedCaseInsensitiveContains(query)
                if !b.isHidden {
                    b.frame = box(2+CGFloat(n%3)*165,2+CGFloat(n/3)*39,160,34)
                    n += 1
                }
            }
            list.contentOffset = .zero; list.contentSize = CGSize(width:494,height:CGFloat((n+2)/3)*39+4)
            empty.isHidden = n != 0
        }
        for (id,name) in entries {
            let b = key("",box(0,0,160,34),nil,8,list) { [weak self,weak list] in
                guard let self = self, let list = list else { return }
                self.venue = id; self.stadiumID = 1
                UserDefaults.standard.set(id,forKey:preference)
                for case let button as Tile in list.subviews {
                    highlight(button,button.tag == id)
                }
                highlight(home,false)
                desc.text = hint(name,neutral)
            }
            b.tag = id; b.accessibilityLabel = name
            if id > 0 { logo(id,box(7,7,20,20),b) }
            else if nfl { photo(NFLArt.image("Logos/Midfield/NFL.png"),box(7,7,20,20),b) }
            let icon = id > 0 || nfl
            let label = text(name,box(icon ? 32:9,2,icon ? 122:142,30),8,white,b,.left)
            label.numberOfLines = 2
            highlight(b,id == venue)
            buttons.append(b)
        }
        field.addAction(UIAction { [weak field] _ in filterVenues(field?.text ?? "") },for:.editingChanged)
        filterVenues("")
    }
}
