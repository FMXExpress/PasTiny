unit TRKASK;
(* PasTinyTrk: asking the beat expert.

   AskOpen loads BEAT.BIN into the integer engine: TNYNET.PAS of
   PasTinyAsm under DOS, TNYNET.PAS of the Delphi 1 port under Windows 3.1
   (two units of the same name with the same network inside; this unit
   hides what differs between them).  Ask gives the expert a cleaned request and takes its
   line: guided writing keeps the line inside the beat language, the
   checks of BEATLANG compare it with the request, and if it fails them
   the expert's second choice is taken at each of the three places where
   it was least sure, as MAKECOM does.

   Dialect: Turbo Pascal 7, Delphi 1 and Free Pascal in TP mode. *)
{$IFDEF FPC}{$MODE TP}{$ENDIF}
{$IFDEF VER80}{$DEFINE TRKWIN}{$ENDIF}
{$IFDEF WIN16}{$DEFINE TRKWIN}{$ENDIF}
{$R-}{$Q-}{$F+}
interface
type TAskProc=procedure(Reading:Boolean; Done,Total:Integer; var Part:String);
var
 AskReady:Boolean;
 AskWhy:String;               (* why the expert is not there, or why a line was refused *)
 AskSecond:Boolean;           (* the line returned was a second choice *)
 (* Called while the expert works, so the tracker can show it and poll the keyboard. *)
 AskShow:TAskProc;
 AskCancel:Boolean;           (* set it from AskShow to stop the expert *)
function AskOpen(FileName:String):Boolean;
procedure AskClose;
(* True and the line, or False and AskWhy. *)
function Ask(Request:String; var Line:String):Boolean;
(* The mood expert in FileName is loaded in the beat expert's place, asked for
   its line (MOODLANG), and the beat expert is put back.  False if it is not
   there or wrote no line. *)
function AskMood(FileName,Request:String; var Line:String):Boolean;

implementation
uses TNYNET,BEATLANG,MOODLANG;
var Part:String; BeatFile:String; Roomy:Boolean;       (* Roomy: the network's memory is there *)

function FileCrc(Name:String; var Crc:Longint):Boolean;
var F:File; Buf:array[0..2047] of Byte; Got:Word; J,B:Integer; C:Longint; Tab:array[0..255] of Longint;
begin
 FileCrc:=False;
 for J:=0 to 255 do begin
  C:=J;
  for B:=1 to 8 do if Odd(C) then C:=(C shr 1) xor Longint($EDB88320) else C:=C shr 1;
  Tab[J]:=C
 end;
 C:=-1; FileMode:=0; Assign(F,Name); {$I-}Reset(F,1);{$I+}
 if IOResult<>0 then Exit;
 repeat
  {$I-}BlockRead(F,Buf,SizeOf(Buf),Got);{$I+}
  if IOResult<>0 then Got:=0;
  for J:=0 to Integer(Got)-1 do C:=Tab[(C xor Buf[J]) and 255] xor ((C shr 8) and $00FFFFFF)
 until Got=0;
 Close(F); Crc:=not C; FileCrc:=True
end;

procedure Stop;
begin
 {$IFDEF TRKWIN}AbortThink:=True{$ELSE}Cancelled:=True{$ENDIF}
end;

function Stopped:Boolean;
begin
 {$IFDEF TRKWIN}Stopped:=AbortThink{$ELSE}Stopped:=Cancelled{$ENDIF}
end;

procedure OnStep(I,N:Integer); far;
begin
 if Assigned(AskShow) then AskShow(True,I,N,Part);
 if AskCancel then Stop
end;

procedure OnLetter(C:Integer); far;
begin
 Part:=Part+Chr(C);
 if Assigned(AskShow) then AskShow(False,Length(Part),0,Part);
 if AskCancel then Stop
end;

{$IFDEF TRKWIN}
(* The Delphi 1 engine stops the program when the file is damaged; do it quietly. *)
procedure Damaged(const Msg:String); far;
begin Halt(1) end;
{$ENDIF}

(* Put the network of FileName into the engine.  '' or why it could not be done. *)
function LoadNet(FileName:String):String;
var Crc:Longint;
begin
 LoadNet:='';
 if not FileCrc(FileName,Crc) then begin LoadNet:=FileName+' is not there'; Exit end;
 {$IFDEF TRKWIN}
 UseInt:=True; Creativity:=0; OnFail:=Damaged;
 LoadModel(FileName); if not Roomy then AllocMemory; Roomy:=True;
 {$ELSE}
 (* the one shape of network the engine is built for *)
 D:=96; L:=4; H:=4; HID:=256; HD:=D div H;
 Creativity:=0; if not Roomy then AllocMemory; Roomy:=True;
 if not TryModel(FileName,Crc) then LoadNet:=FileName+' would not load: '+LoadError;
 {$ENDIF}
end;

function AskOpen(FileName:String):Boolean;
var Why:String;
begin
 AskOpen:=False; AskReady:=False; BeatFile:=FileName;
 Why:=LoadNet(FileName);
 if Why<>'' then begin AskWhy:='the beat expert '+Why; Exit end;
 Guide:=Viable; AskReady:=True; AskOpen:=True
end;

function AskMood(FileName,Request:String; var Line:String):Boolean;
var Raw:String; Tokens:Longint; {$IFDEF TRKWIN}K:Integer;{$ENDIF}
begin
 AskMood:=False; Line:=''; AskCancel:=False; Part:='';
 if LoadNet(FileName)='' then begin
  Guide:=MoodViable; MoodTempo:=TempoIn(Request);
  {$IFDEF TRKWIN}K:={$ENDIF}Think(Request,Raw,Tokens,OnStep,OnLetter);
  MoodTempo:=0;
  if not Stopped and (MoodState(Raw)=2) then begin Line:=Raw; AskMood:=True end
 end;
 (* the beat expert back in its place *)
 if AskReady then begin AskReady:=LoadNet(BeatFile)=''; Guide:=Viable end
end;

procedure AskClose;
begin
 {$IFNDEF TRKWIN}if Roomy then ReleaseMemory;{$ENDIF}
 Roomy:=False; AskReady:=False
end;

function Ask(Request:String; var Line:String):Boolean;
var Raw,Up,Why2:String; Tokens:Longint; K:Integer; At:array[1..MAXDOUBT] of Integer;
begin
 Ask:=False; Line:=''; AskSecond:=False; AskCancel:=False; Part:='';
 if not AskReady then Exit;
 GuideRequest:=Request;
 {$IFDEF TRKWIN}K:={$ENDIF}Think(Request,Raw,Tokens,OnStep,OnLetter);
 if Stopped then begin AskWhy:='cancelled'; GuideRequest:=''; Exit end;
 if Passes(Request,Raw,AskWhy) then begin Line:=Raw; Ask:=True end
 else begin
  for K:=1 to MAXDOUBT do At[K]:=Doubt[K].At;
  for K:=1 to MAXDOUBT do if (At[K]>0) and (Line='') then begin
   Up:=Raw; Part:=''; ThinkAgain(Request,Up,At[K],OnStep);
   if Stopped then begin AskWhy:='cancelled'; GuideRequest:=''; Exit end;
   if (Up<>'') and Passes(Request,Up,Why2) then begin Line:=Up; AskSecond:=True; Ask:=True end
  end;
  if (Line='') and (Raw<>'') then AskWhy:=AskWhy+' in "'+Raw+'"'
 end;
 GuideRequest:=''
end;

begin
 AskReady:=False; Roomy:=False; BeatFile:=''; AskWhy:=''; AskShow:=nil; AskCancel:=False; AskSecond:=False
end.
