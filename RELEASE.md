# Heisman 27 release notes

## 0.14.0

### What changed

- Fixed a crash when the crowd reacted to a sack. The **SACKED!** strip now leads into the next down.
- Simulated kickoffs before live play show where the return started, how it went and where the drive begins. Tap to advance one card at a time.
- Pass rushers can shed their blocks sooner. Pressure depends on the matchup, difficulty and stadium noise.
- Wide receivers and tight ends keep working after the last cut. Look for a second break, a comeback or a route continuing deep.
- Receivers can catch in stride. A jump now depends on the pass trajectory, the receiver's skill and where they meet the ball.

Existing saves carry forward. Pressure and receiver movement are still being tuned across teams and difficulties.

## 0.13.0

### What changed

- NativePass is now **Heisman 27**. Look for the new pixel-art sideline icon on your Home Screen. Your existing save slots and JSON backups still work.
- Quarterbacks tackled behind the line after a scramble now trigger **SACKED!** and credit the tackler with a sack. Reaching the line still counts as a rush.
- Commentary now keeps the same stepped corners on a short score and a long kickoff announcement.
- The [artwork collection](https://github.com/JohnJailbreak/NativePass/tree/main/Sources/inspirational%20assets) includes stadiums, logos, sprites and uniform palettes. These reference files stay out of the IPA.

This is a work in progress. Exhibition, Dynasty and the high school QB demo run offline. Coverage AI, collision timing and parts of the menus still differ from RBC 27.
