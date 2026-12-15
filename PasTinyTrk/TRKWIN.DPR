program TRKWIN;
(* PasTinyTrk for Windows 3.1: the same tracker as TRACKER.PAS, in a window.

   Delphi 1:  DCC /B /U..\DELPHI1 TRKWIN.DPR
              (in the IDE: Options, Project, Directories/Conditionals,
               Unit directories: ..\DELPHI1)
   The screen, keys and timer are TNYWIN.PAS and the network is TNYNET.PAS
   of the Delphi 1 port in ..\DELPHI1; sound goes to MMSYSTEM's waveOut.
   Keep BEAT.BIN and BEATS.TXT beside TRKWIN.EXE.

   No forms: the project has no .DFM or .RES files, and that is intended. *)
{$IFDEF FPC}{$MODE TP}{$ENDIF}
{$M 32768,8192}
uses TRKUI;
begin
 Run
end.
