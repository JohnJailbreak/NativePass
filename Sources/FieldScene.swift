import SpriteKit
import Combine
import UIKit

private extension Point {
    var cg: CGPoint { CGPoint(x: x, y: y) }
    init(_ location: CGPoint) { self.init(Double(location.x), Double(location.y)) }
}

final class FieldScene: SKScene, ObservableObject {
    enum Screen { case menu, playing, paused, result }
    @Published private(set) var screen = Screen.menu
    private(set) var drill = PassingDrill()
    private(set) var best = UserDefaults.standard.integer(forKey: "bestDrive")
    private var lastTime: TimeInterval?
    private weak var finger: UITouch?
    private var players: [SKSpriteNode] = []
    private var shadows: [SKSpriteNode] = []
    private var frames: [[SKTexture]] = []
    private let ballNode = SKSpriteNode()
    private let groundBall = SKSpriteNode(color: .black.withAlphaComponent(0.26), size: CGSize(width: 9, height: 3))
    private let guide = SKNode()
    private let status = SKLabelNode(fontNamed: "Menlo-Bold")
    private let hint = SKLabelNode(fontNamed: "Menlo-Bold")
    private let clockBar = SKSpriteNode(color: FieldArt.gold, size: CGSize(width: 480, height: 2))

    override init(size: CGSize) {
        super.init(size: size)
        backgroundColor = FieldArt.ink
        scaleMode = .aspectFit
        isUserInteractionEnabled = true
    }
    required init?(coder aDecoder: NSCoder) { fatalError("Use init(size:)") }

    override func didMove(to view: SKView) {
        guard players.isEmpty else { return }
        view.isMultipleTouchEnabled = false
        let field = SKSpriteNode(texture: FieldArt.field())
        field.position = CGPoint(x: 240, y: 135)
        addChild(field)
        let zone = SKLabelNode(fontNamed: "Menlo-Bold")
        zone.fontColor = FieldArt.gold
        zone.fontSize = 20
        zone.verticalAlignmentMode = .center
        zone.text = "END ZONE"
        zone.position = CGPoint(x: 439, y: 135)
        zone.zRotation = .pi / 2
        zone.zPosition = 1
        addChild(zone)
        for side in [true, false] {
            frames.append((0...2).map { FieldArt.athlete(home: side, stride: $0) })
        }
        for i in 0..<6 {
            let shade = SKSpriteNode(color: UIColor.black.withAlphaComponent(0.22),
                                     size: CGSize(width: 15, height: 4))
            shade.zPosition = 2
            addChild(shade)
            shadows.append(shade)
            let athlete = SKSpriteNode(texture: frames[i < 3 ? 0 : 1][0])
            athlete.setScale(1.35)
            if i >= 3 { athlete.xScale *= -1 }
            athlete.zPosition = 4
            addChild(athlete)
            players.append(athlete)
        }
        groundBall.zPosition = 3
        addChild(groundBall)
        ballNode.texture = FieldArt.football()
        ballNode.size = CGSize(width: 11, height: 7)
        ballNode.zPosition = 6
        addChild(ballNode)
        guide.zPosition = 5
        addChild(guide)
        for _ in 0..<12 {
            let dot = SKSpriteNode(color: FieldArt.paper, size: CGSize(width: 2, height: 2))
            guide.addChild(dot)
        }
        let ring = SKShapeNode(circleOfRadius: 12)
        ring.lineWidth = 2
        ring.strokeColor = FieldArt.gold
        guide.addChild(ring)
        for label in [status, hint] {
            label.fontSize = 10
            label.fontColor = FieldArt.paper
            label.verticalAlignmentMode = .center
            label.zPosition = 7
            addChild(label)
        }
        status.position = CGPoint(x: 218, y: 257)
        hint.position = CGPoint(x: 240, y: 13)
        clockBar.anchorPoint = .zero
        clockBar.position = CGPoint(x: 0, y: 244)
        clockBar.zPosition = 8
        addChild(clockBar)
        drawPlay()
    }

    func newDrive() {
        drill = PassingDrill()
        beginSnap()
    }

    func nextSnap() {
        drill.nextPlay()
        beginSnap()
    }

    private func beginSnap() {
        finger = nil
        lastTime = nil
        screen = .playing
        drawPlay()
    }

    func pauseGame() {
        guard screen == .playing else { return }
        finger = nil
        if drill.phase == .aiming { drill.resetSnap() }
        screen = .paused
    }

    func resumeGame() { beginSnap() }

    func home() {
        finger = nil
        screen = .menu
    }

    override func update(_ currentTime: TimeInterval) {
        guard screen == .playing else { return }
        let delta = max(0, min(currentTime - (lastTime ?? currentTime), 0.1))
        lastTime = currentTime
        guard drill.phase == .inFlight || drill.phase == .aiming else { return }
        drill.advance(delta)
        drawPlay()
        if drill.phase == .dead {
            finger = nil
            if drill.points > best {
                best = drill.points
                UserDefaults.standard.set(best, forKey: "bestDrive")
            }
            screen = .result
        }
    }

    private func drawPlay() {
        guard players.count == 6 else { return }
        let locations = [PassingDrill.passer] + drill.receivers(at: drill.clock) + drill.defenders(at: drill.clock)
        let animated = drill.phase == .aiming || drill.phase == .inFlight
        for i in locations.indices {
            var pos = locations[i].cg
            pos.x.round()
            pos.y.round()
            players[i].position = pos
            shadows[i].position = CGPoint(x: pos.x + 2, y: pos.y - 11)
            let stride = animated && i > 0 ? 1 + (Int(drill.clock * 9) + i) % 2 : 0
            players[i].texture = frames[i < 3 ? 0 : 1][stride]
        }
        let point = drill.ball.cg
        ballNode.position = CGPoint(x: point.x + (drill.phase == .inFlight ? 0 : 5),
                                    y: point.y + CGFloat(drill.height))
        ballNode.zRotation = drill.phase == .inFlight ? CGFloat(drill.fraction * 12) : 0.4
        groundBall.position = CGPoint(x: point.x, y: point.y - 9)
        guide.isHidden = drill.phase != .aiming
        if !guide.isHidden {
            for (i, dot) in guide.children.enumerated() {
                let t = Double(i + 1) / Double(guide.children.count)
                dot.position = PassingDrill.passer.towards(drill.target, fraction: t).cg
            }
        }
        clockBar.xScale = CGFloat(max(0, 1 - drill.clock / PassingDrill.pocket))
        clockBar.color = clockBar.xScale < 0.25 ? .systemRed : FieldArt.gold
        status.text = "PASS  \(drill.attempt)/5      CATCHES  \(drill.completions)      PTS  \(drill.points)      BEST  \(best)"
        switch drill.phase {
        case .ready: hint.text = "HOLD THE FIELD TO START  •  DRAG TO AIM  •  LIFT TO PASS"
        case .aiming: hint.text = "LEAD A GOLD RECEIVER  •  RELEASE BEFORE THE BAR RUNS OUT"
        case .inFlight: hint.text = "PASS IN FLIGHT"
        case .dead: hint.text = drill.outcome?.rawValue.uppercased()
        }
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard screen == .playing, drill.phase == .ready, let t = touches.first else { return }
        let loc = t.location(in: self)
        guard loc.y > 28 && loc.y < 242 else { return }
        finger = t
        drill.aim(at: Point(loc))
        drawPlay()
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let t = finger, touches.contains(t) else { return }
        drill.aim(at: Point(t.location(in: self)))
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let t = finger, touches.contains(t) else { return }
        drill.release(at: Point(t.location(in: self)))
        finger = nil
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard finger != nil else { return }
        finger = nil
        drill.resetSnap()
        drawPlay()
    }
}
