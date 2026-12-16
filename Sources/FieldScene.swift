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
    private var cpuContext = PlayContext()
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

    func stadium(_ team: School, _ logo: UIImage?, weather condition: Int, neutral: String? = nil, visitors: School? = nil, lighting: Int = 1) {
        let visitor = neutral == nil ? nil:visitors
        grassNode.texture = fieldSurface(team,visitor:visitor,title:neutral)
        fans(team,visitor:visitor,weather:condition)
        let seminoles = team.id == 35 && neutral == nil
        midfield.isHidden = logo == nil || neutral != nil || seminoles
        midfield.texture = logo.map { SKTexture(image:$0) }
        midfield.texture?.filteringMode = .nearest
        midfield.size = CGSize(width:106,height:106)
        for (i,sign) in signs.enumerated() {
            let t = i == 0 ? (visitor ?? team):team
            sign.isHidden = seminoles || (neutral != nil && VenueArt.endZone(t.id) != nil)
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
        // Time of day is independent of precipitation in exhibition games.
        switch lighting {
        case 2:
            shade.color = FieldArt.color(0xffb260); shade.alpha = condition == 1 ? 0.16:0.09
        case 3:
            shade.color = FieldArt.color(0x552953); shade.alpha = condition == 1 ? 0.33:0.21
        case 4:
            shade.color = FieldArt.color(0x06122a); shade.alpha = condition == 1 ? 0.41:0.29
        default: break
        }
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

    func play(_ play: PassingDrill, side: Int, defense: Bool, line: Double, labels: [String], steer: Bool, context: PlayContext = PlayContext()) {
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
        cpuContext = context
        cpuRun = defense && Double.random(in:0..<1) >= context.passChance
        screen = .playing
        begin()
    }
    func timeoutCallout() {
        // Attach to the field at the spot of the call, so the message
        // moves with the camera and can finish across the whistle.
        let label = SKLabelNode(fontNamed:"PixelOperator8-Bold")
        label.name = "timeout"
        label.fontSize = 17; label.fontColor = .black
        label.text = "Time Out!"
        label.position = (model.ballSpot+Point(0,54)).cg
        label.xScale = leftward ? -1:1
        label.zPosition = 20
        turf.addChild(label)
        let rise = SKAction.moveBy(x:0,y:30,duration:0.78)
        let fade = SKAction.sequence([.wait(forDuration:0.42),.fadeOut(withDuration:0.36)])
        label.run(.sequence([.group([rise,fade]),.removeFromParent()]))
    }

    private func begin() {
        turf.childNode(withName:"timeout")?.removeFromParent()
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
        return Int(min(3,idle)*60)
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
        if model.result == .touchdown || model.pickSix {
            // Visual follow-through only. Keep the spot, scoring distance
            // and replay model at the crossing while the runner slows down.
            let direction = model.pickSix ? -1.0:1.0
            let u = min(1,Double(age)/46)
            let travel = 84*u*(2-u)*direction
            let end = Point(min(2440,max(160,pos.x+travel)),pos.y)
            let moving = age < 46 && !model.diving
            let pose = moving ? "run_ball":"celebrate"
            let frame = moving ? runner.runFrame+age/6:max(0,age-46)/30
            showPlayer(index,end,pose,frame:frame,facing:direction,away:away)
        } else if down && (model.returnTackler != nil || model.tackler != nil || model.spill != nil || model.result == .sack) {
            showFall(index,pos,age:age,ball:model.spill == nil,facing:facing,away:away)
        } else if model.diving || (down && !model.outOfBounds) {
            if down && age >= 21 {
                showPlayer(index,pos,age < 51 ? "getup_ball":"stand_ball",frame:min(1,(age-21)/15),facing:facing,away:away)
            } else {
                showPlayer(index,pos,"dive_ball",frame:down ? 2:model.diveFrame,facing:facing,away:away)
            }
        } else if let contact = model.wrap {
            showPlayer(index,pos,"wrestle",frame:contact.age/15,facing:facing,away:away)
        } else if model.stutter > 0 {
            let frame = (SkillMove.stutterTicks-model.stutter)*8/60
            showPlayer(index,pos,"jockey",frame:min(3,frame),facing:facing,away:away)
        } else if model.truck > 0 || t-model.truckAt < 15 {
            let a = model.truck > 0 ? 20-model.truck:20+t-model.truckAt
            showPlayer(index,pos,"stiffarm",frame:min(5,a*8/60),facing:facing,away:away)
        } else if model.carryPose == .catchHigh {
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
            let set = model.passerSet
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
            } else if (model.wrap?.slot == i || model.blocked(i) || (model.escorts[i] != nil && !dead)) && !spilled {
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
                if (model.escorts[i+7] != nil || model.wrap?.slot == i+7) && !dead {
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
        if !replaying && !dead && turf.childNode(withName:"timeout") == nil {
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
                    model.startCPU(run:cpuRun,context:cpuContext)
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
    // The snow layer uses the same room coordinates as the field.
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
            func fill(_ rect: CGRect,_ color: Int,_ alpha: CGFloat = 1) {
                c.setFillColor(rgba(color).withAlphaComponent(alpha).cgColor); c.fill(rect)
            }
            // One texture pixel = two room units. The daylight reference has
            // 169 rows of turf, six rows of boundary paint, and a 20-to-20 bench.
            let full = box(0,0,1300,237)
            let fsu = team.id == 35 && title == nil
            let chalk = 0xe9f1d6
            fill(full,0x668743)
            fill(box(40,28,1220,181),0xd8e5c7)
            fill(box(40,28,1220,4),0xe6efe0)
            fill(box(50,34,1200,169),0x6b913f)
            fill(box(50,34,100,169),fsu ? 0x7a403f:(visitor ?? team).color)
            fill(box(1150,34,100,169),fsu ? 0x7a403f:team.color)
            for y in stride(from:34,to:203,by:2) {
                let even = y%4 == 0
                c.setFillColor(rgba(even ? 0x263a15:0xe1f798).withAlphaComponent(even ? 0.12:0.09).cgColor)
                for x in stride(from:even ? 50:52,to:1250,by:4) {
                    c.fill(box(CGFloat(x),CGFloat(y),1,1))
                }
            }
            fill(box(350,209,600,8),team.trim,0.82)
            fill(box(350,217,600,9),team.color,0.83)
            for x in stride(from:30,to:1270,by:6) {
                fill(box(CGFloat(x),214,3,1),chalk,0.74)
                fill(box(CGFloat(x),229,3,1),chalk,0.78)
            }
            for j in 0...100 {
                let x = CGFloat(150+10*j)
                if j%5 == 0 { fill(box(x,34,1,169),chalk,0.79) }
                if j == 20 || j == 80 {
                    fill(box(x-1,34,3,169),team.trim)
                    fill(box(x,34,1,169),team.color)
                }
                for y in [34,86,147,200] { fill(box(x,CGFloat(y),1,3),chalk) }
            }
            for x in [49,149,1149,1249] {
                for y in [28,197] { fill(box(CGFloat(x),CGFloat(y),2,7),0xed4234) }
            }
            // Keep the chain crew, benches and stencil numerals separate
            // from the school marks and all live players.
            VenueArt.touchlines.draw(in:full)
            if fsu { VenueArt.fsu.draw(in:full) }
            if let title = title {
                let label = title.uppercased() as NSString
                let font = pixel(min(10,CGFloat(190)/CGFloat(max(1,title.count))))
                let attrs: [NSAttributedString.Key:Any] = [.font:font,.foregroundColor:UIColor.white]
                let sz = label.size(withAttributes:attrs)
                for (i,school) in [(0,visitor ?? team),(1,team)] {
                    guard let image = VenueArt.endZone(school.id) else { continue }
                    c.saveGState()
                    c.translateBy(x:i == 0 ? 100:1200,y:118)
                    c.rotate(by:i == 0 ? -.pi/2:.pi/2)
                    image.draw(at:CGPoint(x:-image.size.width/2,y:-8))
                    c.restoreGState()
                }
                fill(box(642-sz.width/2,107,sz.width+16,22),0x11244e,0.89)
                label.draw(at:CGPoint(x:650-sz.width/2,y:118-sz.height/2),withAttributes:attrs)
            } else if !team.high && !fsu {
                for x in [400,900] {
                    let label = String(team.conference.prefix(5)).uppercased() as NSString
                    let attrs: [NSAttributedString.Key:Any] = [.font:pixel(15),.obliqueness:0.45,.foregroundColor:rgba(team.color)]
                    let sz = label.size(withAttributes:attrs)
                    label.draw(at:CGPoint(x:CGFloat(x)-sz.width/2,y:x==400 ? 68:153),withAttributes:attrs)
                }
            }
        })
        texture.filteringMode = .nearest
        return texture
    }

    func stage(_ x: Double,side: Int) {
        turf.childNode(withName:"timeout")?.removeFromParent()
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
    // Keep the scoring end in view until the new defensive HUD appears.
    // Subsequent frames follow the normal 60 Hz camera easing to the ball.
    func revealPossession() {
        guard screen == .playing, preSnap, !UIAccessibility.isReduceMotionEnabled else { return }
        followKick(2300)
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
        VenueArt.validate()
        for n in players where !n.isHidden {
            precondition(abs(n.frame.height - n.texture!.size().height*2) < 0.1)
        }
    }
    #endif
}

// Textures share the 1300 x 237 field coordinate system. The separate
// wordmark sheet has one 16-pixel row per school, indexed by campus ID.
private enum VenueArt {
    #if DEBUG
    static func validate() {
        // Indexed PNGs must retain an actual transparent palette entry.
        // Check decoded pixels, since a valid file can still flatten the turf.
        func alpha(_ image: UIImage,_ x: CGFloat,_ y: CGFloat) -> UInt8 {
            let tile = image.cgImage!.cropping(to:box(x,y,1,1))!
            let context = CGContext(data:nil,width:1,height:1,bitsPerComponent:8,bytesPerRow:4,
                                    space:CGColorSpaceCreateDeviceRGB(),
                                    bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
            context.clear(box(0,0,1,1))
            context.draw(tile,in:box(0,0,1,1))
            return context.data!.assumingMemoryBound(to:UInt8.self)[3]
        }
        precondition(alpha(touchlines,650,118) == 0 && alpha(touchlines,500,10) == 255)
        precondition(alpha(fsu,650,118) == 255 && alpha(fsu,500,118) == 0)
        precondition(rows.count == 138 && endZone(35)?.size.height == 16)
        precondition(alpha(venues,155,17) == 0)
    }
    #endif
    static func endZone(_ id: Int) -> UIImage? {
        guard let (row,width) = rows[id], let glyphs = venues.cgImage?.cropping(to:box(0,CGFloat(16*row),CGFloat(width),16)) else { return nil }
        return UIImage(cgImage:glyphs)
    }
    private static let rows: [Int:(Int,Int)] = [
32:(0,156),33:(1,91),34:(2,67),35:(3,156),36:(4,156),37:(5,156),38:(6,94),39:(7,74),
40:(8,94),41:(9,44),42:(10,139),43:(11,138),44:(12,156),45:(13,156),46:(14,91),47:(15,156),
48:(16,156),49:(17,70),50:(18,62),51:(19,75),52:(20,115),53:(21,138),54:(22,80),55:(23,139),
56:(24,94),57:(25,119),58:(26,156),59:(27,62),60:(28,156),61:(29,156),62:(30,156),63:(31,156),
64:(32,61),65:(33,156),66:(34,156),67:(35,146),68:(36,136),69:(37,81),70:(38,81),71:(39,155),
72:(40,156),73:(41,134),74:(42,156),75:(43,156),76:(44,76),77:(45,156),78:(46,63),79:(47,156),
80:(48,156),81:(49,156),82:(50,133),83:(51,156),84:(52,79),85:(53,155),86:(54,156),87:(55,156),
88:(56,156),89:(57,79),90:(58,156),91:(59,80),92:(60,78),93:(61,67),94:(62,44),95:(63,144),
96:(64,72),97:(65,106),98:(66,156),99:(67,150),100:(68,156),101:(69,156),102:(70,156),103:(71,156),
104:(72,118),105:(73,124),106:(74,156),107:(75,156),108:(76,156),109:(77,152),110:(78,82),111:(79,63),
112:(80,156),113:(81,156),114:(82,156),115:(83,156),116:(84,156),117:(85,156),118:(86,156),119:(87,153),
120:(88,156),121:(89,156),122:(90,156),123:(91,156),124:(92,156),125:(93,76),126:(94,134),127:(95,156),
128:(96,123),129:(97,78),130:(98,156),131:(99,156),132:(100,126),133:(101,86),134:(102,62),135:(103,88),
136:(104,156),137:(105,156),138:(106,156),139:(107,156),140:(108,156),141:(109,76),142:(110,113),143:(111,88),
144:(112,75),145:(113,149),146:(114,142),147:(115,142),148:(116,80),149:(117,156),150:(118,145),151:(119,156),
152:(120,122),153:(121,156),154:(122,156),155:(123,101),156:(124,156),157:(125,152),158:(126,156),159:(127,156),
160:(128,156),161:(129,66),162:(130,156),166:(131,156),167:(132,117),178:(133,156),188:(134,136),215:(135,108),
217:(136,83),287:(137,156)
    ]
    static let venues = UIImage(data:Data(base64Encoded:"""
iVBORw0KGgoAAAANSUhEUgAAAJwAAAigCAMAAAD9MbvOAAADAFBMVEX////1/vX/9PT+8/Pv8/no/ujj/uPb/tvY/tjV/tXW8964/ri1/rW0/rSD/oP/7+/8
1lT80Rb80gT8zgT/2AD/yC78xiT8xgT8tiz8tSX8thz8thT67u7y8v737Ozv5uzu7vvr7/jp6f7f7eLk5/ji5vnr5evh5fXv2Nja2v3Z2f3Z2fXX2vjk0qzO
0fnNzc3cxpzMwpT0wgTlvIbxuSngs2TMtoT7thzqqgDJycnEtoTEtoHCx8nAwMBjwTAAsj61o2q3mFDMlgTsdiTyZRz8XgT8RhTkRgShoeicpqy0omyqk2Ci
klu0ggSid1KUlpSPkeOBgfuEioyAgIB9ft8AlP/6RA7bJTLREkHMFizEAjRPLB1EF30MJPIpH9UPJE8UKkwMJkQMHkQoKCgMGzoAJv8AHl0EIlwELlQEJlQJ
JVIGI0MGCAj/AAD6AAC0AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADh
hZE1AAABAHRSTlP/////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
//////////////////////////////////////////////////////////////////////////////////////////////////////////////////8AU/cH
JQAAfXBJREFUeNrtvevfHMd151e0j2J7N4lsASKp9YoP7SzlJBstaJoCDZCMSEGmAhqkEmFB09YqCxlaRaKw5vz/b04w011V5/I7VdUz3TNDi80P8XRX1+Vb
51Y1fav0Zt74xVb36u6bb8osaq/k47qFVYjzKqtruyYn0LLeVXAmh4eLq+jAoQYTCzlACgj3ZgAn8r65CO7NCI4rnNudDkuSyMFavaW9/OfNWgVrfp+bTe75
ZBvO1LI2nNj3cC+2E+HexHC+uUE4nXoSnJTQ0XCySpn65gQnTJGNb2wO96Y2BB2uIjhNF8Hx9nBIrbqiBtyb68GJ3KvA8alwR3nraXBnCSV9OF4Cp4uxDfUw
CL95KbhwhJj/7Q/8Snd+4Gc0KQmHcjz6hgN/d8qkDasHx7ayN3kMDk6Z+Iq3F3Bp2njam5PLlvdZnK8lci2p7tUyK8AZjAac+ps0kIJLa8GlYbhk4eZ9zqe3
gZsbyf/mEyK1NJjEqfyvgTX9PAuclpYsLdWcRE9WgxNEaDch6UhzOzucaTABh5j/rSVN1rPAMYLTYUV6zZnh2OgqaRaVwBvCJeELMrUYFhCU9tK14VCz2oeb
cInVIJM2CMLsQq8e1ZIl0qKzweV64LYZW2HQGIJTo+mmcEqOjOHM6A58fOUpk41LfhzQcnVROW03JXStXDXcH+53/jDv/HsI9+/PBVensfavHC/DacGVwM0C
3dgHjoObdXyVcEZ92dz+8BrgUgCXrgLuD/+9EtN1wRkzuzKH0EBXB/eHwl+vDk5Gk+QybXutBPza93AozxnH1nlQFVEsmhOcFy6n/SGQ5GXg1ET9j/b//pHn
fglN5/9nlhngpTHmoA5/gSihw+g6kxWqn/VxZK6C7aWgpX2ml2DySxjuvr049CLFw92fqOqfXDSXuK8ld9+2dN9OZ01yKXG/Dukv+StX43DFn5fAaVl5ODff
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
RU5ErkJggg==
""",options:.ignoreUnknownCharacters)!)!
    static let touchlines = UIImage(data:Data(base64Encoded:"""
iVBORw0KGgoAAAANSUhEUgAABRQAAADtCAMAAAD5nQmsAAADAFBMVEX//v7q8Nfl8N/Z5MnV6orZ2+LX0ODRz9/XzszOzt3NzdbKzdvIydnBzN7Bx8m7yLTA
vaivtK/KpnirmYGtln2pln2oln6nln+nln2nlX+nlXugqsGdpb2hpKybo7ulln2QlpF0nSBulEVrkEVrkB3Fg1SzhmedhXOegWR3g59zfZx5glloikNmiz5l
ikNmji5liENkiEBkiDtkhkNiiUFihzxihkJihkBhhTxhfkxigxpfgERefkRee0lWeTwSfq/GYTiJV0Byc1ZgZm5kXUR+QUBZc0lYc0hYcktYc0RYdxhXdUlX
c0NXckpXckhXckZXcUlWdEdWckVWcUdWcEZVcktVcEZUckdUcUhRcEdTckVUcj9Ra0dOazhPaUFOYVdHYjpEYitNWHlEUDtBTzI8XXAxT1M/SXM6RGZATi89
RkY6P2s5RGwZQmzGOUO+K0FmM0B0KUBmKD9lLUVdNEFgLENYJjtZETc1PmY0Plc1OV4tM1gpMVctLUMpLEsrK08vJT0yEiYmLEsmNRkmK0kmK0QmKUgoKEom
KE0mKEomJ0ogLlUlKUwlKEcjKEogLzAlJ0MhJ0scIzwgIk0ZFSoLDitIABwAACYAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAo
VzcRAAABAHRSTlP/////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
//////////////////////////////////////////////////////////////////////////////////////////////////////////////////8AU/cH
JQAAbqxJREFUeNrtnYtDEln7x3VNkAFxxdsqF7MMkbVe7Y6bJikXE4FAwFAxqS3KEC1FRPOyhVleUgTxv93f85wzIChW7/7W9pU9393GOXPOnNvM+czzzOVQ
tL38P6YVsny39m5lZWUptQHBP3jB+sofX933j5Xj4UUVaHH5X6I//oKWN/7ATl1Z2Vihfb28vEE3keUfsIQjsQIrK6eJFvz1Wn2t2u9y9l9Z+XZ7vt0Tp59f
cBat8It09U9r1l/u1NyaYs9t0O6D5f8np/MgHKb/1aj9n1PR9gl9+PAhO7h+LPxV7cIZ/o0kn0+NgOpgFp8xxa4+sbG7u1i+srOyur6z8xk3fo4Lk5+zs/ik
Xf+ck+uKZDmnkJREpQWplr9Sh8/bZ6J3sXf/n90/b++eXd1yhdch/LOy/HkdT+fP2wgE6O3FlQ/bnxGVu9ufcTzDn9O0jidKPtFYPHh52/I5tvgOx9BOOnZ3
BS+Gy7vfrPU6zfKUHlrfIQV/ytQju0yA/MePH2H5+eNHGL2rH9/hls+7K7j98wqN/WN5Nbb7N2gb+2DnSKf34f9D2/+Q8h9TGKbfGLUndkHtfI0ru6c3Ek++
z//FUNn9uLOdVYOdz1tbuYBbPwnFd/fv31/NyiIO4fD3FpiSyWTBU2P3wuHw3qmR+7jv3jYdD3p9YvkwIZQurcRDm5tk08dloSSVs8uhZJnvi90l7NmUVJqD
v0UpMHEyAlSMZzUoGo2un/XZsrnZ09ND6rIzOzu7GfkLqIL9dv7bndb/e21/3hdKxPH9jXKJZH9lUiKRpPY/CyWC1P5GqaR0fz8KWzY2FoWwfePzRn5FI5FI
dCvvcP208ZnE7mewlzuaF0USVOLjNmVIVErCKRrKpkmOPn/eiKD28tbn0+e9SYic3NjIU6PllXKhYHE/KRFJJpcWJSLp/s6GUEC3CBdXFnH7YhSW+3vbFGP/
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
RU5ErkJggg==
""",options:.ignoreUnknownCharacters)!)!
    static let fsu = UIImage(data:Data(base64Encoded:"""
iVBORw0KGgoAAAANSUhEUgAABRQAAADtCAMAAAD5nQmsAAADAFBMVEXw+d/m9tTe8svn8NTe78zj7c/f7cze7svc7Mrf6c3Z2rPaxJPOxI/SvYvJu4LLtoTD
u4WGnFJukkNukz1sk0JrkkBukERskUNskT5qkUJrkD9pkT9pkTxkiDhrcj2ESEBcSDR8Rjx2RjuCPz17QT15QDtsPTE6PCgvOSd7N0AuMh0rMB0pLhwmLhsr
LRsoLR0oLRsoLRldJxs1LBkhJxIpIhIaHgoOFwQICgEABgAAAgAhAAAAAAMAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAD7
aGnFAAABAHRSTlP/////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
//////////////////////////////////////////////////////////////////////////////////////////////////////////////////8AU/cH
JQAADO9JREFUeNrt3WuXmkgCgGEQC0EUSWZ3dnd2MwQUigZvqM2tN///Z7lgdzr2LensdGPE9zkzGZ0vOZae91RRXJQ9AOCewhAAAFEEAKIIAEQRAIgiABBF
ACCKAEAUAYAoAgBRBACiCABEEQCIIgAQRQAgigBAFAGAKAIAUQQAoggARBEAiCIAEEUAIIoAQBQBAEQRAIgiABBFACCKAEAUAYAoAgBRBACiCABEEQCIIgAQ
RQAgigBAFAGAKALARUfRsqzDH9bdSwC45Cge55AoAiCKRzkkigCIIlEEQBSJIgCiSBQBEEWiCIAo/lwUjzHaAIgiUQRAFJ+vIqMN4NKj+OIbALjAKAIAUQQA
ovj86pnjiACIIlEEQBSJIgCiSBQBEMWfiyLnKQIgikQRAFEkigCI4g+jePyO0QZAFAHgrdNCFAFcegfvavL+x+KIIoDziaJFFAHg8UTxfKP48CMRSAB/eaL4
7rMtpZ2Pwyk5AP5yFK0uRJHzFAG8YRT35x1FTt0G8HZRPF5Dn3cU92y5vMZV7f7FrafvgIuN4v3k6uyjuG/hU3SliVfHDTxU8IomAvuHu86dWD4TxVcl8WEU
mSYCL0yxOKZ4QU3cP+wfNQTuatLa36S8+8cgi69cORNF4FfQzsnbRPFHTfwaQJoIXEQUb8PIaL88TdwzUQR+jbU0z33+FZrIIUXgVctNixtCXEoSWT0DP9FE
otjpJj4I4MN54xVnKQJE8dJmifuXorjnzG3gUUw6ce0zX+ZrponflsoPK0gTgc5FkdO3ARBFovjKtfOrMWAgikSRJhJFoINRPH7HFwuAKALAG9WEKALAt5q0
cyNCoggARBEAThBFAHirGVYnLvN79Kn4YgFceBSPH6rAUhrApUfx6ImERBHA2062zjSKe6KIH/lN7WuaoYt+v2/8xnDgtE1sJYpHZ10Cj3+BtagWR0kli8xU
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
TkSuQmCC
""",options:.ignoreUnknownCharacters)!)!
}
