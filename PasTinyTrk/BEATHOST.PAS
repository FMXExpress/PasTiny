program BEATHOST;
(* PasTinyTrk: the beat expert from the command line, for tests and scoring.

     BEATHOST [BEAT.BIN [BEATS.TXT]] [/NOGUIDE] [/GRID] < requests

   Reads one request a line and prints "request -> line", or
   "request -> ? (why)" when no answer passes the checks.  /GRID adds the
   tempo and the six tracks of the bar.  The expert runs in the integer
   engine of PasTinyAsm (TNYNET.PAS), as it will in the tracker: first
   answer, then the second choice at the three places where the expert was
   least sure, as MAKECOM does. *)
{$IFDEF FPC}{$MODE TP}{$ENDIF}
uses TNYNET,BEATLANG;
var Model,BankFile,Q,Raw,A,Up,Why,Why2:String; Tokens:Longint; ShowGrid,Done:Boolean;
 I,K,T:Integer; At:array[1..MAXDOUBT] of Integer; Beat:TBeat;

(* The CRC-32 of the file, which TryModel wants to see again. *)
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

procedure Show(Line,Note:String);
begin
 WriteLn(Q,' -> ',Line,Note);
 if ShowGrid and Compile(Line,Beat) then begin
  WriteLn('   tempo ',Beat.Tempo);
  for T:=0 to BL_TRACKS-1 do WriteLn('   ',TrackLetters[T+1],' ',TrackText(Beat,T))
 end
end;

begin
 Model:='BEAT.BIN'; BankFile:='BEATS.TXT'; ShowGrid:=False; Guide:=Viable; K:=0;
 for I:=1 to ParamCount do begin
  A:=ParamStr(I);
  if (A='/NOGUIDE') or (A='/noguide') then Guide:=nil
  else if (A='/GRID') or (A='/grid') then ShowGrid:=True
  else begin Inc(K); if K=1 then Model:=A else BankFile:=A end
 end;
 if not LoadBank(BankFile) then begin WriteLn('cannot read the bank ',BankFile); Halt(1) end;
 D:=96; L:=4; H:=4; HID:=256; HD:=D div H; Creativity:=0;
 AllocMemory;
 if not TryModel(Model,FileCrc(Model)) then begin WriteLn('cannot load ',Model); Halt(1) end;
 while not Eof do begin
  ReadLn(Q); Q:=CleanRequest(Q);
  if Q<>'' then begin
   if Assigned(Guide) then GuideRequest:=Q else GuideRequest:='';
   Think(Q,Raw,Tokens,nil,nil); A:=Raw;
   if Passes(Q,A,Why) then Show(A,'')
   else begin
    Done:=False;
    for K:=1 to MAXDOUBT do At[K]:=Doubt[K].At;
    for K:=1 to MAXDOUBT do if (At[K]>0) and not Done then begin
     Up:=Raw; ThinkAgain(Q,Up,At[K],nil);
     if (Up<>'') and Passes(Q,Up,Why2) then begin Show(Up,'   (second choice)'); Done:=True end
    end;
    if not Done then WriteLn(Q,' -> ? (',Why,': "',A,'")')
   end
  end
 end;
 ReleaseMemory
end.
