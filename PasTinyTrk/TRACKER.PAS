program TRACKER;
(* PasTinyTrk for DOS: a four channel tracker that takes beats in plain words.

     fpc -Mtp -Cp80386 -Fu..\PasTinyAsm TRACKER.PAS       Free Pascal for DOS (go32v2)
     TRACKER                 the tracker; BEAT.BIN and BEATS.TXT beside it
     TRACKER < SONG.TXT      build a song from a script, without a screen

   The Windows 3.1 program is TRKWIN.DPR, from the same units. *)
{$IFDEF FPC}{$MODE TP}{$ENDIF}
{$M 65520,0,655360}
uses TRKUI;
begin
 Run
end.
