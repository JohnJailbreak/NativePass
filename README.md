# NativePass 0.12.1

An unofficial, in-progress native iOS adaptation of the offline RBC 27 game. UIKit draws the menus and SpriteKit runs the field. The app bundles the game data it uses. It can run offline.

[Download the latest unsigned IPA](https://github.com/JohnJailbreak/NativePass/releases/latest) · [Build history](https://github.com/JohnJailbreak/NativePass/actions) · [Port status and source map](PORTING.md)

## Playing

The app includes 427 home fields across FBS, FCS and Division II, plus neutral venues, rivalry fields and rain and snow overlays. Stadium art loads from the app, so switching schools does not need an internet connection. Most high schools still share a field design. An afternoon kickoff starts in daylight and moves toward sunset during the game. An evening kickoff starts at dusk and reaches full night by halftime.

1. Open **Play → Exhibition** and pick teams, uniforms and a stadium. Tap **Stadium** to search schools or neutral sites. **Home team** restores the stadium of player two. The exhibition wrench sets weather, drive direction, kickoff returns, quarter length and time of day. The main menu wrench still has the full settings list. Use **Play → Practice** for a repeatable passing drill.
2. Tap **Kick Off** to simulate the opposing return or **Receive** to field a kick. With kick returns enabled, the returner tracks the ball automatically. After the catch, let the runner advance automatically or flick up or down to cut. Flick horizontally while still in your own end zone to take a touchback at the 25. The other team receives after halftime. Open **Roster** and tap the **KR** tag at the top left of an eligible RB, WR, DB or safety profile to handle both kickoffs and punts. This enables kick returns. Tap again to restore automatic selection. Dynasty saves the choice with the player. Exhibition uses the current roster only.
3. Pull back against the direction of play and release to throw. When attacking left, drag down and right to lead an upper receiver. When attacking right, drag down and left. Tap with a second finger while aiming to change pass type. Slide back to the starting point and release to run with the quarterback. Tap the circled running back for a handoff.
4. Runners advance automatically. Flick up or down to juke, back to stutter or toward the goal to dive. A forward flick into a single defender can start a truck. Direction follows the drive, so a left swipe dives when attacking left and slows you down when attacking right. With **Drag to run** on, keep a flick under 160 ms. Hold and drag to steer. On defense, choose **Call** and an optional disguise, tap a blue ring to snap, then drag to run. A released swipe keeps steering for about 0.62 seconds. Aim toward a ball carrier less than 9.25 yards away to track him for about 0.78 seconds. Tap **Switch** with another finger to cycle defenders. Double-tap to jump at a pass or dive at the ball carrier. Missed dives leave the defender on the ground. Tap a replay to skip it.
5. On fourth down, stay on offense or take the offered kick. For a **field goal or PAT**, tap to lock power in the green, then tap to aim between the uprights. Red power skips manual aim. For a **punt**, select one of the three circled players, tap for direction, then tap for power. Drag to pursue the returner. When fielding a punt, use the same cuts, stutter, dive and optional **Drag to run** as on a kickoff return.
6. In **Dynasty**, play or simulate weeks, train players, upgrade facilities and recruit. The **QB Career** demo follows a high school senior through Signing Day.
7. Tap the pause bars above the field. Use **Cam Zoom** to change the camera and **Replays** to cycle through Off, Dynamic and Every Play. The three controller rows are inactive on touch. Tap the white triangle to resume or **Game Paused** to open the box score and other match options.

### Stadium Pulse

The home crowd gets louder on visiting third and fourth downs, after a sack and during a visiting field goal. **CROWD** appears above 60. **LOUD** marks a pressure situation before the snap. The meter can stay visible as the roar subsides because the game remembers how loud it was at the snap. An experienced quarterback can soften the effects on accuracy and catching. Crowd pressure can also speed up the kick meter.

**Options → Stadium Pulse** turns the feature on or off for the next game. The Exhibition wrench still contains the five game setup controls. iOS Reduce Motion suppresses camera shake and route movement. Audio and vibration follow their respective settings.

### Reading the defense

On defense, mix up your calls. After three snaps in the same situation, the opposing quarterback’s team favors routes that beat the coverage you’ve been using. Showing blitz can draw a quick throw into coverage. A quarterback who sees pressure still needs a passing lane. A faster quarterback can keep the ball or take off when a lane opens.

In the last minute of either half, an opponent with the lead favors runs. A tied or trailing opponent favors passes. A team down by nine or more can hurry up with 2:30 remaining.

When a defender dives into a runner from behind, the defender finishes the dive while the runner falls. Both slide in the direction of the hit. The referee spots the ball at contact. The same visual sequence can occur when an offensive player brings down an interception returner.

### After a pass

Watch the ball after a tip. It can stay in play for another catch or interception. On defense, switch toward the landing point and double-tap to jump as the ball comes down. To make a diving tackle, line up with the runner across the field. Upright tackles can take several frames to finish.

**Interceptions are live.** When your defense catches the ball, your player runs toward the opposite end zone. Swipe toward that goal to dive, back to hesitate, or across the field to cut. If you throw a pick, drag to pursue with the selected player, tap **Switch** to change tacklers and double-tap to dive. The red **INTERCEPTION!** message clears while the play continues. Either team can score on the return.

After a tackle, tap the field to move on or let the players get up. **Stop Clock** appears once an offensive runner has the ball and your team has a timeout. Tap it once to spend a timeout immediately. The play stays live. The button disappears, “Time Out!” appears on the field and the clock stops at the whistle. A call after an in-bounds tackle returns the seconds that ran off since the whistle. One- and two-minute quarters give each team two timeouts per half. Three-minute quarters give each team three.

After a touchdown, choose **1 PT** to kick or **2 PT** to run another play. A successful two-point try shows **SCORED!!!** and the scorer’s name. When the opponent receives the kick, the game announces their field position and continues to defense. With replays enabled, tap to skip a replay.

## Roster and depth chart

Open **Roster** for a human team in Exhibition or from the season hub. Use the arrows to page through ten cards at a time. Blue cards show offense, red cards show defense and orange cards show specialists. Tap a card for the full name, condition, eligibility and current and potential attributes. The arrows on the profile move through the same card order.

**Bench** gives the next eligible teammate at that position the spot. Tap **Benched** to reverse it. **Swap** lets you choose a teammate at the same position. A missing starter gets a generic backup. The active lineup drives both team ratings and the individual movement, pursuit and blocking calculations. In Dynasty, active players earn XP from their game stats, training intensity and facilities. Season receiving totals follow individual players through swaps. Earlier saves retain anonymous receiving totals in Other / Prior. Spend 25 XP with **+** to improve a bar up to its limit.

**Extras → Saves & Backups** exports NativePass JSON. Import into an empty slot of the same mode. The website uses a different save format.

## Export a debug log

Open **Extras → Export Debug Log → Save to Files**. Choose a location in Files. The app writes a timestamped text report you can read on Windows. The Credits button is still on Home and Play.

For a short report, use **Clear Log** before reproducing the problem. Confirming clears the local history and restarts the counters. Existing exports and game saves stay intact. Play until you see the issue, then export. If the app closed unexpectedly, reopen it and export before playing again. The last few events may be missing after a sudden exit.

The four counters cover this session. Plays counts field setups, including practice and pre-snap changes. Gaps counts field updates more than 50 ms apart. The file also includes recent sessions. Look for the quarter, clock and score near the incident, then follow the same play number through the timeline.

| Question | Search the text file for |
| --- | --- |
| Why did a swipe, throw or defender switch behave that way? | `INPUT`, `STICK`, `PASS` and the following `STATE` samples |
| What happened at the tackle or interception? | `LUNGE`, `CONTACT`, `WHISTLE` and `RESOLVE` |
| Was the crowd affecting the play? | `PULSE` for display, shake and pressure, and `STATE` for the effective value |
| Why did the clock run or the picture stutter? | `CLOCK`, `TIMEOUT`, `PERF`, `FRAME_GAP`, `THERMAL` and `MEMORY_WARNING` |
| Did a save or import fail? | `SAVE` and `ERROR` for the operation and numeric code |

Recording runs locally in release builds. Three rotating files retain up to 1.5 MiB on disk. If writing fails, the latest events stay in memory until you clear the log or close the app. Reports include timestamps, device display and OS details, settings, team IDs, match events and relative game gestures. They omit player and coach names, typed text, file paths, device identifiers and save contents. Nothing uploads automatically. Review the report before sharing it.

## Building from Windows

Commit source changes to GitHub. The [iOS workflow](.github/workflows/ios.yml) uses GitHub-hosted macOS runners for the Swift tests, Xcode build and IPA packaging. A successful main build publishes the unsigned IPA to Releases. Sign it for your iPhone using your usual sideloading method. A local Mac is optional.

The project targets landscape iOS 16 or newer. See [PORTING.md](PORTING.md) for the current limitations and how to test changes.

## Credits

RBC 27 by Owen C (TFM), Kee Whi and the field, scoreboard and community roster contributors. Retro Bowl College by New Star Games and Five Aces Publishing, with original code and design by Simon Read and artwork by @pixelnfl. The game assets, school marks and typefaces belong to their respective owners.
