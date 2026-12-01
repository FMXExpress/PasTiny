@echo off
rem Install native Free Pascal 3.2.2 for DOS, put its BIN\GO32V2 on PATH.
rem Supply -dFLOATMATH as argument to select the float engine.
rem This links the stock run-time library, which copies memory through the
rem coprocessor: the program needs one. The released TINY.EXE, which does
rem not, is built by tests/build_fpcdos.sh (see README.TXT).
fpc -Tgo32v2 -Mtp -O3 -Cp80386 -XX -Xs -B %1 %2 TINY.PAS
