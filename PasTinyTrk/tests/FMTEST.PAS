program FMTEST;
(* PasTinyTrk test helper: what the AdLib card and the speaker would be sent.

     FMTEST SONG.MOD

   Plays the module a tick at a time and prints, for each tick, a line
   "T n", then "F reg value" for every AdLib register written and
   "S divisor" for every change of the speaker's timer (0: silent).
   The values are decimal. *)
{$IFDEF FPC}{$MODE TP}{$ENDIF}
uses TRKSONG,TRKMIX,TRKFM;
var N:Longint;
procedure Reg(R,V:Byte); {$IFDEF FPC}{$ELSE}far;{$ENDIF}
begin WriteLn('F ',R,' ',V) end;
procedure Spk(D:Word); {$IFDEF FPC}{$ELSE}far;{$ENDIF}
begin WriteLn('S ',D) end;
begin
 NewSong;
 if not LoadMod(ParamStr(1)) then begin WriteLn('cannot load'); Halt(1) end;
 FmOut:=Reg; SpkOut:=Spk;
 PlayStart(0,0,-1,False); N:=0;
 WriteLn('T -1'); FmReset; SpkReset;
 repeat
  PlayTick;
  if Playing then begin WriteLn('T ',N); FmTick; SpkTick; Inc(N) end
 until not Playing or (N>100000);
 WriteLn('END ',N)
end.
