import Combine
import SpriteKit
import UIKit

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
    private var mirroredKits = false
    private var defending = false
    private var steerEnabled = true
    private var cpuTicks = 0
    private var yardLine = 2000.0
    private var stripes = [SKSpriteNode]()
    private var runnerStart = Point.zero
    private var runnerTime = 0.0
    private var frames = [PassingDrill]()
    private var replayTime = 0.0
    private let midfield = SKSpriteNode()
    private let signs = [SKLabelNode(), SKLabelNode()]
    private let targets = (0..<4).map { _ in SKLabelNode(fontNamed:"PixelOperator8-Bold") }
    private var names = [String]()
    private let rings = (0..<6).map { _ in SKShapeNode(circleOfRadius:18) }
    private let shade = SKSpriteNode(color:.black,size:CGSize(width:2600,height:540))
    private var weather: SKEmitterNode?
    private var finalFrame: PassingDrill?
    var result: PassingDrill { finalFrame ?? model }

    func stadium(_ team: School, _ logo: UIImage?, weather condition: Int) {
        midfield.isHidden = logo == nil
        midfield.texture = logo.map { SKTexture(image:$0) }
        midfield.texture?.filteringMode = .nearest
        midfield.size = CGSize(width:106,height:106)
        for sign in signs { sign.text = team.name.uppercased(); sign.fontColor = FieldArt.color(team.trim) }
        shade.alpha = condition == 3 ? 0.30 : (condition == 1 ? 0.16 : 0)
        weather?.removeFromParent()
        weather = nil
        if condition == 1 || condition == 2 {
            let rain = condition == 1
            let e = SKEmitterNode()
            e.particleBirthRate = rain ? 320:80
            e.particleLifetime = rain ? 0.65:4
            e.particleSpeed = rain ? 530:80
            e.emissionAngle = -.pi/2 - 0.16
            e.particleColor = .white
            e.particleAlpha = rain ? 0.4:0.75
            e.particleSize = CGSize(width:rain ? 0.7:1.5,height:rain ? 7:1.5)
            e.position = CGPoint(x:size.width/2,y:275)
            e.particlePositionRange = CGVector(dx:900,dy:18)
            e.zPosition = 31; addChild(e); weather = e
        }
    }

    func play(_ play: PassingDrill, side: Int, defense: Bool, line: Int, labels: [String], steer: Bool) {
        model = play
        contest = true
        live = true
        mirroredKits = side == 1
        defending = defense
        steerEnabled = steer
        yardLine = Double(300+line*20)
        concept = play.concept
        names = labels
        cpuTicks = Int.random(in:75...140)
        screen = .playing
        begin()
    }
    private func begin() {
        frames = []
        finalFrame = nil
        replaying = false
        mainTouch = nil; modeTouch = nil; steerOrigin = nil
        lastTime = nil; idle = 0; elapsed = 0
        preSnap = model.phase == .ready
        endPlay = false
        drawRoutes(); pan(reset:true,delta:0); render()
    }
    func switchPlayer() { model.switchPlayer() }
    func tackle() { model.tackle() }
    func replay() {
        guard endPlay && !frames.isEmpty else { return }
        replayTime = 0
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
        size = CGSize(width: max(480, 270 * available.width / available.height), height: 270)
        placeHUD()
        pan(reset: true, delta: 0)
    }

    override func didMove(to view: SKView) {
        view.isMultipleTouchEnabled = true
        guard players.isEmpty else { return }
        addChild(turf)
        func layer(_ texture: SKTexture, _ y: CGFloat) {
            let sprite = SKSpriteNode(texture: texture)
            sprite.anchorPoint = .zero
            sprite.setScale(2)
            sprite.position.y = y
            turf.addChild(sprite)
        }
        layer(art.grass, 0)
        layer(art.crowd, 474)
        midfield.zPosition = 0.5; midfield.position = CGPoint(x:1300,y:240)
        turf.addChild(midfield)
        for (i,n) in signs.enumerated() {
            n.position = CGPoint(x:i==0 ? 200:2400,y:240)
            n.fontName = "PixelOperator8-Bold"
            n.fontSize = 16; n.verticalAlignmentMode = .center
            n.zRotation = i==0 ? -.pi/2:.pi/2
            n.zPosition = 0.6; turf.addChild(n)
        }
        shade.position = CGPoint(x:1300,y:270)
        shade.zPosition = 1.1
        turf.addChild(shade)
        for n in rings {
            n.lineWidth = 3; n.strokeColor = .cyan
            n.zPosition = 2.8; turf.addChild(n)
        }
        for n in targets {
            n.fontSize = 13; n.zPosition = 13; n.fontColor = .white
            n.horizontalAlignmentMode = .right
            let background = SKSpriteNode(color: .black.withAlphaComponent(0.74),size:CGSize(width:43,height:17))
            background.position = CGPoint(x:-18,y:5)
            background.zPosition = -0.5
            n.addChild(background)
            turf.addChild(n)
        }
        for (x, color) in [(1800, 0x1579eb), (2000, 0xffcb1b)] {
            let stripe = SKSpriteNode(color: FieldArt.color(color), size: CGSize(width: 3, height: 336))
            stripe.position = CGPoint(x: CGFloat(x), y: 240)
            stripe.zPosition = 1
            stripe.alpha = 0.8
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
            node.texture = pose.texture
            node.size = pose.texture.size()
            node.anchorPoint = pose.pivot
        }
        node.xScale = facing < 0 ? -2 : 2
        node.yScale = 2
    }

    func start(live: Bool) {
        contest = false
        defending = false
        mirroredKits = false
        shade.alpha = 0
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
        if model.phase == .aiming || model.phase == .ready { model.cancelGesture() }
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
        for (i,route) in model.routes.enumerated() {
            let points = route.points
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
                line.strokeColor = back ? .black : (i == 4 ? FieldArt.color(0x83baff) : FieldArt.color(0x64e163))
                line.alpha = back ? 0.6 : 0.98
                line.lineJoin = .round
                line.lineCap = .round
                line.lineWidth = back ? 7 : 4.5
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
        let ideal = aiming ? aimZoom : 1.2
        if reset { zoom = 2 }
        else { zoom += (ideal - zoom) * (1 - pow(0.98, delta * 60)) }
        let w = Double(size.width) * zoom, h = 270 * zoom
        let requested = Point(ball.x - w * (aiming ? 0.4 : 0.5), (aiming ? 260 : ball.y) - h / 2)
        let gain = reset ? 1 : 1 - pow(0.97, delta * 60)
        let p = cameraOrigin + (requested - cameraOrigin) * gain
        cameraOrigin = Point(max(0, min(2600 - w, p.x)), max(0, min(540 - h, p.y)))
        turf.setScale(CGFloat(1 / zoom))
        turf.position = (cameraOrigin * (-1 / zoom)).cg
    }

    override func update(_ currentTime: TimeInterval) {
        guard screen == .playing else { return }
        let dt = max(0, min(currentTime - (lastTime ?? currentTime), 0.12))
        lastTime = currentTime
        if replaying {
            replayTime += dt * 13
            let i = Int(replayTime)
            if i >= frames.count { stopReplay(); return }
            model = frames[i]
            pan(reset:i==0,delta:dt); render()
            return
        }
        if model.phase == .dead { idle += dt; return }
        if model.phase == .ready { return }
        if contest && preSnap { preSnap = false }
        if defending && model.phase == .aiming && model.ticks >= cpuTicks { model.throwCPU() }
        model.advance(dt * timeScale)
        if contest {
            if (frames.last?.ticks ?? -3) + 3 <= model.ticks { frames.append(model) }
            if elapsed != model.ticks/60 { elapsed = model.ticks/60 }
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
        pan(reset: false, delta: dt)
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

    private func render() {
        guard players.count == 22 else { return }
        let ready = model.phase == .ready, air = model.phase == .inFlight
        let aiming = model.phase == .aiming, dead = model.phase == .dead
        let t = model.ticks
        routes.isHidden = !ready || defending
        for n in [topLabel,bottomLabel] { n.isHidden = contest }
        for panel in [topPanel,bottomPanel] { panel.isHidden = contest }
        for i in stripes.indices {
            stripes[i].position.x = i == 0 ? model.scrimmage : yardLine
            stripes[i].isHidden = model.returning || (i == 1 && yardLine >= 2300)
        }
        for n in rings { n.isHidden = true }
        for i in targets.indices {
            targets[i].isHidden = !ready || defending || !contest || !names.indices.contains(i) || names[i].isEmpty
            targets[i].text = names.indices.contains(i) ? names[i] : ""
            targets[i].position = (model.receivers[i].pos + Point(-15,13)).cg
        }
        for i in [19,20,21] { players[i].isHidden = true; shadows[i].isHidden = true }
        if defending {
            for i in model.coverage.indices where ready || model.defender == i {
                rings[i].isHidden = false; rings[i].position = model.coverage[i].pos.cg
                rings[i].strokeColor = ready ? .cyan : gold
            }
        } else if ready && contest {
            rings[0].isHidden = false; rings[0].position = model.receivers[4].pos.cg
        }
        let qb = model.qb.pos
        if model.carrier == -1 {
            showPlayer(0, qb, "run_ball", frame: t / 6, facing: model.qb.facing)
        } else if ready {
            showPlayer(0, qb, "stand_ball")
        } else if aiming {
            let long = (model.pull?.vector.length ?? 0) > 85
            showPlayer(0, qb, long && t > 30 ? "qb_aim" : "qb_walk", frame: long && t > 30 ? 0 : t / 10)
        } else {
            showPlayer(0, qb, t - model.releasedAt < 13 ? "qb_throw" : "stand")
        }
        for (i, r) in model.receivers.enumerated() {
            let key = model.carrier == i ? "run_ball" : (ready || r.velocity.length < 0.13 ? "stand" : "run")
            showPlayer(i==4 ? 19 : i+1, r.pos, key, frame: Int(r.stride / 9), facing: r.facing)
        }
        for i in 5...8 {
            players[i].isHidden = true
            shadows[i].isHidden = true
        }
        for (i, db) in model.coverage.enumerated() {
            let look = ready ? "stand" : (aiming && i < 2 ? "jockey" : "run")
            showPlayer(i>=4 ? i+16 : 5+i, db.pos, look, frame: Int(db.stride / 10), facing: ready || aiming ? -1 : db.facing, away: true)
        }
        for i in 0..<5 {
            let side = Double(i - 2)
            let y = 240 + 21 * side
            let drift = ready ? 0 : min(Double(t) * 0.26, 26) + 4 * sin(Double(t)/11 + side)
            let x = model.scrimmage - 11 - drift
            let frame = (t / 11 + i) % 2
            showPlayer(9 + i, Point(x, y), ready ? "stand" : "wrestle", frame: frame)
            if live {
                let rush = (i == 0 || i == 4) ? max(0, Double(t - model.pressure + 110)) / 110 : 0
                let pressure = aiming ? min(1, rush) : 0
                let start = Point(x + (ready ? 31 : 19), y)
                let defender = start + (qb - start) * pressure
                showPlayer(14 + i, defender, ready ? "stand" : (pressure > 0 ? "run" : "wrestle"),
                           frame: frame, facing: -1, away: true)
            } else {
                players[14 + i].isHidden = true
                shadows[14 + i].isHidden = true
            }
        }
        if model.returning {
            for i in 9...18 { players[i].isHidden = true; shadows[i].isHidden = true }
        }
        if model.diving, let i = model.carrier { players[i == 4 ? 19:i+1].zRotation = -1.3 }
        star.position = (model.ballSpot + Point(0, 41)).cg
        star.isHidden = air || dead || defending
        for i in dots.indices {
            let visible = aiming && i < model.dots.count
            dots[i].isHidden = !visible
            dotShadows[i].isHidden = !visible
            if visible {
                let f = model.dots[i]
                dotShadows[i].position = (qb + f.ground).cg
                dots[i].position = (qb + f.ground + Point(0, f.height)).cg
            }
        }
        marker.isHidden = !air
        marker.position = (model.landing - Point(16, 0)).cg
        let showBall = model.flight != nil && model.carrier == nil
        football.isHidden = !showBall
        ballShadow.isHidden = !showBall
        if showBall, let f = model.flight {
            setPose(football, art.pose("ball1", frame: f.tick / 3))
            football.position = (f.ground + Point(0, max(0, f.height))).cg
            ballShadow.position = f.ground.cg
            football.zRotation = CGFloat(atan2(f.heading.y * f.speed + f.vertical, f.heading.x * f.speed))
        }
        if contest {
            topPanel.isHidden = !aiming || defending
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
            if replaying || (contest && model.phase == .dead) { return }
            if defending {
                if mainTouch != nil { model.switchPlayer(); continue }
                let spot = Point(touch.location(in:self))
                if model.phase == .ready {
                    let field = Point(touch.location(in:turf))
                    let positions = model.coverage
                    let i = positions.indices.min { (positions[$0].pos-field).length < (positions[$1].pos-field).length } ?? 0
                    model.select(i)
                    model.snapCPU(run:Int.random(in:0..<100)<28)
                } else if touch.tapCount >= 2 { model.tackle() }
                mainTouch = touch; steerOrigin = spot
                continue
            }
            if model.phase == .dead {
                guard idle > 0.18 else { continue }
                reset()
            }
            if mainTouch == nil {
                let spot = Point(touch.location(in: self))
                if contest && model.phase == .ready && (Point(touch.location(in:turf)) - model.receivers[4].pos).length < 34 {
                    model.giveBall()
                }
                if model.phase == .running {
                    runnerStart = spot; runnerTime = touch.timestamp
                    if touch.tapCount >= 2 { model.moveRunner(Point(1,0)) }
                    mainTouch = touch
                    steerOrigin = spot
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
        let point = Point(touch.location(in: self))
        if let origin = steerOrigin {
            let offset = point - origin
            if defending { model.control(offset) } else if steerEnabled || !contest { model.steer(offset) }
            if offset.length > 36 { steerOrigin = point - offset.unit * 36 }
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
            if defending { model.control(.zero) }
            else if steerOrigin == nil { model.lift(Point(touch.location(in: self))) }
            else if contest && touch.timestamp-runnerTime < 0.21 {
                let flick = Point(touch.location(in:self))-runnerStart
                if flick.length > 13 { model.moveRunner(flick) }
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
        model.cancelGesture()
        render()
    }
}
