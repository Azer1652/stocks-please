# STOCKS, PLEASE

*Papers, Please* at a trader's desk, October 1999. You lost two million dollars that was not yours.
Someone has pushed a telephone under your door.

Each day you check faxed insider tips for forgeries, trade on the real ones in a live market, pay the
people who sent them, and try not to be noticed. `GDD.md` is the design this was built from.

## Play

Open the folder in **Godot 4.7** and press F5, or:

```
godot --path .
```

**Play it in the browser:** https://azer1652.github.io/stocks-please/ (phones too, held sideways; on Android, "Add to Home
screen" makes it an app). Every push to `main` is tested, built and put there by `.github/workflows/pages.yml`. The build is
named in the corner of the loading screen, and runs in progress survive updates.

To build it yourself: `python3 tools/get_godot.py web` fetches the export template, then `tools/build_web.sh` writes the static
site to `build/play/` and the whole game as one file, `build/stocks-please.html`, which opens with a double click.

Desktop: `python3 tools/get_godot.py windows linux`, then `tools/build_desktop.sh` makes one file for each in `build/`.

| | |
|---|---|
| Drag | move paper; drop it in the slot under the monitor to trade on it, or in the shredder |
| Click | take a fax, open the rule book, use the registry, pick up a tool |
| Red pen | click what is wrong, then shred it: proof of a fake pays a bounty, shredding alone pays nothing |
| Right click | put a tool back |
| Space, 1 2 3, arrows | in the market: the big key, speed, next company |
| Esc | pause and options (morning clock, calm mode, volume) |

On a phone or tablet the same game switches to touch at the first tap: tap a paper to hold it up at double size, tap the lie or draw
round it (no need to fetch the pen; PUT DOWN or a tap on the empty desk puts the paper away again), tap the Registry for the
whole list or swipe it, drag to move the lamp and the loupe, which float above the finger, and tap their place on the left to put them back. Hold the phone sideways.

With a gamepad (or on a Steam Deck) it switches at the first button, and the prompts at the bottom of the screen say what works
where:

| | |
|---|---|
| Left stick, D-pad | move the hand freely; jump to the next thing worth touching |
| A | hold a paper up, choose, circle the lie; held down, carry a paper or a scrap |
| B | put it down, put the tool back, go back |
| X | take the next fax; in the market, the big key |
| Y | the Registry's list; in the market, buy or short |
| LB, RB | change tool; in the market, how much to borrow |
| LT, RT | trade on the paper you are holding up, or shred it |
| D-pad in the market | up and down the listings, left and right for the stake |
| View, Menu | to TRADE, or the market's speed; pause |

The game pauses by itself when its window loses focus, the device goes to sleep or the gamepad drops out.

## A day

1. **Morning.** Compare fax, memo, registry, rule book, watermark, microprint, sums. A new rule arrives most
   days until day 14. Looking things up costs minutes, and the bell is at 09:30. The harder you looked, the surer the
   tip and the narrower the window its news will land in.
2. **Market.** One session in about 80 seconds. Choose a stake and leverage, buy or short before the news, get out
   before it fades. Buying late and large is loud.
3. **Ledger.** What was true, who noticed, rent, cuts, and what goes to Mr Brandt.
4. **Night.** Messages, some with choices, the classifieds, sleep. The game saves here.

There are two ways to play, chosen in the introduction, and seven endings.

## Code

```
src/core      rules and state, no scenes: tips, market, heat, game, evening
src/desk      room, papers, registry, morning, ledger, night
src/terminal  the live market
src/menu      title, introduction, endings, options
src/ui, fx    pixel text and boxes, click zones, sound, shaders
data          companies, rules, informants, events, headlines, upgrades (JSON)
tools         generators for every picture, font and sound in assets/
tests         see below
```

Everything is drawn at 640x360 and scaled up. `View` screens redraw each frame and declare clickable areas as they
draw, so there is no scene tree to keep in step with the state.

## Tests

```
tests/run.sh          rules, packets, market, heat, endings, saves
tests/balance.sh 20   simulated players with different habits, and how their runs end
tests/play.sh days=3  plays the real game with real mouse events and checks each step
```

`play.sh` takes `seed=`, `path=straight`, `from=15` (start on a later day), `touch=1` (fingers only), `pad=1` (nothing but a gamepad; also checks that the D-pad reaches
everything on show), `tour=1 resume=1` (rule book, pause, leave and
continue) and `shots=<folder>` (screenshots, needs a display). To see it try to win:
`tests/play.sh days=45 lev=5 stake=50 late=1 rest=58 speed=20`, a few minutes.

The tests in `run.sh` hold one rule above the others: a genuine packet breaks no rule, and a forged one breaks exactly one
that has already been taught.

## Differences from the design document

- **Focus is folded into the clock.** Checks cost minutes, not a second currency.
- **The market is live.** The GDD rolls the outcome once; here you sit in the position and choose when to leave.
- **45 days at most,** with 30 to clear the debt.
- **Not built:** tip chains that run over several days, memos torn across several faxes, the Bloomberg-style research
  tools for the honest path, controller support, translations.

## Credits

Pictures are rendered with Blender from `tools/`, sounds are synthesised by `tools/gen_audio.py`. Fonts are X11 bitmap
fonts, see `assets/fonts/LICENSE.txt`. Signatures were drawn with open handwriting fonts from Fontsource.
