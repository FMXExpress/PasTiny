# PasTiny

A Pascal port of [TINY 2.1](https://github.com/WollyMonjac/Tiny-2.1), a small character-level question-answering transformer for DOS.

- Default integer inference engine; original float engine with `FLOATMATH`.
- DOS neon interface, neural monitor, PC-speaker voice, and plain text mode.
- Free Pascal native host and 32-bit DOS builds; TP7/BP7 build commands supplied.
- Unchanged upstream model and reference implementation retained for comparisons.

## Project guide

| Project | Where it runs | What to try |
| --- | --- | --- |
| [PasTiny](#run-on-dos) | 386 DOS or native Linux | Ask the original Tiny model a question. The DOS edition has a neon text interface, a live neural monitor and PC-speaker chatter. Start with [TP7TINY.ZIP](dist/TP7TINY.ZIP) for a 386 without a coprocessor. |
| [Delphi 1 edition](delphi1/README.TXT) | Windows 3.1 | Run the same model in an 80×25 Win16 chat window with the monitor and voice. |
| [Modern Pascal editions](delphi13/README.md) | Delphi 13 or Free Pascal | Run `TinyConsole` for terminal chat, build `TinyChat` for Windows VCL, or open `TinyChatFMX` for the FireMonkey interface with PasClaw’s dark theme. |
| [PasTinyMoE](PasTinyMoE/README.md) | 386 DOS | Ask a question in `AUTO` to route it among 100 specialists, with original Tiny as the fallback. Use `LIST` and `USE` to pick one yourself. [SPEC100.ZIP](PasTinyMoE/dist/SPEC100.ZIP) |
| [PasTinyJev](PasTinyJev/README.md) | 386 DOS | Give the support-triage model a message and ask for a yes/no probability, a choice or a score. The edition fits on a [1.44 MB floppy image](PasTinyJev/dist/JEV1.IMG). |
| [PasTinyAsm](PasTinyAsm/README.md) | 386 DOS | Describe a small DOS program one instruction at a time, edit the generated program and press F5 to run the resulting `.COM` file. [PASASM.ZIP](PasTinyAsm/dist/PASASM.ZIP) |
| [Hand-written networks](PasTinyMoE/handwritten/README.md) | PasTinyMoE and PasTinyJev runtimes | Explore weights that implement algorithms directly, including word reversal, ROT13, number comparison and addition. |

### Screenshots from DOSBox-X

![PasTiny DOS conversation and live neural monitor](docs/screenshots/pastiny.png)

PasTiny’s Turbo Pascal 7 DOS build, captured from the VGA text buffer with its neon palette.

| PasTinyMoE routes two questions | PasTinyJev scores a billing message |
| --- | --- |
| [![SPEC100 answers Lima with original Tiny, then loads Debugger Vocabulary for a breakpoint question](docs/screenshots/moe-neon.png)](docs/screenshots/moe-neon.png) | [![PasTinyJev assigns a billing probability of 0.9826 to “I was charged twice this month”](docs/screenshots/jev.png)](docs/screenshots/jev.png) |

| PasTinyAsm editor | Running the program with F5 |
| --- | --- |
| [![DOS editor showing a triangle, multiples of nine and a repeat block](PasTinyAsm/docs/editor-shapes.png)](PasTinyAsm/docs/editor-shapes.png) | [![Output of the program built in the PasTinyAsm editor](PasTinyAsm/docs/editor-run.png)](PasTinyAsm/docs/editor-run.png) |

## Run on DOS

For a 386 without a coprocessor, use **[TP7TINY.ZIP](https://github.com/FMXExpress/PasTiny/raw/refs/heads/main/dist/TP7TINY.ZIP)**: the Turbo Pascal 7 real-mode build, whose engine works in whole numbers only. It has passed all 60 reference answers with the FPU enabled, plus the five-question benchmark with `fpu=false`, and it runs on a physical Pocket386 at 0.6 to 0.7 tokens a second ([measurements](#on-a-real-pocket386)). No CWSDPMI or WMEMU387 file is needed for this build.

For the Free Pascal 32-bit DOS build, download [TINYPAS.ZIP](https://github.com/FMXExpress/PasTiny/raw/refs/heads/main/dist/TINYPAS.ZIP) and extract it into a DOS directory. The archive is flat and **every entry uses uppercase 8.3 filenames**. It includes the Pascal integer and float executables, unchanged model, runtime files, Pascal source, and build commands. `TINY.EXE` in it needs no coprocessor and no emulator file; it was the faster of the two DOS builds in the emulator (14.1 tokens a second against 12.3 for Turbo Pascal, FPU off, 50,000 cycles).

```dos
TINY 0
TINY 0 /P
TINY /BENCH > BENCH.TXT
```

Keep `TINY.BIN` in the working directory and `CWSDPMI.EXE` beside the DOS executable. `WMEMU387.DXE` is needed only by `TNYFLT.EXE`, the floating point build.

**Why the Free Pascal build used to die without a coprocessor, and what changed.** On a Pocket386 the earlier `TINYPAS.ZIP` reported that there is no coprocessor and stopped. Two things needed one. The program loaded Free Pascal's coprocessor emulator, whose set-up fails on that machine. And Free Pascal's own run-time library copies every block of memory longer than 36 bytes, strings included, through the coprocessor. Now the integer build has no floating point in the engine, the monitor, the clock or the benchmark printout; it no longer loads the emulator; and it is linked against a run-time library whose system unit is compiled again from the unchanged Free Pascal 3.2.2 sources with `-dOLD_ASSEMBLER`, which makes it copy memory with ordinary instructions. In DOSBox-X as a 386 with the FPU off and no emulator file present it gives all 60 reference answers. A handful of coprocessor control instructions remain in Free Pascal's start-up code (they set the coprocessor up and compute nothing). **The rebuilt program has not yet been run on the Pocket386.**

The repository root `TINY.EXE` is the original Turbo C reference executable. The new Pascal builds are [`BIN/DOS/TINY.EXE`](BIN/DOS/TINY.EXE) (integer) and [`BIN/DOS/TNYFLT.EXE`](BIN/DOS/TNYFLT.EXE) (float). `TINYPAS.ZIP` contains only the Pascal executables.

## Build and test on Linux

Install Free Pascal 3.2.2, GCC, Make, and Python 3:

```sh
make host
make test
./build/int/TINY 0 /P
./build/int/TINY /BENCH
```

A static x86-64 Linux build and model are also included in `BIN/LINUX`.

The released Free Pascal DOS programs are built by `tests/build_fpcdos.sh`, which runs the DOS compiler under DOSBox-X and rebuilds the run-time units described above (set `FPC_DOS` to an unpacked Free Pascal 3.2.2 for DOS and `FPC_SRC` to its sources). `BUILDFPC.BAT`, and `make go32v2` with a cross compiler, link the stock run-time library: those programs work, but need a coprocessor. The CPU flag is `-Cp80386`.

`BUILD.BAT` supplies Turbo Pascal 7 and Borland Pascal 7 real-mode and BP7 protected-mode commands. Keep `TNYUI.INC` with the Pascal units. Turbo Pascal 7 real mode is now verified; BP7 protected mode remains unverified. To reproduce the TP7 checks with your own compiler files:

```sh
TP7_DIR=/path/to/compiler/bin make test-tp7
```

## Validation and benchmarks

Both Pascal engines match **60/60 reference answers on Linux and DOSBox-X**. The actual Borland Turbo Pascal 7 real-mode integer and float builds also match 60/60; the classic integer ASM and NOASM variants are compared separately. Debug and NOASM host builds pass; malformed model errors match C. Screen dump comparisons pass outside the documented clock/speed/version cells, and 279 deterministic sound events match.

DOSBox-X 2025.02.01, normal core, emulated 386, **50,000 fixed cycles**, 16 MB. Every executable runs in plain mode with the same input within each comparison. A shared external timer measures the complete process, including startup, model loading, and output. All timed runs returned the expected answers.

### FPU enabled

Five questions, 189 character tokens per run; median of three runs. Average seconds per answer is the median whole-program time divided by five.

![FPU-enabled comparison: FPC integer is fastest at 2.62 seconds per answer, followed by TP7 integer ASM at 3.06 seconds.](BENCH/FPUON.SVG)

| Version | Average seconds/answer | Tokens/second |
|---|---:|---:|
| FPC integer | 2.62 | 14.434 |
| TP7 integer ASM | 3.06 | 12.367 |
| FPC float | 4.70 | 8.046 |
| Original C | 9.06 | 4.170 |
| TP7 integer, pure Pascal | 9.63 | 3.926 |
| TP7 float | 10.73 | 3.523 |

### FPU disabled: the all-integer engine

The default engine now does everything in whole numbers. Before, only the dot products were integer; the scaling between layers, the normalising and the attention weights were floating point, and without a coprocessor those library calls were most of the time. Same settings as the table below, same build of the program with and without the change, one run each:

| Engine (Turbo Pascal 7, no FPU) | One question, 34 tokens | Five questions, 189 tokens | Tokens/second |
|---|---:|---:|---:|
| All-integer (default) | 2.97 s | 15.65 s | 12.07 |
| Integer dot products, floating point between (`/DOLDGLUE`) | 17.35 s | 96.76 s | 1.95 |

That is about six times faster without a coprocessor, and the same speed as with one (15.62 s for the five questions with the FPU on, against 15.33 s for the old engine). All 60 reference answers are unchanged in every build. Start-up needs no floating point either: the exponential table is in the program (`EXPTAB.INC`) and the file's scales are taken apart bit by bit. The figures below this section were measured before the change and are kept as they were. Emulator figures, not Pocket386 measurements; raw logs in [BENCH/INTGLUE.TXT](BENCH/INTGLUE.TXT).

#### On a real Pocket386

The project owner ran the Preview 4 packages on a Pocket386 (a 386SX at 40 MHz without a coprocessor) and reported the speed each program showed:

| Program | Package | Floating point engine before | Whole-number engine |
|---|---|---:|---:|
| PasTiny | `TP7TINY.ZIP` | 0.1 to 0.2 tokens/s | 0.6 to 0.7 tokens/s |
| PasTinyMoE, 100 specialists | `SPEC100.ZIP` | 0.1 to 0.2 | 0.8 |
| PasTinyAsm | `PASASM.ZIP` / `PASRES.ZIP` | 0.1 to 0.2 | 0.6 to 0.7 |
| PasTiny for Windows 3.1, run under Windows 3.1 | `DELPHI1.ZIP` | 0.1 to 0.2 | 0.6 to 0.7 |
| PasTiny, Free Pascal build | `TINYPAS.ZIP` | | the earlier package reported no coprocessor and stopped; the rebuilt one has not been run there yet |

So the real machine is four to six times faster than it was, close to the factor of six the emulator gave. The emulator's absolute speed was far too high, about 12 tokens a second at its 50,000-cycle setting against well under 1 on the machine, so its figures on this page are good for comparing engines and not for predicting a Pocket386. This is also the first run of the Delphi 1 program on real hardware: Windows 3.1 on the same Pocket386. These are figures read off the screen as reported; no logs from the machine are in the repository.

PasTinyMoE and PasTinyAsm have the same engine. In the same emulator without a coprocessor, the 100-specialist program wrote its eleven check answers (210 letters) in 59.4 s of answering time against 389.8 s, and PasTinyAsm ran a two-request session from start to finish in 11.3 s against 64.4 s; both give the answers they gave before. PasTinyAsm has no floating point left anywhere, so Turbo Pascal's emulator is no longer part of it. The Delphi 1 port has it as well: its unit gives the 60 reference answers on the host with range and overflow checks on, and `TINY.EXE` (57,088 bytes) is rebuilt with Delphi 1, but it has still not been run under Windows 3.1, where its two new assembler routines would run for the first time. Not converted: the Free Pascal DOS build (`BIN/DOS`, `TINYPAS.ZIP`), which was not rebuilt.

### FPU disabled

One run per version of **“what is 7 times 8”**, 34 character tokens. This shorter workload keeps the software-float runs practical. These are seconds for that single question, not the five-question averages above.

![No-FPU comparison: TP7 integer ASM takes 17.47 seconds, pure Pascal integer 23.44 seconds, original C 245.99 seconds, and TP7 float 274.45 seconds.](BENCH/FPUOFF.SVG)

| Version | Seconds for the test question | Tokens/second |
|---|---:|---:|
| TP7 integer ASM | 17.47 | 1.946 |
| TP7 integer, pure Pascal | 23.44 | 1.451 |
| Original C | 245.99 | 0.138 |
| TP7 float | 274.45 | 0.124 |

**TP7 integer ASM was 14.1× faster than the original C executable and 15.7× faster than TP7 float without an FPU.** Built-in software floating point supplies compatibility; the integer engine and assembly dot products provide the main speed gain. The FPC integer build was fastest with the FPU enabled.

These are **emulator comparisons, not physical Pocket386 timing predictions**. The FPU-on and FPU-off workloads differ, so compare versions within each table. The earlier `/BENCH` results in [REPORT.TXT](REPORT.TXT) use different settings and exclude startup; they are not directly comparable to this complete-process measurement.

[Raw CSV](BENCH/BENCH.CSV), [methodology](BENCH/README.TXT), [per-run logs and executable checksums](BENCH), and [chart generation script](BENCH/PLOT.PY) are included. SVG and PNG versions of both charts are available in `BENCH`; regenerate them with `python3 BENCH/PLOT.PY` after installing Matplotlib. Every benchmark asset and path component uses an 8.3 filename.

The TP7 real-mode integer build also passes the separate five-question no-FPU benchmark (189 tokens, `FPU found: no`) and no longer contains floating point or Turbo Pascal's emulator (the program went from 51,664 to 39,472 bytes). The **FPC go32v2** integer build now passes the 60 questions with `fpu=false` and no emulator file; stock FPC `Emu387`, which the float build still uses, returns NaN in this emulator. Pentium hardware, BP7 DPMI, 16-bit FPC, and Windows host builds remain unverified; for the Pocket386 see [the measurements above](#on-a-real-pocket386). See [REPORT.TXT](REPORT.TXT) for the earlier validation details and [test evidence](tests/evidence).

## Documentation and attribution

See [README.TXT](README.TXT) for options, keyboard controls, runtime requirements, and build details. The full source checkout also contains host tests and Git metadata with long filenames; the DOS distribution `TINYPAS.ZIP` uses 8.3 names throughout.

Based on TINY 2.1 revision `1d5cf54677addf188a090ca1c91acb3d02989a1d`. Upstream files retain their original attribution; [ORIGINAL.TXT](ORIGINAL.TXT) is its original documentation. This repository's MIT license covers its contributions and does not change the terms of upstream or third-party files. Upstream has no project license file; no additional rights over its model or C reference are asserted here. Runtime notices are in `BIN/DOS`.

## Delphi 1 / Windows 3.1

[`delphi1/`](delphi1/) is a Windows 3.1 port for Delphi 1 ([DELPHI1.ZIP](https://github.com/FMXExpress/PasTiny/raw/refs/heads/main/dist/DELPHI1.ZIP) has `TINY.EXE` built with Delphi 1, the source and `TINY.BIN` in one archive): the same network file, answers, neon screen, neural monitor and PC-speaker voice, drawn in a window. It uses the integer engine with 8086 assembler kernels by default, with `/FLOAT`, `/BENCH` and `/IN=`/`/OUT=` file mode. Open `TINY.DPR` in Delphi 1, or run `DCC TINY.DPR`, then put `TINY.EXE` next to the root `TINY.BIN`.

Its network unit gives the same 60 reference answers as `TINY.C` when built with Free Pascal in TP mode, and the whole program compiles and assembles for Win16 with Free Pascal's i8086 compiler. It builds with Delphi 1's own command-line compiler (`DCC /B TINY.DPR`, Delphi Compiler Version 8.0). **It has not yet been run on Windows 3.1**; see [delphi1/README.TXT](delphi1/README.TXT).

## Delphi 13 and modern Free Pascal

The [modern Pascal edition](delphi13/) includes Delphi 13 FireMonkey and Windows VCL chat applications and a shared console project for Delphi and FPC in Delphi Unicode mode. The native Linux console passes the 60-question reference suite with both the integer and float engines.

## PasTinyMoE

[Download the complete 100-expert DOS edition](PasTinyMoE/dist/SPEC100.ZIP). Extract the archive and run `EXPERT`. On 1,381 in-scope evaluation prompts, automatic routing selected the intended expert 1,381 times and generated 1,159 exact answers. The questions use new wording for topics covered in training. [All 100 scores and example questions](PasTinyMoE/specialists/batch100/scorecard.md)

**SPEC100 AUTO falls back to the original Tiny model when no expert matches.** Replaying the original 60 questions under DOS raised exact matches from 3/60 to 50/60. Tiny answered all 47 unmatched questions correctly. Specialists handled the other 13 and answered three correctly.

The [PasTinyMoE runtime and downloads](PasTinyMoE/) add manual and keyword-based model selection to a separate TP7 executable. The three-file FAT12 edition and 100-file SD edition use one resident model. Both currently ship labeled copies of the general model for capacity and recovery testing.

The [three trained pilot specialists](PasTinyMoE/specialists/) are available separately in [SPEC3.ZIP](PasTinyMoE/dist/SPEC3.ZIP).

The [four-expert SD edition](PasTinyMoE/dist/SPEC4.ZIP) adds [Word Bench](PasTinyMoE/specialists/wordbench/) for eight common adjectives.

The [five-expert SD edition](PasTinyMoE/dist/SPEC5.ZIP) includes [PC Workbench](PasTinyMoE/specialists/pcbench/) and a TP7 coprocessor status command.

[Download the eight-expert SD edition](PasTinyMoE/dist/SPEC8.ZIP) or see the [100-expert plan and progress](PasTinyMoE/docs/expert-plan.md).

The [nine-expert SD edition](PasTinyMoE/dist/SPEC9.ZIP) adds [Punctuation](PasTinyMoE/specialists/punctuation/).

The [ten-expert SD edition](PasTinyMoE/dist/SPEC10.ZIP) adds [Synonyms](PasTinyMoE/specialists/synonyms/) with separate routing for definitions and substitutions.
