program TRKTEST;
(* PasTinyTrk test helper: beat lines to a module and a .WAV, without the expert.

     TRKTEST BEATS.TXT OUT.MOD OUT2.MOD OUT.WAV RATE < lines

   Line n goes into pattern n and the order list plays them in turn.  The
   module is saved, read back and saved again as OUT2.MOD, which must be
   the same file.  Prints the bytes of sound rendered. *)
{$IFDEF FPC}{$MODE TP}{$ENDIF}
uses BEATLANG,TRKSONG,TRKKIT,TRKMIX;
var S:String; N,Code:Integer; Beat:TBeat; Rate:Longint;
begin
 if not LoadBank(ParamStr(1)) then begin WriteLn('cannot read the bank'); Halt(1) end;
 NewSong;
 if not MakeKit then begin WriteLn('no memory for the kit'); Halt(1) end;
 Song.Title:='trktest'; N:=0;
 while not Eof do begin
  ReadLn(S);
  if S<>'' then begin
   if not Compile(S,Beat) then begin WriteLn('bad line ',S); Halt(1) end;
   if not LayBeat(Beat,N,0,3) then begin WriteLn('no pattern'); Halt(1) end;
   Song.Order[N]:=N; Inc(N)
  end
 end;
 Song.Len:=N;
 if not SaveMod(ParamStr(2)) then begin WriteLn('cannot save'); Halt(1) end;
 if not LoadMod(ParamStr(2)) then begin WriteLn('cannot load'); Halt(1) end;
 if not SaveMod(ParamStr(3)) then begin WriteLn('cannot save again'); Halt(1) end;
 Val(ParamStr(5),Rate,Code); MixRate:=Rate;
 if not RenderWav(ParamStr(4),600) then begin WriteLn('cannot render'); Halt(1) end;
 WriteLn('ok')
end.
