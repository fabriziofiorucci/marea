# Marea

**A falling-cargo puzzle for the Commodore 16, written in 7501 assembly.**

![Marea in play: gold rows waiting for the tide in the harbour of Camogli](media/gameplay.png)

*Marea* is Italian for "tide". Cargo drops from a crane into a well by the quay. Full rows
do not disappear: they turn to gold and stay in your way until high tide washes them out.
Each piece you land moves the sea one step, so the skill is in having as much gold as
possible under water when the moon is full.

- Runs on a stock 16 KB C16 or C116, and on the Plus/4
- Eight harbours, each with its own tide, speed and wrecks, then a faster second voyage
- An original two-voice tune, sound effects, and a sea that rises and falls across the whole screen
- Joystick in either port, or keyboard

| Title screen | Calling a giant wave |
|---|---|
| ![Title screen](media/title.png) | ![A giant wave covering the well](media/wave.png) |

## Quick start

The ready-made tape image is [`dist/marea.tap`](dist/marea.tap).

**In VICE:**

```
xplus4 -model c16 -autostart dist/marea.tap
```

**By hand, in any emulator that takes C16 .tap files:**

1. Attach `marea.tap` as the tape.
2. Type `LOAD` and press RETURN.
3. Press PLAY on the emulated tape recorder when the computer asks for it.
4. When `READY.` appears, type `RUN` and press RETURN.

The tape uses the computer's own standard format, so it takes about **4 minutes** at real
speed. Turn on the emulator's warp mode to skip the wait.

## Controls

| Action | Joystick (either port) | Keyboard |
|---|---|---|
| Move | left, right | cursor left, cursor right |
| Turn | fire | Z, X or cursor up |
| Sink faster | down | cursor down |
| Drop at once | - | SPACE |
| Spend a moon | up | M |
| Pause | - | P (then Q gives up the game) |
| Music on/off | - | S |

On the title screen, left and right choose the starting harbour, and fire or SPACE starts.

## How to play

1. **Fill rows.** There are eight pieces of 2, 3 or 5 cells. The well is 12 cells wide and
   21 deep. The dotted outline shows where a piece will land, and the crane holds the next one.
2. **A full row turns to gold** and stays where it is.
3. **Watch the moon.** Each landing moves the tide one row. The moon fills as the water
   rises, and the arrow beside TIDE shows its direction. The sea rests for a few landings
   at low water.
4. **High tide takes the gold.** When the tide reaches its height, every gold row under
   water is washed out together. Gold above the water has to wait.
5. **Spend a moon** to call a giant wave, fourteen rows high, without waiting. You start
   with two and can hold five. You earn one for each harbour cleared, and one for washing
   out six or more rows together.
6. **Reach the harbour.** Wash out the number of rows shown beside TO GO to sail on.

Cargo sinks more slowly under water. The game ends when a new piece has no room to enter.

### Scoring

| Rows washed out together | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 or more |
|---|---|---|---|---|---|---|---|---|---|---|
| Points | 50 | 150 | 300 | 500 | 750 | 1050 | 1400 | 1800 | 2250 | 2750 |

- The points are multiplied by the harbour's number, 1 to 8.
- If the falling stack brings more gold under water, that second wash counts double, a third triple, and so on.
- Clearing a harbour pays 500 times its number, up to 8000.
- Sinking or dropping a piece pays about one point per row.

The best score is kept until the computer is switched off.

### The harbours

| | Harbour | Rows to wash | Low tide | High tide | Frames per row |
|---|---|---|---|---|---|
| 1 | Camogli | 6 | 0 | 6 | 38 |
| 2 | Chioggia | 8 | 0 | 5 | 33 |
| 3 | Procida | 8 | 1 | 7 | 28 |
| 4 | Alghero | 10 | 0 | 4 | 24 |
| 5 | Trani | 10 | 0 | 8 | 20 |
| 6 | Cefalu | 12 | 0 | 3 | 16 |
| 7 | Maratea | 12 | 2 | 6 | 13 |
| 8 | Venezia | 14 | 0 | 9 | 10 |

Tides are in rows of the well. Frames per row is the falling speed at 50 frames a second
(PAL); smaller is faster. NTSC machines run the game about a fifth faster.

## Building from source

You need [64tass](https://sourceforge.net/projects/tass64/), Python 3 and `make`. On
Debian or Ubuntu:

```
sudo apt install 64tass python3 make
cd src
make
```

This writes `dist/marea.tap`. The intermediate files, including `marea.prg`, go to `src/build/`.

```
dist/marea.tap         the game, ready to load
media/                 screenshots
src/marea.asm          the game
src/boot.asm           BASIC line and unpacker
src/Makefile
src/tools/assets.py    lettering, graphics, pieces, wrecks and the tune
src/tools/pack.py      packs the program to shorten the tape
src/tools/mktap.py     writes the tape image
src/tools/bot.py       automatic player for testing
src/tools/vmon.py      talks to VICE's binary monitor
```

Harbour speeds, tides and goals are the `l_` tables in `marea.asm`. Pieces, wrecks and
music are plain text near the end of `assets.py`.

## Technical notes

- **Memory.** The program runs from `$1000`. The well is at `$0200`, the character set at
  `$0400`, colours at `$0800` and the screen at `$0C00`. Nothing above `$3FFF` is used as RAM.
- **Screen.** Multicolour text with a custom character set. Raster interrupts change the
  background, border and shared colours, which gives the sky bands and tints everything
  under water. The boat and moon are redrawn into the character set as they change.
- **Sound.** Voice 1 plays the melody. Voice 2 plays the bass and lends itself to the effects.
- **Tape.** A version 1 `C16-TAPE-RAW` image. Pulse lengths, leaders and block layout match a
  recording made by the C16 ROM's own `SAVE`; the C64's format is different.

## Testing

Tested in VICE 3.7.1, loading the .tap on a 16 KB C16 (PAL and NTSC) and on a Plus/4. An
automatic player has completed all eight harbours through the emulated joystick port, checking
the screen against the game's memory at every piece.

Not tested: other emulators, and real hardware.

To run the automatic player you need VICE with its ROMs, Pillow (`pip install pillow`), a
display and a finished build:

```
cd src
python3 tools/bot.py ../dist/marea.tap 1 100 60
```

The numbers are the starting harbour, the most pieces to play and the time limit in
seconds. Screenshots are written to `/tmp`. Set `MODE=bad` to see it lose, or `MODE=moon` to
see it spend moons early.
