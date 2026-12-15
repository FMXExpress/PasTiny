unit TRKSYS;
(* PasTinyTrk: the machine under the tracker.  One 80 x 25 text screen,
   keys and a clock, the same calls on both sides:

     DOS (Free Pascal go32v2, Turbo Pascal 7)   TNYSYS of PasTinyAsm
     Windows 3.1 (Delphi 1, or FPC win16)       TNYWIN of the Delphi 1 port

   On any other system (the host build that the tests use) there is no
   screen and no keyboard, and the tracker runs from a script.

   Keys are their character, or 256 + the scan code for the others.

   Dialect: Turbo Pascal 7, Delphi 1 and Free Pascal in TP mode. *)
{$IFDEF FPC}{$MODE TP}{$ENDIF}
{$IFDEF VER80}{$DEFINE TRKWIN}{$ENDIF}
{$IFDEF WIN16}{$DEFINE TRKWIN}{$ENDIF}
{$IFDEF VER70}{$DEFINE TRKDOS}{$ENDIF}
{$IFDEF GO32V2}{$DEFINE TRKDOS}{$ENDIF}
{$IFDEF MSDOS}{$DEFINE TRKDOS}{$ENDIF}
{$R-}{$Q-}
interface
const
 K_ENTER=13; K_ESC=27; K_BS=8; K_TAB=9; K_STAB=256+15;
 K_F1=256+59; K_F2=256+60; K_F3=256+61; K_F4=256+62; K_F5=256+63; K_F6=256+64; K_F7=256+65;
 K_F8=256+66; K_F9=256+67; K_F10=256+68; K_ALTX=256+45;
 K_UP=256+72; K_DOWN=256+80; K_LEFT=256+75; K_RIGHT=256+77; K_HOME=256+71; K_END=256+79;
 K_PGUP=256+73; K_PGDN=256+81; K_INS=256+82; K_DEL=256+83;
procedure SysOpen;
procedure SysClose;
(* Text at column X (1..80) of line Y (1..25) in colour Attr; what does not fit is cut. *)
procedure PutAt(X,Y:Integer; S:String; Attr:Byte);
(* The same, filled with spaces to W columns. *)
procedure PutPad(X,Y,W:Integer; S:String; Attr:Byte);
(* Bring the screen up to date, with the cursor at X,Y (0,0: hidden). *)
procedure Show(X,Y:Integer);
function KeyHit:Boolean;
function GetKey:Integer;
function Ticks:Longint;                    (* milliseconds *)
(* Is there a screen and a keyboard?  If not, the tracker reads a script. *)
function Interactive:Boolean;
(* Has the window been closed? *)
function Closing:Boolean;
(* The folder of the program, with its last backslash, or '' *)
function HomeDir:String;
(* The screen as 4000 bytes, a character and its colour for each cell, for pictures. *)
procedure SaveScreen(FileName:String);
(* Say why the program cannot go on, and end it. *)
procedure Fatal(Msg:String);

implementation
{$IFDEF TRKWIN}
uses TNYWIN;
{$ELSE}
uses {$IFDEF TRKDOS}Dos,{$ENDIF}TNYSYS;
{$ENDIF}
var CursorOn:Boolean;

procedure PutAt(X,Y:Integer; S:String; Attr:Byte);
var I,P:Integer;
begin
 if (Y<1) or (Y>25) then Exit;
 for I:=1 to Length(S) do begin
  P:=(Y-1)*80+X+I-2;
  if (X+I-1>=1) and (X+I-1<=80) then
   {$IFDEF TRKWIN}Cells[P]{$ELSE}Screen[P]{$ENDIF}:=Ord(S[I]) or (Word(Attr) shl 8)
 end
end;

procedure PutPad(X,Y,W:Integer; S:String; Attr:Byte);
begin
 if Length(S)>W then S[0]:=Chr(W);
 while Length(S)<W do S:=S+' ';
 PutAt(X,Y,S,Attr)
end;

procedure Show(X,Y:Integer);
begin
 {$IFDEF TRKWIN}
 if (X>0) <> CursorOn then begin CursorOn:=X>0; Cursor(CursorOn) end;
 if X>0 then begin Window(1,1,80,25); GotoXY(X,Y) end;
 Flush
 {$ELSE}
 {$IFDEF TRKDOS}
 if (X>0) <> CursorOn then begin CursorOn:=X>0; Cursor(CursorOn) end;
 if X>0 then begin Window(1,1,80,25); GotoXY(X,Y) end;
 Flush
 {$ENDIF}
 {$ENDIF}
end;

{$IFDEF TRKDOS}
(* TNYSYS redraws the screen before it looks for a key; the tracker asks
   many times a second while it plays, so it asks the BIOS itself. *)
function KeyHit:Boolean;
var R:Registers;
begin R.AH:=1; Intr($16,R); KeyHit:=(R.Flags and $40)=0 end;
function GetKey:Integer;
var R:Registers;
begin
 R.AH:=0; Intr($16,R);
 if (R.AL=0) or (R.AL=$E0) then GetKey:=256+R.AH else GetKey:=R.AL
end;
{$ELSE}
function KeyHit:Boolean;
begin KeyHit:=KeyPressed end;
function GetKey:Integer;
begin GetKey:=ReadKey end;
{$ENDIF}

function Ticks:Longint;
begin
 {$IFDEF TRKWIN}Ticks:=Clock{$ELSE}Ticks:=NowMs{$ENDIF}
end;

function Interactive:Boolean;
begin
 {$IFDEF TRKWIN}Interactive:=True{$ELSE}Interactive:=ConsoleIO{$ENDIF}
end;

function Closing:Boolean;
begin
 {$IFDEF TRKWIN}Closing:=Quitting{$ELSE}Closing:=False{$ENDIF}
end;

function HomeDir:String;
var S:String; I:Integer;
begin
 {$IFDEF TRKWIN}HomeDir:=ExeDir;
 {$ELSE}
 S:=ParamStr(0); I:=Length(S);
 while (I>0) and not (S[I] in ['\','/',':']) do Dec(I);
 HomeDir:=Copy(S,1,I)
 {$ENDIF}
end;

procedure SaveScreen(FileName:String);
var F:File; Done:Word;
begin
 Assign(F,FileName); {$I-}Rewrite(F,1);{$I+}
 if IOResult<>0 then Exit;
 {$I-}BlockWrite(F,{$IFDEF TRKWIN}Cells{$ELSE}Screen{$ENDIF},4000,Done); Close(F);{$I+}
 if IOResult<>0 then Exit
end;

procedure Fatal(Msg:String);
begin
 {$IFDEF TRKWIN}ShowBox(Msg,'PasTinyTrk',True);{$ELSE}WriteLn('PasTinyTrk: ',Msg);{$ENDIF}
 Halt(1)
end;

procedure SysOpen;
begin
 CursorOn:=True;
 {$IFDEF TRKWIN}ScrOpen(PAL_CLASSIC);{$ENDIF}
 {$IFDEF TRKDOS}if ConsoleIO then begin TextMode(3); DisableBlink end;{$ENDIF}
end;

procedure SysClose;
begin
 {$IFDEF TRKWIN}ScrClose;{$ENDIF}
 {$IFDEF TRKDOS}
 if ConsoleIO then begin TextAttr:=7; Window(1,1,80,25); ClrScr; Cursor(True); Flush end;
 {$ENDIF}
end;

end.
