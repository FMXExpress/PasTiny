#!/bin/sh
# Build the DOS TRACKER.EXE of dist/PASTRK.ZIP with a Free Pascal 3.2.2
# cross compiler (ppcross386, binutils-djgpp).
#
#   FPC_X    the directory that holds ppcross386 and units/go32v2/rtl
#   FPC_SRC  the Free Pascal 3.2.2 sources: the directory that holds rtl/
#   OUT      where TRACKER.EXE goes (default build/)
#
# As in ../../tests/build_fpcdos.sh, the system unit is compiled again from
# the unchanged sources with -dOLD_ASSEMBLER: the stock unit copies memory
# blocks of more than 36 bytes through the coprocessor, so on a 386 without
# one every longer string comes out wrong.
set -eu
cd "$(dirname "$0")/.."
: "${FPC_X:?Set FPC_X to the directory of ppcross386}"
: "${FPC_SRC:?Set FPC_SRC to the Free Pascal 3.2.2 source directory}"
out=${OUT:-build}; rtl=$out/rtl; here=$(pwd)
mkdir -p "$out/units" "$rtl"; out=$(cd "$out" && pwd); rtl=$out/rtl
for f in prt0.o exceptn.o fpu.o; do cp "$FPC_X/units/go32v2/rtl/$f" "$rtl/"; done
r=$FPC_SRC/rtl
c="$FPC_X/ppcross386 -Tgo32v2 -O2 -Ur -XPi586-pc-msdosdjgpp- -Fu$rtl -Fu$r/go32v2 -Fu$r/inc -Fi$r/inc -Fi$r/i386 -Fi$r/go32v2 -FE$rtl"
cd "$r/go32v2"
$c -Us -Sg -dOLD_ASSEMBLER system.pp > "$rtl/system.log"
$c go32.pp > "$rtl/go32.log"
$c ../inc/strings.pp > "$rtl/strings.log"
$c dos.pp > "$rtl/dos.log"
cd "$here"
"$FPC_X/ppcross386" -Tgo32v2 -Mtp -O2 -Cp80386 -XX -Xs -B -XPi586-pc-msdosdjgpp- \
  -Fu"$rtl" -Fu../PasTinyAsm -FU"$out/units" -o"$out/TRACKER.EXE" TRACKER.PAS > "$out/build.log"
ls -l "$out/TRACKER.EXE"
