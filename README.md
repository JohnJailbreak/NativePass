# NativePass 0.3

An unofficial, in-progress native iOS adaptation of the offline RBC 27 game. UIKit draws the menus and SpriteKit runs the field. The app bundles the game data it uses. It can run offline.

[Download the latest unsigned IPA](https://github.com/JohnJailbreak/NativePass/releases/latest) · [Build history](https://github.com/JohnJailbreak/NativePass/actions) · [Port status and source map](PORTING.md)

## Playing

1. Open **Play → Exhibition** and pick teams, uniforms and a stadium. For short games, open the wrench and choose one-minute quarters. Use **Play → Practice** for a repeatable passing drill.
2. Pull left and release to throw. Drag down-left to lead an upper receiver. Tap with a second finger while aiming to change pass type. Slide back to the starting point and release to run with the quarterback. Tap the circled running back for a handoff.
3. Drag to steer, flick up or down to juke, and flick toward the goal to dive. On defense, tap a defender to snap, drag to steer, switch players or double-tap to dive. Turn defense off to simulate the opponent.
4. In **Dynasty**, play or simulate weeks, train players, upgrade facilities and recruit. The **QB Career** demo follows a high school senior through Signing Day.

**Extras → Saves & Backups** exports NativePass JSON. Import into an empty slot of the same mode. The website uses a different save format.

## Building from Windows

Commit source changes to GitHub. The [iOS workflow](.github/workflows/ios.yml) uses GitHub-hosted macOS runners for the Swift tests, Xcode build and IPA packaging. A successful main build publishes the unsigned IPA to Releases. Sign it for your iPhone using your usual sideloading method. A local Mac is optional.

The project targets landscape iOS 16 or newer. See [PORTING.md](PORTING.md) for the current limitations and how to test changes.

## Credits

RBC 27 by Owen C (TFM), Kee Whi and the field, scoreboard and community roster contributors. Retro Bowl College by New Star Games and Five Aces Publishing, with original code and design by Simon Read and artwork by @pixelnfl. The game assets, school marks and typeface belong to their respective owners.
