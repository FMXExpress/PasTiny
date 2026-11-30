# PasTinyAsm

Say what a small DOS program should do, and get a `.COM` file that does it. It runs on a 386 in real mode.

![The editor with a program built from plain sentences](docs/editor-shapes.png)

You type a sentence, the program on the screen grows by a line, and the `.COM` file is rewritten. Above: "print a triangle of stars with 4 lines", "print the first 4 multiples of 9", and a `repeat 2 times:` block with the blue typing line inside it. F5 runs it without leaving:

![The same program run with F5](docs/editor-run.png)

## XMS streaming edition

[Download PASASM.ZIP](dist/PASASM.ZIP) for the default extended editor. Load HIMEM.SYS or another XMS driver before running MAKECOM. It streams the six original 8-bit experts by projection and supports 180 source lines, a 14,000-byte output buffer, and indexed storage with GET and PUT. The archive includes the editable Go example and its compiled game. Use [PASRES.ZIP](dist/PASRES.ZIP) for the 40-line resident editor on systems without XMS. [Streaming benchmark](experiments/xms/README.md)

When the extended DOS editor sends your request to Tiny, the right sidebar shows the selected expert, live layer activity, character confidence, recent output and generation speed. The last model pass stays visible until the next editor action. F9 captures it; F5 runs the generated program as usual. Scripted runs use the plain transcript.

The extended editor uses the DOS PC speaker for key clicks and robot chatter after each model pass. Each expert has its own pitch and cadence. **F3** toggles sound, **F4** toggles voice, and **Esc** stops playback. Scripted runs are silent.

![The PasTinyAsm neural monitor after translating an English request](docs/editor-monitor.png)


## Exact text arguments

Begin a request with `display the phrase` or `write the sentence` to print the rest of the request literally, including command words and punctuation. These forms accept up to 60 characters. Use a quoted phrase to delimit the text when supplying a separate instruction afterward.

Use one quoted phrase with PRINT or SAY to preserve punctuation and spaces. Close the quotes and use 1–60 characters. For `print the number`, `print out the number` or `show me the number`, the editor directly accepts 0–65535 or a number word from zero to twenty. Invalid values prompt for a whole number.

## Room games and sound lookup

Type **ASK WORLD** in the DOS editor to build a standalone adventure. Name up to 120 rooms, connect their east and west exits by room number (0 means no exit), and choose where the lamp starts. Run the resulting `.COM` from DOS. The player can type `east`, `west`, `look`, `take lamp`, `inventory` and `quit`. The earlier key-tree interview remains available with `ASK adventure`.

For a scripted world, use `WORLD answers.in` in MAKECOM or `WORLDGEN answers.in` from DOS. Put each reply on its own line: new filename without extension, room count, then description, east exit and west exit for each room, then the lamp room. Keep `WORLDGEN.EXE` and `WORLD.DAT` next to MAKECOM. The builder runs as a separate process while MAKECOM releases the resident model and restores it afterward.

Sound requests now try a disk-based example lookup before loading the sound expert. The lookup substitutes the requested quantities, converts seconds to milliseconds, and passes a candidate through the compiler and meaning checks. A missing table, low similarity, conflicting best matches or a rejected candidate sends the request through the existing neural path. On 300 held-out sound requests (generator seed 935), the merged slots editor scored **263/300** exact before lookup and **292/300** with it, with 29 misses recovered and no previously exact answers lost.

In DOSBox-X the previous TP7 build reported **648 bytes** of free conventional heap with a model resident. The new build reported **1,208 bytes**, also the largest free block, before and after a world-building subprocess with XMS caching switched off. The 24,510-byte sound map is read twelve records at a time on the stack. The loader reuses inference scratch memory, and attention projections with disjoint lifetimes share storage. A generated 50-room game occupied **1,046 bytes** and retained the lamp through travel to room 50. These measurements are from the emulator.

To regenerate the data assets, run `python3 tools/soundmap.py` and `python3 tools/worldcore.py` from PasTinyAsm. The latter uses GNU as and ld. BUILD.BAT builds the editor, exporter and world builder with TP7.

## In pictures

All of these are the Turbo Pascal 7 build running under DOS (DOSBox-X); see Limits for how they were captured.

| | |
|---|---|
| ![Typing inside a loop](docs/editor.png) | ![After Enter](docs/editor-added.png) |
| **Up twice** put the blue line inside the loop; "beep" is being typed there. | **Enter** added it: the yellow lines say what the sentence became. |
| ![A sentence typed in the editor](docs/editor-typed.png) | ![Tests, key loops and timers](docs/editor-tests.png) |
| "count to 3" typed inside a block became a loop of its own. | Five one-sentence programs: a test with "otherwise", ask-until, a key loop, a timer, a colour cycle. |
| ![Changing a line](docs/editor-change.png) | ![Cursor inside the line](docs/editor-cursor.png) |
| **F2** takes a line up for changing, in its place. | **Left, Right, Home, End, Del** work inside the line: `I=3` became `I=9`. |
| ![A block deleted](docs/editor-deleted.png) | ![Help](docs/editor-help.png) |
| **Del** on a block's first line removes the whole block. | **F1**. |

From a file, without the editor, the same thing is plain text:

```
C:\ASM> MAKECOM
> make screen flash, play sound
1 make screen flash -> FLASH 3
2 play sound -> BEEP 440 300
wrote OUT.COM 189 bytes, OUT.ASM
> count down from 5 and beep each time then say liftoff
1 count down from 5 and beep each time then say liftoff -> FOR I=5 DOWNTO 1:OUT I:BEEP:NEXT:ECHO liftoff
wrote OUT.COM 234 bytes, OUT.ASM
> quit
C:\ASM> OUT
5
4
3
2
1
liftoff
```

The models never write an instruction. A 380 KB network cannot be trusted to get machine code right, where one wrong character is a wrong program. So the work is shared:

| Step | Done by | What happens |
|---|---|---|
| Split | code | The request is cut into sentences, and those into steps at commas, "and" and "then" |
| Route | code | Each step goes to one of four experts, by its words. A sentence that asks for a loop, a question or a test goes whole to the tasks expert |
| Translate | model | The expert turns the step into one line of a small language: `FLASH 3`, or `FOR I=5 DOWNTO 1:OUT I:BEEP:NEXT` |
| Check | code | The line must compile, the numbers typed must be in it, and any text it prints must be words of the request. Otherwise it is refused, and nothing is written |
| Compile | code | All the lines become 8086 code, followed by the library routines that were used |

Six experts, each a 381,808-byte TINY 2.1 model trained from the general `TINY.BIN`:

| Expert | Writes |
|---|---|
| `SCREEN.BIN` | `CLS`, `FLASH n`, `COLOR n`, `INK n`, `BORDER n`, `GOTO row col`, `HIDE`, `SHOW` |
| `SOUND.BIN` | `BEEP hertz ms`, `SIREN n`, `SCALE`, `WAIT ms`, `KEY`, `REPEAT n` |
| `TEXT.BIN` | `PRINT text`, `NEWLINE`, `NUMBER n` |
| `TASKS.BIN` | whole small programs with loops, keyboard input, arithmetic and tests |
| `SLOTS.BIN` | the same programs, asked with markers in place of numbers and quoted texts |

`ROUTER.BIN` (2,330 bytes) is not an expert: it is the small network that decides which of them gets a request.
| `RECIPES.BIN` | the steps of a named thing, as sentences for the other four |

Two kinds of step skip the model: a step that is already a line of the language, and a step with text in double quotes, which prints that text exactly (`print "Hello, World!"`).

## Building a program in blocks

The program is built a sentence at a time, and the `.COM` file is written again after every change. Words before a colon open a block, and what you type next goes inside it.

**In the editor** (the program started at the keyboard):

| Key | What it does |
|---|---|
| typing, then Enter | adds what you typed at the blue line |
| Up, Down, PgUp, PgDn | move the blue line through the program; it takes the indent of the block it is in |
| Tab, Shift-Tab | jump to the end of the next or the previous block |
| Home, End, on an empty line | go to the top or the bottom |
| F2, or Enter on an empty line | take up the line below for changing: its code appears on the blue line, in its place; change it, or type a new sentence, and press Enter ([during](docs/editor-change.png), [after](docs/editor-changed.png)) |
| Left, Right, Home, End, Del, Backspace, Ctrl-Left, Ctrl-Right | move and correct inside what you are typing ([example](docs/editor-cursor.png)); a long line scrolls sideways |
| Del, on an empty line | delete the line below, or the whole block if that line opens one ([example](docs/editor-deleted.png)) |
| Esc | clear what you typed and leave a line unchanged; while an expert is working, cancel it |
| typing `load name` | take up the program kept in `name.SRC` |
| F5 | run the program and come back; what it left on the screen stays until a key is pressed |
| F1 | help ([screen](docs/editor-help.png)) |
| Alt-X or F10, or typing `quit` | leave |

A changed line goes through the same checks as a new one, and if it is refused the old line stays. The first line of a block can only become another first line of a block (`TIMES 2` to `TIMES 5`, or to `count from 1 to 5`); its closing line follows by itself. Closing lines and `ELSE` cannot be changed.

Every block has its closing line on the screen, so the position alone says where you are: before a block's `END` is inside it, after it is outside. The yellow lines at the bottom show what your last sentence became, or why it was refused.

`MAKECOM file` starts the editor with the lines of a file already entered.

**From a file** (`MAKECOM < file`) the same moves are typed commands, and the output is plain text:

```
> repeat 2 times:
> say hello
> count from 1 to 3:
> print the count
> end
> beep
> end
> say "done"
> show
  1 TIMES 2
  2   PRINT hello
  3   FOR X=1 TO 3
  4     OUT X
  5   NEXT
  6   BEEP 440 300
  7 END
  8 PRINT "done"
   >
```

The commands are `UP`, `DOWN`, `TOP`, `BOTTOM`, `GO n`, `TAB`, `BACK`, `END` (leave the block), `DEL`, `DEL n`, `EDIT n text` (change line n), `LOAD name`, `SAVE`, `SHOW` and `NEW`.

Blocks are opened by code, not by a model, from a small set of wordings:

| You type | Opens |
|---|---|
| `repeat 3 times:` | `TIMES 3 ... END` |
| `count from 1 to 10:`, `count down from 5:` | `FOR X=1 TO 10 ... NEXT`; nested counts use Y and Z; inside, `print the count` gives `OUT X` |
| `forever:` | `FOREVER ... END`; `stop` inside it ends the program |
| `if it is bigger than 5:` (also smaller, not, at least, at most) | `IF A>5 ... END`, about the number last asked for; `else` adds the other branch |
| `if the key is q:` (a letter, a digit, space, enter, escape) | `IF K='q' ... END`, about the key last waited for |
| any opening line of the language, such as `FOR I=1 TO 5:` | itself |

Inside a block, sentences go to the experts as usual, so one-sentence programs from the tasks expert can be nested too. A request is added whole or not at all, and a line that does not fit where it is put ("else" outside an "if") is refused.

## Recipes: say little, get a program

"build an alarm clock" names a thing and says nothing about how. A fifth expert, `RECIPES.BIN`, knows what such a thing consists of and says it in sentences the other experts understand. It is asked for one step at a time, because a whole expansion would not fit in its 128-character window:

```
> build an alarm clock
build an alarm clock:
  = ask for a number and count down from it and wait a second each time
1 ... -> INPUT A:FOR I=A DOWNTO 1:OUT I:WAIT:NEXT
  = play a siren
2 play a siren -> SIREN 2
  = flash the screen 3 times
3 flash the screen 3 times -> FLASH 3
```

Each step is then planned exactly like a sentence typed by hand, so every check on typed sentences applies, and a number in the request that does not turn up in any step refuses the whole request. A recipe is asked for with "build ...", "create ..." or "write a ... program".

It knows 30 recipes (alarm clock, kitchen timer, metronome, traffic light, doorbell, police car, SOS, rocket launch, guessing game, piano, fireworks, star tree, welcome screen and others; the list is in [`training/gen_recipes.py`](training/gen_recipes.py)), some with a number, and three changes: "N times", "with ... at the end", "on a blue screen".

**It recalls recipes; it does not adapt them.** End to end, the request alone against its steps typed by hand, 100 requests per set. Two ways of asking were tried: with the step number and the whole request, and (the one in use) with the step number, the request cut to its core and the first 20 characters of the previous step:

| Set | Same program, first way | Same program, with the previous step |
|---|---:|---:|
| Trained recipes and recipe-with-change pairs, new numbers | 96 | 100 |
| Recipe-with-change pairs held out of training | 33 | 24 |
| Names and request wordings never trained on | 21 | 36 |

- A change moves the steps: "on a blue screen" puts a new step first, so every later step has a new number. For pairs it was trained on the expert gets that right. For a recipe it has only seen without that change, it mostly loses its place: steps go missing or steps from other recipes appear.
- Giving it the previous step was meant to let it say only "what comes next". It made trained requests perfect and did nothing for held-out pairs (33 and 24 of 100 are the same result within the noise of 100 requests). So the trouble is not keeping its place; it has not learned that a change applies to every recipe.
- This is the opposite of the tasks expert, which combines parts it knows at 281 of 300. That expert writes one answer in which the parts stand side by side; here a change has to alter the answer to a different question.
- The remedy is the rule that has held everywhere else in this project: let code do the structure. Have the expert name the recipe, its number and the change, recall the plain steps, and let code wrap, prepend or append. That is not built.
- The second stage is checked only for acceptance: the steps of all 30 recipes, typed by hand, are accepted, and the recipes run under DOS printed the right things, but no test yet compares every recipe's program with what it should be.

![A program built from two recipes, a block and two sentences](docs/demo-listing.png)

Built from "build a welcome screen", "build a rocket launch from 5", a `repeat 2 times:` block with two sentences, "print a triangle of stars with 4 lines" and `say "The End"`. Run with F5:

![That program run](docs/demo-run.png)

## The interviewer: answer questions, get a program

"Make an adventure" says nothing about what happens in it. So, as ELIZA did, the program answers with a question, and each reply decides the next one. Nothing but replies is typed: no block is opened or closed by hand.

![The interviewer asking about the next key](docs/editor-interview.png)

```
> make an adventure
What does the player see first?
> you are in a dark cave, press n for north or e for east
Which keys can they press now?  (Enter if none)
> n and e
What happens when they press n?
> you fall into a pit, game over, stop
What happens when they press e?
> you find a locked door, press o to open it or b to go back
I could not use "press o to open it or...".  Another way?  (Enter: as typed)
> press o for open or b for back
Which keys can they press now?  (Enter if none)
> o
What happens when they press o?
> the door opens and you are free, play a high beep
```

and so on until every key has been dealt with; then "And for any other key?" and the program is whole.

**How it works.** A reply is cut at its commas. A part that starts with a word like `beep`, `play` or `stop` goes to the experts as it is; any other part is text, and goes to them as `say ..., new line`. The questions carry the structure: the keys named become `IF K='n'` blocks, one inside another up to three deep, inside one `FOREVER`, so a key that leads nowhere starts the place again. `KEY`, the blocks and `STOP` are written by rule; the experts write the texts and the sound and screen lines.

**A refused line comes back as a question.** When the checks refuse what an expert wrote, the interviewer shows the words it could not use and asks for another way of saying them. Enter alone prints them exactly as typed, without an expert. Because the interviewer knows a reply is text, it also checks more than a typed `say` can: the line must print all the words of the reply and no others. That caught "that is not on the menu" coming back as `PRINT that is not`, and the second choice was right.

**The questions are a file.** [`ASK.SCR`](ASK.SCR) holds them, as ELIZA's script held its patterns: a `kind` line names a kind of program by the words that ask for it (`adventure game story maze quest`, `menu chooser`) and the lines after it give that kind's questions. Change the wording, or add a kind, without touching the program. `ASK` or `ASK menu` starts an interview too; `cancel` ends one.

**What was tried, before guided writing.** Three programs were built from replies alone and played under DOS ([`evidence/interview/`](evidence/interview/)): the cave (30 lines), a sound menu (20 lines) and a second game with a house, a ghost and a chest (37 lines). All three play as described. Of the 25 texts in the replies, the text expert wrote 20 as first worded (6 of them on a second choice), 1 after rewording, and 4 were printed as typed after Enter. The four it could not write were all long: two "press c for ... or w for ..." lines and two sentences joined by "and". With guided writing (below) the house game goes through without one "Another way?" ([`evidence/slots/HOUSE2.OUT`](evidence/slots/HOUSE2.OUT)).

**What it does not do.** It asks the same questions whatever is said; it does not understand the story. A program is a tree of key presses, with no memory between places, so there is no inventory. The design is still the person's: the interviewer only makes sure nothing about the structure has to be typed.

## Slots and guided writing

Two older ideas, both about not asking the model to do what code does better.

**Slots.** A small network copies badly. Asked to "count from 250 to 4000" the tasks expert, trained on numbers up to about 100, wrote lines the checks refused 296 times in 300. So a second expert for small programs, `SLOTS.BIN`, never sees a number or a quoted text. The program swaps them for markers before it asks and puts the values back into the answer:

```
count from 250 to 4000 and say "all done" at the end      what you type
count from n1 to n2 and say t1 at the end                 what the expert is asked
FOR I=n1 TO n2:OUT I:NEXT:ECHO t1                         what it writes
FOR I=250 TO 4000:OUT I:NEXT:ECHO all done                what is compiled
```

Any number will do, and a quoted text of several words can sit inside a loop or a test, which was not possible before: a quote used to make the program print the text and drop the rest of the request.

**The two experts work side by side.** The first slots expert, used alone, was worse on ordinary requests than the tasks expert (277 against 298 on new wordings). So nothing is taken away: the tasks expert is asked first, exactly as before, and the slots expert is asked when a task has a text in quotes, or when no line of the tasks expert passes the checks.

| 300 requests each | tasks expert alone, as before | slots expert alone, first run | both, as shipped |
|---|---|---|---|
| trained shapes and combinations | 300 | 296 | 300 |
| held-out combinations | 299 | 294 | 299 |
| first held-out wordings | 300 | 300 | 300 |
| new wordings | 298 | 277 | 300 |
| numbers far outside training | 4 | 300 | 300 |
| a text of several words in quotes | 0 | 300 | 300 |

New wordings rose from 298 to 300 because the number check now also reads number words in a task: "for six rounds" written as `TIMES 4` is refused, and the request falls through to a second choice or to the slots expert.

**Number words as digits.** The screen and sound experts are asked "flash 18 times" when you type "flash eighteen times". On new wordings the screen expert went from 297 to 300 and the sound expert from 259 to 261. Text to print is left alone.

**Guided writing.** An expert writes a line a letter at a time. Before each letter is added, the program asks whether the line can still become a valid one: the first word of a statement must begin a word of the language, what `PRINT` prints must be words of the request in their order, and a colon may only follow a whole statement. If not, the expert's next best letter is tried.

- It helps where the expert garbles. Thirty long adventure texts were given to the interviewer ([`evidence/slots/TEXTS.TXT`](evidence/slots/TEXTS.TXT)): unguided, 12 were accepted and 18 came back with "Another way?"; guided, all 30 were accepted. Here the interviewer knows the words to print, so the guide leaves the expert little to decide beyond `PRINT`.
- It does not help where the expert misunderstands. On the screen, sound and text test sets the scores with and without the guide are the same: those errors are a wrong call or the wrong words kept, spelled perfectly. On the text expert's new wordings it is slightly worse in one respect: 113 are right either way, but the 3 lines that used to be refused are now steered into lines that pass, and are accepted wrong.
- Holding back the end of a line made things worse. The first version let a line end only if it passed every check; an expert that wanted to stop then rambled, and the sound expert fell from 259 to 205 on new wordings. The end is never held back now, except while a text the interviewer asked for is unfinished.

`GUIDE OFF` and `GUIDE ON` switch the guide (and the digits) for comparison.

## The router: a two-kilobyte network chooses the expert

Which expert gets a request used to be decided by word lists in the program: "beep", "tone" and thirty other words meant sound, "count", "table" and thirty more meant a small program. Every collision was patched with another word. Now a small recurrent network decides, `ROUTER.BIN`, 2,330 bytes.

**What it is.** A FastGRNN cell (Kusupati and others, 2018) 32 wide. It reads the request a letter at a time, 29 letters in all (every digit is the same letter, and the comma is one), and after the last letter picks one of seven answers: `screen`, `sound`, `text`, `tasks`, `recipes`, `several` (split the sentence and route each step) or `none` (something the program cannot do). Its weights are 8-bit, its state 16-bit fixed point, and its sigmoid and tanh are straight lines, so it uses no floating point and stays in memory beside whichever expert is loaded. [`ROUTER.PAS`](ROUTER.PAS) is 110 lines; [`training/train_router.py`](training/train_router.py) trains it in eight minutes and does the same whole-number sums, and the tests check that the two agree on 300 requests.

**How it compares with the word lists.** 2,000 requests of each kind, right when sent to the class they belong to ([`evidence/router/ROUTING.TXT`](evidence/router/ROUTING.TXT)):

| | word lists | router, same data as the lists | router as shipped, with `none` |
|---|---|---|---|
| trained wordings | 1,992 | 1,995 | 1,992 |
| wordings held back from the router | 1,989 | 1,997 | 2,000 |
| "new" wordings, which the lists had been mended on | 1,990 | 2,000 | 1,993 |
| fresh wordings, written afterwards and new to both | 1,289 | 1,397 | 1,568 |

In the last column the first two sets also hold out-of-scope requests, so they are not the same 2,000 as in the others.

- **On wordings it has met, it is as good as the lists.** A first router, trained without the "new" set, got 1,818 of those 2,000 where the lists got 1,990; but the lists had been corrected against exactly that set. Given the same wordings, the router gets them all.
- **On wordings neither has met, it is better, and unevenly so.** Five routers, differing in width, in what they were trained on and in the run, gave 1,397, 1,516, 1,568, 1,617 and 1,657 of 2,000 on the fresh set, against 1,289 for the lists, which did not recognise a single fresh recipe request ("make me an egg timer").
- **End to end the scores are nearly the same.** Of the twelve test sets, nine are unchanged. Text on trained wordings went from 298 right and 2 accepted wrong to 297 right and 1 accepted wrong ("print the words ... fast" no longer becomes a counting loop, but two requests are now "not understood"); sound on trained wordings went from 300 to 298, both lost to "not understood". Trained recipe requests went from 100 to 99 of 100.

**Where it is worse: saying no.** The lists knew nothing but their own words, so a request with none of them was "not understood". Of twenty hand-written requests for things the program cannot do ("what time is it", "format the disk"), the lists refused 19. A router with no `none` answer sent every one to some expert, and four came back as accepted lines (`HIDE` for "turn off the computer"). Trained with 64 kinds of out-of-scope request as a seventh answer, it refuses 13 of the twenty and 5 are still accepted wrong; a second run refused 15 and let 2 through. That is better than nothing and not as good as the lists.

**How long it takes.** About 22 times as long as the lists: 13.0 ms a request against 0.58 ms, for 300 requests of 39 letters on average in DOSBox-X at the repository's standard 50,000 fixed cycles on an emulated 386, and 83.5 ms against 3.75 ms at 7,800 cycles ([`evidence/router/TIMING.TXT`](evidence/router/TIMING.TXT)). It runs when Enter is pressed, once for the sentence and once for each step, not while typing. A whole single-step request took 1,977 ms at the same setting, nearly all of it the expert writing its line. The inner loop is in assembly; the rest of each unit's arithmetic still goes through Turbo Pascal's 32-bit library and could be made faster. None of this was timed on a real machine.

**Memory.** The default edition, which streams its weights from extended memory, has 298,408 bytes of heap spare with the router in it. The resident edition (no XMS) only fits because there the editor writes straight to colour text memory and keeps no copy of the screen: 1,672 bytes spare.

## Running, the log and extended memory

**Run and come back.** With a model loaded there is no room in 640K to start another program. So F5 (or `RUN` in a script) lets the model go, hands the memory above MAKECOM back to DOS, runs the `.COM` file, then takes the memory back and loads the model again. The program being built is not in that memory, so nothing is lost. A scripted `RUN` refuses a program that waits for the keyboard, because its input would be the rest of the script.

**The program as text.** Beside `NAME.COM` and `NAME.ASM`, every change also writes `NAME.SRC`: the program's lines as the editor shows them, one to a line. `LOAD name` in the editor or a script, or `MAKECOM name.SRC` at the DOS prompt, takes such a file up again, so quitting no longer loses the editable form. It is plain text and can be written in any editor. Its lines are code and are not put to the experts; a file with a line that is not code, a block left open, or more than the editor’s line limit is refused and the program in hand is kept.

**As Turbo Pascal or QBasic.** `EXPORT name PAS` and `EXPORT name BAS` turn `name.SRC` into a Turbo Pascal or a QBasic program by fixed rules; no model takes part. It is a separate small program (`bin/EXPORT.EXE`, 20 KB), so it costs MAKECOM no memory.

```
FOR I=10 DOWNTO 1:OUT I:BEEP:NEXT:ECHO liftoff

for I := 10 downto 1 do begin               FOR I = 10 TO 1 STEP -1
  WriteLn(I);                                 PRINT LTRIM$(STR$(I))
  Beep(440, 300);                             CALL Tone(440, 300)
end;                                        NEXT I
WriteLn('liftoff');                         PRINT "liftoff"
```

- **The Pascal was compiled and run.** Six programs covering arithmetic, loops both ways, nested blocks, tests with `ELSE`, keyboard numbers, key loops with `STOP`, the screen calls, the sound calls and a calculator that mixes typed numbers with single keys were exported, compiled with Turbo Pascal 7 and run beside our own `.COM` files under DOS. What they printed was the same byte for byte; the colour left on the screen was the same (`1E`); the sound program took 61 clock ticks from the `.COM` and 62 from the Pascal. The sources, the exports and the comparison are in [`evidence/export/`](evidence/export/).
- **Numbers are read the way the `.COM` reads them.** The exported Pascal first used `ReadLn`, which holds a whole line back and lost input when a program also read single keys; the calculator showed it. `Ask` now reads digits with the same DOS call as the library. Text typed in quotes also keeps the spaces at its ends in the `.COM`, as it always did in the exports.
- **It is made to match.** The Pascal uses `Crt` for sound, delays and the cursor but writes through DOS, so text keeps the colours already on the screen as it does in the `.COM`; its numbers are `Word`s with checks off, cut to a `Word` where they are printed or compared, so 3 minus 5 is 65534 in both. A Pascal program is about 5 KB where the `.COM` is a few hundred bytes.
- **Turbo Pascal's `Crt` stops with runtime error 200 on a very fast machine.** That is Borland's fault, not this program's, and it happened here until the emulator was slowed to a 386's speed. On a 386 it does not arise.
- **The QBasic has not been run.** No QBasic was to hand. It is checked for form only: numbers are long integers and do not wrap at 65535, waits use the `TIMER` clock, and `SOUND` counts in clock ticks, so timings will be close and not equal.

**The log.** Every request and what became of it, refusals included, is added to `MAKECOM.LOG`. It is the place to look for wordings the experts get wrong; they are what the next training round needs.

**Extended memory.** Changing experts means loading 381,808 bytes. With an XMS driver (HIMEM.SYS) each expert's file is read from the disk once, kept above the first megabyte, and copied down each time it is wanted. `MEM` shows how often experts came from memory and from disk; `XMS OFF` goes back to the disk. Each expert kept takes 373 KB, and all of it is given back when the program ends.

## The language

The language exists because Tiny's window is 128 characters for request and answer together. Raw assembly spends that in three or four instructions; this fits a whole small program in one answer. [`TBC.PAS`](TBC.PAS) is the compiler and has the full description.

```
FOR I=10 DOWNTO 1:OUT I:BEEP:NEXT:ECHO liftoff
INPUT A:IF A>10:ECHO big:ELSE:ECHO small:END
LET S=0:FOR I=1 TO 100:LET S=S+I:NEXT:OUT S
TIMES 3:FOR I=0 TO 7:COLOR I:WAIT 300:NEXT:END
```

| Statement | Meaning |
|---|---|
| the 16 library calls | as in the table above; `BEEP`, `FLASH`, `SIREN` and `WAIT` alone mean `BEEP 440 300`, `FLASH 1`, `SIREN 1`, `WAIT 1000` |
| `OUT n`, `ECHO text` | print a number or a text, and start a new line |
| `LET v=n`, `INPUT v` | set a variable, or read a number from the keyboard |
| `FOR v=n TO n ... NEXT`, `FOR v=n DOWNTO n ... NEXT` | count up or down by one |
| `TIMES n ... END` | do the block n times |
| `FOREVER ... END`, `STOP` | loop without end; end the program |
| `IF n<n ... ELSE ... END` | tests are `=` `<>` `<` `>` `<=` `>=` |
| `REPEAT n` | on a line of its own: run the whole program n times |

`KEY` keeps the key that was pressed in K, and a character in single quotes is its code, so `IF K='q'` tests it. Variables are the letters A to Z, whole numbers from 0 to 65535. A number may be an expression with `+ - * /` and no spaces (`I*100+200`). Statements are separated by colons. A line typed whole must close the blocks it opens; a block that spans lines is opened in block mode. You can type the language yourself; nothing is asked of a model then.

Beside the `.COM` file the program writes a complete `.ASM` listing of the main part, instruction by instruction. The 17 library routines are in [`LIB.ASM`](LIB.ASM), 456 bytes of 8086 code; a program holds only the ones it uses.

## What was measured

**The compiler is exact.** For 12 programs typed in the language (every call, loops both ways, nested blocks, tests, arithmetic, input), the `.COM` file is byte for byte what NASM makes from the program's own listing plus the routines in `LIB.ASM`. 13 invalid lines are refused. Five block-mode sessions, with nesting, navigation, deleting and a refused `ELSE`, and two sessions that change lines in place (including refused changes that must leave the line alone), give the expected outlines and also match NASM.

**The tasks expert combines parts it knows in ways it has not seen.** A request is built from parts: a head (count up, count down, N times, ask for a number, test a number), actions inside it, and an action at the end. Some combinations are held out of training, though every part is trained in other combinations. Scored in the 8-bit runtime, 300 requests per set:

| Set | Right | Refused | Wrong but accepted |
|---|---:|---:|---:|
| Trained shapes and combinations, new numbers and texts | 300 | 0 | 0 |
| Held-out combinations of trained parts | 299 | 0 | 1 |
| The first version's held-out wordings, trained on since | 300 | 0 | 0 |
| Wordings never trained on | 298 | 0 | 2 |

- **Shapes.** About 60: counting with actions, `TIMES` loops, tests on a typed number with one or two actions, tables, multiples, squares, cubes, powers, sums, products, star patterns, colour cycles, tones, timers, and loops that run until a key or a number.
- **Held-out combinations** are 10 of 40 count forms with two actions, 8 of 42 action pairs in a `TIMES` loop, two actions never seen after "that many times", 9 of 42 test-and-action pairs, every "ask and count" with both an each-round and an end action, and every "if ... otherwise" with two actions. The one miss is in the last class.
- **Wordings.** The first version of this expert got 133 of 300 on wordings it had not seen, and each wording was right every time or wrong every time. Training on three to five wordings per part, in place of two or three, brought a fresh unseen set to 298. The two sets are different phrases, so this shows that variety helps, not that any wording will work.
- An earlier training round of this expert got 281 on the held-out combinations and could not write a test with two texts ("say yes if it is 7 otherwise say no") at all, because the generator never produced one. Adding that shape and the bare wording "if it is 7" brought it to the figures above.

**Second choices.** When an expert's first answer fails a check, the planner goes back to the place in that answer where the expert was least sure, takes its second choice there and lets it write on, and does the same for the next two such places. The first answer that passes every check is taken and marked `(second choice)`. One check was added to make this bite: a single call must be about something the step names, so `SHOW` needs "show", "on", "visible" or the like in the step. On the 300 unseen wordings per expert:

| Expert | Before: right / refused / wrong | With second choices | Second choices used | Of those, right |
|---|---|---|---:|---:|
| Screen | 291 / 0 / 9 | 297 / 0 / 3 | 6 | 6 |
| Sound | 207 / 20 / 73 | 259 / 41 / 0 | 55 | 55 |

"take the cursor away" now gives `HIDE`, "repeat the program 5 times" gives `REPEAT 5`, "take a break for two seconds" gives `WAIT 2000`. Trained wordings are unaffected (no second choice was needed in 1,200 of them). The word lists behind the new check are short and hand-written, which is why 21 more sound steps are refused: a refusal is the safe way to be wrong. The text and tasks experts are not helped, because their lines have no single key word to hold them to.

**The three single-call experts** (the table below includes second choices) are exact on trained wordings and unreliable on new ones. Each expert was scored in the 8-bit runtime on 300 fresh steps per set (new numbers, colours and texts every time):

| Expert | Trained wordings | First held-out set, after training on it | New held-out set: right | refused | wrong but accepted |
|---|---:|---:|---:|---:|---:|
| Screen | 300 of 300 | 300 of 300 | 297 | 0 | 3 |
| Sound | 300 of 300 | 300 of 300 | 259 | 41 | 0 |
| Text | 298 of 300 | 299 of 300 | 113 | 3 | 184 |
| All | 898 of 900 | 899 of 900 | 669 | 44 | 187 |

How this came about. The first version was trained on fixed phrases and scored 790 of 900 on a held-out set, with 108 valid calls for the wrong thing ("make the cursor invisible" gave `SHOW`). For this version those wordings went into training, the phrase lists became combinable patterns (about 4,800 distinct screen wordings where there were about 60), and a fresh held-out set was written. Every earlier failure is now right. The fresh set shows the same weakness again:

- **An expert's first answer to a wording is either always right or always wrong.** Before second choices, "take the cursor away" gave `SHOW` every time, "repeat the program 5 times" gave `SIREN 5` and "take a break for two seconds" gave a beep: 269 such answers in 900. Words the expert has never seen ("program", "break") are not understood from their meaning. Second choices and the key-word check now put most of the screen and sound ones right or refuse them.
- **The text expert's low score has one cause.** It cannot tell wrapping words it has not met from the text itself: "display the phrase hello" prints "the phrase hello", "show me hello" prints "me hello". Quotes avoid this: `display the phrase "hello"`.
- **The checks help where they apply.** The refusals are wrong calls they caught.

So more wordings make the experts right on more phrasings, but do not make them understand new ones. The plan is printed before anything runs, so a wrong call is visible. [`training/gen_asm.py`](training/gen_asm.py) holds all the wordings; `tests/test_asm.py --models --show` lists the wrong calls.

**No floating point.** The engine works in whole numbers only, as PasTiny's does (see [the parent README](../README.md#fpu-disabled-the-all-integer-engine)), and the panel and the clock were changed to match, so nothing in the program uses a coprocessor or Turbo Pascal's emulator, which is no longer linked in. The banner says `FPU not used`. Old and new write the same lines for the 3,000 requests of the score sheets and for the DOS transcripts. In DOSBox-X as a 386 at 50,000 cycles with the FPU off, a session of two requests took 11.3 s from start to finish against 64.4 s. The program is 7.6 KB smaller and has about 10 KB more memory free: the resident edition had 1,624 bytes of heap left with a model loaded and now has 11,576. `/DOLDGLUE` builds the earlier engine. Those are emulator figures. On a real Pocket386 (386SX-40, no coprocessor) the project owner reported 0.6 to 0.7 tokens a second, against 0.1 to 0.2 with the earlier engine.

**Under DOS.** `bin/MAKECOM.EXE` is the Turbo Pascal 7 build (93,504 bytes, the default streaming edition). In DOSBox-X with an emulated FPU it ran four request files, and every program it wrote was then run. What each printed is in [`evidence/OUTPUTS.TXT`](evidence/OUTPUTS.TXT).

| Request | The program printed |
|---|---|
| count down from 5 and beep each time then say liftoff | 5 4 3 2 1 liftoff |
| ask for a number and print its double (typed 21) | 42 |
| print the 7 times table | 7 14 21 ... 70 |
| add up the numbers from 1 to 100 | 5050 |
| count down from 4 and beep each time then play a siren (a held-out combination) | 4 3 2 1 |
| ask for a number and say yes if it is 7 otherwise no (typed 7, then 3) | yes, then no |
| count from 9 to 3 | refused: the expert wrote `TO`, and that loop would not run |
| the block session shown above | hello 1 2 3 hello 1 2 3 done |
| ask for a number and print its double, then an if/else block (typed 21, then 3) | 42 big, then 6 small |
| forever: wait for a key; if the key is q: stop; say again (keys a, b, q) | again again |
| a count inside a count, edited with TOP, GO and DEL | next next next |
| a loop whose count and body were changed with EDIT | yo yo yo |

- Transcripts: [`evidence/lang/TASKS.LOG`](evidence/lang/TASKS.LOG) (sentences), [`evidence/blocks/BLOCKS.LOG`](evidence/blocks/BLOCKS.LOG) (block sessions), [`evidence/lang/LANG.LOG`](evidence/lang/LANG.LOG) (seven programs typed in the language: arithmetic, nested tests, loops ending at 0 and at 65535, zero counts), [`evidence/FPU.LOG`](evidence/FPU.LOG) (single calls).
- The earlier checks still pass: `COLOR 1` leaves `1F` in screen memory, `WAIT 2000` takes 36 clock ticks (1.98 seconds), a 12-step program using every screen call ends with the right colours.
- **The editor** cannot be driven from a file, so the emulator typed into it, starting from a four-line program: Up, Up, `beep`, Enter put `BEEP 440 300` inside the loop (the pictures above, and the listing it wrote); Home, Del removed the whole loop and left one line; Home, F2, Backspace, `5`, Enter changed `TIMES 2` to `TIMES 5` in place; on line 2, F2, Home, Right six times, Del, `9`, Enter changed `FOR I=3` to `FOR I=9` in the middle of the line; typing `bep`, Left, `e`, Home, `x`, Del, End, Backspace, `p` left `xeep`, as it should; F1 showed the help page. That is all that was tried: Tab, PgUp, PgDn, Ctrl-Left and Ctrl-Right, sideways scrolling of a long line, scrolling of a long program and Esc during an expert's work were not.
- On an emulated 386 without an FPU, a countdown request and a block gave a program that printed 3 2 1 liftoff hi hi ([`evidence/NOFPU.LOG`](evidence/NOFPU.LOG)).

## Limits

- The pictures in `docs/` are not photographs of a monitor. DOSBox-X's window stayed black on the virtual display used here, so a helper saved the text screen and the BIOS font from inside the emulator and `tools/screenshot.py` drew them. The editor saves its own screen when F9 is pressed, which is how its pictures were taken; after F5 that screen is a copy of what the program left in screen memory. The emulator's typing command could not type a colon, so the pictures start from a program loaded with `MAKECOM file`.
- The flash and the sounds were not seen or heard: DOSBox-X ran without a display or sound device. What was checked is that the programs finish, take the right time and leave the right colours in screen memory. Nothing was run on real hardware.
- The screen routines write to colour text memory at `B800:0000` and assume 80 by 25. Delays use BIOS interrupt 15h function 86h (AT-class machines).
- Text without quotes is small letters and digits only, and a text with "and" or "then" in it is split into two steps. Use quotes.
- A step holds 72 characters, a line 80, a text 60, and a program 180 lines, 14,000 bytes and 48 texts in the default XMS build. An interview goes three keys deep, with six keys in one place; the second game above, at 37 lines, is about as large as an adventure gets.
- In a single call the numbers check only looks at numbers typed as digits: "beep for five seconds" is not checked against the 5. In a small program number words from two to twenty are checked too.
- The package no longer fits one floppy: with six experts and the exporter it unpacks to 2,466,820 bytes. Without `TASKS.BIN` (and with a three-entry catalog) the program still runs, at about 1.2 MB, which does fit.
- The slots expert was trained once more after the table above was begun (10,000 steps, 0 and 1 no longer slotted) and that second run was only measured together with the tasks expert, not alone.
- Markers are `n1` to `n6` and `t1` to `t3`: a request has at most six numbers from 2 up and three quoted texts, and a quoted text inside a task cannot hold a colon.
- The tasks expert knows about 30 program shapes. A request outside them gets a wrong line or a refusal; it does not reason about new logic.
- Variables are unsigned 16-bit; arithmetic wraps, and dividing by zero ends the program with the DOS divide message.
- The program needs about 590 KB of free conventional memory, and 360 bytes of heap remained in the TP7 text-binding smoke test with a model loaded. Slots and guided writing were paid for by putting the network's work vectors on the heap at their real sizes (5 KB) and by turning off stack checks in every unit but the main program. To make room for the interviewer the help text moved into `MAKECOM.HLP`, a stored line went from 120 characters to 80 (none can be longer than 66) and the model file buffer was halved; the stack was raised to 20 KB for the recipe path. Its copies of the engine units are cut to the one model shape it uses and to 8 catalog entries, which is where the room came from.
- Block openers are a fixed set of wordings read by code. Without the colon, "repeat 3 times" still means the whole program.
- The editor shows the code, not your sentences, so a line taken up for changing shows its code. The cursor moves inside the line being typed, but typing always inserts; there is no overwrite mode. It assumes an 80 by 25 text screen.
- One run of the typed change test stalled in the emulator and three repeats of the same keys did not; I could not find a cause in the program.
- The router was chosen among its training runs by the wordings held back from it, not by the fresh set or the twenty out-of-scope requests; those two are where the runs differ most. The fresh wordings and the out-of-scope requests were written by the author of everything else.
- The router's times are from an emulator; no real 386 was used.
- In the resident edition the editor writes to colour text memory at `B800:0000` directly, so a monochrome card is not served there. The default streaming edition is unchanged. `PASASM.ZIP` and `PASRES.ZIP` carry the router; the other packages in `dist/` hold earlier builds, which still route by word lists.
- `bin/MAKECOM.EXE` was built with a Turbo Pascal 7 copy whose runtime differs slightly from the one used for the other executables in this repository.
- One training run per expert and version; the scores above are from those runs.
- The new held-out set was written by the same author as the training wordings, so it is easier than what a stranger would type.

## Build, test, train

```
python3 tools/buildlib.py                     LIB.ASM -> LIB.INC (needs NASM)
fpc -Mtp -B MAKECOM.PAS                       host build for testing
python3 tests/test_asm.py ./MAKECOM           compiler against NASM
python3 tests/test_asm.py ./MAKECOM --models  plans, refusals and expert scores
TPC /B /DXMSSTREAM;GAMEARRAY MAKECOM.PAS      the default DOS editor (BUILD.BAT)
TPC /B EXPORT.PAS                             the exporter
```

To retrain an expert (PyTorch, 35 to 55 minutes on one CPU core), then rewrite the catalog:

```
python3 training/train_asm.py screen ../PasTinyMoE/TINY.BIN SCREEN.BIN 6000
THREADS=4 python3 training/train_asm.py tasks ../PasTinyMoE/TINY.BIN TASKS.BIN 8000
THREADS=4 python3 training/train_asm.py slots ../PasTinyMoE/TINY.BIN SLOTS.BIN 10000
python3 training/train_router.py ROUTER.BIN 32 8000        the router; ROUTER.BIN.TXT becomes tests/ROUTER.TXT
python3 tools/package.py
```

To add a routine: write it in `LIB.ASM` with its `;;` header line, run `tools/buildlib.py`, add wordings for it to `training/gen_asm.py` retrain that expert, and retrain the router (`training/train_router.py`), which learns the new wordings from the same file.

The task shapes and their held-out combinations are in [`training/gen_tasks.py`](training/gen_tasks.py).

`TNYNET.PAS`, `TNYSYS.PAS` and `EXPCAT.PAS` are copies of the PasTinyMoE engine units. `tests/attr.asm`, `tests/ticks.asm` and `tests/snap.asm` are the helper programs used for the DOS checks and the pictures.
