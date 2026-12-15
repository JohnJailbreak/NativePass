import Combine
import SpriteKit
import UIKit

private extension FieldArt {
    var ballIndex: Int { (Int(ballKey.dropFirst(4)) ?? 1)-1 }
}

private extension Point {
    var cg: CGPoint { CGPoint(x: x, y: y) }
    init(_ location: CGPoint) { self.init(Double(location.x), Double(location.y)) }
}

final class FieldScene: SKScene, ObservableObject {
    enum Screen { case menu, playing, paused }
    @Published private(set) var screen = Screen.menu
    @Published var strength = 8
    @Published var extended = false
    @Published var concept = 0
    private(set) var live = false
    private var model = PassingDrill()
    private var attempts = 0
    private var catches = 0
    private var lastTime: TimeInterval?
    private var idle = 0.0
    private weak var mainTouch: UITouch?
    private weak var modeTouch: UITouch?
    private var steerOrigin: Point?
    var art = FieldArt()
    var timeScale = 1.0
    @Published var preSnap = false
    @Published var endPlay = false
    @Published var replaying = false
    @Published var elapsed = 0
    private var contest = false
    private var kickHeard = false
    private var mirroredKits = false
    private var defending = false
    private var steerEnabled = true
    private var cpuTicks = 0
    private var cpuNeed = 10, cpuDown = 1
    private var taps = TouchSequence()
    private var travel = 0.0
    private var yardLine = 2000.0
    private var stripes = [SKSpriteNode]()
    private var runnerStart = Point.zero
    private var runnerTime = 0.0
    private var startingHeading = Point(1,0)
    private var floated = false
    private var cpuRun = false
    private let callout = SKLabelNode(fontNamed:"PixelOperator8-Bold")
    private var frames = [PassingDrill]()
    private var replayTime = 0.0, replayIndex = 0
    private let midfield = SKSpriteNode()
    private let signs = [SKLabelNode(), SKLabelNode()]
    private let targets = (0..<4).map { _ in SKLabelNode(fontNamed:"PixelOperator8-Bold") }
    private var names = [String]()
    var leftward = false
    private let grassNode = SKSpriteNode()
    private let crowdNode = SKSpriteNode()
    private let rings = (0..<8).map { _ in SKSpriteNode() }
    private var stars = [SKSpriteNode](), outlines = [SKSpriteNode]()
    private var goalposts = [SKSpriteNode]()
    private var special = false
    private let snow = SKSpriteNode()
    private let shade = SKSpriteNode(color:.black,size:CGSize(width:2600,height:540))
    private var weather: SKEmitterNode?
    private var finalFrame: PassingDrill?
    var result: PassingDrill { finalFrame ?? model }

    func stadium(_ team: School, _ logo: UIImage?, weather condition: Int, neutral: String? = nil, visitors: School? = nil) {
        let visitor = neutral == nil ? nil:visitors
        grassNode.texture = fieldSurface(team,visitor:visitor,title:neutral)
        fans(team,visitor:visitor,weather:condition)
        midfield.isHidden = logo == nil || neutral != nil
        midfield.texture = logo.map { SKTexture(image:$0) }
        midfield.texture?.filteringMode = .nearest
        midfield.size = CGSize(width:106,height:106)
        for (i,sign) in signs.enumerated() {
            let t = i == 0 ? (visitor ?? team):team
            let caption = i == 0 && visitor == nil ? t.name:t.mascot
            sign.text = String((caption.isEmpty ? t.name:caption).uppercased().prefix(16))
            sign.fontColor = FieldArt.color(t.trim)
            sign.fontSize = min(28,CGFloat(260)/CGFloat(max(1,sign.text?.count ?? 1)))
        }
        snow.isHidden = condition != 2
        snow.texture = condition == 2 ? snowCover(team.id):nil
        // At 47% opacity this leaves the wet turf close to #60684E, the
        // mid-field sample from the rainy Texas–Florida State recording.
        shade.color = FieldArt.color(condition == 1 ? 0x54395e:0x06122a)
        shade.alpha = condition == 3 ? 0.23 : (condition == 1 ? 0.47 : 0)
        weather?.removeFromParent()
        weather = nil
        if condition == 1 || condition == 2 {
            let rain = condition == 1
            let e = SKEmitterNode()
            // Rain falls vertically at 1.8...4.5 room units per 60 Hz tick.
            // Convert to the half-scale scene. Vary the depth of each shower.
            e.particleBirthRate = rain ? 185:80
            e.particleLifetime = rain ? 2.35:4
            e.particleLifetimeRange = rain ? 1.6:0
            e.particleSpeed = rain ? 94.5:80
            e.particleSpeedRange = rain ? 81:0
            e.emissionAngle = rain ? -.pi/2 : -.pi/2 - 0.16
            e.particleColor = .white
            e.particleAlpha = rain ? 0.32:0.75
            e.particleSize = CGSize(width:rain ? 0.8:1.5,height:rain ? 4:1.5)
            e.position = CGPoint(x:size.width/2,y:275)
            e.particlePositionRange = CGVector(dx:rain ? size.width:900,dy:18)
            if rain { e.advanceSimulationTime(3.2) }
            e.zPosition = 31; addChild(e); weather = e
        }
    }

    func play(_ play: PassingDrill, side: Int, defense: Bool, line: Double, labels: [String], steer: Bool, down: Int = 1, need: Int = 10) {
        special = false
        model = play
        contest = true
        live = true
        mirroredKits = side == 1
        defending = defense
        steerEnabled = steer
        yardLine = Double(300+line*20)
        concept = play.concept
        names = labels
        cpuRun = Double.random(in:0..<1) >= SkillMove.passChance(down,need)
        cpuNeed = need; cpuDown = down
        cpuTicks = Int.random(in:75...140)
        if defense && !cpuRun && play.shownCall == 0 {
            let level = 3-play.level
            if Double.random(in:0..<1) < [0.60,0.65,0.75,0.85][level] {
                cpuTicks = [32,30,27,26][level]
            }
        }
        screen = .playing
        begin()
    }
    private func begin() {
        frames = contest ? [model] : []; kickHeard = false
        taps = TouchSequence()
        finalFrame = nil
        replaying = false
        mainTouch = nil; modeTouch = nil; steerOrigin = nil
        lastTime = nil; idle = 0; elapsed = 0
        preSnap = model.phase == .ready
        endPlay = false
        drawRoutes(); pan(reset:true,delta:0); render()
    }
    private var chasing: Bool { model.interceptor == nil ? defending : !defending }
    func switchPlayer() {
        guard chasing, !replaying, screen == .playing else { return }
        taps = TouchSequence()
        model.switchPlayer(now:CACurrentMediaTime())
    }
    func tackle() { model.tackle() }
    func replay() {
        guard endPlay && !frames.isEmpty else { return }
        replayTime = 0; replayIndex = 0
        lastTime = nil
        replaying = true
    }
    func stopReplay() {
        if let finalFrame = finalFrame { model = finalFrame }
        replaying = false
        pan(reset:true,delta:0); render()
    }
    private let turf = SKNode()
    private let routes = SKNode()
    private var players = [SKSpriteNode]()
    private var shadows = [SKSpriteNode]()
    private let football = SKSpriteNode()
    private let marker = SKSpriteNode()
    private let ballShadow = SKSpriteNode(color: .black.withAlphaComponent(0.4), size: CGSize(width: 9, height: 4))
    private var dots = [SKSpriteNode]()
    private var dotShadows = [SKSpriteNode]()
    private let star = SKSpriteNode()
    private let topLabel = SKLabelNode(fontNamed: "Menlo-Bold")
    private let bottomLabel = SKLabelNode(fontNamed: "Menlo-Bold")
    private let topPanel = SKSpriteNode(color: FieldArt.color(0x0b2543), size: CGSize(width: 302, height: 20))
    private let bottomPanel = SKSpriteNode(color: FieldArt.color(0x0b2543), size: CGSize(width: 320, height: 17))
    private let gold = FieldArt.color(0xffd052)
    private var zoom = 2.0
    var cameraZoom = false
    private var gestureScale = 2.0
    private var cameraOrigin = Point.zero

    override init(size: CGSize) {
        super.init(size: size)
        scaleMode = .aspectFit
        backgroundColor = FieldArt.color(0x07192b)
        isUserInteractionEnabled = true
    }
    required init?(coder aDecoder: NSCoder) { fatalError("Use init(size:)") }

    func fit(_ available: CGSize) {
        guard available.height > 0 else { return }
        let ratio = available.width / available.height
        let canvas = CGSize(width:max(480,270*ratio),height:max(270,480/ratio))
        guard canvas != size else { return }
        size = canvas
        placeHUD()
        if !special { pan(reset: true, delta: 0) }
    }

    override func didMove(to view: SKView) {
        view.isMultipleTouchEnabled = true
        guard players.isEmpty else { return }
        addChild(turf)
        func layer(_ sprite: SKSpriteNode,_ texture: SKTexture, _ y: CGFloat) {
            sprite.texture = texture; sprite.size = texture.size()
            sprite.anchorPoint = .zero
            sprite.setScale(2)
            sprite.position.y = y
            turf.addChild(sprite)
        }
        layer(grassNode,art.grass, 0)
        layer(crowdNode,art.crowd, 474)
        midfield.zPosition = 0.5; midfield.position = CGPoint(x:1300,y:240)
        turf.addChild(midfield)
        for (i,n) in signs.enumerated() {
            n.position = CGPoint(x:i==0 ? 200:2400,y:240)
            n.fontName = "PixelOperator8-Bold"
            n.fontSize = 23; n.verticalAlignmentMode = .center
            n.zRotation = i==0 ? -.pi/2:.pi/2
            n.zPosition = 0.6; turf.addChild(n)
        }
        snow.position = CGPoint(x:1300,y:237)
        snow.size = CGSize(width:2600,height:474)
        snow.zPosition = 0.8; snow.isHidden = true; turf.addChild(snow)
        shade.position = CGPoint(x:1300,y:270)
        shade.zPosition = 1.1
        turf.addChild(shade)
        for i in 0...1 {
            let stand = SKSpriteNode(texture:SKTexture(image:FieldArt.graphic("goal_stand_co",i)))
            stand.texture?.filteringMode = .nearest; stand.setScale(2)
            stand.position = CGPoint(x:i==0 ? 90:2510,y:268); stand.zPosition = 11.9
            turf.addChild(stand)
            let goal = SKSpriteNode(texture:SKTexture(image:FieldArt.graphic("goal_post",2)))
            goal.texture?.filteringMode = .nearest
            goal.setScale(2); goal.zPosition = 12
            goal.position = CGPoint(x:i==0 ? 80:2489,y:281)
            let far = SKSpriteNode(texture:goal.texture); far.setScale(2)
            far.position = CGPoint(x:goal.position.x,y:goal.position.y+66)
            far.zPosition = 11.8; turf.addChild(far)
            goalposts.append(goal); turf.addChild(goal)
        }
        let ring = SKTexture(image:FieldArt.graphic("highlight"))
        ring.filteringMode = .nearest
        for n in rings {
            n.texture = ring; n.colorBlendFactor = 1
            n.zPosition = 2.8; turf.addChild(n)
        }
        callout.fontSize = 17; callout.fontColor = .black
        callout.zPosition = 18; callout.isHidden = true; turf.addChild(callout)
        for n in targets {
            n.fontSize = 12; n.zPosition = 13; n.fontColor = .black
            turf.addChild(n)
        }
        for (x, color) in [(1800, 0x0000ff), (2000, 0xffff00)] {
            let stripe = SKSpriteNode(color: FieldArt.color(color), size: CGSize(width: 2, height: 339))
            stripe.position = CGPoint(x: CGFloat(x), y: 240)
            stripe.zPosition = 1
            stripe.alpha = 0.6
            turf.addChild(stripe); stripes.append(stripe)
        }
        routes.zPosition = 2
        turf.addChild(routes)
        // QB, four targets, four coverage players, five blockers and five rushers.
        for _ in 0..<22 {
            let shadow = SKSpriteNode(color: .black.withAlphaComponent(0.30), size: CGSize(width: 20, height: 5))
            shadow.zPosition = 3
            turf.addChild(shadow)
            shadows.append(shadow)
            let node = SKSpriteNode()
            turf.addChild(node)
            players.append(node)
            let badge = SKSpriteNode(), outline = SKSpriteNode()
            setPose(badge,art.pose("star_s"))
            setPose(outline,art.pose("stand_highlight"))
            for n in [badge,outline] {
                n.colorBlendFactor = 1; n.color = FieldArt.color(0xffff00)
                n.isHidden = true; turf.addChild(n)
            }
            badge.zPosition = 14
            stars.append(badge); outlines.append(outline)
        }
        for _ in 0..<20 {
            let dot = SKSpriteNode()
            setPose(dot, art.pose("aim"))
            dot.zPosition = 16
            turf.addChild(dot)
            dots.append(dot)
            let ground = SKSpriteNode(color: .black.withAlphaComponent(0.55), size: CGSize(width: 3, height: 3))
            ground.zPosition = 3
            turf.addChild(ground)
            dotShadows.append(ground)
        }
        setPose(marker, art.pose("bouncespot"))
        marker.colorBlendFactor = 1
        marker.color = gold
        marker.alpha = 0.72
        marker.zPosition = 3
        setPose(star, art.pose("star_s"))
        star.colorBlendFactor = 1
        star.color = gold
        star.zPosition = 14
        football.zPosition = 15
        ballShadow.zPosition = 3
        for n in [marker, star, football, ballShadow] { turf.addChild(n) }
        for panel in [topPanel, bottomPanel] {
            panel.zPosition = 40
            panel.alpha = 0.95
            addChild(panel)
        }
        for label in [topLabel, bottomLabel] {
            label.zPosition = 41
            label.fontColor = .white
            label.verticalAlignmentMode = .center
            label.fontSize = 9
            addChild(label)
        }
        topLabel.fontSize = 10
        placeHUD()
        drawRoutes()
        pan(reset: true, delta: 0)
        render()
    }

    private func placeHUD() {
        topPanel.position = CGPoint(x: size.width / 2, y: 257)
        topLabel.position = topPanel.position
        bottomPanel.position = CGPoint(x: size.width / 2, y: 15)
        bottomLabel.position = bottomPanel.position
    }

    private func setPose(_ node: SKSpriteNode, _ pose: FieldArt.Pose, facing: Double = 1) {
        if node.texture !== pose.texture {
            // SpriteKit's size setter includes the existing transform. Reset it
            // before changing frames or the next pose is half as tall.
            node.setScale(1)
            node.texture = pose.texture
            node.size = pose.texture.size()
            node.anchorPoint = pose.pivot
        }
        node.xScale = facing < 0 ? -2 : 2
        node.yScale = 2
    }

    func start(live: Bool) {
        special = false; leftward = false
        grassNode.texture = art.grass; crowdNode.removeAllActions(); crowdNode.texture = art.crowd; crowdNode.colorBlendFactor = 0
        contest = false
        defending = false
        mirroredKits = false
        shade.alpha = 0; snow.isHidden = true
        weather?.removeFromParent()
        weather = nil
        midfield.texture = nil
        midfield.isHidden = true
        for sign in signs { sign.text = nil }
        yardLine = 2000
        names = []
        self.live = live
        catches = 0
        attempts = 0
        reset()
        screen = .playing
    }

    private func reset() {
        model = PassingDrill(concept: concept, strength: strength, live: live, extended: extended)
        begin()
    }

    func pauseGame() {
        guard screen == .playing else { return }
        taps = TouchSequence()
        if chasing { model.control(.zero) }
        else if model.phase == .aiming || model.phase == .ready { model.cancelGesture() }
        mainTouch = nil
        modeTouch = nil
        steerOrigin = nil
        screen = .paused
    }

    func resumeGame() {
        lastTime = nil
        screen = .playing
    }

    func home() { screen = .menu }

    private func drawRoutes() {
        routes.removeAllChildren()
        if model.returning { return }
        if contest {
            let qb = model.qb.pos
            let stem = SKShapeNode(rectOf:CGSize(width:66,height:5))
            stem.fillColor = .white; stem.strokeColor = .clear; stem.position = (qb-Point(33,0)).cg
            let tip = SKShapeNode(circleOfRadius:5)
            tip.fillColor = .white; tip.strokeColor = .clear; tip.position = (qb-Point(66,0)).cg
            routes.addChild(stem); routes.addChild(tip)
        }
        for (i,route) in model.routes.enumerated() {
            var points = route.points
            if i == 4 && contest { points[1] = model.takeoff }
            guard points.count > 1, let first = points.first, let last = points.last else { continue }
            let path = CGMutablePath()
            path.move(to: first.cg)
            for p in points.dropFirst() { path.addLine(to: p.cg) }
            let direction = (last - points[points.count-2]).unit
            let end = last - direction * 13
            let normal = Point(-direction.y, direction.x) * 8
            path.move(to: (end + normal).cg)
            path.addLine(to: last.cg)
            path.addLine(to: (end - normal).cg)
            for back in [true, false] {
                let line = SKShapeNode(path: path)
                line.strokeColor = back ? .black : (i == 4 ? FieldArt.color(0x74a4ff) : FieldArt.color(0x56d856))
                line.alpha = back ? 0.5 : 1
                line.lineJoin = .round
                line.lineCap = .round
                line.lineWidth = 5
                line.isAntialiased = false
                line.position.y = back ? -2 : 0
                line.zPosition = back ? 0 : 0.1
                routes.addChild(line)
            }
        }
    }

    private func pan(reset: Bool, delta: Double) {
        let aiming = model.phase == .ready || model.phase == .aiming
        let ball = model.ballSpot
        let farthest = model.receivers.map { ($0.pos - model.qb.pos).length }.max() ?? 300
        let aimZoom = min(2, max(1.6, 3.2 - 360 / max(1, farthest)))
        if let k = model.kickoff, k.received == nil {
            let lead = min(125.0,Double(model.liveTicks)*2)
            followKick(max(260,k.ball.x-lead))
            return
        }
        if contest {
            let full = 540 / Double(size.height)
            let scale = FieldCamera.zoom(zoom/full,enabled:cameraZoom,aiming:aiming,
                                         furthest:farthest,seconds:delta,reset:reset)
            zoom = full*scale
            let span = Double(size.width)*zoom
            let origin = FieldCamera.origin(cameraOrigin.x,focus:ball.x,span:span,seconds:delta,reset:reset)
            let center = aiming ? 240 : 240+(ball.y-240)*0.5
            let gain = reset ? 1 : 1-pow(0.95,max(0,delta)*60)
            let y = cameraOrigin.y+(center-270*scale-cameraOrigin.y)*gain
            cameraOrigin = Point(origin,max(0,min(540*(1-scale),y)))
            positionCamera()
            return
        }
        let ideal = aiming ? aimZoom : 1.2
        if reset { zoom = 2 }
        else { zoom += (ideal - zoom) * (1 - pow(0.98, delta * 60)) }
        let w = Double(size.width) * zoom, h = Double(size.height) * zoom
        let requested = Point((aiming ? model.scrimmage:ball.x) - w * (aiming ? 0.4 : 0.5), (aiming ? 260 : ball.y) - h / 2)
        let gain = reset ? 1 : 1 - pow(0.97, delta * 60)
        let p = cameraOrigin + (requested - cameraOrigin) * gain
        cameraOrigin = Point(max(0, min(2600 - w, p.x)), max(0, min(540 - h, p.y)))
        positionCamera()
    }
    private func positionCamera() {
        turf.xScale = (leftward ? -1:1)/zoom
        turf.yScale = 1/zoom
        turf.position = (cameraOrigin * (-1 / zoom)).cg
        if leftward { turf.position.x = size.width + cameraOrigin.x/zoom }
        // Printed numbers and wordmarks stay readable when the drive flips.
        grassNode.xScale = leftward ? -2:2
        grassNode.position.x = leftward ? 2600:0
        midfield.xScale = leftward ? -1:1
        for sign in signs { sign.yScale = leftward ? -1:1 }
    }
    private func input(_ touch: UITouch) -> Point {
        let v = touch.location(in:self)
        let origin = leftward ? Point(size.width,0) : .zero
        return origin+SkillMove.fieldInput(Point(v),leftward:leftward)
    }

    override func update(_ currentTime: TimeInterval) {
        guard screen == .playing else { return }
        let dt = max(0, min(currentTime - (lastTime ?? currentTime), 0.12))
        lastTime = currentTime
        if replaying {
            replayTime += dt * 0.78
            guard let last = frames.last, replayTime*60 < Double(last.ticks)+40 else { stopReplay(); return }
            // Look up by simulation time, including frames recorded after a slow display refresh.
            while replayIndex+1 < frames.count && Double(frames[replayIndex+1].ticks) <= replayTime*60 {
                replayIndex += 1
            }
            model = frames[replayIndex]
            pan(reset:replayIndex == 0,delta:dt*0.78); render()
            return
        }
        if model.phase == .dead || model.phase == .ready {
            idle += dt
            if contest && (model.phase == .ready || idle < 2.5 || model.result == .touchdown || model.pickSix) {
                pan(reset:false,delta:dt)
                render()
            }
            return
        }
        if contest && preSnap { preSnap = false }
        let wasPicked = model.interceptor != nil
        model.advance(dt * timeScale)
        if contest && !wasPicked && model.interceptor != nil {
            // A held stick, throwing finger or jump tap must never count
            // as the first cut or dive after ownership changes.
            mainTouch = nil; modeTouch = nil; steerOrigin = nil
            taps = TouchSequence()
            Audio.shared.cue("audience_dis",0.32)
        }
        if contest {
            if let k = model.kickoff, !kickHeard, model.ticks >= k.contact {
                Audio.shared.cue("kick",0.8); kickHeard = true
            }
            if model.phase == .dead || (frames.last?.ticks ?? -2) + 2 <= model.ticks { frames.append(model) }
            if elapsed != model.clockSeconds { elapsed = model.clockSeconds }
            if model.phase == .dead { finalFrame = model; endPlay = true }
        }
        if model.phase == .dead {
            attempts += 1
            if let i = model.carrier, i >= 0 { catches += 1 }
            mainTouch = nil
            modeTouch = nil
            steerOrigin = nil
            idle = 0
        }
        pan(reset: false, delta: dt*timeScale)
        render()
    }

    private func showPlayer(_ index: Int, _ p: Point, _ key: String, frame: Int = 0,
                            facing: Double = 1, away: Bool = false) {
        let n = players[index]
        n.isHidden = false
        setPose(n, art.pose(key, frame: frame, away: away != mirroredKits), facing: facing)
        n.position = p.cg
        n.zRotation = 0
        n.zPosition = 10 - CGFloat(p.y / 100)
        shadows[index].position = p.cg
        shadows[index].isHidden = false
    }

    func takeTouchback() {
        guard screen == .playing, !replaying, model.canKneel else { return }
        model.kneel()
        finalFrame = model; endPlay = true
        frames.append(model); render()
    }

    private var recoveryTicks: Int {
        if replaying { return max(0,Int(replayTime*60)-model.ticks) }
        return Int(min(2,idle)*60)
    }
    private func showFall(_ i: Int, _ p: Point, age: Int, ball: Bool, facing: Double, away: Bool = true) {
        let base = age < 40 ? "falling":(age < 70 ? "getup":"stand")
        let key = base + (ball ? "_ball":"")
        let frame = age < 40 ? max(0,age)/20:(age < 70 ? (age-40)/15:0)
        showPlayer(i,p,key,frame:frame,facing:facing,away:away)
    }
    private func showCarrier(_ index: Int, _ runner: Runner, down: Bool, age: Int, away: Bool = false) {
        let t = model.ticks, afterCatch = t-model.caughtAt
        let pos = runner.pos, facing = runner.facing
        if down && (model.returnTackler != nil || model.tackler != nil || model.spill != nil || model.result == .sack) {
            showFall(index,pos,age:age,ball:model.spill == nil,facing:facing,away:away)
        } else if model.diving || (down && !model.outOfBounds) {
            if down && age >= 21 {
                showPlayer(index,pos,age < 51 ? "getup_ball":"stand_ball",frame:min(1,(age-21)/15),facing:facing,away:away)
            } else {
                showPlayer(index,pos,"dive_ball",frame:down ? 2:model.diveFrame,facing:facing,away:away)
            }
        } else if model.stutter > 0 {
            let frame = (SkillMove.stutterTicks-model.stutter)*8/60
            showPlayer(index,pos,"jockey",frame:min(3,frame),facing:facing,away:away)
        } else if model.result == .touchdown || model.pickSix {
            showPlayer(index,pos,"celebrate",frame:age/30,facing:facing,away:away)
        } else if model.truck > 0 || t-model.truckAt < 15 {
            let a = model.truck > 0 ? 20-model.truck:20+t-model.truckAt
            showPlayer(index,pos,"stiffarm",frame:min(5,a*8/60),facing:facing,away:away)
        } else if model.catchHigh && afterCatch < 23 {
            showPlayer(index,pos,"jump_catch_ball",frame:min(4,2+afterCatch*8/60),facing:facing,away:away)
        } else {
            let still = model.phase == .dead
            showPlayer(index,pos,still ? "stand_ball":"run_ball",frame:runner.runFrame,facing:facing,away:away)
        }
    }

    private func showKickoff(_ k: Kickoff) {
        let t = model.ticks-k.contact
        let dead = model.phase == .dead, caught = k.received != nil
        for node in dots+dotShadows { node.isHidden = true }
        let runner = model.receivers[4]
        if caught { showCarrier(0,runner,down:dead && model.result == .keeper && !model.outOfBounds,age:recoveryTicks) }
        else { showPlayer(0,runner.pos,runner.velocity.length < 0.12 ? "stand":"run",frame:runner.runFrame,facing:runner.facing) }
        for i in 0..<10 {
            let blocker = k.blockers[i], defender = model.coverage[i]
            let paired = k.engaged[i] > 0
            let job = t <= 0 ? "stand":(paired ? "wrestle":"run")
            showPlayer(1+i,blocker.pos,k.engaged[i] < 0 ? "stand":job,frame:paired ? model.ticks/15:blocker.runFrame,facing:blocker.facing)
            showPlayer(11+i,defender.pos,job,frame:paired ? model.ticks/15:defender.runFrame,facing:defender.facing,away:true)
        }
        let kicker = model.coverage[10]
        let kickPose = t < -18 ? "stand":(t < 0 ? "kick1":(t < 15 ? "kick2":"run"))
        showPlayer(21,kicker.pos,kickPose,frame:t < 15 ? max(0,t+18)/5:kicker.runFrame,facing:kicker.facing,away:true)
        if !dead && !replaying { ring(0,runner.pos,0xffffff,32,0.68) }
        if dead, let i = model.tackler, i < 10 {
            let r = model.coverage[i]
            showFall(11+i,r.pos,age:recoveryTicks,ball:false,facing:r.facing)
        }
        star.isHidden = dead || replaying
        star.position = (runner.pos+Point(0,40)).cg
        marker.isHidden = t <= 0 || caught || dead || replaying
        marker.position = (model.landing-Point(16,0)).cg
        football.isHidden = caught; ballShadow.isHidden = caught
        setPose(football,art.pose(art.ballKey,frame:max(0,t)/4))
        football.position = (k.ball+Point(0,max(1,k.height))).cg
        football.zRotation = CGFloat(max(0,t))*0.22
        ballShadow.position = k.ball.cg
    }

    private func render() {
        guard players.count == 22 else { return }
        let ready = model.phase == .ready, air = model.phase == .inFlight
        let aiming = model.phase == .aiming, dead = model.phase == .dead
        let t = model.ticks
        for node in stars+outlines { node.isHidden = true }
        callout.isHidden = true
        routes.isHidden = !ready || defending || replaying
        for n in [topLabel,bottomLabel] { n.isHidden = contest }
        for panel in [topPanel,bottomPanel] { panel.isHidden = contest }
        for i in stripes.indices {
            stripes[i].position.x = i == 0 ? model.scrimmage : yardLine
            stripes[i].isHidden = replaying || model.returning || model.interceptor != nil || (i == 1 && yardLine >= 2300)
        }
        for n in rings { n.isHidden = true }
        for i in targets.indices {
            targets[i].isHidden = defending || !ready || !contest || !names.indices.contains(i) || names[i].isEmpty
            targets[i].xScale = leftward ? -1:1
            targets[i].horizontalAlignmentMode = leftward ? .left:.right
            targets[i].text = names.indices.contains(i) ? names[i] : ""
            targets[i].position = (model.receivers[i].pos + Point(-15,13)).cg
        }
        if let k = model.kickoff { showKickoff(k); return }
        for i in [18,19,20,21] { players[i].isHidden = true; shadows[i].isHidden = true }
        let qb = model.qb.pos
        let mesh = model.phase == .exchange
        let exchangeAge = t-model.exchangeAt
        let settle = dead ? recoveryTicks:0
        let down = (dead && model.result != .touchdown && !model.outOfBounds && model.result != .touchback)
        let spilled = model.spill != nil
        let fallAge = spilled ? t-model.spillAt+settle:settle
        let visibleArt = !replaying
        let highlight = ready && contest && visibleArt && !defending
        let pick = model.interceptionSpot != nil
        if pick && !dead && visibleArt {
            if let k = model.chaser { ring(0,model.pursuer(k).pos,0xff4040,48.8,0.65) }
            else { ring(0,model.ballSpot,0x74a4ff,44,0.45) }
        } else if defending && visibleArt && !dead {
            for i in model.coverage.indices where model.motion[i].down == 0 {
                let selected = ready ? i == 2:model.defender == i
                ring(i,model.coverage[i].pos,selected ? 0xff4040:0x74a4ff,selected ? 48.8:44,selected ? 0.65:0.32)
            }
        }
        if highlight && !defending { ring(7,model.receivers[4].pos,0x74a4ff,44,1) }
        if contest && !air && !dead && !spilled && visibleArt {
            ring(defending ? 7:6,model.ballSpot,0xffffff,32,0.68)
        }
        // All eleven original offensive players can make the stop, including
        // a lineman after the pocket dissolves. Keep the original uniform.
        func showChase(_ k: Int,_ index: Int) {
            let r = model.pursuer(k), motion = model.chaseMotion[k]
            let bulky = k >= 6 ? "_bulky":""
            if dead && model.returnTackler == k {
                showFall(index,r.pos,age:settle,ball:false,facing:r.facing,away:false)
            } else if motion.down > 0 {
                showFall(index,r.pos,age:70-motion.down+settle,ball:false,facing:r.facing,away:false)
            } else if motion.dive > 0 {
                showPlayer(index,r.pos,"dive",frame:min(2,(23-motion.dive)*8/60),facing:r.facing)
            } else if model.escorts.values.contains(k) && !dead {
                showPlayer(index,r.pos,"wrestle"+bulky,frame:t/15,facing:r.facing)
            } else {
                let key = dead || r.velocity.length < 0.13 ? "stand":"run"
                showPlayer(index,r.pos,key+bulky,frame:r.runFrame,facing:r.facing)
            }
        }
        if pick { showChase(0,0) }
        else if model.carrier == -1 {
            showCarrier(0,model.qb,down:down || spilled,age:fallAge)
        } else if ready {
            showPlayer(0,qb,"stand_ball")
        } else if mesh || exchangeAge < 23 {
            showPlayer(0,qb,"handoff",frame:mesh ? 0:1)
        } else if aiming {
            // The aim strip indexes the selected ball, not elapsed time.
            let set = t > 30 && model.qb.velocity.length < 0.3
            showPlayer(0,qb,set ? "qb_aim":"qb_walk",frame:set ? art.ballIndex : t/10)
        } else if model.result == .sack {
            showFall(0,qb,age:settle,ball:true,facing:1,away:false)
        } else if spilled {
            showPlayer(0,qb,"run",frame:model.qb.runFrame,facing:model.qb.facing)
        } else {
            showPlayer(0,qb,model.flight != nil && t-model.releasedAt < 14 ? "qb_throw":"stand")
        }
        for (i,r) in model.receivers.enumerated() {
            let n = i == 4 ? 19:i+1
            if pick { showChase(i+1,n) }
            else if model.pickup.contains(i) && !spilled {
                showPlayer(n,r.pos,"wrestle",frame:t/15)
            } else if model.carrier == i {
                showCarrier(n,r,down:down || spilled,age:fallAge)
            } else if air && (model.landing-r.pos).length < 24, let f = model.flight,
                      f.vertical < 0 && f.height <= 48 && f.height > 19 {
                showPlayer(n,r.pos,"jump_catch",frame:f.height > 34 ? 0:1,facing:r.facing)
            } else {
                let pose = ready || r.velocity.length < 0.13 || dead ? "stand":"run"
                showPlayer(n,r.pos,pose,frame:r.runFrame,facing:r.facing)
            }
        }
        for i in 5...8 {
            players[i].isHidden = true
            shadows[i].isHidden = true
        }
        for (i,db) in model.coverage.enumerated() {
            let n = i == 6 ? 18:(i>=4 ? i+16:5+i)
            let motion = model.motion[i]
            if pick && i == model.interceptor {
                showCarrier(n,db,down:down && !model.pickSix,age:settle,away:true)
            } else if (model.blocked(i) || (model.escorts[i] != nil && !dead)) && !spilled {
                showPlayer(n,db.pos,"wrestle",frame:t/15,facing:-1,away:true)
            } else if (dead || spilled) && i == model.tackler {
                showFall(n,db.pos,age:fallAge,ball:false,facing:db.facing)
            } else if motion.down > 0 {
                let remaining = motion.down-settle
                if motion.missedDive && remaining > 30 {
                    showPlayer(n,db.pos,"dive",frame:2,facing:db.facing,away:true)
                } else {
                    showFall(n,db.pos,age:70-remaining,ball:false,facing:db.facing)
                }
            } else if motion.dive > 0 {
                showPlayer(n,db.pos,"dive",frame:min(2,(23-motion.dive)*8/60),facing:db.facing,away:true)
            } else if motion.jump > 0 {
                showPlayer(n,db.pos,"jump",frame:min(2,(23-motion.jump)*8/60),facing:db.facing,away:true)
            } else {
                let backpedal = aiming && i < 2 && i != model.defender
                let look = ready || dead || db.velocity.length < 0.1 ? "stand":(backpedal ? "jockey":"run")
                showPlayer(n,db.pos,look,frame:db.runFrame,facing:ready || backpedal ? -1:db.facing,away:true)
            }
        }
        if contest {
            for (i,pair) in model.front.enumerated() {
                let frame = (t/15+i)%2
                if pick { showChase(i+6,9+i) }
                else if pair.beaten {
                    showFall(9+i,pair.blocker.pos,age:t-pair.release+settle,ball:false,facing:1,away:false)
                } else {
                    let key = ready ? "lineman":(pair.free ? (dead ? "stand_bulky":"run_bulky"):"wrestle_bulky")
                    showPlayer(9+i,pair.blocker.pos,key,frame:ready ? 1:(pair.free ? pair.blocker.runFrame:frame),facing:pair.blocker.facing)
                }
                let r = pair.rusher
                if model.escorts[i+7] != nil && !dead {
                    showPlayer(14+i,r.pos,"wrestle_bulky",frame:frame,facing:r.facing,away:true)
                } else if model.tackler == i+7 && (dead || spilled) {
                    showFall(14+i,r.pos,age:fallAge,ball:false,facing:r.facing)
                } else {
                    let key = ready ? "lineman":(pair.free ? (dead ? "stand_bulky":"run_bulky"):"wrestle_bulky")
                    showPlayer(14+i,r.pos,key,frame:ready ? 1:(pair.free ? r.runFrame:frame),facing:r.facing,away:true)
                }
            }
            let blocking = model.pickup.contains(5)
            let centerPose = blocking ? "wrestle_bulky":(model.centerBlock.velocity.length > 0.1 && !dead ? "run_bulky":"stand_bulky")
            if pick { showChase(10,13) }
            else { showPlayer(13,model.centerBlock.pos,ready ? "lineman":centerPose,frame:ready ? 1:(blocking ? t/15:model.centerBlock.runFrame)) }
        } else {
            for i in 0..<5 {
                let p = Point(model.scrimmage-12,240+14*Double(i-2))
                showPlayer(9+i,p,ready ? "stand":"wrestle",frame:t/15)
                if live {
                    let rush = aiming && (i == 0 || i == 4) ? max(0,Double(t-model.pressure+110))/110:0
                    let at = p+Point(24,0)
                    showPlayer(14+i,at+(qb-at)*rush,ready ? "stand":(rush > 0 ? "run":"wrestle"),frame:t/15,facing:-1,away:true)
                } else { players[14+i].isHidden = true; shadows[14+i].isHidden = true }
            }
        }
        if highlight || (contest && !dead && visibleArt && !pick) {
            let pulse = CGFloat(0.68+0.32*cos(idle*6))
            for i in players.indices where !players[i].isHidden {
                let p = players[i]
                let n = outlines[i]
                n.position = p.position; n.xScale = p.xScale; n.zPosition = p.zPosition-0.01
                n.isHidden = !highlight
                n.alpha = pulse
                let offense = i < 5 || (9...13).contains(i) || i == 19
                stars[i].color = FieldArt.color(offense == defending ? 0xff4040:0xffff00)
                stars[i].position = CGPoint(x:p.position.x,y:p.position.y+39)
                stars[i].alpha = ready ? pulse:0.92
                stars[i].isHidden = (9...17).contains(i) || (!ready && i == 0 && model.carrier != -1)
            }
        }
        star.position = (model.ballSpot + Point(0,41)).cg
        star.isHidden = air || dead || contest
        if !replaying && !dead {
            let sinceCatch = t-model.caughtAt, sinceTruck = t-model.truckAt
            let age = spilled ? t-model.spillAt:min(sinceTruck,sinceCatch)
            if age < 34 && !pick {
                callout.isHidden = false
                callout.alpha = CGFloat(min(1,Double(34-age)/18))
                callout.text = spilled ? "Fumble!" : (sinceTruck < sinceCatch ? "TRUCKED!":"Caught!")
                callout.position = (model.ballSpot+Point(0,47+Double(age)*0.65)).cg
                callout.xScale = leftward ? -1:1
            }
        }
        for i in dots.indices {
            let visible = aiming && !defending && !replaying && i < model.dots.count
            dots[i].isHidden = !visible
            dotShadows[i].isHidden = !visible
            if visible {
                let f = model.dots[i]
                dotShadows[i].position = (qb + f.ground).cg
                dots[i].position = (qb + f.ground + Point(0, f.height)).cg
            }
        }
        marker.isHidden = !air || replaying || defending
        marker.position = (model.landing - Point(16, 0)).cg
        let showBall = spilled || (model.flight != nil && model.carrier == nil && !dead)
        football.isHidden = !showBall
        ballShadow.isHidden = !showBall
        if showBall, let f = model.spill ?? model.flight {
            setPose(football, art.pose(art.ballKey, frame: f.tick / 3))
            football.position = (f.ground + Point(0, max(0, f.height))).cg
            ballShadow.position = f.ground.cg
            football.zRotation = CGFloat(atan2(f.heading.y * f.speed + f.vertical, f.heading.x * f.speed))
        }
        if contest {
            // Keep the default passing lane clear of the UIKit pause button.
            topPanel.isHidden = !aiming || defending || replaying || (model.mode == .normal && model.pull?.keeper != true)
            topLabel.isHidden = topPanel.isHidden
            topLabel.text = model.pull?.keeper == true ? "QB RUN" : model.mode.rawValue
            return
        }
        let label = PassingDrill.playNames[concept].uppercased()
        let pass = model.mode.rawValue
        let tally = "\(catches)/\(attempts)"
        topLabel.text = "\(label)    •    \(pass)    •    REC  \(tally)"
        bottomLabel.fontColor = .white
        if let result = model.result {
            let yards = model.carrier != nil ? "  \(model.gained) YD" : ""
            bottomLabel.text = result.rawValue + yards + "    •    TAP TO REPEAT"
            bottomLabel.fontColor = gold
        } else if ready {
            bottomLabel.text = "PULL LEFT TO SNAP    •    LIFT TO THROW"
        } else if aiming {
            if model.pull?.keeper == true {
                bottomLabel.text = "RELEASE FOR QB RUN"
            } else {
                let strength = Int(min(100, model.pull?.vector.length ?? 0))
                let next = model.mode.cycled(extended: extended).rawValue
                bottomLabel.text = "\(strength)%    •    TAP 2ND FINGER FOR \(next)"
            }
        } else if air {
            bottomLabel.text = "PASS IN FLIGHT"
        } else {
            bottomLabel.text = "DRAG TO RUN"
        }
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard screen == .playing else { return }
        for touch in touches.sorted(by: { $0.timestamp < $1.timestamp }) {
            if replaying || (contest && model.phase == .dead) || (model.returning && model.phase == .inFlight) { return }
            if chasing {
                gestureScale = zoom
                let spot = input(touch)*gestureScale
                let viewPoint = Point(touch.location(in:view))
                if model.phase != .ready && taps.paired(touch.timestamp,at:viewPoint) { model.tackle() }
                if mainTouch != nil { continue }
                if model.phase == .ready {
                    let field = Point(touch.location(in:turf))
                    let positions = model.coverage
                    let i = positions.indices.min { (positions[$0].pos-field).length < (positions[$1].pos-field).length } ?? 0
                    guard (positions[i].pos-field).length < 38 else { continue }
                    model.select(i)
                    model.snapCPU(run:cpuRun,release:cpuTicks,need:cpuNeed,down:cpuDown)
                    _ = taps.paired(touch.timestamp,at:viewPoint)
                }
                floated = false
                mainTouch = touch; steerOrigin = spot
                continue
            }
            if model.phase == .dead {
                guard idle > 0.18 else { continue }
                reset()
            }
            if mainTouch == nil {
                let spot = input(touch)
                if contest && model.phase == .ready && (Point(touch.location(in:turf)) - model.receivers[4].pos).length < 34 {
                    model.giveBall()
                }
                if model.phase == .running {
                    gestureScale = zoom
                    runnerStart = spot*gestureScale; runnerTime = touch.timestamp
                    startingHeading = model.drive
                    travel = 0; floated = false
                    mainTouch = touch
                    steerOrigin = runnerStart
                } else if model.phase == .ready {
                    mainTouch = touch
                    model.touchDown(spot)
                }
            } else if modeTouch == nil && model.phase != .running {
                modeTouch = touch
            }
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard screen == .playing, let touch = mainTouch, touches.contains(touch) else { return }
        let point = input(touch)
        if let origin = steerOrigin {
            let room = point*gestureScale
            let offset = room-origin
            if !chasing { travel = max(travel,(room-runnerStart).length) }
            if offset.length > SkillMove.stickRadius {
                floated = true
                steerOrigin = room-offset.unit*SkillMove.stickRadius
            }
            if chasing { model.control(offset,floated:floated) }
            else if steerEnabled || !contest { model.steer(offset) }
        } else {
            model.drag(point)
            render()
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard screen == .playing else { return }
        if let secondary = modeTouch, touches.contains(secondary) {
            modeTouch = nil
            if let primary = mainTouch, !touches.contains(primary) { model.secondFinger() }
        }
        if let touch = mainTouch, touches.contains(touch) {
            if chasing {
                if let origin = steerOrigin {
                    let offset = input(touch)*gestureScale-origin
                    model.releaseControl(offset,floated:floated || offset.length > SkillMove.stickRadius)
                }
            }
            else if steerOrigin == nil { model.lift(input(touch)) }
            else if contest {
                let flick = input(touch)*gestureScale-runnerStart
                let seconds = touch.timestamp-runnerTime
                if SkillMove.flick(flick.length,seconds,steering:steerEnabled) {
                    model.moveRunner(flick,restore:startingHeading)
                } else if steerEnabled && seconds < 0.16 {
                    if max(travel,flick.length) >= 12 {
                        model.moveRunner(.zero,restore:startingHeading)
                    } else if taps.paired(touch.timestamp) { model.moveRunner(Point(model.interceptor == nil ? 1:-1,0)) }
                }
            }
            mainTouch = nil
            modeTouch = nil
            steerOrigin = nil
        }
        render()
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        if let secondary = modeTouch, touches.contains(secondary) { modeTouch = nil }
        guard let touch = mainTouch, touches.contains(touch) else { return }
        mainTouch = nil
        modeTouch = nil
        steerOrigin = nil
        taps = TouchSequence()
        if chasing { model.control(.zero) } else { model.cancelGesture() }
        render()
    }
    private func ring(_ i: Int,_ pos: Point,_ color: Int,_ w: CGFloat,_ opacity: CGFloat) {
        let n = rings[i]
        n.isHidden = false; n.color = FieldArt.color(color)
        n.size = CGSize(width:w,height:w); n.alpha = opacity; n.position = pos.cg
    }

    // Resolve the palette placeholders on a copy, so the next matchup can use different colors.
    private func uniformsInImage(_ image: UIImage, primary: Int, secondary: Int) -> UIImage {
        guard let source = image.cgImage else { return image }
        let w = source.width, h = source.height
        let bitmap = CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.premultipliedLast.rawValue
        guard let context = CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:w*4,
                                      space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:bitmap),
              let data = context.data?.assumingMemoryBound(to:UInt8.self) else { return image }
        context.draw(source,in:box(0,0,CGFloat(w),CGFloat(h)))
        for i in stride(from:0,to:w*h*4,by:4) where data[i+3] == 255 {
            let rgb = Int(data[i])*65536 + Int(data[i+1])*256 + Int(data[i+2])
            if rgb != 0xff00ff && rgb != 0x800080 && rgb != 0x8080ff { continue }
            let color = rgb == 0x8080ff ? secondary:primary
            let shade = rgb == 0x800080 ? 0.67:1.0
            for component in 0...2 {
                let v = (color >> ((2-component)*8)) & 255
                data[i+component] = UInt8((Double(v)*shade).rounded())
            }
        }
        guard let output = context.makeImage() else { return image }
        return UIImage(cgImage:output)
    }
    // Bake the five rows once, preserving the original seat pitch, stairways and shirt masks.
    private func fans(_ home: School,visitor: School?,weather: Int) {
        let seats = FieldArt.graphic("Stands")
        let format = UIGraphicsImageRendererFormat(); format.scale = 1
        let r = UIGraphicsImageRenderer(size:seats.size,format:format)
        var atlas = [CGImage]()
        for color in [home.color,visitor?.color ?? home.trim] {
            for key in ["Female_Regular","Male_Regular"] {
                let sprite = FieldArt.graphic(key)
                atlas.append(uniformsInImage(sprite,primary:color,secondary:color).cgImage!)
            }
        }
        var frames = [SKTexture]()
        for frame in 0..<4 {
            var dice = Dice(value:UInt64(home.id+721))
            let img = r.image { context in
                context.cgContext.interpolationQuality = .none
                seats.draw(at:.zero)
                let sections = [1...161,171...355,365...549,559...743,753...937,947...1131,1141...1300]
                for feet in [5,11,17,23,29] {
                    for span in sections {
                        for x in stride(from:span.lowerBound+1,through:span.upperBound-6,by:8) {
                            let male = dice.draw(100) < 65, tone = dice.draw(9), roll = dice.draw(100)
                            let second = visitor == nil ? dice.draw(100) >= 72:x < 650
                            let sweater = male ? 1:2
                            let outfit: Int
                            if weather == 2 { outfit = sweater }
                            else if weather == 1 { outfit = roll < 70 ? sweater:sweater-1 }
                            else if male { outfit = roll < 20 ? 1:0 }
                            else { outfit = roll < 35 ? 0:(roll < 85 ? 1:2) }
                            let longHair = dice.draw(100) < 30
                            let look = (frame+dice.draw(16))%16
                            let up = (frame+dice.draw(36))%36 < 2
                            var row = look < 2 ? 1:(look < 4 ? 2:0)
                            if male && longHair { row += 3 }
                            if up { row = male ? (longHair ? 7:6):3 }
                            let sheet = atlas[(second ? 2:0)+(male ? 1:0)]
                            let from = box(CGFloat(1+76*outfit+8*tone),CGFloat(1+14*row),7,13)
                            if let cell = sheet.cropping(to:from) {
                                UIImage(cgImage:cell).draw(at:CGPoint(x:x,y:feet-13))
                            }
                        }
                    }
                }
            }
            let texture = SKTexture(image:img); texture.filteringMode = .nearest; frames.append(texture)
        }
        crowdNode.removeAllActions()
        crowdNode.texture = frames[0]
        crowdNode.color = rgba(weather == 1 ? 0x202e5c:0x252e94)
        crowdNode.colorBlendFactor = weather == 1 ? 0.69:(weather == 0 ? 0.22:0.08)
        crowdNode.run(.repeatForever(.animate(with:frames,timePerFrame:0.34,resize:false,restore:false)))
    }
    // Repaint the playing surface but retain the supplied sideline and stands.
    // Create a stable, pixel-aligned layer once per snowy game. Keep it
    // anchored to the turf as the camera pans and the teams change ends.
    private func snowCover(_ seed: Int) -> SKTexture {
        var dice = Dice(value:UInt64(seed))
        let format = UIGraphicsImageRendererFormat(); format.scale = 1
        let image = UIGraphicsImageRenderer(size:CGSize(width:1300,height:237),format:format).image { ctx in
            let c = ctx.cgContext
            c.setShouldAntialias(false)
            c.setFillColor(rgba(0xe9edfa).withAlphaComponent(0.48).cgColor)
            c.fill(box(0,0,1300,237))
            c.clip(to:box(50,33,1200,169))
            let pattern = (0..<(112*18)).map { _ in Double(dice.draw(1000))/1000 }
            func sample(_ x: Int,_ y: Int) -> Double {
                let i = (y/12)*112+x/12
                let a = Double(x%12)/12, b = Double(y%12)/12
                let top = pattern[i]*(1-a)+pattern[i+1]*a
                let bottom = pattern[i+112]*(1-a)+pattern[i+113]*a
                return top*(1-b)+bottom*b
            }
            c.setFillColor(rgba(0xedf0fa).withAlphaComponent(0.90).cgColor)
            for y in 33...201 {
                var start: Int?
                for x in 50...1250 {
                    let sx = x%100, sy = y-33
                    let numbers = (14...40).contains(sy) || (126...154).contains(sy)
                    let chalk = (x%50<2) || (numbers && (sx < 18 || sx > 82))
                    let covered = x < 1250 && !chalk && sample(x,y)+Double(dice.draw(10))*0.009 > 0.51
                    if covered && start == nil { start = x }
                    if !covered, let from = start {
                        c.fill(box(CGFloat(from),CGFloat(y),CGFloat(x-from),1))
                        start = nil
                    }
                }
            }
        }
        let texture = SKTexture(image:image); texture.filteringMode = .nearest
        return texture
    }

    private func fieldSurface(_ team: School,visitor: School?,title: String?) -> SKTexture {
        let format = UIGraphicsImageRendererFormat(); format.scale = 1
        let r = UIGraphicsImageRenderer(size:CGSize(width:1300,height:237),format:format)
        let texture = SKTexture(image:r.image { ctx in
            let c = ctx.cgContext
            c.interpolationQuality = .none; c.setShouldAntialias(false)
            let sideline = uniformsInImage(UIImage(cgImage:art.grass.cgImage()),primary:team.color,secondary:team.trim)
            sideline.draw(in:box(0,0,1300,237))
            func fill(_ rect: CGRect,_ color: Int,_ alpha: CGFloat = 1) {
                c.setFillColor(rgba(color).withAlphaComponent(alpha).cgColor); c.fill(rect)
            }
            // Match the recorded daylight surface before applying rain, night or snow.
            // Bake the staggered turf pixels once, in the same grid as the sideline art.
            fill(box(0,0,1300,237),0x142441,0.14)
            let chalk = 0xe8eed3
            fill(box(45,27,1210,181),0xd7e1be)
            fill(box(50,33,1200,169),0x6b923f)
            fill(box(50,33,100,169),(visitor ?? team).color,0.86)
            fill(box(1150,33,100,169),team.color,0.86)
            for y in stride(from:34,to:202,by:2) {
                let even = y%4 == 0
                c.setFillColor(rgba(even ? 0x263a15:0xe1f798).withAlphaComponent(even ? 0.19:0.12).cgColor)
                for x in stride(from:even ? 50:52,to:1250,by:4) {
                    c.fill(box(CGFloat(x),CGFloat(y),1,1))
                }
            }
            // The long bench at the near sideline is bounded by the two 20s.
            fill(box(350,208,600,8),team.trim,0.85)
            fill(box(350,216,600,8),team.color,0.88)
            for x in stride(from:345,to:955,by:6) {
                fill(box(CGFloat(x),228,3,1),chalk,0.78)
            }
            for j in 0...100 {
                let x = CGFloat(150+10*j)
                if j%5 == 0 { fill(box(x,33,1,169),chalk,0.78) }
                if j == 20 || j == 80 {
                    fill(box(x-1,33,2,169),team.color,0.82)
                }
                for y in [33,86,147,199] { fill(box(x,CGFloat(y),1,3),chalk) }
            }
            // Stencil each digit on its own side of the stripe, leaving the
            // yard line visible through the middle of the pair.
            let digits = [
                ["1111","1001","1001","1001","1001","1001","1111"],
                ["0010","0110","0010","0010","0010","0010","0111"],
                ["1111","0001","0001","1111","1000","1000","1111"],
                ["1111","0001","0001","0111","0001","0001","1111"],
                ["1001","1001","1001","1111","0001","0001","0001"],
                ["1111","1000","1000","1111","0001","0001","1111"]
            ]
            for i in 1...9 {
                for side in 0...1 {
                    c.saveGState()
                    c.translateBy(x:CGFloat(150+100*i),y:side==0 ? 61:174)
                    if side == 0 { c.rotate(by:.pi) }
                    for (j,digit) in [min(i,10-i),0].enumerated() {
                        for (y,row) in digits[digit].enumerated() {
                            for (x,bit) in row.enumerated() where bit == "1" {
                                fill(box(CGFloat((j == 0 ? -6:2)+x),CGFloat(y*2-7),1,2),chalk)
                            }
                        }
                    }
                    if i != 5 {
                        let dx: CGFloat = ((i < 5) != (side == 0)) ? -1:1
                        for n in 0...2 { fill(box(dx*CGFloat(8+n),CGFloat(n-2),1,CGFloat(5-n*2)),chalk) }
                    }
                    c.restoreGState()
                }
            }
            if let title = title {
                let label = title.uppercased() as NSString
                let font = pixel(min(10,CGFloat(190)/CGFloat(max(1,title.count))))
                let attrs: [NSAttributedString.Key:Any] = [.font:font,.foregroundColor:UIColor.white]
                let sz = label.size(withAttributes:attrs)
                fill(box(642-sz.width/2,107,sz.width+16,22),0x11244e,0.89)
                label.draw(at:CGPoint(x:650-sz.width/2,y:118-sz.height/2),withAttributes:attrs)
            } else if !team.high {
                for x in [400,900] {
                    let label = String(team.conference.prefix(5)).uppercased() as NSString
                    let attrs: [NSAttributedString.Key:Any] = [.font:pixel(15),.obliqueness:0.45,.foregroundColor:rgba(team.color)]
                    let sz = label.size(withAttributes:attrs)
                    label.draw(at:CGPoint(x:CGFloat(x)-sz.width/2,y:x==400 ? 150:75),withAttributes:attrs)
                }
            }
        })
        texture.filteringMode = .nearest
        return texture
    }

    func stage(_ x: Double,side: Int) {
        special = true; screen = .menu; mirroredKits = side == 1
        replaying = false; mainTouch = nil; modeTouch = nil; steerOrigin = nil
        for list in [players,shadows,dots,dotShadows,rings,outlines,stars,stripes] {
            for node in list { node.isHidden = true }
        }
        for node in targets { node.isHidden = true }
        for node in [marker,star,football,ballShadow,topPanel,bottomPanel] { node.isHidden = true }
        callout.isHidden = true; topLabel.isHidden = true; bottomLabel.isHidden = true; routes.isHidden = true
        followKick(x)
    }
    private func followKick(_ x: Double) {
        zoom = 540 / Double(size.height)
        let span = Double(size.width)*zoom
        cameraOrigin = Point(max(0,min(2600-span,x-span/2)),0)
        positionCamera()
    }
    func kickPoint(_ p: CGPoint) -> Point {
        Point(turf.convert(convertPoint(fromView:p),from:self))
    }
    func kickPixel(_ p: Point) -> CGPoint {
        convertPoint(toView:convert(p.cg,from:turf))
    }
    func specialFrame(_ k: SpecialTeams) {
        let flight = k.phase == .flight || k.phase == .returning || k.phase == .done
        let frame = k.liveTicks*8/60
        let snapped = k.phase == .snap
        let active = snapped || flight
        let center = k.punt ? k.line-50 : max(k.line,2520-Double(size.width))
        let tracking = k.punt ? k.ball.x+80:max(center,k.ball.x)
        let fraction = min(1,Double(k.flightAge)/56)
        followKick(flight ? (k.phase == .flight ? center+(tracking-center)*fraction:tracking):center)
        for n in rings+stars+outlines { n.isHidden = true }
        let frameKick = snapped ? max(0,(k.age-(k.punt ? 27:14))/4):0
        let pose = flight ? "kick2":(snapped ? "kick1":"stand")
        let runUp = snapped ? max(0,30-Double(k.age)):30
        let spot = k.kicker-Point(flight ? 0:runUp,0)
        showPlayer(0,spot,pose,frame:flight ? min(4,k.flightAge/4):frameKick)
        if !k.punt {
            let press = active ? min(1,Double(k.liveTicks)/12):0
            let contest = active ? "wrestle":"stand"
            for i in 0..<5 {
                let y = k.center+Double(i-2)*26
                let p = Point(k.line-10+6*press,y), d = Point(k.line+22-7*press,y)
                showPlayer(i+1,p,contest,frame:(k.liveTicks/15+i)%2)
                showPlayer(i+11,d,contest,frame:(k.liveTicks/15+i)%2,facing:-1,away:true)
            }
            for i in 0..<4 {
                let lane = k.center+Double([-37,-12,12,37][i])
                showPlayer(7+i,Point(k.line-30,lane),"stand")
                showPlayer(16+i,Point(k.line+52,lane),"stand",facing:-1,away:true)
            }
            showPlayer(20,Point(k.line+79,k.center-15),"stand",facing:-1,away:true)
            showPlayer(21,Point(k.line+79,k.center+15),"stand",facing:-1,away:true)
            showPlayer(6,k.kicker+Point(0,9),"stand",facing:-1)
            if !flight { ring(0,spot,0xffffff,32,0.47) }
        } else {
            // One punter, five linemen, two gunners, three shields.
            // The receiving side has six rushers, two jammers, two
            // safeties and a return man. Never leave a stale slot on screen.
            let done = k.phase == .done
            let carrying = k.phase == .returning
            if k.flightAge >= 30 {
                showPlayer(0,k.pursuit[0],done ? "stand":"run",frame:frame)
            }
            for i in k.protection.indices {
                let slot = i < 5 ? i+1:i+4
                let art = done ? "stand":flight ? "run":(snapped && i < 5 ? "wrestle":"stand")
                showPlayer(slot,k.pursuit[i+1],art,frame:frame+i)
            }
            for i in k.rushers.indices {
                let art = done ? "stand":flight ? "run":snapped ? "wrestle":"stand"
                showPlayer(i+11,k.rushers[i],art,frame:frame+i,facing:flight ? 1:-1,away:true)
            }
            for i in k.coverage.indices {
                let p = k.coverage[i]
                let action = !active || done ? "stand":k.engaged.contains(i) ? "wrestle":"run"
                let dir = p.x > k.returner.x ? -1.0:1.0
                showPlayer(6+i,p,action,frame:frame+i,facing:dir)
                if !k.cpu && !done && (k.phase == .coverage || k.selected == i) {
                    ring(i,p,k.selected == i ? 0xf64e45:0x74a4ff,44,1)
                }
            }
            for i in 0..<2 {
                let block = active && !done
                let jam = k.engaged.contains(i) || (snapped && k.age <= 18)
                showPlayer(17+i,k.jammers[i],!block ? "stand":jam ? "wrestle":"run",
                           frame:frame+i,facing:jam || !block ? -1:1,away:true)
                showPlayer(19+i,k.safeties[i],block ? "run":"stand",frame:frame+i,
                           facing:!block || carrying ? -1:1,away:true)
            }
            let returnPose = carrying ? "run_ball":flight && !done ? "run":"stand"
            showPlayer(21,k.returner,returnPose,frame:frame,facing:-1,away:true)
            if k.cpu && flight && !done { ring(0,k.returner,0x74a4ff,36,1) }
        }
        if !flight && k.phase != .snap {
            for i in players.indices where !players[i].isHidden && (k.punt || i != 6) {
                let p = players[i]
                stars[i].alpha = 1
                stars[i].color = FieldArt.color((i < 11) == k.cpu ? 0xff4040:0xffff00)
                stars[i].position = CGPoint(x:p.position.x,y:p.position.y+37)
                stars[i].isHidden = false
                if !k.punt {
                    let n = outlines[i]
                    n.position = p.position; n.xScale = p.xScale
                    n.zPosition = p.zPosition-0.01; n.isHidden = false
                }
            }
        } else { for n in outlines { n.isHidden = true } }
        setPose(football,art.pose(art.ballKey,frame:k.ticks/4))
        football.position = (k.ball+Point(0,max(1,k.height))).cg
        football.zRotation = flight ? CGFloat(k.flightAge)*0.24:0
        ballShadow.position = k.ball.cg
        football.isHidden = k.phase == .returning; ballShadow.isHidden = football.isHidden
    }
    #if DEBUG
    func validateSprites() {
        for n in players where !n.isHidden {
            precondition(abs(n.frame.height - n.texture!.size().height*2) < 0.1)
        }
    }
    #endif
}
