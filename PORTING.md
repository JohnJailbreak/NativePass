# NativePass porting notes

**Current target** — 0.3, an in-progress native offline adaptation for landscape iOS 16+. The starting point was the 0.2 passing drill. The online head-to-head service is deliberately outside this port.

Read this before starting a session. Update it at the end of every session, including sessions that leave a bug unresolved. See [AGENTS.md](AGENTS.md).

## Reference builds

The user-supplied game archive identifies itself as release-web `4d40369`. The [live game](https://rbc27.pages.dev/) displayed public-trial `8B4A132` during the December 13 comparison. Check the build before attributing a mismatch to Swift. The archive supplies the tables, sprite frames, typeface, sound and reference logic. The site was used to compare the title, Home, Play, Extras, Exhibition setup, conference picker, kickoff return, pre-snap formation and the result of a diagonal throw. An existing browser Dynasty save was left untouched.

## What works and what still differs

| Area | In Swift | Remaining work |
| --- | --- | --- |
| Front end | Title, Home, Play, Extras, controls, options, credits, trophies, slot picker and import/export | Match secondary screens, transitions, controller navigation and accessibility. Mascot Mashup was marked coming soon on the reference site. |
| Schools and players | 427 colleges and marks, 13,579 high schools, four uniform selections, 2,954 named community records for 127 schools and generated fill-ins | Reproduce all depth-chart logic, portraits, helmet treatments, high school fields and school-specific stadium packs. |
| Offense | 103 four-receiver templates, 32 route types, 10 alignments, situational calls, practice selection, pull-to-throw, bullets, lobs, handoffs, keepers, steering, jukes and dives | Match route assignment by personnel, hash placement, break separation, pass rush, collision and blocking. Practice preserves the original drill spacing. |
| Defense | Select and switch defenders, steer, jump or dive, four coverage calls, contested catches, pass breakups and optional simulation | Extend coverage disguises, CPU reads, line assignments, takeaways, returns and missed-tackle animations. |
| Matches | Exhibition, same-device alternating offense, CPU simulation, possessions, downs, four quarters, overtime, kicks, returns, replay, box scores and play log | Tune play timing, timeouts, special teams and difficulty. Returns start with the ball. Punts use a distance calculation. The current field always attacks to the right. |
| Dynasty | Five slots, weekly play and simulation, development, GPA, eligibility, facilities, staff, recruiting hours and visits, transfer rounds, standings, postseason and job changes | Dynamic schedules, FCS/D2 crossovers, conference championships, bowl assignments, awards, coach contracts, transfer competition and recruiting AI need more work. |
| QB Career | Five slots, ten senior games, weighted grades, scouting interest, three visits, offers and Signing Day | The native demo ends at commitment. Other positions, full customization and college progression are absent. The supplied archive describes college progression as debug-only. |
| Presentation | UIKit menus, SpriteKit field, midfield marks, recolored players, weather overlays, replay and selected bundled sounds | Compare on a physical iPhone, align the full broadcast graphics, add school crowds, game-day effects, remaining sounds and stadium-specific art. |

## JavaScript to Swift map

Names below refer to the supplied GameMaker build and its mod scripts. These are the closest implementation boundaries. Some rules map directly, while others are approximations documented above.

| Original source or data | Swift entry point | How it fits together |
| --- | --- | --- |
| `ui-kit.js`, `title-screen.js`, `home-screen.js` | [NativePassApp.swift](Sources/NativePassApp.swift) · `Desk`, `Tile`, `titlePage`, `home` | SwiftUI hosts a UIKit controller. Layout uses a centered 480 × 270 board. The app button links to NativePass Releases. |
| `team-picker.js`, `settings.js`, `how-to-play.js`, `credits.js` | [Menus.swift](Sources/Menus.swift) · `pick`, `pickList`, `exhibition`, `options` | Division and conference selection, state lists, search, teams, kit previews and help. |
| `save-slots.js`, `save-fields.js` | `Storage`, `Slot`, `Desk.save`, `openSlot`, `slotPage` | Native Codable JSON in Application Support. Slots 1–5 are Dynasty and 6–10 are Career. Match saves checkpoint between plays. Web INI/IndexedDB backups need a separate converter. |
| `s_aiming`, `s_throw_ball`, `s_update_ball_movement`, `passing.js`, `gameplay-ratings.js` | [PassingDrill.swift](Sources/PassingDrill.swift) · `Pull`, `Arm`, `Flight` | Pull threshold 20, cap 100, 20 room units per yard. A 60 Hz tick applies horizontal decay 0.986 and vertical acceleration −0.08. Aim dots use the same flight integrator. |
| `offense-rework.js` · `passConcepts`, `expandedConceptGroup`, `weightedConcept`, `customRoutePoints`, `formationPoints` | `Playbook.templates`, `choose`, `routes`, `alignment` | Concept names, route assignments, depth weights, breaks and base personnel spacing. SpriteKit flips the vertical axis. Defensive and situational adjustments remain partial. |
| `catching.js` · `BALL_SKILL_SCALE`, `CONTEST`, `contestSlack`, `resolveContest` | `BallSkills.closeEnough`, `BallSkills.result`, `PassingDrill.tick` | The user-selected defender gets a timed jump bonus and one roll for the pick, breakup or live ball. Swift uses difficulty indices 0–3 for source rows 1–4. CPU defenders and tipped balls still use simplified rules. |
| `offense-touch.js`, `defense-touch.js`, `defense-switch.js`, `defense-coverage.js`, `tackling.js`, `replays.js` | [FieldScene.swift](Sources/FieldScene.swift) and `PassingDrill.tick` | Touch handling, steering and snapshots in the scene. Ball, movement, tackles, CPU reads and outcomes in the model. Five linemen per side are animated separately. |
| `scorebug.js`, `box-score.js`, `kickoff.js`, `punt.js`, `match-end.js` | [GameUI.swift](Sources/GameUI.swift) and [Match.swift](Sources/Match.swift) | `Desk.advance` chooses the next screen. `Match.resolve` consumes a completed play. `LineStats` feeds postgame totals and the career grade. |
| `roster-overhaul.js`, `dynamic-schedule.js`, `d2-schedule.js`, `dynasty-balance.js`, `recruit-core.js`, `coach-jobs.js` | [College.swift](Sources/College.swift) · `Campus`, `Program`, `Fixture` and [ProgramUI.swift](Sources/ProgramUI.swift) | Weekly progression, postseason and recruiting. FBS and FCS use the archive's 16 calendar years in rotation. D2 generates an eleven-game slate. Active rosters have 24 players with room for six reserves. |
| `career-start.js`, `career-senior.js`, `career-recruit.js`, `career-core.js` | `Program.seniorGame`, `grade`, `visit`, `checkOffers`, `Desk.offers` | Senior-year loop with increasing grade weights and 60/92 interest thresholds. School discovery, visit bonuses and player progression are simplified. |
| `html5game/v2`, `logos`, font, launcher icon and GameMaker atlases | [CollegeData.swift](Sources/CollegeData.swift), [SchoolData.swift](Sources/SchoolData.swift), [FieldArt.swift](Sources/FieldArt.swift) | The Pack tables use base64 over raw DEFLATE. Decode the tab-separated UTF-8 rows with `Campus.rows`. College IDs start at 32. High school IDs add 10,000. Each college mark is a 32 × 32 cell in a 20-column atlas. |
| `snd_*.ogg` | [GameAudio.swift](Sources/GameAudio.swift) · `Audio` | Selected original clips converted to mono AAC for AVFoundation. Home has a persistent sound toggle. |

### Tracing a throw

1. `FieldScene.touchesBegan` stores the first finger in scene coordinates. `touchesMoved` forwards each sample to `PassingDrill.drag`. The scene uses an upward Y axis. Dragging down and left aims up and right. Keep the finger coordinates independent of the moving field camera.
2. `aim-hold.js` maps to `Pull.move` and `Pull.lift`. A pull longer than 20 arms the pass. Lifting uses the last held sample, including a deliberate return under 20 for a keeper. When there is no held sample, the lift supplies the flick. A second finger cycles the modes in `PassMode.cycled`.
3. In `gameplay-ratings.js`, `throwStrengthRating` and `throwPower` correspond to `Arm.init` and `Arm.solve`. `lobTarget` and `limitThrow` map to `Arm.launch`. `flightDistance` maps to `Flight.distance`. The reference cases cover ten strengths, three pass modes and seventeen pull lengths with no fatigue. The aim preview takes every third step of the same trajectory.
4. `PassingDrill.tick` advances runners, coverage and the ball. The approximations begin before the catch. Review `catching.js`, `blocking.js`, `defense-cpu.js` and `tackling.js` alongside this method. A correct landing spot does not guarantee the receiver gets there at the right time.
5. `Desk.watchPlay` shows the result. Replays display cached frames. Tapping Next calls `Match.resolve` once, then `Desk.advance` checkpoints a linked game. Final-score Continue calls `Program.finish` to advance the week.

### Data and save boundaries

The supplied `html5game/v2` tables are packed into Swift constants. `Teams_CO.txt`, `Conferences_CO.txt`, `lookup.csv` and `uniforms_default_CO.txt` supply the college rows. `community_rosters.csv` supplies player overrides by school and position. `Schedule_CO.txt` supplies year, week, away and home IDs. `highschools/hs_teams.csv` and `highschools/state-index.csv` supply the school picker. Player names outside the community roster and high school ratings use generated values. The packed subset excludes full stadium downloads.

Use `Campus.collegeIndex` for IDs 32–458 and `Campus.highIndex` for high school IDs. The internal slot array is zero-based. A local save contains a `Program` and an optional `Match`. Its between-play checkpoint excludes the current gesture and replay frames. The app does not import browser saves. Keep `Storage.decode` and the fixtures in sync when changing the schema.

## Decisions for the next contributor

- Keep simulation code independent of UIKit so the runner can execute it before building the device app. There is no web view, JavaScript interpreter, remote updater or game server dependency.
- Keep the Windows workflow intact. The [iOS workflow](.github/workflows/ios.yml) builds on GitHub-hosted macOS. Only a successful main build publishes an unsigned IPA. A device installation still needs signing.
- The repo carries selected game assets. Keep the complete device archive private. Never commit personal saves or device backups. Preserve attribution for the original game, mod and contributors.
- When changing a save field, support older JSON and add a round-trip fixture. Use a fresh slot for destructive tests. The current backup format is version-specific.
- The two source builds differ. Treat the 510 throw cases as a numerical regression suite for a fresh arm. They cannot establish camera, collision, animation or touch parity.
- The Play tab keeps Practice in the lower-right slot. Mascot Mashup is a disabled tile on Home. The online tab stays disabled. The Get the App button opens the native releases page.

## Verification

1. [Tests/main.swift](Tests/main.swift) exercises gestures, 510 sampled flight cases, dot positions, and a drill at 30, 60 and 120 Hz.
2. [Tests/Offline.swift](Tests/Offline.swift) checks decompression, font and image decoding, rosters, 6,180 route layouts, possession changes, overtime, three college divisions, senior year and JSON reloading. For the selected defender it checks 16 reach boundaries and 120,000 probability samples across 12 cases. These are checks of the decision tables, not 120,000 simulated plays.
3. The development branch builds a debug app for an iPhone simulator. `-OfflineSmoke` drives native screens with test data and writes PNGs to the temporary simulator. Review the `NativePass-simulator` artifact when available. A generated screenshot alone cannot establish pixel parity.
4. On a physical iPhone, try a diagonal pull, a second-finger bullet, a handoff, a defender switch and a replay. Check timeouts, resuming a saved game, and the signing-day flow. Record the device, iOS version, build and observed differences here.

## Session log

### December 13, 2026 · NativePass 0.3

- Expanded the passing drill into offline Exhibition, Dynasty and the high school QB demo. Wired up the original route templates, team and roster data, native screens, player controls, audio, saves and build checks.
- [Run 4](https://github.com/JohnJailbreak/NativePass/actions/runs/49095077909) passed the initial gameplay and season tests. [Run 6](https://github.com/JohnJailbreak/NativePass/actions/runs/49161702607) compiled the device app but its simulator timed out during Apple's CoreLocation data migration, before the game launched. The next run uses macOS 15 and prefers iOS 18.
- [Run 7](https://github.com/JohnJailbreak/NativePass/actions/runs/49162604886) passed the device build and launched the simulator. It captured ten screens. Reviewed the title, Home, Exhibition, Dynasty and field previews. The field needed more readable receiver initials. The empty save tile showed a matchup before the user had chosen a school.
- Adjusted the title spacing and blink, the Home, Play and Extras layouts, the empty slot and the field labels. Reset practice to clear stadium art, replay frames and the previous down marker. Added iPhone and iPad home-screen icons during packaging.
- [Run 8](https://github.com/JohnJailbreak/NativePass/actions/runs/49164282212) passed the gameplay, geometry, season, save, device build, simulator and packaging checks for those changes. The debug launch reached `smoke-ok.txt`. The simulator automation calls screen methods directly. It does not reproduce a user's touch timing. The following catch changes came after this simulator run.
- Replaced automatic interceptions on first contact with position checks and a chance of a breakup. Verified the test counts for every difficulty against the supplied `catching.js` tables.
- Merged [PR 1](https://github.com/JohnJailbreak/NativePass/pull/1) into main. [Run 9](https://github.com/JohnJailbreak/NativePass/actions/runs/49165286804) passed the 510 trajectory cases, 120,000 defender outcomes, 16 reach boundaries, 6,180 layouts, season and save checks. The iOS build and release jobs succeeded. [Build 9.1](https://github.com/JohnJailbreak/NativePass/releases/tag/build-9.1) contains the unsigned IPA for [adfaacf](https://github.com/JohnJailbreak/NativePass/commit/adfaacf588a03e8d9b98fecc63253046cf2b8b10). The asset digest matches the published SHA-256. This final notes-only commit leaves that binary unchanged. No physical iPhone test was performed.
- Next verify a full game on a physical iPhone and compare the release, catch windows, coverage and running controls against the same web build. Use a fresh slot, try Florida against Florida State, then save and resume a Dynasty game. Record the iOS version, teams, quarter length, passing mode and any reproducible mismatch.
