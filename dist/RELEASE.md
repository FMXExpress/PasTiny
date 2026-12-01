Ready-to-run packages built from `main`. Each DOS package is self-contained: unzip into an empty directory and run.

| File | What it is | Needs |
|---|---|---|
| `TP7TINY.ZIP` | PasTiny, the original chat program, Turbo Pascal 7 real-mode build | DOS, a 386; no coprocessor needed |
| `TINYPAS.ZIP` | PasTiny, Free Pascal protected-mode build, with `CWSDPMI.EXE` | DOS, a 386; no coprocessor needed; **not yet run on a real one without** |
| `PASASM.ZIP` | PasTinyAsm, the default edition: say what a small DOS program should do and get a `.COM` | DOS, a 386, an XMS driver (HIMEM.SYS) |
| `PASRES.ZIP` | PasTinyAsm, the resident edition for machines without XMS | DOS, a 386, about 590 KB of free conventional memory, a colour card |
| `SPEC100.ZIP` | PasTinyMoE: 100 specialist models and a router; run `EXPERT` and ask in `AUTO` | DOS, a 386, an XMS driver, about 39 MB of disk |
| `DELPHI1.ZIP` | PasTiny for Windows 3.1: `TINY.EXE` built with Delphi 1, its source and `TINY.BIN` | Windows 3.1 or 3.11 |

Notes

- **This release is the whole-number engine.** `TP7TINY.ZIP`, `PASASM.ZIP`, `PASRES.ZIP`, `SPEC100.ZIP` and `DELPHI1.ZIP` no longer use floating point while they think, so a machine without a coprocessor no longer spends its time emulating one. In DOSBox-X as a 386 at 50,000 cycles with the FPU off: PasTiny answered five questions (189 tokens) in 15.7 s against 96.8 s, about 12 tokens a second against 2; the 100 specialists wrote their eleven check answers in 59.4 s against 389.8 s; a PasTinyAsm session of two requests took 11.3 s against 64.4 s. The answers are the same as before.
- **New in this release: `TINYPAS.ZIP` no longer needs a coprocessor.** The earlier package stopped on a Pocket386 with a no-coprocessor message. `TINY.EXE` in it now has the whole-number engine, loads no emulator, and is linked against a Free Pascal run-time library rebuilt so that it does not copy memory through the coprocessor. In the emulator with the FPU off and no emulator file it gives all 60 reference answers at 14.1 tokens a second, against 12.3 for the Turbo Pascal build. It has not yet been run on the Pocket386.
- `TP7TINY.ZIP` is rebuilt too: nothing in it uses floating point any more, so Turbo Pascal's emulator is gone and `TINY.EXE` is 39,472 bytes (was 51,664). Same answers.
- `PASASM.ZIP` and `PASRES.ZIP` have no floating point left at all; the banner says `FPU not used`. The resident edition has about 10 KB more memory free than before.
- `DELPHI1.ZIP` holds `TINY.EXE` (57,088 bytes) built with the Delphi 1 command-line compiler (`DCC /B TINY.DPR`, Delphi Compiler Version 8.0). It has since been run under Windows 3.1 on a Pocket386.
- The times above are from an emulator. On a real Pocket386 (386SX-40, no coprocessor) the project owner then reported 0.6 to 0.7 tokens a second for `TP7TINY`, `PASASM`/`PASRES` and `DELPHI1` and 0.8 for `SPEC100`, against 0.1 to 0.2 with the earlier engine; `TINYPAS` reported that there is no coprocessor.
