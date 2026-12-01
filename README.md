# Midnight Mall

**[Play it in your browser](https://harry0052.github.io/midnight-mall/)**: on a computer it runs inside a phone frame (use the mouse as a finger); on a phone it opens full screen. No install, nothing to sign up for.


An original management mobile game built with **Godot 4.7** and GDScript.

You run a shopping mall that only opens at night, and every customer is a
monster. Before each night, set the mall up: drag shops onto empty units,
buy more units, turn the lights down for the vampires, fit tall doors for
the ogres, hire staff, build the escalator to the upper floor. Then open the
doors for a 60-second rush, and tap HELP wherever a queue builds. Beat the
night's satisfaction target for full rent.

Portrait, fully offline. No accounts, ads, analytics or purchases.

| Home | Dim the lights | Opening night | Night won | Drag a shop | Big appetites | Set up a shop | Two floors | Monster book |
|---|---|---|---|---|---|---|---|---|
| ![Home](store/screenshots/01_home.png) | ![Lights](store/screenshots/02_dim_the_lights.png) | ![Rush](store/screenshots/03_opening_night.png) | ![Won](store/screenshots/04_night_won.png) | ![Drag](store/screenshots/05_drag_a_shop.png) | ![Ogres](store/screenshots/06_big_appetites.png) | ![Sheet](store/screenshots/07_set_up_a_shop.png) | ![Floors](store/screenshots/08_two_floors.png) | ![Book](store/screenshots/09_monster_book.png) |

## Status

Release candidate for a first small launch. What that means precisely:

- **Verified here:**
  - Automated tests of the mall rules, including:
    - the blueprint's six tests: vampires avoid lit shops, unreachable shops sell nothing, queue time scores deterministically, a night pays once, pause freezes the rush, a save survives a force-close mid-rush
    - the five monsters' traits, helpers, hiring, save repair
    - fourteen nights of random actions checked against every rule
  - An automated play-through that drives every screen with real touch input at four screen sizes, with larger text, and on a notched phone.
  - A 20-minute random-input soak.
  - A balance report showing that:
    - a careful manager wins the three challenge nights;
    - a careless one does not.
  - A debug Android build.

  Numbers and raw evidence are in [docs/TEST_REPORT.md](docs/TEST_REPORT.md).
- **Not verified here:** play on a physical phone or tablet, whether new
  players read the rules from the screen without help, frame rate with a
  hundred customers on real hardware, and how the sound actually sounds. See
  [docs/MANUAL_TEST.md](docs/MANUAL_TEST.md).
- **Needs you:** developer accounts, signing keys, a final bundle identifier and
  the store submission itself. See [docs/EXPORT.md](docs/EXPORT.md).

Known issues are listed, with priorities, in [docs/BUGS.md](docs/BUGS.md).

## How to play

- **Between nights**:
  - Drag a shop from the tray onto an empty unit you own.
  - Tap a shutter to buy that unit, or the closed upper floor to build the escalator.
  - Tap a shop to set its lights (sun = bright, moon = dim) and its staff, upgrade it, fit a tall door, or close it down.
  - The flag button shows tonight's crowd and target; the Monsters button opens the monster book.
- **OPEN THE DOORS** starts the 60-second rush. Customers arrive in waves, pick the quickest shop they are willing and able to use, queue, shop and leave.
  - A triangle with ! over a head means someone is getting impatient.
  - A **HELP** bubble over a shop means its queue needs a hand: tap it and that shop serves twice as fast for 8 seconds. There are three helpers a night.
- **The results** say exactly why the score is what it is: who was served, who gave up and where, who found nowhere to shop and which rule kept them out. Rent is paid for every open shop (half if the target was missed), plus the sales.

| Monster | Shops at | Rule |
|---|---|---|
| Ghost | Arcade, Cafe | Drifts through the shop wall, so never queues at the door |
| Vampire | Boutique, Cafe, Pharmacy | Never goes into a bright shop |
| Ogre | Cafe, Arcade, Pharmacy | Ducks under a normal door: half as long again inside, unless the shop has a tall door |
| Werewolf (night 4) | Arcade, Cafe | Walks fastest, gives up soonest |
| Mummy (night 5) | Pharmacy, Boutique | Walks slowest, waits longest |

| Night | Crowd | Target |
|---|---|---|
| 1 Opening Night | 15 ghosts, 10 vampires | 65% (wins the Night Pharmacy) |
| 2 Big Appetites | 12 ghosts, 12 vampires, 10 ogres | 72% |
| 3 Full Moon Sale | 16 ghosts, 15 vampires, 14 ogres | 78% |
| Encore nights | larger every night; werewolves from 4, mummies from 5 | 80% |

## Run it

1. Install [Godot 4.7.x](https://godotengine.org/download) (standard build).
2. Open `project.godot` in the editor and press Play, or from a terminal:

```bash
godot --path .
```

## Tests

```bash
godot --headless --path . --import
```

```bash
godot --headless --path . --script res://tests/run_tests.gd
```

The second command exits non-zero if any test fails. The automated
play-through needs a display (use `xvfb-run` on a headless box):

```bash
tools/run_bot.sh bot_smoke.gd /tmp/mall-shots 390x844
```

`tools/collect_evidence.sh` runs everything and refreshes `docs/evidence/`;
`tools/make_test_report.py` then rebuilds `docs/TEST_REPORT.md` from it.

## Project layout

```text
main.tscn               boot scene
scenes/                 home, mall (thin wrappers around scripts/ui)
scripts/core/           boot, palette, content loading, the save model
scripts/game/           the mall rules, the rush simulation and the reference manager (no rendering code)
scripts/ui/             screens, the mall view, HUD, sheets, panels and all drawing code
kit/                    shared foundation: save file, audio, screen flow, clock, widgets, test tools
data/                   mall.json, shops.json, monsters.json, nights.json, tuning.json
assets/                 font (OFL), synthesised audio, icons
tests/                  headless tests and play-test bot scenarios
tools/                  content and asset tools (audio, icons, balance report, evidence, report)
docs/                   test report, device test plan, export steps, store listing, bugs
```

The rules never touch nodes: `scripts/game/mall.gd` holds the mall between
nights and `scripts/game/rush.gd` steps a night at a fixed 1/60 s. Each
customer's choice, queue, wait and score follow from the rules alone, so a
night plays out identically at any frame rate and can be replayed in tests.
A rush in progress is never saved: closing the app mid-rush abandons that
night with nothing paid and nothing lost.

## Tuning and content

- Monsters are in `data/monsters.json`, shops, staff and decorations in
  `data/shops.json`, the floors in `data/mall.json`, the nights in
  `data/nights.json`, and scoring in `data/tuning.json`.
- After changing them, check that the challenges can still be won, and that
  planning still matters:

```bash
godot --headless --path . --script res://tools/mall_report.gd
```

- Sound is rendered by `tools/make_audio.py`; icons by `tools/make_icons.gd`.

## Browser preview

The playable page linked at the top is the game's real web export (Godot,
single-threaded, so it runs on plain static hosting) inside a phone-frame page.
It lives on the `gh-pages` branch and is served by GitHub Pages. To rebuild it:

```bash
tools/make_web_preview.sh /tmp/preview
```

Then commit the contents of that folder to `gh-pages`. Progress in the browser
is saved in the browser's own storage.

## Credits and licences

Game design, code, art and audio in this repository are original to this
project. See [LICENSE.md](LICENSE.md) for terms and third-party notices
(Godot Engine, and the Fredoka font under the SIL Open Font License). The
design brief this was built from is kept as [GAME_BLUEPRINT.md](GAME_BLUEPRINT.md).
