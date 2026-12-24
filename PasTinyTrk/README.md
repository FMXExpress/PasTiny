# PasTinyTrk

A four-channel MOD tracker where you type what the drums and the bass should do, and a small network writes the beat. It builds for DOS on a 386 with Free Pascal, and the same source is a Delphi 1 project for Windows 3.1.

![The opening screen: a music note and the name, with the bar of what is made ready](docs/splash.png)

![The Compose screen: three requests and what was made of each](docs/compose.png)

**[Download PASTRK.ZIP](dist/PASTRK.ZIP)** for DOS: the program, both networks, the eleven demo songs as `.MOD` files with the scripts that made them, and `CWSDPMI.EXE`. It needs a 386 and no coprocessor. It also plays any four-channel `.MOD`: `load NAME`, then `play song`.

The pictures on this page are the tracker's own 80 x 25 screen, written out by a script on the Linux build and drawn with a modern font in the tracker's sixteen colours; on a VGA card the letters are the card's.

The program opens on **Compose**: a box to say what you want, and under it each request with what was made of it, in words. F5 plays the song, F7 writes another take of it, Ctrl-Z takes the last request back, Ctrl-S saves. F10 opens the menus, which hold everything else. F3 shows the notes.

```
> make a fast techno beat with no hats and a fill
=TECHNO:T160:-H:!FILL
> kick every 4 and snare on beats 2 and 4
K/4:S@4,@12
> bass c2 on the offbeats
BC2/4+2
```

The second line of each pair is what the network wrote. The tracker compiles it, checks it against the request, and lays it into the pattern.

## What to type first

Type one of these in the box and press Enter. None needs anything else from this page.

![The Compose screen before anything is asked](docs/home.png)

| Type | You get |
|---|---|
| `edm christmas song` | a whole song: a carol the tracker picks, a house beat |
| `acid jingle bells` | that tune, with an acid line |
| `techno silent night at 140 bpm` | that tune, that style, that tempo |
| `make a house beat at 128 bpm` | one pattern of drums and bass |
| `kick every 4` | one change to the pattern on the screen |
| `play me something dark and acid` | a whole song with an invented tune |
| `styles`, `tunes` | the names that can be asked for |

Then F5 to hear it and Ctrl-S to keep it. F4 lists the styles, the tunes and the moods, and puts the one you choose into the box. A sentence the tracker cannot read is refused with these examples in the answer.

## The screens

The colours are PasTiny's: the VGA card's sixteen colours are set to deep navy and neon, with double frames, titles on tabs and bars for anything that has a level. A card that is not VGA keeps its own sixteen.

The program opens with green letters raining down the screen; what they leave standing behind them is a music note and the name. Under it a bar fills as the beat bank, the drum kit, the beat expert and the sound device are made ready. Any key skips it.

![The rain part of the way down, the note and the name showing behind it](docs/rain.png)

On the Compose screen the panel at the right shows the four channels as bars while a song plays, how far through the song it is, the tempo, the sound device and whether the beat expert is there. While the expert reads a request its progress is a bar on the answer line.

![The Song menu open over the Compose screen](docs/menu.png)

| Key | Does |
|---|---|
| F2 | Compose: the box, and the list of what was asked and made |
| F3 | Pattern: the notes of the pattern, to read or to edit |
| F4 | Ideas: choose a style, a tune or a mood from a list |
| F5, F6, F8 | play the song, play the pattern, stop |
| F7 | another take: a different invented tune for the same words |
| Ctrl-Z | undo the last request (one step; the song before it is kept in `UNDO.MOD`) |
| Ctrl-S, Ctrl-O, Ctrl-N | save, open, new song |
| F10, or Alt and the first letter | the menus: File, Song, Pattern, Sound, Help |
| F1 | help |
| Alt-X | quit |

The menus open boxes in place of typed commands: a list of the `.MOD` files of the folder to open one, a line for the name to save under, a list of the sound devices. A star before the file name in the top line means the song has changes that are not saved. Writing a new song over the one in memory, opening another, and quitting with changes all ask first.

![Opening a module from the list of files](docs/open.png)

While a song or a beat is written the Pattern screen comes up and each note is shown going in, from the top of the pattern down, at 10 ms a note or as fast as the screen can be drawn. A song has 700 to 1,000 notes. Any key skips to the end; Song, *Watch it write* turns it off. The song is the same either way.

![A bass line going in, part of the way down the pattern](docs/writing.png)

Every typed command still works, in the Compose box or after Enter on the Pattern screen, and a script is still a file of those lines.

## How a sentence becomes a beat

The patterns themselves are not in the network. They are a table, `BEATS.TXT`, one line a style:

```
HOUSE T125:K/4:S/8+4:H/4+2:BC2/4+2 house, four on the floor
ACID T126:K/4:C/8+4:H/2:O/4+2 acid, 303
```

The network (`BEAT.BIN`, a PasTinyAsm expert, whole numbers only) reads the request and writes one short line of the beat language: which pattern to start from, and what to change.

| Item | Meaning |
|---|---|
| `=NAME` | start from a pattern of `BEATS.TXT` |
| `T138` | tempo, 60 to 220 |
| `K` `S` `C` `H` `O` + hits | kick, snare, clap, closed hat, open hat |
| `B` + notes and hits | bass, notes `C1` to `B3` |
| `/4`, `/4+2`, `@6` | every 4 steps, every 4 from step 2, on step 6 (a bar is 16 steps, 0 to 15) |
| `-H` | take that track out |
| `!HALF`, `!FILL` | half time; a fill in the last bar |

While the network writes, a guide lets it write only lines the language allows, only pattern names the request has a word for, and only tempos the request gives. The finished line is then checked: a style named must be used, a number typed must appear, a track named must be touched, and nothing may be in the line that the request did not speak of. A line that fails is tried a second way and then refused. Because the names come from the table, a new line in `BEATS.TXT` works without training; `ACID` was added that way.

You can also type a line of the beat language directly, and the network is not asked.

## The tracker

![The Pattern screen with a pattern of an invented acid tune](docs/tracker.png)

Channels 1 to 3 are the kick, the other drums, and the bass; channel 4 is free for a tune. A pattern is 64 rows, four bars. The nine samples (kick, snare, clap, two hats, bass, lead, two acid sounds) are computed at start, so there are no sample files. Songs are saved as standard `M.K.` modules and can be written out as WAV.

Commands, typed in the Compose box or on the Pattern screen's line (Enter opens it): `save`, `load`, `wav`, `new`, `clear`, `play`, `play song`, `stop`, `pattern N`, `order 0 0 1 2`, `copy N`, `bar N`, `bar all`, `rate N`, `title`, `show`, `row N`, `screen NAME`, `sample N NAME`, `use N`, `fx CH ROW CMD`, `styles`, `tunes`, `undo`, `help`, `quit`, and two for notes:

```
melody e3 . e3 . e3 . . .          a note every 2 rows of channel 4
acid c2 c2! c3~ . c2 g2!           a 303 line on channel 3, a note a row
```

`fx CHANNEL ROW COMMAND` puts a module command on a row or a range of rows: `fx 4 0-15 486` is vibrato on the melody's first bar, `fx 2 60-63 E93` a retriggered roll.

| Command | What it does |
|---|---|
| `0xy` | arpeggio |
| `1xx` `2xx` | slide up, down |
| `3xx` | slide to the note |
| `4xy` | vibrato, speed x depth y |
| `5xy` `6xy` | the slide to the note, or the vibrato, goes on while the volume slides |
| `7xy` | tremolo |
| `9xx` | start the sample further in |
| `Axy` | volume slide |
| `Bxx` `Dxx` | jump to an order, break to a row |
| `Cxx` | volume |
| `E1x` `E2x` | fine slide up, down |
| `E9x` | retrigger every x ticks |
| `EAx` `EBx` | fine volume up, down |
| `ECx` `EDx` | cut the note after x ticks, delay it x ticks |
| `Fxx` | speed, or tempo from 32 |

On the screen each instrument has a colour (kick red, snare yellow, clap magenta, hats cyan, bass green, lead blue, acid magenta) and commands are green.

A recorded sound can be an instrument: `sample 10 VOICE` loads `VOICE.WAV` (8 or 16 bit, any rate, first channel) as sample 10, brought to the rate at which C-3 plays it as recorded and cut at 60,000 bytes, about 3.6 seconds. `melody` then plays that sample, at any pitch; `use 7` goes back to the lead. The sound is stored inside the saved module, as every sample of a module is.

In an acid line `!` is an accent, `~` a slide from the note before, `.` a rest and `-` a held row; `up 5` or `down 5` before the notes moves the riff to another chord, and the notes repeat until the bars are full.

With input from a file the tracker runs as a script, which is how the demos in `songs/` are made:

```
TRACKER < songs\XMASACID.TXT
```

The demos, each a module made by running its script (`TRACKER < songs\NAME.TXT`); play them in any module player:

| Module | What it is | Length | How it was made |
|---|---|---|---|
| [XMAS.MOD](songs/XMAS.MOD) | Jingle Bells as trance | 90 s | script: drums and bass asked of the beat expert, tune typed ([XMAS.TXT](songs/XMAS.TXT)) |
| [XMASACID.MOD](songs/XMASACID.MOD) | Jingle Bells with an acid line | 109 s | script: drums asked of the beat expert, tune and 303 line typed ([XMASACID.TXT](songs/XMASACID.TXT)) |
| [SILENT.MOD](songs/SILENT.MOD) | Silent Night as acid | 118 s | script, as above; each bar of three stretched to a bar of four ([SILENT.TXT](songs/SILENT.TXT)) |
| [JOY.MOD](songs/JOY.MOD) | Joy to the World as acid | 85 s | script, as above ([JOY.TXT](songs/JOY.TXT)) |
| [GODREST.MOD](songs/GODREST.MOD) | God Rest Ye Merry, Gentlemen at 140 | 82 s | script: every beat written by hand as lines of the beat language, no network ([GODREST.TXT](songs/GODREST.TXT)) |
| [FROST.MOD](songs/FROST.MOD) | "Frost on the Wire", an original acid tune | 86 s | script: the beat built up by asking the beat expert for one thing at a time ([FROST.TXT](songs/FROST.TXT)) |
| [AULD.MOD](songs/AULD.MOD) | Auld Lang Syne as acid | 84 s | one sentence: `write me an acid auld lang syne` ([AULD.TXT](songs/AULD.TXT)) |
| [DECK.MOD](songs/DECK.MOD) | Deck the Halls as acid | 79 s | one sentence: `another acid christmas song`, then effects with `fx` ([DECK.TXT](songs/DECK.TXT)) |
| [INVENT.MOD](songs/INVENT.MOD) | an invented tune in A minor, acid | 75 s | one sentence: `play me something dark and acid` ([INVENT.TXT](songs/INVENT.TXT)) |
| [EERIE.MOD](songs/EERIE.MOD) | an invented tune in A minor, acid, slow | 110 s | one sentence: `write me an eerie frosty acid tune` ([EERIE.TXT](songs/EERIE.TXT)) |
| [HAPPY.MOD](songs/HAPPY.MOD) | an invented tune in C, acid | 84 s | one sentence: `write me a happy acid tune`, then effects with `fx` ([HAPPY.TXT](songs/HAPPY.TXT)) |

The first six scripts were typed by hand. The arranger writes such a script from one sentence.

### Sound in DOS: Sound Blaster, AdLib or the PC speaker

The tracker takes the first of the three it finds, and `device sb`, `device adlib`, `device speaker`, `device none` or `device auto` chooses.

| Device | What you hear |
|---|---|
| Sound Blaster 2.0 or later | The samples, mixed: what the `.WAV` render holds. |
| AdLib (OPL2, port 388) | Four FM voices. The card cannot play samples, so each of the kit's nine has an FM instrument made for it, chosen by the sample's name. Slides, vibrato, arpeggio, volume and tremolo follow the song tick by tick. The bass and the acid line are a saw through a closing filter, which FM does not have: their modulator is turned down a step each tick, bright to dull, and a second voice an octave below gives the weight. |
| PC speaker | One square wave. A drum has it for the one to three ticks it lasts (the kick falls in pitch, the others are a rattle), and otherwise the notes that sound take turns, a tick each. |

A module from elsewhere plays on the AdLib and the speaker with the right notes and the wrong sounds: a sample whose name holds none of the kit's names is a plain held tone if it loops and a plucked one if it does not, and its pitch is right only if it is cut to 32 bytes a cycle.

The same song recorded from DOSBox-X through each: [Sound Blaster](docs/heard/happy-sb.mp3), [AdLib](docs/heard/happy-adlib.mp3), [PC speaker](docs/heard/happy-speaker.mp3).

In a script, `play` and `play song` make no sound until a `device` line names one; then they play to the end before the next line is read.

## A whole song from one sentence

```
> write me an acid auld lang syne
  title auld lang syne acid
  make an acid beat at 126 bpm
  =ACID:T126
  make an acid beat at 126 bpm with a fill
  =ACID:T126:!FILL
  make an acid beat at 126 bpm with no kick
  =ACID:T126:-K
  acid c2 c2! c3~ . c2 g2 c2! . c3 c2~ . a#2! c2 g2~ c3! c2
  melody every 1 from 0 c3 . . . . . c3 . c3 . . . e3 . . .
  ...
  order 0 1 2 3 4 5 1 2 3 4 0
a song: auld lang syne as acid at 126 bpm, 6 patterns, an acid line
```

The network is asked three times, for the drums. Everything else is tables and rules (`TRKARR.PAS`):

| Part | Where it comes from |
|---|---|
| Tune and chords | invented if the sentence names none; else `TUNES.TXT`, picked by name; by a shared word such as "christmas", the letters of the sentence choose among the tunes that have it |
| Style | the pattern of `BEATS.TXT` the sentence names, or house |
| Tempo | a number from 60 to 220 in the sentence, or the tune's own |
| Drums | three requests to the beat expert (plain, with a fill, with no kick), copied to the patterns that share them; without `BEAT.BIN`, three lines of the beat language |
| Bass | if the sentence says acid, a riff moved to each bar's chord; else the chord's root on the offbeats |
| Form | riff without the kick, the tune, a breakdown, the tune again, the first pattern to end |

A sentence that names no tune gets one invented. Nothing is learned for this; it is the old rules of the craft: one of nine chord progressions known to work (the canon's C G A E F C F G among them), a rhythm for each bar from a short list, a chord note wherever a half bar begins and scale steps between, and a form of four phrases (a phrase, the phrase again over the next chords, a second phrase that starts higher, the first again ending on the key note). The letters of the sentence are the seed, so the same sentence gives the same tune. Over 200 invented tunes, every note that begins a half bar was a note of its chord, and 46 of 10,651 notes leapt more than a sixth. Three invented tunes are among the demos; the other 197 nobody has heard.

A second small network, `MOOD.BIN`, reads the sentence for the tune's character and writes one short line, such as `P6:R1:T78`: which progression, how busy the tune is (1 long notes to 3 short ones), and the tempo. "sad" gives a slow minor tune of long notes, "epic and fast" a busy one at 150. It is loaded in the beat expert's place for that one question and the beat expert is put back. Without `MOOD.BIN` a few keywords choose instead.

Any sentence that does not speak of a beat (a track, a tempo, a step) is taken as a wish for a song, so `play me something dark and acid` makes one.

`TUNES.TXT` holds Jingle Bells, Silent Night, Joy to the World, Deck the Halls, Auld Lang Syne and God Rest Ye Merry, Gentlemen, a bar a line (`CHORD note:length ...`, lengths in sixteenths). Add a tune there and it can be asked for. A sentence is taken as a request for a song when it says "song" or "carol", names a tune, or starts with the command `song`. 

## Building

| Target | Command |
|---|---|
| DOS, 386 (go32v2) | `ppcross386 -Tgo32v2 -Mtp -O2 -Cp80386 -Fu..\PasTinyAsm TRACKER.PAS` |
| DOS, 386 without a coprocessor (the program in `dist/PASTRK.ZIP`) | `FPC_X=... FPC_SRC=... sh tests/build_dos.sh` |
| Windows 3.1, Delphi 1 | `DCC /B /U..\DELPHI1 TRKWIN.DPR` |
| Linux, for scripts and tests | `fpc -Mtp -Fu../PasTinyAsm TRACKER.PAS` |

Keep `BEAT.BIN`, `MOOD.BIN`, `BEATS.TXT` and `TUNES.TXT` beside the program. The DOS build needs `CWSDPMI.EXE`.

The first DOS command links Free Pascal's stock run-time library, which copies memory through the coprocessor: without one that program prints garbage and stops. `tests/build_dos.sh` compiles the system unit again from the unchanged Free Pascal 3.2.2 sources with `-dOLD_ASSEMBLER`, as the main PasTiny build does, and links against that.

## What has been checked, and what has not

Run `python3 tests/test_beat.py` for the first five rows, and add `--model` for the network scores.

| Check | Result |
|---|---|
| Beat language, Pascal against a Python reference | 5,642 valid lines mean the same, 38 invalid lines refused |
| Lay, save, reload, render | 27 beats, resaved file identical |
| Scripted session without the network | 24 lines, no failures |
| Arranger without the network | four sentences to whole songs, no failures |
| Mixer commands | 11 measured on a pure tone (pitch, level, timing), no failures |
| DOS build under DOSBox-X (386) against the Linux build | `XMASACID.MOD` and `XMASACID.WAV` byte-identical |
| The `TRACKER.EXE` of `dist/PASTRK.ZIP` under DOSBox-X as a 386, coprocessor on and off | `HAPPY` script: `.MOD` identical to the checked-in one, `.WAV` identical to the Linux render; a pattern played through all three devices in both |
| What the AdLib and the speaker are sent (`tests/FMTEST.PAS`) | 8 checks of pitch and timing on a test song, no failures |
| Sound Blaster, recorded from DOSBox-X, against the `.WAV` render | all 84 s of `HAPPY` played; fifteen 0.1 s stretches match the render with correlation 0.80 to 1.00 |
| PC speaker, recorded, against what it was sent | of 2,964 ticks holding a note of 110 to 1000 Hz, 2,851 measured at that pitch |
| AdLib, recorded, against what it was sent | of 2,159 held melody notes, the note is the strongest pitch near it in 1,636 (1,578 in the Sound Blaster recording, by the same measure) |
| AdLib against Sound Blaster, where the energy lies | below 100 Hz 16% against 17%, 100 to 300 Hz 45% against 50%, 300 to 2000 Hz 31% against 27%, above 2000 Hz 8% against 6% |
| The screens, menus and boxes, keys pressed by a script (`keys` lines, `tests/test_beat.py`) | 36 checks of what stands on the screen and what it did to the song and the files, no failures |
| The same key script on `TRACKER.EXE` under DOSBox-X, 386, no coprocessor | 14 screens (two of the opening among them), the saved `.MOD`, the `.WAV` and the printed output byte-identical to the Linux build's |
| Interactive screen under DOSBox-X, keys typed by the emulator | the opening played through, then File menu, Open, a file from the list, F5, a typed command, F8, `quit`: every key taken, 18 s of Sound Blaster sound; the screen saved while it played shows the four channel bars and the song bar moving |
| Windows build | every unit compiles with Free Pascal's Win16 compiler; not linked, not run |

Not checked:

- The repository's owner listened to the WAV renders of the demos and found they sounded good. That is one listener, on the renders: the rebuilt `INVENT` demo (it changed when the mood expert arrived) has not been heard, and nothing has been heard through the Windows code. The owner also listened to the first AdLib and speaker recordings and found the Sound Blaster the better of the two cards: its acid line had a rich bass and the AdLib's was flat. The AdLib's bass and acid instruments were made again for that, and balanced against the Sound Blaster recording by measurement; the AdLib recording above is the new one and has not been listened to.
- The three devices have played only in DOSBox-X. The recordings run 0.4 to 0.5% long for all three alike, which is put down to the recording and not measured further.
- The neon colours have not been seen on a screen: the pictures here are drawn from the screen's letters and colour numbers with the same sixteen colour values the program sends the card, and the emulator ran without a display. The calls are the ones PasTiny's own screen uses.
- How the notes going in look at speed has not been seen by anyone: a script took one picture part of the way, and the emulator run only shows that the show ends and leaves the right song. How long it takes on a real 386 is not measured.
- The emulator's key typing failed on some runs against a ten-line test program too, so the interactive screen has one good run of the new screens to its name; no person has used them yet. The Alt keys and Ctrl-S, Ctrl-Z, Ctrl-O, Ctrl-N have only been pressed by the script, which hands the program their codes, not by a keyboard.
- `no hats` on its own is read as `H/4`, hats every 4 steps; `house beat with no hats` is read rightly. That is the network, and it was so before these screens.
- The Windows `waveOut` code has not run, and the project has not been compiled with Delphi 1 itself. `tests/fpcwin/MMSYSTEM.PAS` is a stand-in written from memory for the Free Pascal check.
- Nothing has run on real hardware.

## How well the network reads

`BEAT.BIN` is the checkpoint at step 6,000 of a run planned for 8,000, stopped there because the score on new wordings had stopped rising. Scored in the integer engine, 300 requests a set, with the guide and the checks on:

| Requests | Right | Refused | Wrong but accepted |
|---|---|---|---|
| Styles, changes and wordings it was trained on | 293 | 4 | 3 |
| Pairs of style and change held out of training | 300 | 0 | 0 |
| Wordings never trained on | 195 | 62 | 43 |

Without the guide the third row is 185 right, 76 refused, 39 wrong. So it combines what it knows, and it recalls wordings more than it reads them: say a thing the way the generator does (`training/gen_beat.py`) and it is nearly always right; say it another way and about one answer in seven is a wrong beat that passes the checks.

### The mood expert

Measured on a first run that kept two words of each of the nine moods out of training (`python3 tests/test_mood.py`, 300 requests a set, integer engine):

| Requests | Whole line right | Chords | Feel | Tempo |
|---|---|---|---|---|
| Trained mood words and wordings | 300 | 300 | 300 | 300 |
| Mood words never trained on ("gloomy", "majestic") | 57 | 59 | 203 | 184 |
| Trained words in wordings never trained on | 233 | 239 | 274 | 274 |

It does not know what a word means unless it was trained on it: for an unseen word the chords are right 59 times in 300, where guessing would give about 33. What it adds over a keyword list is reading the words it knows in sentences it has not seen. The `MOOD.BIN` in this folder is a second run trained on all 85 words, the 18 held-out ones included, so the table above is not a measurement of that file.

## Training

`training/gen_beat.py` makes requests and answers from `BEATS.TXT`; `training/train_beat.py START OUT [STEPS]` fine-tunes `PasTinyMoE/TINY.BIN` with PyTorch and writes a `BEAT.BIN` the integer engine reads.
