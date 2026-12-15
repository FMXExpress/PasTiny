program BLCHECK;
(* PasTinyTrk test helper: for each line read, print its state (0, 1 or 2),
   whether every start of it could still become a line, and what it means:
   state|starts|tempo|K|S|C|H|O|B     (see tests/test_beat.py) *)
{$IFDEF FPC}{$MODE TP}{$ENDIF}
uses BEATLANG;
var S:String; I,T:Integer; Ok:Boolean; Beat:TBeat;
begin
 if not LoadBank(ParamStr(1)) then begin WriteLn('cannot read the bank'); Halt(1) end;
 while not Eof do begin
  ReadLn(S); Ok:=True;
  for I:=1 to Length(S) do if LineState(Copy(S,1,I))=0 then Ok:=False;
  Write(LineState(S),'|',Ord(Ok));
  if Compile(S,Beat) then begin
   Write('|',Beat.Tempo);
   for T:=0 to BL_TRACKS-1 do Write('|',TrackText(Beat,T))
  end;
  WriteLn
 end
end.
