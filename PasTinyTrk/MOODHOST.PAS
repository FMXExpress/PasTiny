program MOODHOST;
(* PasTinyTrk: the mood expert from the command line, for scoring.

     MOODHOST [MOOD.BIN] [/NOGUIDE] < requests

   Reads one request a line and prints "request -> line".  The expert runs
   in the integer engine of PasTinyAsm, guided by MOODLANG, as it does when
   the arranger asks it. *)
{$IFDEF FPC}{$MODE TP}{$ENDIF}
uses TNYNET,BEATLANG,MOODLANG;
var Model,Q,Raw,A:String; Tokens:Longint; I:Integer; Guided:Boolean;

function FileCrc(Name:String):Longint;
var F:File; Buf:array[0..4095] of Byte; Got:Word; J,B:Integer; C:Longint; Tab:array[0..255] of Longint;
begin
 for J:=0 to 255 do begin
  C:=J;
  for B:=1 to 8 do if Odd(C) then C:=(C shr 1) xor Longint($EDB88320) else C:=C shr 1;
  Tab[J]:=C
 end;
 C:=-1; FileMode:=0; Assign(F,Name); {$I-}Reset(F,1);{$I+}
 if IOResult<>0 then begin FileCrc:=0; Exit end;
 repeat
  BlockRead(F,Buf,SizeOf(Buf),Got);
  for J:=0 to Integer(Got)-1 do C:=Tab[(C xor Buf[J]) and 255] xor ((C shr 8) and $00FFFFFF)
 until Got=0;
 Close(F); FileCrc:=not C
end;

begin
 Model:='MOOD.BIN'; Guided:=True;
 for I:=1 to ParamCount do begin
  A:=ParamStr(I);
  if (A='/NOGUIDE') or (A='/noguide') then Guided:=False else Model:=A
 end;
 D:=96; L:=4; H:=4; HID:=256; HD:=D div H; Creativity:=0;
 AllocMemory;
 if not TryModel(Model,FileCrc(Model)) then begin WriteLn('cannot load ',Model); Halt(1) end;
 if Guided then Guide:=MoodViable else Guide:=nil;
 while not Eof do begin
  ReadLn(Q); Q:=CleanRequest(Q);
  if Q<>'' then begin
   if Guided then MoodTempo:=TempoIn(Q);
   Think(Q,Raw,Tokens,nil,nil);
   WriteLn(Q,' -> ',Raw)
  end
 end;
 ReleaseMemory
end.
