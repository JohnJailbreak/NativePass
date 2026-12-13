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
                SpriteView(scene: scene, preferredFramesPerSecond: 60)
                    .frame(width: geo.size.width, height: geo.size.height)
                    .allowsHitTesting(scene.screen == .playing)
                    .onAppear { scene.fit(geo.size) }
                    .onChange(of: geo.size) { value in scene.fit(value) }
                    .accessibilityLabel("Pull left on the field and lift to throw.")
                if scene.screen == .playing {
                    Button(action: scene.pauseGame) {
                        Image(systemName: "pause.fill")
                            .font(.system(size: 11 * scale, weight: .black))
                            .foregroundColor(.white)
                            .frame(width: 31 * scale, height: 20 * scale)
                            .background(navy)
                            .frame(width: max(44, 42 * scale), height: max(44, 28 * scale))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Pause")
                    .position(x: geo.size.width/2 + 192*scale, y: geo.size.height/2 - 122*scale)
                } else {
                    Color.black.opacity(0.52)
                    if scene.screen == .menu {
                        menu.frame(width: 480, height: 270).scaleEffect(scale)
                    } else {
                        timeout.frame(width: 480, height: 270).scaleEffect(scale)
                    }
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea()
        .onChange(of: life) { phase in
            if phase != .active { scene.pauseGame() }
        }
    }

    private func setting(_ text: String, _ value: String, width: CGFloat,
                         action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Text(text)
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(.white)
                Text(value)
                    .font(.system(size: 12, weight: .black, design: .monospaced))
                    .foregroundColor(gold)
            }
            .frame(width: width, height: 39)
            .background(Color.black.opacity(0.24))
            .overlay(StepFrame().stroke(.white.opacity(0.65), lineWidth: 1.5))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var menu: some View {
        ZStack {
            StepFrame().fill(navy)
            StepFrame().stroke(.white, lineWidth: 2)
            VStack(spacing: 10) {
                Text("NATIVE PASS")
                    .font(.system(size: 24, weight: .black, design: .monospaced))
                    .foregroundColor(gold)
                VStack(spacing: 4) {
                    Text("Pull left to snap. Lift to throw.")
                    Text("Pull farther for depth. Tap a second finger for a bullet.")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                }
                HStack(spacing: 9) {
                    setting("ROUTE  ›", PassingDrill.playNames[scene.concept].uppercased(), width: 124) {
                        scene.concept = (scene.concept + 1) % PassingDrill.playNames.count
                    }
                    setting("QB ARM  ›", "\(scene.strength) / 10", width: 78) {
                        scene.strength = scene.strength % 10 + 1
                    }
                    setting("PASS STYLE  ›", scene.extended ? "EXTENDED" : "ORIGINAL", width: 108) {
                        scene.extended.toggle()
                    }
                }
                Text(scene.extended ? "NORMAL  ›  BULLET  ›  LOB  ›  NORMAL" : "NORMAL  ›  BULLET  ›  NORMAL")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                HStack(spacing: 19) {
                    Button("DRILLS") { scene.start(live: false) }.buttonStyle(ArcadeButton(primary: true))
                    Button("LIVE") { scene.start(live: true) }.buttonStyle(ArcadeButton(primary: false))
                }
                Text("DRILLS  Free practice      LIVE  Coverage + pressure")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
            }
            .foregroundColor(.white)
            .font(.system(size: 12, weight: .bold, design: .monospaced))
        }
        .frame(width: 394, height: 222)
        .overlay(alignment: .top) {
            Text("  PASSING PRACTICE  •  0.2  ")
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundColor(.white)
                .background(navy)
                .offset(y: -6)
        }
    }

    private var timeout: some View {
        ZStack {
            StepFrame().fill(navy)
            StepFrame().stroke(.white, lineWidth: 2)
            VStack(spacing: 12) {
                Text("TIMEOUT")
                    .font(.system(size: 21, weight: .black, design: .monospaced))
                    .foregroundColor(gold)
                Text("Pull down-left to throw toward the top right.")
                Text("Slide back to the start and lift for a QB run.")
                HStack(spacing: 16) {
                    Button("MENU", action: scene.home).buttonStyle(ArcadeButton(primary: false))
                    Button("RESUME", action: scene.resumeGame).buttonStyle(ArcadeButton(primary: true))
                }
            }
            .font(.system(size: 11, weight: .bold, design: .monospaced))
            .foregroundColor(.white)
        }
        .frame(width: 368, height: 160)
    }
}
