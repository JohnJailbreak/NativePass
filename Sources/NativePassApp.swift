import SwiftUI
import SpriteKit

@main
struct NativePassApp: App {
    var body: some Scene {
        WindowGroup {
            PlayView()
                .statusBarHidden(true)
        }
    }
}

// Native adaptation of the uploaded launcher's 480 × 270 canvas, stepped
// white outline, navy fill, gold accent and down-left press effect.
private let navy = Color(red: 5.0/255, green: 50.0/255, blue: 110.0/255)
private let gold = Color(red: 1.0, green: 0.81, blue: 0.33)

private struct StepFrame: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height
        var p = Path()
        p.addLines([CGPoint(x:4,y:0), CGPoint(x:w-4,y:0), CGPoint(x:w-4,y:2),
                    CGPoint(x:w-2,y:2), CGPoint(x:w-2,y:4), CGPoint(x:w,y:4),
                    CGPoint(x:w,y:h-4), CGPoint(x:w-2,y:h-4), CGPoint(x:w-2,y:h-2),
                    CGPoint(x:w-4,y:h-2), CGPoint(x:w-4,y:h), CGPoint(x:4,y:h),
                    CGPoint(x:4,y:h-2), CGPoint(x:2,y:h-2), CGPoint(x:2,y:h-4),
                    CGPoint(x:0,y:h-4), CGPoint(x:0,y:4), CGPoint(x:2,y:4),
                    CGPoint(x:2,y:2), CGPoint(x:4,y:2)])
        p.closeSubpath()
        return p
    }
}

private struct ArcadeButton: ButtonStyle {
    var primary: Bool
    func makeBody(configuration: Configuration) -> some View {
        let down = configuration.isPressed
        return ZStack {
            StepFrame().fill(Color.black.opacity(0.48)).offset(x: -2, y: 3)
            StepFrame().fill(primary ? gold : navy)
                .overlay(StepFrame().stroke(.white, lineWidth: 2))
                .overlay(configuration.label.font(.system(size: 12, weight: .black, design: .monospaced))
                            .foregroundColor(primary ? navy : .white))
                .offset(x: down ? -2 : 0, y: down ? 3 : 0)
        }
        .frame(width: 132, height: 34)
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }
}

private struct PlayView: View {
    @StateObject private var scene = FieldScene(size: CGSize(width: 480, height: 270))
    @Environment(\.scenePhase) private var life

    var body: some View {
        GeometryReader { geo in
            let scale = min(geo.size.width / 480, geo.size.height / 270)
            ZStack {
                Color(FieldArt.ink).ignoresSafeArea()
                SpriteView(scene: scene, preferredFramesPerSecond: 60)
                    .frame(width: 480 * scale, height: 270 * scale)
                    .allowsHitTesting(scene.screen == .playing)
                    .accessibilityLabel("Passing drill. Hold on the field, drag to aim, then lift to pass.")
                if scene.screen == .playing {
                    Button(action: scene.pauseGame) {
                        Image(systemName: "pause.fill")
                            .font(.system(size: 11 * scale, weight: .black))
                            .foregroundColor(.white)
                            .frame(width: max(44, 39 * scale), height: max(44, 27 * scale))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Pause")
                    .position(x: geo.size.width/2 + 214*scale, y: geo.size.height/2 - 122*scale)
                } else {
                    panel.frame(width: 480, height: 270).scaleEffect(scale)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .onChange(of: life) { phase in
            if phase != .active { scene.pauseGame() }
        }
    }

    private var heading: String {
        switch scene.screen {
        case .paused: return "TIMEOUT"
        case .result: return scene.drill.outcome?.rawValue.uppercased() ?? "PLAY OVER"
        default: return "PASSING DRILL"
        }
    }

    private var panel: some View {
        let game = scene.drill
        let menu = scene.screen == .menu
        let end = scene.screen == .result && game.finalPlay
        return ZStack {
            if menu { navy } else { Color.black.opacity(0.54) }
            VStack(spacing: 15) {
                ZStack {
                    StepFrame().fill(navy)
                    StepFrame().stroke(.white, lineWidth: 2)
                    VStack(spacing: 8) {
                        Text(heading)
                            .font(.system(size: 26, weight: .black, design: .monospaced))
                            .foregroundColor(gold)
                        if menu {
                            Text("Hold on the field to start a play.")
                            Text("Drag ahead of a gold jersey and lift to throw.")
                            Text("5 PASSES    •    60 PTS PER TD    •    BEST  \(scene.best)")
                                .foregroundColor(gold)
                        } else if scene.screen == .paused {
                            Text("PASS  \(game.attempt) / 5     •     \(game.points) PTS")
                            Text("Aim ahead of your receiver. Avoid red jerseys.")
                        } else {
                            Text("+\(game.gained) PTS     •     \(game.completions) / \(game.attempt) CAUGHT")
                            Text("\(end ? "FINAL" : "SCORE")  \(game.points)     •     BEST  \(scene.best)")
                                .foregroundColor(gold)
                        }
                    }
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundColor(.white)
                    .padding(.horizontal, 8)
                }
                .frame(width: 362, height: 132)
                .overlay(alignment: .top) {
                    Text(menu ? "NATIVE PASS" : (end ? "DRIVE COMPLETE" : "PASS  \(game.attempt) / 5"))
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundColor(.white)
                        .padding(.horizontal, 9)
                        .background(navy)
                        .offset(y: -7)
                }
                HStack(spacing: 16) {
                    if !menu {
                        Button("MENU", action: scene.home).buttonStyle(ArcadeButton(primary: false))
                    }
                    if scene.screen == .paused {
                        Button("RESUME", action: scene.resumeGame).buttonStyle(ArcadeButton(primary: true))
                    } else if menu || end {
                        Button(menu ? "START" : "PLAY AGAIN", action: scene.newDrive)
                            .buttonStyle(ArcadeButton(primary: true))
                    } else {
                        Button("NEXT PASS", action: scene.nextSnap).buttonStyle(ArcadeButton(primary: true))
                    }
                }
            }
        }
    }
}
