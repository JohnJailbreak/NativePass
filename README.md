# NativePass 0.2

A SwiftUI and SpriteKit passing practice app for iPhone and iPad. This update adapts the throwing controls, flight calculations and selected art from the supplied RBC 27 game data. The app runs locally. It contains no web view or remote updater.

## Update the existing GitHub project from Windows

1. Extract this ZIP and open the folder that contains **Sources** and **Tests**.
2. In your existing NativePass repository, go to **Code → Add file → Upload files** at the same level as NativePass.xcodeproj.
3. Drag **Sources** and **Tests** together onto the upload page. Keep the folders intact. Check that it lists Sources/PassingDrill.swift and Tests/main.swift. Commit them together to main. Your current Xcode project and working workflow can stay in place.
4. Open **Actions → Build native iOS demo**. After a successful build, download **NativePass-unsigned** under Artifacts, unzip it and sign the IPA using your existing installation method.

If starting a fresh repository, also include NativePass.xcodeproj. If the website skips the workflow, use **Add file → Create new file**, enter `.github/workflows/ios.yml`, and paste the contents of **ios-workflow.txt**. Only one workflow is needed. Use a private repository for the supplied game resources. Keep the original phone backup off GitHub.

## First throw

Choose **Drills**, leaving the route on **Verticals** and QB arm on **8**. Press near the middle of the field and drag left with a slight downward angle. Around 55 to 60 percent power, hold for roughly a second and a half, then lift. Watch the arc head toward the upper receivers. Tap the field after the result to run the same play again.

| Gesture | Result |
| --- | --- |
| Pull left from your initial touch | Start the snap and aim toward the right |
| Pull down-left or up-left | Throw toward the upper or lower sideline |
| Pull farther | Increase speed and depth, capped at 100 GUI units |
| Lift while aiming | Throw using the last held aim |
| Tap a second finger while aiming | Switch between normal and bullet |
| Choose Extended in the menu | Add a lob after bullet in the second-finger cycle |
| Return close to the starting point after the snap and lift | Run with the quarterback |
| Drag while carrying | Steer after a catch or keeper |

Tap the route, QB arm or pass style on the menu to cycle options. The pause button opens the menu or resumes the current rep. Pausing during a pull resets that snap.

**Drills** has no defense, pressure timer or random throw error. **Live** adds simplified coverage, a five-second pocket, and the supplied game's 8% normal or bullet and 31% lob direction-error chances. A misthrow changes the heading by 1.2 to 2.8 degrees.

## Implementation and scope

The 270-unit-high touch space stays fixed while the field camera follows play. The football simulation uses 20 field units per yard. Every 60 Hz tick multiplies horizontal speed by 0.986 and subtracts 0.08 from vertical speed before updating position. Dots show every third predicted step, limited by QB skill. Pulling past 20 units arms a pass. The cap is 100 units.

The drill uses fresh arm strength, neutral team modifiers, a fixed 14-unit release height and skill 8. The five concepts use selected route shapes from the mod. The receiver response, QB dropback, line play, camera, catches, defenders and running are simplified. This build focuses on passing. It does not implement full matches, dynasty, head-to-head, the original save format or the full playbook.

The game build used for comparison was 45615c9dd1475413. Sources/PassingDrill.swift adapts the ball update, aim hold, ratings and pass rules. FieldArt.swift carries only the selected texture data needed for this scene. Sources/FieldScene.swift handles touch tracking, movement and animation. Sources/NativePassApp.swift contains the menus. No saved games, credentials, browser databases or device settings are included.

## Checks

Tests/main.swift contains 510 reference cases for a fresh arm, sampled from the supplied build at 10 strength levels, three pass types and 17 pull distances. The workflow runs them along with input checks, arc checks, and a full practice rep at 30, 60 and 120 Hz display schedules. On a successful test run, it builds the unsigned device package.

An independent calculation matched the reference cases during preparation. The project structure, workflow and assets were checked locally. The Swift tests, Xcode build and device play test still need a macOS runner or iPhone.
