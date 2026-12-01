#!/bin/sh
# Build the Free Pascal DOS programs (build/dos/TINY.EXE, build/dosfloat/TNYFLT.EXE)
# with the DOS compiler itself, run under DOSBox-X.
#
#   FPC_DOS  an unpacked Free Pascal 3.2.2 for DOS: the directory that holds
#            bin/go32v2 and units/go32v2 (basedos.zip and aslddos.zip from
#            dos322full.zip)
#   FPC_SRC  the Free Pascal 3.2.2 sources: the directory that holds rtl/
#
# TINY.EXE is linked against a run-time library whose system unit is compiled
# again from the unchanged sources with -dOLD_ASSEMBLER.  The stock unit copies
# memory blocks of more than 36 bytes through the coprocessor (fild/fistp), so
# every longer string came out wrong, or the program died, on a 386 without
# one.  With the switch it copies with REP MOVS.  The units that depend on it
# (go32, strings, dos) are compiled again to match.  TNYFLT.EXE, the floating
# point build, uses the stock library and the emulator as before.
set -eu
cd "$(dirname "$0")/.."
: "${FPC_DOS:?Set FPC_DOS to an unpacked Free Pascal 3.2.2 for DOS}"
: "${FPC_SRC:?Set FPC_SRC to the Free Pascal 3.2.2 source directory}"
dosbox=${DOSBOX_X:-dosbox-x}
root=$(pwd)
mkdir -p build
stage=$(mktemp -d "$root/build/fpcdos.XXXXXX")
mkdir "$stage/FPC" "$stage/RTL" "$stage/RTLNEW" "$stage/SRC" "$stage/FLT"
cp -r "$FPC_DOS/bin" "$FPC_DOS/units" "$stage/FPC/"
for d in go32v2 inc i386; do cp -r "$FPC_SRC/rtl/$d" "$stage/RTL/"; done
for f in prt0.o exceptn.o fpu.o; do cp "$stage/FPC/units/go32v2/rtl/$f" "$stage/RTLNEW/"; done
for d in SRC FLT; do cp TINY.PAS TNYNET.PAS TNYSYS.PAS TNYUI.INC EXPTAB.INC "$stage/$d/"; done
cat > "$stage/BUILD.CON" <<'CON'
[sdl]
output=surface
[dosbox]
memsize=64
[dos]
lfn=true
ver=7.1
[cpu]
core=normal
cputype=386
cycles=max
[mixer]
nosound=true
CON
# DOS takes 127 characters on a command line, so the options are in a file
printf '%s\r\n' -O2 -Ur '-FuC:\RTLNEW' '-FuC:\RTL\GO32V2' '-FuC:\RTL\INC' \
  '-FiC:\RTL\INC' '-FiC:\RTL\I386' '-FiC:\RTL\GO32V2' '-FEC:\RTLNEW' > "$stage/RTL.CFG"
P='-Mtp -O3 -Cp80386 -XX -Xs'
{
 printf 'set PATH=C:\\FPC\\BIN\\GO32V2;%%PATH%%\r\n'
 printf 'cd \\RTL\\GO32V2\r\n'
 printf 'ppc386 @C:\\RTL.CFG -Us -Sg -dOLD_ASSEMBLER system.pp > C:\\RTLNEW\\SYSTEM.LOG\r\n'
 printf 'ppc386 @C:\\RTL.CFG go32.pp > C:\\RTLNEW\\GO32.LOG\r\n'
 printf 'ppc386 @C:\\RTL.CFG ..\\inc\\strings.pp > C:\\RTLNEW\\STRINGS.LOG\r\n'
 printf 'ppc386 @C:\\RTL.CFG dos.pp > C:\\RTLNEW\\DOS.LOG\r\n'
 printf 'cd \\SRC\r\n'
 printf 'ppc386 %s -FuC:\\RTLNEW -oTINY.EXE TINY.PAS > BUILD.LOG\r\n' "$P"
 printf 'cd \\FLT\r\n'
 printf 'ppc386 %s -B -dFLOATMATH -FuC:\\FPC\\UNITS\\GO32V2\\RTL -oTNYFLT.EXE TINY.PAS > BUILD.LOG\r\n' "$P"
 printf 'exit\r\n'
} > "$stage/GO.BAT"
SDL_VIDEODRIVER=${SDL_VIDEODRIVER:-dummy} SDL_AUDIODRIVER=${SDL_AUDIODRIVER:-dummy} \
  "$dosbox" -conf "$stage/BUILD.CON" -nogui -fastlaunch -c "mount c $stage" -c 'c:' -c 'GO.BAT' > "$stage/emulator.log" 2>&1
# without these the compiler would quietly fall back on the stock library
for u in system go32 strings dos; do
  test -s "$stage/RTLNEW/$u.ppu" || { cat "$stage/RTLNEW/"*.LOG; echo "run-time unit $u was not built"; exit 1; }
done
test -s "$stage/SRC/TINY.EXE" || { cat "$stage/RTLNEW/SYSTEM.LOG" "$stage/SRC/BUILD.LOG"; exit 1; }
test -s "$stage/FLT/TNYFLT.EXE" || { cat "$stage/FLT/BUILD.LOG"; exit 1; }
mkdir -p build/dos build/dosfloat
cp "$stage/SRC/TINY.EXE" build/dos/TINY.EXE
cp "$stage/FLT/TNYFLT.EXE" build/dosfloat/TNYFLT.EXE
ls -l build/dos/TINY.EXE build/dosfloat/TNYFLT.EXE
