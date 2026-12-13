# Native Pass

A native iOS passing drill built with SwiftUI and SpriteKit. The app opens to a Swift adaptation of the startup layout from the supplied RBC 27 launcher. The drill, its artwork and scoring are original examples. The project has no HTML, JavaScript, WebView, server, third-party packages or downloaded assets.

## Play

Tap **Start**. Hold a finger on the field to send two gold receivers downfield. Drag toward where a receiver will be and lift to throw. Avoid the red defenders and release before the pocket timer runs out. A catch earns points for distance. An end zone catch earns 60 points. Each drive lasts five throws. The app saves your best score locally.

## Build on a Mac

1. Open `NativePass.xcodeproj` with Xcode 16 or newer. Choose the **NativePass** scheme and an iPhone simulator running iOS 16 or later.
2. Press **Run**. For an iPhone, select your development team in **Signing & Capabilities** and set a unique bundle identifier.
3. To run the simulation checks separately from the project folder, use the following commands.

```sh
xcrun swiftc Sources/PassingDrill.swift Tests/main.swift -o /tmp/native-pass-tests
/tmp/native-pass-tests
```

## Build from Windows using GitHub Actions

1. Extract the ZIP. Make the contents of the NativePass folder the root of your Git repository. Include the hidden `.github` directory. The repository should show `NativePass.xcodeproj` and `.github` at the same level.
2. Push to the main branch or choose **Actions → Build native iOS demo → Run workflow**. A macOS runner executes the Swift tests and builds the device app.
3. A successful run provides the **NativePass-unsigned** artifact. Unzip it to find `NativePass-unsigned.ipa`. It requires signing for your device before it can be installed. The workflow has read-only repository access and does not publish a release.

## What to edit

| File | Purpose |
| --- | --- |
| Sources/NativePassApp.swift | Startup, pause and score screens |
| Sources/PassingDrill.swift | Routes, coverage, timing, collision checks and scoring |
| Sources/FieldScene.swift | SpriteKit scene, touch input, game clock and high score |
| Sources/FieldArt.swift | Original field, athletes and ball drawn in Swift |
| Tests/main.swift | Standalone Swift simulation tests |
| IPA-inspection.md | Findings on the submitted launcher and the files missing for a full port |

## Scope and verification

This is an independent prototype. It does not implement RBC 27 matches, rosters, stadiums, dynasty, multiplayer or save compatibility. It has its own bundle identifier and uses the default development icon. The project files, workflow structure and test-case calculations were checked before packaging. The preparation environment had no Swift compiler, Xcode or iOS simulator. Compilation and play testing remain unverified.
