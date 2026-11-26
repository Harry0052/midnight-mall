# Known issues and open risks

Priorities: **P0** blocks release, **P1** should be resolved before a public
launch, **P2** is polish. Nothing here is hidden behind a passing test.

## P0

None known.

## P1

| # | Issue | Why it matters | What to do |
|---|---|---|---|
| 1 | Never run on a physical phone or tablet. | Dragging shops onto units, tapping HELP bubbles during a busy rush, and reading the small shop signs depend on a real screen and real fingers. Everything was tested with scripted touches on a software renderer. | Run `docs/MANUAL_TEST.md` on real devices. |
| 2 | Whether new players understand the rules is untested with people. | The guide is three touches (the cafe, its lights, the doors), and the bot does them in about 4 seconds. Whether people get *why* vampires stayed away needs watching real players. The results screen states the reason. | Watch five new players. |
| 3 | Audio has not been listened to by a person. | All sounds and both music loops are synthesised by code and checked only numerically. | Listen on a phone speaker and headphones; tune `tools/make_audio.py`. |
| 4 | Bundle identifier is a placeholder (`com.harry0052.midnightmall`). | It cannot be changed after the first store upload. | Decide the final id before uploading. |
| 5 | Only a debug-signed APK was built. | Store builds need a release keystore and a Mac with Xcode for iOS. | Follow `docs/EXPORT.md`. |
| 6 | Frame rate with a full mall is unmeasured on hardware. | Late encore nights bring 100+ customers, each drawn as vector shapes every frame. That was fine on the desktop software renderer, but nothing has been measured on a mid-range phone. | Profile a late night on a mid-range Android phone. |

## P2

| # | Issue | Notes |
|---|---|---|
| 7 | The balance has only been played by a script. | `docs/mall_report.txt`:<br>- A careful manager wins the three challenge nights at about 90%.<br>- A careless one (no dimmed lights, no tall doors) loses Opening Night at 59%.<br>- Encore nights tighten to around 80%.<br>Nobody has played it yet, so the numbers are first guesses. |
| 8 | Encore nights go on for ever. | After the three challenges, each night is larger. A full mall of twelve shops eventually cannot keep up; there is no end screen beyond "all three challenge nights won". |
| 9 | Decorations are only cosmetic. | The decoration panel says so. |
| 10 | Shop signs are small on a 360-pt-wide phone. | The shop's picture and the light symbol carry the meaning, and the sheet names the shop. |
| 11 | "Larger text" applies from the next screen, not instantly. | A toast says so. |
| 12 | English only. | All text is in code and data. |
| 13 | The debug APK manifest lists `android.permission.DUMP` (from Godot's debug template). | Confirm it is absent from the release build's manifest. |
| 14 | Safe-area insets were only exercised with simulated values. | Check on a notched device. |
