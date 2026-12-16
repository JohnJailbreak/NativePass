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

// Textures share the 1300 x 237 field coordinate system. The separate
// wordmark sheet has one 16-pixel row per school, indexed by campus ID.
private enum VenueArt {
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
iVBORw0KGgoAAAANSUhEUgAAAJwAAAigCAMAAAD9MbvOAAABU1BMVEX////1/vX/9PT+8/Pv8/no/ujj/uPb/tvY/tjV/tXW8964/ri1/rW0/rSD/oP/7+/8
1lT80Rb80gT8zgT/2AD/yC78xiT8xgT8tiz8tSX8thz8thT67u7y8v737Ozv5uzu7vvr7/jp6f7f7eLk5/ji5vnr5evh5fXv2Nja2v3Z2f3Z2fXX2vjk0qzO
0fnNzc3cxpzMwpT0wgTlvIbxuSngs2TMtoT7thzqqgDJycnEtoTEtoHCx8nAwMBjwTAAsj61o2q3mFDMlgTsdiTyZRz8XgT8RhTkRgShoeicpqy0omyqk2Ci
klu0ggSid1KUlpSPkeOBgfuEioyAgIB9ft8AlP/6RA7bJTLREkHMFizEAjRPLB1EF30MJPIpH9UPJE8UKkwMJkQMHkQoKCgMGzoAJv8AHl0EIlwELlQEJlQJ
JVIGI0MGCAj/AAD6AAC0AAAAAADSNmYTAAAAcXRSTlP/////////////////////////////////////////////////////////////////////////////
/////////////////////////////////////////////////////////////////////////wROL+gAAH1wSURBVHja7b3r3xzHdedXtI9iezeJbAEiqfWK
D+0s5SQbLWiaAg2QjEhBpgIapBJhQdPWKgsZWkWisOb8/29OMNNdVefyO1XVM90zQ4vND/F0V9flW+dWNX2r9Gbe+MVW9+rum2/KLGqv5OO6hVWI8yqra7sm
J9Cy3lVwJoeHi6vowKEGEws5QAoI92YAJ/K+uQjuzQiOK5zbnQ5LksjBWr2lvfznzVoFa36fm03u+WQbztSyNpzY93AvthPh3sRwvrlBOJ16EpyU0NFwskqZ
+uYEJ0yRjW9sDvemNgQdriI4TRfB8fZwSK26ogbcm+vBidyrwPGpcEd562lwZwklfTheAqeLsQ31MAi/eSm4cISY/+0P/Ep3fuBnNCkJh3I8+oYDf3fKpA2r
B8e2sjd5DA5OmfiKtxdwadp42puTy5b3WZyvJXItqe7VMivAGYwGnPqbNJCCS2vBpWG4ZOHmfc6nt4GbG8n/5hMitTSYxKn8r4E1/TwLnJaWLC3VnERPVoMT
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
""",options:.ignoreUnknownCharacters)!)!
    static let touchlines = UIImage(data:Data(base64Encoded:"""
iVBORw0KGgoAAAANSUhEUgAABRQAAADtCAMAAAD5nQmsAAABy1BMVEX//v7q8Nfl8N/Z5MnV6orZ2+LX0ODRz9/XzszOzt3NzdbKzdvIydnBzN7Bx8m7yLTA
vaivtK/KpnirmYGtln2pln2oln6nln+nln2nlX+nlXugqsGdpb2hpKybo7ulln2QlpF0nSBulEVrkEVrkB3Fg1SzhmedhXOegWR3g59zfZx5glloikNmiz5l
ikNmji5liENkiEBkiDtkhkNiiUFihzxihkJihkBhhTxhfkxigxpfgERefkRee0lWeTwSfq/GYTiJV0Byc1ZgZm5kXUR+QUBZc0lYc0hYcktYc0RYdxhXdUlX
c0NXckpXckhXckZXcUlWdEdWckVWcUdWcEZVcktVcEZUckdUcUhRcEdTckVUcj9Ra0dOazhPaUFOYVdHYjpEYitNWHlEUDtBTzI8XXAxT1M/SXM6RGZATi89
RkY6P2s5RGwZQmzGOUO+K0FmM0B0KUBmKD9lLUVdNEFgLENYJjtZETc1PmY0Plc1OV4tM1gpMVctLUMpLEsrK08vJT0yEiYmLEsmNRkmK0kmK0QmKUgoKEom
KE0mKEomJ0ogLlUlKUwlKEcjKEogLzAlJ0MhJ0scIzwgIk0ZFSoLDitIABwAACYAAABW4vJGAAAAmXRSTlP/////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
///////////////////////////////////////////////eXJ+WAABurElEQVR42u2di0MSWfvHdU2QAXHF2yoXswyRtV7tjpsmKRcTgUDAUDGpLcoQLUVE
87KFWV5SBPG/3d/znDMgKFbv/tb2lT3f3cY5c86c28z5zPPM5VC0vfw/phWyfLf2bmVlZSm1AcE/eMH6yh9f3fePlePhRRVocflfoj/+gpY3/sBOXVnZWKF9
vby8QTeR5R+whCOxAisrp4kW/PVafa3a73L2X1n5dnu+3ROnn19wFq3wi3T1T2vWX+7U3Jpiz23Q7oPl/yen8yAcpv/VqP2fU9H2CX348CE7uH4s/FXtwhn+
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
""",options:.ignoreUnknownCharacters)!)!
    static let fsu = UIImage(data:Data(base64Encoded:"""
iVBORw0KGgoAAAANSUhEUgAABRQAAADtCAMAAAD5nQmsAAAAulBMVEXw+d/m9tTe8svn8NTe78zj7c/f7cze7svc7Mrf6c3Z2rPaxJPOxI/SvYvJu4LLtoTD
u4WGnFJukkNukz1sk0JrkkBukERskUNskT5qkUJrkD9pkT9pkTxkiDhrcj2ESEBcSDR8Rjx2RjuCPz17QT15QDtsPTE6PCgvOSd7N0AuMh0rMB0pLhwmLhsr
LRsoLR0oLRsoLRldJxs1LBkhJxIpIhIaHgoOFwQICgEABgAAAgAhAAAAAAMAAADCVZgjAAAAPnRSTlP/////////////////////////////////////////
/////////////////////////////////////////5f5nrsAAAzvSURBVHja7d1rl5pIAoBhEAtBFElmd3Z3djMEFIoGb6jNrTf//2e5YHc69i3p7HRjxPc5
MxmdLzmWnvdUUVyUPQDgnsIQAABRBACiCABEEQCIIgAQRQAgigBAFAGAKAIAUQQAoggARBEAiCIAEEUAIIoAQBQBgCgCAFEEAKIIAEQRAIgiABBFACCKAEAU
AQBEEQCIIgAQRQAgigBAFAGAKAIAUQQAoggARBEAiCIAEEUAIIoAQBQBgCgCwEVH0bKswx/W3UsAuOQoHueQKAIgikc5JIoAiCJRBEAUiSIAokgUARBFogiA
KP5cFI8x2gCIIlEEQBSfryKjDeDSo/jiGwC4wCgCAFEEAKL4/OqZ44gAiCJRBEAUiSIAokgUARDFn4si5ykCIIpEEQBRJIoAiOIPo3j8jtEGQBQB4K3TQhQB
XHoH72ry/sfiiCKA84miRRQB4PFE8Xyj+PAjEUgAf3mi+O6zLaWdj8MpOQD+chStLkSR8xQBvGEU9+cdRU7dBvB2UTxeQ593FPdsubzGVe3+xa2n74CLjeL9
5Orso7hv4VN0pYlXxw08VPCKJgL7h7vOnVg+E8VXJfFhFJkmAi9MsTimeEFN3D/sHzUE7mrS2t+kvPvHIIuvXDkTReBX0M7J20TxR038GkCaCFxEFG/DyGi/
PE3cM1EEfo21NM99/hWayCFF4FXLTYsbQlxKElk9Az/RRKLY6SY+CODDeeMVZykCRPHSZon7l6K458xt4FFMOnHtM1/ma6aJ35bKDytIE4HORZHTtwEQRaL4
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
""",options:.ignoreUnknownCharacters)!)!
}
