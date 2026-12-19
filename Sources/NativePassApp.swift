import SwiftUI
import UIKit
import SpriteKit
import CoreText
import UniformTypeIdentifiers
import AVFoundation

@main
struct NativePassApp: App {
    init() {
        for bytes in [Pack.operatorFont,FieldArt.resources["PixelPurl.ttf"]!,FieldArt.resources["ByteBounce.ttf"]!] {
            if let provider = CGDataProvider(data:bytes as CFData), let font = CGFont(provider) {
                CTFontManagerRegisterGraphicsFont(font,nil)
            }
        }
    }
    var body: some Scene {
        WindowGroup { NativeRoot().ignoresSafeArea().statusBarHidden(true).persistentSystemOverlays(.hidden) }
    }
}

struct NativeRoot: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Desk { Desk() }
    func updateUIViewController(_ controller: Desk, context: Context) {}
}

struct Preferences: Codable {
    var minutes = 2, difficulty = 1, weather = 0, slot = 0, scheme = 0
    var defense = true, extended = true, steer = false, returns = true, vibration = true
    var labels = true, replay = true, slow = false
    // Optional keys keep the saved 0.5 preferences decodable.
    var exhibitionWeather: Int?
    var exhibitionLight: Int?
    var cameraZoom: Bool?
    var dynamicReplay: Bool?
    var stadiumPulse: Bool?
    var replayTitle: String { !replay ? "OFF" : (dynamicReplay == true ? "DYNAMIC":"EVERY\nPLAY") }
    mutating func cycleReplay() {
        if !replay { replay = true; dynamicReplay = true }
        else if dynamicReplay == true { dynamicReplay = false }
        else { replay = false }
    }
    func shouldReplay(_ play: PassingDrill) -> Bool {
        guard replay else { return false }
        if dynamicReplay != true { return true }
        switch play.result {
        case .touchdown, .pick, .fumble, .recovered: return true
        default:
            if play.returning { return play.returnYards > 25 }
            return play.gained > (play.handoff || play.carrier == -1 ? 15:25)
        }
    }
}

struct Slot: Codable {
    var program: Program
    var match: Match?
}

struct Storage {
    static let root = FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0]
    static func url(_ id: Int) -> URL { root.appendingPathComponent("NativePass-\(id+1).json") }
    static func read(_ id: Int) -> Slot? {
        guard FileManager.default.fileExists(atPath:url(id).path) else { return nil }
        do {
            let file = try decode(Data(contentsOf:url(id)),career:id>=5)
            GameDiagnostics.shared.event("SAVE","read slot=\(id+1) inGame=\(file.match != nil)")
            return file
        } catch {
            GameDiagnostics.shared.failure("save.read",error)
            GameDiagnostics.shared.event("SAVE","unavailable slot=\(id+1)")
            return nil
        }
    }
    static func decode(_ data: Data, career: Bool) throws -> Slot {
        guard data.count < 8_000_000 else { throw CocoaError(.fileReadCorruptFile) }
        let file = try JSONDecoder().decode(Slot.self,from:data)
        let p = file.program
        func legal(_ player: Athlete) -> Bool {
            player.traits.count==4 && player.ceiling.count==4 && (1...5).contains(player.year)
                && player.traits.allSatisfy { (1...10).contains($0) }
        }
        guard p.career == career, p.team.id == p.school, (24...30).contains(p.roster.count),
              p.roster.allSatisfy(legal), p.prospects.allSatisfy({ legal($0.player) }),
              (0...5).contains(p.phase), p.staff.count==2, (1...9999).contains(p.year),
              (1...40).contains(p.week), p.totals.receiving.count==5, p.totals.catches.count==5,
              p.totals.scores.count==5, (!p.career || p.phase==0 || p.phase==5)
        else { throw CocoaError(.fileReadCorruptFile) }
        if let game = file.match {
            guard (0...1).contains(game.side), game.score.count==2, game.stats.count==2, game.timeouts.count==2,
                  (1...4).contains(game.downs), (1...100).contains(game.quarter), (1...99).contains(game.ball),
                  (1...100).contains(game.line), game.exactBall > 0, game.exactBall < 100,
                  game.exactLine <= 100, game.exactLine >= game.exactBall,
                  abs(game.spotFraction ?? 0) < 1, abs(game.lineFraction ?? 0) < 1,
                  game.timeouts.allSatisfy({ (0...3).contains($0) }),
                  game.stats.allSatisfy({$0.receiving.count==5 && $0.catches.count==5 && $0.scores.count==5})
            else { throw CocoaError(.fileReadCorruptFile) }
        }
        return file
    }
    static func write(_ slot: Slot,_ id: Int) throws {
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        try JSONEncoder().encode(slot).write(to:url(id),options:.atomic)
        GameDiagnostics.shared.event("SAVE","wrote slot=\(id+1) inGame=\(slot.match != nil)")
    }
}

let navy = 0x05316e, gold = 0xffd23f, sand = 0xb59f65, dim = 0xa8bac2, white = 0xffffff
let ink = 0x111721, muted = 0x383a40, blue = 0x2475cd
func rgba(_ c: Int) -> UIColor { FieldArt.color(c) }
func pixel(_ size: CGFloat) -> UIFont {
    UIFont(name:"PixelOperator8-Bold",size:size) ?? UIFont.monospacedSystemFont(ofSize:size,weight:.bold)
}
func box(_ x: CGFloat,_ y: CGFloat,_ w: CGFloat,_ h: CGFloat) -> CGRect { CGRect(x:x,y:y,width:w,height:h) }

// Keep the 480x270 reference HUD centered, but let the camera use every
// landscape pixel. Only controls intercept touches above the SpriteKit view.
final class Overlay: UIView {
    var passThrough = false
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        // The exhibition Quit button sits in the extra space on wide phones.
        if !bounds.contains(point), !isHidden && isUserInteractionEnabled && alpha > 0.01 {
            for child in subviews.reversed() {
                if let hit = child.hitTest(convert(point,to:child),with:event) { return hit }
            }
        }
        let hit = super.hitTest(point,with:event)
        return passThrough && hit === self ? nil : hit
    }
}

final class Tile: UIButton {
    var fill = navy, rim = white
    override var isHighlighted: Bool { didSet { setNeedsDisplay(); transform = isHighlighted ? CGAffineTransform(translationX:-1,y:1):.identity } }
    override func draw(_ rect: CGRect) {
        func layer(_ bounds: CGRect,_ color: UIColor) {
            let p = UIBezierPath()
            let x = bounds.minX, y = bounds.minY, a = bounds.maxX, b = bounds.maxY
            p.move(to:CGPoint(x:x+3,y:y))
            let corners: [(CGFloat,CGFloat)] = [(a-3,y),(a-3,y+1),(a-1,y+1),(a-1,y+3),(a,y+3),(a,b-3),(a-1,b-3),(a-1,b-1),(a-3,b-1),(a-3,b),(x+3,b),(x+3,b-1),(x+1,b-1),(x+1,b-3),(x,b-3),(x,y+3),(x+1,y+3),(x+1,y+1),(x+3,y+1)]
            for c in corners { p.addLine(to:CGPoint(x:c.0,y:c.1)) }
            p.close(); color.setFill(); p.fill()
        }
        layer(rect,rgba(rim)); layer(rect.insetBy(dx:2,dy:2),rgba(isHighlighted ? 0x767f90:fill))
    }
}

final class Desk: UIViewController, UIDocumentPickerDelegate {
    let pulseMeter = PulseMeter()
    let board = Overlay(frame:box(0,0,480,270))
    let pitch = SKView(frame:box(0,0,480,270))
    let scene = FieldScene(size:CGSize(width:480,height:270))
    let cover = UIImage(data:Pack.cover)!
    let atlas = UIImage(data:Pack.marks)!.cgImage!
    var prefs = (UserDefaults.standard.data(forKey:"options").flatMap { try? JSONDecoder().decode(Preferences.self,from:$0) }) ?? Preferences()
    var slots = (0..<10).map(Storage.read)
    var current = 0, importIndex = 0
    var program: Program!
    var linked = false, drill = false, againstCPU = false, defensive = false
    var match = Match(), teams = [141,35], kits = [1,0], humans = [true,false]
    var rosters = [[Athlete]](), stadiumID = 1, ballKind = 0
    var concept = 0, arm = 8, calls = 3, coverage = 2, disguise = -1
    var exhibitionLeague = ExhibitionLeague.college
    var activeTab = 0, playing = false, runningReturn = false
    weak var playerLabel: UILabel?
    weak var clockButton: UIButton?
    var lastCarrier: Int?
    var stopAtWhistle = false
    var resumeMessage: (() -> Void)?
    var phaseButton: UIView?, scoreLabel: UILabel?, snapBar: UIView?
    var passed = false, timer: Timer?, meterStart = 0.0
    var setupName = "", starCount = 3, favorite = 64
    var newSchool = 141, isSenior = false
    var backdrop = navy, filter = "", selectedGroup = "", searchField: UITextField?
    var importCareer = false
    var logPicker: UIDocumentPickerViewController?
    var logFile: URL?
    var pulseTraceKey = -1
    private var lastViewport = CGSize.zero
    var venue: Int?, kickState: SpecialTeams?
    var kickView: KickLayer?
    var fieldTest: FieldTest?
    var restoreField: (() -> Void)?
    var leftward: Bool { prefs.scheme == 2 ? match.attacksLeft : prefs.scheme == 1 }
    var inGame: Bool { pitch.superview != nil && !pitch.isHidden }
    override var prefersHomeIndicatorAutoHidden: Bool { true }
    override func viewDidLoad() {
        super.viewDidLoad()
        view.addSubview(pitch); view.addSubview(board); board.clipsToBounds = false
        pitch.preferredFramesPerSecond = 60; pitch.isMultipleTouchEnabled = true
        pitch.presentScene(scene)
        NotificationCenter.default.addObserver(self,selector:#selector(resign),name:UIApplication.willResignActiveNotification,object:nil)
        let center = NotificationCenter.default
        center.addObserver(self,selector:#selector(activated),name:UIApplication.didBecomeActiveNotification,object:nil)
        center.addObserver(self,selector:#selector(backgrounded),name:UIApplication.didEnterBackgroundNotification,object:nil)
        center.addObserver(self,selector:#selector(thermalChanged),name:ProcessInfo.thermalStateDidChangeNotification,object:nil)
        current = bound(prefs.slot,0,9)
        removeLogCopy()
        recordEnvironment()
        titlePage()
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-OfflineSmoke") { smoke() }
        #endif
    }
    @objc func resign() {
        GameDiagnostics.shared.event("APP","resign playing=\(playing) inGame=\(inGame)")
        if playing && !scene.endPlay { pausePage() }
    }
    @objc private func backgrounded() {
        GameDiagnostics.shared.event("APP","background")
        GameDiagnostics.shared.flush()
    }
    @objc private func activated() {
        GameDiagnostics.shared.event("APP","active")
        recordEnvironment()
    }
    @objc private func thermalChanged() {
        GameDiagnostics.shared.event("THERMAL","state=\(ProcessInfo.processInfo.thermalState.rawValue)")
    }
    override func didReceiveMemoryWarning() {
        super.didReceiveMemoryWarning()
        GameDiagnostics.shared.event("MEMORY_WARNING","playing=\(playing) replay=\(scene.replaying)")
    }
    func recordEnvironment() {
        let d = UIDevice.current, display = view.window?.screen ?? UIScreen.main
        let power = ProcessInfo.processInfo
        let pixels = display.nativeBounds.size
        GameDiagnostics.shared.event("DEVICE","os=\(d.systemVersion) idiom=\(d.userInterfaceIdiom.rawValue) " +
            "pixels=\(Int(pixels.width))x\(Int(pixels.height)) scale=\(display.scale) maxHz=\(display.maximumFramesPerSecond) " +
            "targetHz=\(pitch.preferredFramesPerSecond) lowPower=\(power.isLowPowerModeEnabled) thermal=\(power.thermalState.rawValue) " +
            "reduceMotion=\(UIAccessibility.isReduceMotionEnabled) audio=\(Audio.shared.enabled)")
        recordOptions()
    }
    private func recordOptions() {
        let p = prefs
        GameDiagnostics.shared.event("OPTIONS","minutes=\(p.minutes) difficulty=\(p.difficulty) weather=\(p.weather) " +
            "exhibitionWeather=\(p.exhibitionWeather ?? 0) light=\(p.exhibitionLight ?? 0) direction=\(p.scheme) " +
            "defense=\(p.defense) extended=\(p.extended) steer=\(p.steer) returns=\(p.returns) vibration=\(p.vibration) " +
            "labels=\(p.labels) replay=\(p.replay) dynamic=\(p.dynamicReplay == true) slow=\(p.slow) " +
            "zoom=\(p.cameraZoom == true) pulse=\(p.stadiumPulse != false) audio=\(Audio.shared.enabled)")
    }
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let s = min(view.bounds.width/480,view.bounds.height/270)
        guard s > 0 else { return }
        if lastViewport != view.bounds.size {
            lastViewport = view.bounds.size
            GameDiagnostics.shared.event("LAYOUT","points=\(lastViewport.width)x\(lastViewport.height) boardScale=\(s)")
        }
        pitch.frame = view.bounds
        scene.fit(view.bounds.size)
        board.transform = CGAffineTransform(scaleX:s,y:s)
        board.center = CGPoint(x:view.bounds.midX,y:view.bounds.midY)
    }
    func savePrefs() {
        do { UserDefaults.standard.set(try JSONEncoder().encode(prefs),forKey:"options"); recordOptions() }
        catch { GameDiagnostics.shared.failure("preferences.save",error) }
    }
    func save(_ match: Match? = nil) {
        guard let p = program else { return }
        let file = Slot(program:p,match:match)
        do { try Storage.write(file,current); slots[current] = file }
        catch { GameDiagnostics.shared.failure("save.write",error); notify("SAVE FAILED","Your changes are still in memory. Check available device storage.") }
    }
    func notify(_ title: String,_ body: String,_ ok: String = "OK", _ done: (() -> Void)? = nil) {
        let a = UIAlertController(title:title,message:body,preferredStyle:.alert)
        if done != nil { a.addAction(UIAlertAction(title:"Cancel",style:.cancel)) }
        a.addAction(UIAlertAction(title:ok,style:.default) { _ in done?() })
        present(a,animated:true)
    }
    func screen(_ color: Int = navy,field: Bool = false,caller: String = #function) {
        let page = caller.prefix { $0 != "(" }
        GameDiagnostics.shared.event("SCREEN","name=\(page) field=\(field) tab=\(activeTab)")
        clearPulse()
        timer?.invalidate(); timer = nil; playing = false; kickView?.removeFromSuperview(); kickView = nil
        board.subviews.filter { $0 !== pitch }.forEach { $0.removeFromSuperview() }
        playerLabel = nil; clockButton = nil; lastCarrier = nil
        phaseButton = nil; scoreLabel = nil; snapBar = nil; searchField = nil
        Audio.shared.stadium(field && !drill)
        board.passThrough = field
        pitch.isHidden = !field
        pitch.isPaused = !field
        backdrop = color; view.backgroundColor = rgba(color); board.backgroundColor = field ? .clear:rgba(color)
    }
    @discardableResult func panel(_ r: CGRect,_ c: Int,_ a: CGFloat = 1,_ parent: UIView? = nil) -> UIView {
        let v = UIView(frame:r); v.backgroundColor = rgba(c).withAlphaComponent(a)
        (parent ?? board).addSubview(v); return v
    }
    @discardableResult func text(_ str: String,_ r: CGRect,_ size: CGFloat = 8,_ color: Int = white,_ parent: UIView? = nil,_ align: NSTextAlignment = .center) -> UILabel {
        let l = UILabel(frame:r); l.text = str; l.textColor = rgba(color); l.textAlignment = align
        l.font = pixel(size); l.adjustsFontSizeToFitWidth = true; l.minimumScaleFactor = 0.36
        l.numberOfLines = str.contains("\n") ? 0:1
        (parent ?? board).addSubview(l); return l
    }
    @discardableResult func key(_ str: String, _ r: CGRect, _ fill: Int? = nil, _ size: CGFloat = 8, _ parent: UIView? = nil, _ action: @escaping () -> Void) -> Tile {
        let b = Tile(frame:r); b.fill = fill ?? backdrop
        b.backgroundColor = .clear; b.isOpaque = false
        b.layer.shadowColor = rgba(0x616161).cgColor; b.layer.shadowOpacity = 1
        b.layer.shadowRadius = 0; b.layer.shadowOffset = CGSize(width:-1.7,height:2)
        b.accessibilityLabel = str.replacingOccurrences(of:"\n",with:" ")
        b.addAction(UIAction { _ in Audio.shared.cue("click",0.18); action() },for:.touchUpInside)
        (parent ?? board).addSubview(b)
        let caption = text(str,b.bounds.insetBy(dx:3,dy:1),size,fill == gold ? ink:white,b)
        if str.contains("\n") && r.height >= 29 {
            let style = NSMutableParagraphStyle()
            style.alignment = .center; style.lineSpacing = 3
            caption.attributedText = NSAttributedString(string:str,attributes:[.paragraphStyle:style,.font:pixel(size)])
        }
        return b
    }
    func symbol(_ name: String,_ x: CGFloat,_ y: CGFloat,_ action: @escaping ()->Void) {
        let b = key("",box(x,y,32,31),nil,8,nil,action)
        b.accessibilityLabel = name
        let asset = ["xmark":"cross","wrench.fill":"spanner","arrow.left":"arrowL","arrow.right":"arrowR","house.fill":"home"]
        if let token = asset[name] { photo(FieldArt.graphic(token),box(0,0,32,32),b); return }
        let i = UIImageView(image:UIImage(systemName:name)); i.contentMode = .scaleAspectFit
        i.frame = b.bounds.insetBy(dx:7,dy:7); i.tintColor = .white; b.addSubview(i)
    }
    func photo(_ image: UIImage,_ r: CGRect,_ parent: UIView? = nil, flip: Bool = false) {
        let v = UIImageView(image:image); v.frame = r; v.contentMode = .scaleAspectFit
        v.layer.magnificationFilter = .nearest; v.layer.minificationFilter = .nearest
        if flip { v.transform = CGAffineTransform(scaleX:-1,y:1) }
        (parent ?? board).addSubview(v)
    }
    func mark(_ id: Int) -> UIImage? {
        if NFL.ids.contains(id) { return NFLArt.logo(id) }
        let n = id - 32
        guard n >= 0 && n < 427, let crop = atlas.cropping(to:box(CGFloat(n%20)*32,CGFloat(n/20)*32,32,32)) else { return nil }
        return UIImage(cgImage:crop)
    }
    func logo(_ id: Int,_ r: CGRect,_ parent: UIView? = nil) {
        if let image = mark(id) { photo(image,r,parent) }
        else {
            let team = Campus.team(id)
            let patch = panel(r,team.color,1,parent); patch.isUserInteractionEnabled = false
            text(team.abbr,patch.bounds,9,white,patch)
        }
    }
    func frame(_ name: String,_ r: CGRect) {
        let outline = panel(r,backdrop); outline.layer.borderWidth = 2; outline.layer.borderColor = UIColor.white.cgColor
        outline.layer.cornerRadius = 4; outline.isUserInteractionEnabled = false
        let width = min(r.width-6,CGFloat(name.count*9+10))
        text(name,box(r.midX-width/2,r.minY-6,width,12)).backgroundColor = rgba(backdrop)
    }
    func header(_ str: String,_ back: @escaping ()->Void) {
        text(str,box(22,4,436,24),15)
        symbol("arrow.left",8,232,back)
    }
    func scroll(_ r: CGRect, _ count: Int, _ height: CGFloat = 26) -> UIScrollView {
        let s = UIScrollView(frame:r); s.contentSize = CGSize(width:r.width,height:CGFloat(count)*height+3)
        s.showsVerticalScrollIndicator = true; s.indicatorStyle = .white
        s.delaysContentTouches = false; board.addSubview(s); return s
    }
    func community(_ index: Int) {
        let links = ["https://ko-fi.com/thefloridamancustoms","https://discord.gg/wmXmG7zDSy","https://github.com/JohnJailbreak/OpenBowl/releases/latest"]
        if let url = URL(string:links[index]) { UIApplication.shared.open(url) }
    }
    func turf(_ r: CGRect,_ parent: UIView) {
        let home = parent !== board
        let v = panel(r,home ? 0x3f8f3a:0x3d8f3a,1,parent)
        v.isUserInteractionEnabled = false
        v.clipsToBounds = true
        let width: CGFloat = home ? 20:30
        for i in 0..<Int(ceil(r.width/width)) {
            let x = CGFloat(i)*width
            if home && i%2 == 1 { panel(box(x,0,width,r.height),0x3a8435,1,v) }
            panel(box(x+width-1,0,1,r.height),white,home ? 0.75:1,v)
        }
    }
    private func qbCard(_ parent: Tile) {
        let card = panel(box(parent.bounds.midX-17,6,34,34),0x5cc8ff,1,parent)
        card.isUserInteractionEnabled = false
        card.clipsToBounds = true
        for i in -2...2 {
            let band = panel(box(-18,14+CGFloat(i)*17,70,6),0x57bcf0,1,card)
            band.transform = CGAffineTransform(rotationAngle: -.pi/4)
        }
        text("QB",box(3,1,22,12),8,white,card,.left)
        text("CAREER",box(3,42,parent.bounds.width-6,22),16,white,parent)
        text("DEMO",box(2,65,parent.bounds.width-4,14),8,0xffda55,parent)
        parent.accessibilityLabel = "Quarterback Career demo"
    }
    func titlePage() {
        screen()
        func spaced(_ label: UILabel,_ kern: CGFloat) {
            label.attributedText = NSAttributedString(string:label.text ?? "",attributes:[.kern:kern])
        }
        photo(cover,box(85,36,40,40))
        spaced(text("HEISMAN",box(135,30,188,32),24,white,nil,.left),3)
        spaced(text("27",box(324,30,58,32),24,gold),3)
        spaced(text("COLLEGE FOOTBALL",box(135,62,255,18),12,white,nil,.left),2)
        turf(box(0,100,480,64),board)
        let title = text("TAP TO START",box(16,100,448,64),26)
        spaced(title,2)
        title.layer.shadowOffset = CGSize(width:-2,height:2); title.layer.shadowOpacity = 1; title.layer.shadowRadius = 0
        if !UIAccessibility.isReduceMotionEnabled {
            let flash = CAKeyframeAnimation(keyPath:"opacity")
            flash.values = [1.0,0.35,1.0]
            flash.keyTimes = [0,0.5,1]
            flash.calculationMode = .discrete
            flash.duration = 1.2
            flash.repeatCount = .infinity
            title.layer.add(flash,forKey:"start")
        }
        let start = UIButton(frame:box(0,0,480,193)); start.accessibilityLabel = "Tap to start"
        start.addAction(UIAction { _ in Audio.shared.cue("co_brass1",0.23); self.home() },for:.touchUpInside); board.addSubview(start)
        for (i,s) in ["KO-FI","DISCORD","GET THE APP"].enumerated() {
            key(s,box(54+CGFloat(i)*130,198,112,26),[0xc94f4c,0x4752c4,0xb59e65][i]) { self.community(i) }
        }
        text("SUPPORT THE GAME · JOIN THE COMMUNITY · PLAY OFFLINE",box(8,238,464,14),8,dim)
        text("HEISMAN 27 · \(GameDiagnostics.version)",box(270,255,204,12),8,dim,nil,.right)
    }
    func home(_ tab: Int = 0) {
        linked = false; drill = false; activeTab = tab
        let s = slots[current]?.program
        screen(s?.team.color ?? navy)
        panel(box(0,0,480,40),0,0.26)
        photo(cover,box(12,8,24,24)); text("HEISMAN",box(42,7,101,26),14)
        text("27",box(145,7,32,26),14,gold)
        let xs: [CGFloat] = [196,264,328,404,474]
        for (i,label) in ["HOME","PLAY","ONLINE","EXTRAS"].enumerated() {
            let b = key(label,box(xs[i],9,xs[i+1]-xs[i]-6,22),i==tab ? 0x999da5:nil) { self.home(i) }
            if i == 2 { b.isEnabled = false; b.alpha = 0.48 }
        }
        symbol("wrench.fill",5,230) { self.options { self.home(tab) } }
        func audioToggle() {
            symbol(Audio.shared.enabled ? "speaker.wave.2.fill":"speaker.slash.fill",443,230) {
                Audio.shared.enabled.toggle(); self.recordOptions()
                self.home(tab)
            }
        }
        audioToggle()
        if tab != 3 { key("CREDITS",box(200,232,80,30)) { self.credits() } }
        if tab == 0 {
            let careerSlot = current >= 5
            let hero = key("",box(14,48,226,176)) { self.openSlot(self.current) }
            let mode = careerSlot ? "CAREER":"DYNASTY"
            let headline = (s == nil ? "NEW ":"CONTINUE ") + mode
            hero.accessibilityLabel = headline
            text(headline,box(0,4,226,12),8,dim,hero)
            if let p = s { logo(p.school,box(12,18,44,42),hero) } else { photo(cover,box(12,18,44,42),hero) }
            let name = s?.team.name.uppercased() ?? "WELCOME"
            text(name,box(64,16,156,24),name.count > 9 ? 8:16,white,hero,.left)
            let intro = careerSlot ? "YOUR SENIOR YEAR":"PICK A SCHOOL"
            let tagline = careerSlot ? "OFFERS AWAIT":"BUILD A PROGRAM"
            text(s.map { $0.record+"  "+$0.team.conference } ?? intro,box(64,37,152,14),8,white,hero,.left)
            text(s.map { "YEAR \($0.year) · \($0.stageTitle)" } ?? tagline,box(64,51,154,12),8,dim,hero,.left)
            let next = s.flatMap { $0.next?.other($0.school) }
            if s == nil || next != nil { turf(box(8,70,210,50),hero) }
            if let school = s?.school, let id = next {
                logo(school,box(32,76,40,38),hero)
                logo(id,box(154,76,40,38),hero)
                text("NEXT · VS "+Campus.team(id).name.uppercased(),box(6,124,214,16),8,white,hero)
            }
            let call = next != nil ? "VS" : (s == nil ? "TAP TO START":"OPEN HUB")
            let fieldLabel = text(call,box(8,79,210,32),16,white,hero)
            fieldLabel.layer.shadowOffset = CGSize(width:1,height:1)
            fieldLabel.layer.shadowOpacity = 1; fieldLabel.layer.shadowRadius = 0
            key("SLOT \(current%5+1)  >  SWITCH",box(44,190,166,26)) { self.slotPage(careerSlot) }
            qbCard(key("",box(250,48,104,84)) { self.slotPage(true) })
            let ex = key("",box(362,48,104,84)) { self.exhibition(true) }
            ex.accessibilityLabel = "Play Exhibition"
            logo(64,box(25,9,26,26),ex); logo(71,box(53,9,26,26),ex)
            text("PLAY",box(0,38,104,20),16,white,ex); text("EXHIBITION",box(3,62,98,13),8,dim,ex)
            let online = key("",box(250,140,104,84),muted) {}
            text("1v1",box(2,6,100,30),24,white,online)
            text("ONLINE",box(2,38,100,20),16,white,online)
            text("HEAD 2 HEAD",box(2,62,100,13),8,dim,online)
            online.accessibilityLabel = "Online head to head unavailable"
            online.isEnabled = false; online.alpha = 0.65
            let mascot = key("",box(362,140,104,84),0x222222) {}
            for x in [24,54] {
                text("?",box(CGFloat(x),8,26,26),16,0x777777,mascot).backgroundColor = rgba(0x2c2c2c)
            }
            text("MASCOT\nMASHUP",box(2,37,100,25),9,0x8a8a8a,mascot)
            text("COMING SOON",box(2,64,100,13),8,0x8a8a8a,mascot)
            mascot.accessibilityLabel = "Mascot Mashup coming soon"
            mascot.isEnabled = false
            text(" NEW ",box(424,136,32,12),8,ink).backgroundColor = rgba(0xe8c86a)
        } else if tab == 1 {
            text("FRANCHISE",box(14,45,135,12),8,dim,nil,.left)
            let dynasty = key("",box(14,58,222,84)) { self.slotPage(false) }
            dynasty.accessibilityLabel = "Dynasty"
            if let p = s, !p.career { logo(p.school,box(94,6,34,34),dynasty) }
            else { photo(cover,box(94,6,34,34),dynasty) }
            text("DYNASTY",box(2,42,218,22),16,white,dynasty)
            text("BUILD A PROGRAM",box(2,65,218,14),8,dim,dynasty)
            qbCard(key("",box(244,58,222,84)) { self.slotPage(true) })
            text("QUICK PLAY",box(14,149,135,12),8,dim,nil,.left)
            for (i,name) in ["EXHIBITION","MASCOT MASHUP"].enumerated() {
                let b = key("",box(14+CGFloat(i)*230,162,222,62)) {
                    if i==0 { self.exhibition(true) } else { self.practice() }
                }
                b.accessibilityLabel = name
                if i==1 { b.isEnabled = false; b.alpha = 0.55 }
                text(name,box(2,12,218,22),16,white,b)
                text(i==0 ? "ANY TWO SCHOOLS, ONE GAME":"COMING SOON",box(2,36,218,14),8,dim,b)
            }
            text(" NEW ",box(424,158,32,12),8,ink).backgroundColor = rgba(0xe8c86a)
            key("PRACTICE",box(58,232,100,30)) { self.practice() }
        } else {
            let labels = ["HOW TO\nPLAY","TROPHY\nROOM","SAVES &\nBACKUPS"]
            for i in labels.indices {
                let b = key("",box(14+CGFloat(i)*154,48,144,84)) {
                    switch i {
                    case 0: self.guide(0)
                    case 1: self.trophies()
                    default: self.slotPage(false,true)
                    }
                }
                b.accessibilityLabel = labels[i].replacingOccurrences(of:"\n",with:" ")
                if i==0 { text("?",box(2,6,140,30),24,white,b) }
                else if let icon = UIImage(systemName:i==1 ? "trophy.fill":"line.3.horizontal") {
                    photo(icon.withTintColor(i==1 ? rgba(gold):.white,renderingMode:.alwaysOriginal),box(59,8,26,26),b)
                }
                text(labels[i],box(2,36,140,26),9,white,b)
                text(["CONTROLS · TIPS","RECORDS","IMPORT · EXPORT"][i],box(2,63,140,14),8,dim,b)
            }
            let debugTile = key("",box(14,140,222,84)) { self.debugLogPage() }
            debugTile.accessibilityLabel = "Export Debug Log"
            let hold = UILongPressGestureRecognizer(target:self,action:#selector(holdForPractice(_:)))
            hold.minimumPressDuration = 0.55
            hold.cancelsTouchesInView = true
            debugTile.addGestureRecognizer(hold)
            if let icon = UIImage(systemName:"doc.text.magnifyingglass") {
                photo(icon.withTintColor(rgba(gold),renderingMode:.alwaysOriginal),box(97,7,28,28),debugTile)
            }
            text("EXPORT DEBUG LOG",box(4,37,214,22),12,white,debugTile)
            text("HOLD FOR PRACTICE FIELD",box(4,62,214,14),8,dim,debugTile)
            frame("COMMUNITY",box(244,144,222,80))
            key("KO-FI",box(256,160,198,26)) { self.community(0) }
            key("DISCORD",box(256,192,198,26)) { self.community(1) }
            text("HEISMAN 27 · \(GameDiagnostics.version)",box(236,245,193,14),8,dim,nil,.right)
        }
    }
}
