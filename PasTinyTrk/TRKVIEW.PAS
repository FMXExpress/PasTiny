unit TRKVIEW;
(* PasTinyTrk: the pieces a screen is made of.  A frame, and three boxes
   that open over the screen and wait for an answer:

     MsgBox     a few lines and buttons             Yes  No
     InputBox   a line to type on                    a file name, a title
     ListBox    a list to choose from                files, devices, tunes

   Each paints itself over whatever is on the screen and returns when a
   key decides it; the caller draws its own screen again afterwards.
   Before it paints, a box calls ViewBack, which the tracker sets to
   draw its own screen, so that a box never opens over the last one.
   Keys come from ViewKey, which the tracker sets: it waits for a key
   while the sound goes on, and in a test it hands out the keys of a
   script.  Esc always leaves a box without an answer.

   Dialect: Turbo Pascal 7, Delphi 1 and Free Pascal in TP mode. *)
{$IFDEF FPC}{$MODE TP}{$ENDIF}
{$R-}{$Q-}
interface
uses TRKSYS;
const
 V_MAXLIST=64;
 (* the colours of PasTiny: cyan frames on navy, titles on teal tabs, the choice on teal *)
 A_BOX=$1F; A_BOXHI=$1B; A_BOXKEY=$1E; A_BOXDIM=$17; A_SEL=$3F; A_FIELD=$0E; A_SHADOW=$08;
 A_FRAME=$0B; A_TAB=$3F; A_BOXFRAME=$1B;
type
 TViewKey=function:Integer;
 TViewBack=procedure;
 TItem=String[46];
 TItems=array[0..V_MAXLIST-1] of TItem;
var ViewKey:TViewKey; ViewBack:TViewBack;

function Spaces(N:Integer):String;
(* A frame of double lines, W wide and H high, its title on a tab in the top line. *)
procedure Frame(X,Y,W,H:Integer; Title:String; Attr:Byte);
(* The same, filled, with a shadow to the right and below. *)
procedure Box(X,Y,W,H:Integer; Title:String);
(* A bar W cells wide filled to V of 1000, in half cells; the rest is dots. *)
procedure Meter(X,Y,W,V:Integer; Attr,Back:Byte);
(* Text holds lines parted by |, Buttons names parted by |.  The number of the
   button chosen, from 0; -1 for Esc.  The first letter of a button chooses it. *)
function MsgBox(Title,Text,Buttons:String):Integer;
(* False for Esc; Value is then as it was. *)
function InputBox(Title,Prompt:String; var Value:String; MaxLen:Integer):Boolean;
(* The number of the item chosen, or -1.  Start is where the bar begins. *)
function ListBox(Title:String; var Items:TItems; Count,Start:Integer):Integer;

implementation

function Spaces(N:Integer):String;
var S:String;
begin
 S:=''; while Length(S)<N do S:=S+' ';
 Spaces:=S
end;

procedure Frame(X,Y,W,H:Integer; Title:String; Attr:Byte);
var I:Integer; S:String;
begin
 S:=Chr(201); for I:=1 to W-2 do S:=S+Chr(205); S:=S+Chr(187);
 PutAt(X,Y,S,Attr);
 for I:=1 to H-2 do begin PutAt(X,Y+I,Chr(186),Attr); PutAt(X+W-1,Y+I,Chr(186),Attr) end;
 S:=Chr(200); for I:=1 to W-2 do S:=S+Chr(205); S:=S+Chr(188);
 PutAt(X,Y+H-1,S,Attr);
 if Title<>'' then begin
  PutAt(X+2,Y,Chr(181),Attr); PutAt(X+3,Y,' '+Title+' ',A_TAB); PutAt(X+5+Length(Title),Y,Chr(198),Attr)
 end
end;

procedure Box(X,Y,W,H:Integer; Title:String);
var I:Integer;
begin
 for I:=0 to H-1 do PutPad(X,Y+I,W,'',A_BOX);
 Frame(X,Y,W,H,Title,A_BOXFRAME);
 for I:=1 to H do PutAttr(X+W,Y+I,2,A_SHADOW);
 PutAttr(X+2,Y+H,W,A_SHADOW)
end;

procedure Meter(X,Y,W,V:Integer; Attr,Back:Byte);
var J,N:Integer;
begin
 if V<0 then V:=0; if V>1000 then V:=1000;
 N:=Longint(V)*W*2 div 1000;
 for J:=0 to W-1 do
  if N>=2*J+2 then PutAt(X+J,Y,Chr(219),Attr)
  else if N=2*J+1 then PutAt(X+J,Y,Chr(221),Attr)
  else PutAt(X+J,Y,Chr(250),Back)
end;

(* Part N (from 0) of a string parted by |; '' past the last. *)
function Part(S:String; N:Integer):String;
var P:Integer;
begin
 while N>0 do begin
  P:=Pos('|',S);
  if P=0 then begin Part:=''; Exit end;
  Delete(S,1,P); Dec(N)
 end;
 P:=Pos('|',S);
 if P>0 then S[0]:=Chr(P-1);
 Part:=S
end;

function Parts(S:String):Integer;
var I,N:Integer;
begin
 N:=1;
 for I:=1 to Length(S) do if S[I]='|' then Inc(N);
 Parts:=N
end;

function MsgBox(Title,Text,Buttons:String):Integer;
var Lines,NB,W,H,X,Y,I,Cur,K,BW,BX:Integer; S:String; C:Char;
begin
 Lines:=Parts(Text); NB:=Parts(Buttons);
 W:=Length(Title)+8; BW:=0;
 for I:=0 to Lines-1 do if Length(Part(Text,I))+6>W then W:=Length(Part(Text,I))+6;
 for I:=0 to NB-1 do BW:=BW+Length(Part(Buttons,I))+6;
 if BW+4>W then W:=BW+4;
 if W>76 then W:=76;
 H:=Lines+6; X:=(80-W) div 2+1; Y:=(25-H) div 2+1; Cur:=0;
 ViewBack;
 repeat
  Box(X,Y,W,H,Title);
  for I:=0 to Lines-1 do PutAt(X+3,Y+2+I,Copy(Part(Text,I),1,W-6),A_BOX);
  BX:=X+(W-BW) div 2+1;
  for I:=0 to NB-1 do begin
   S:=Part(Buttons,I);
   if I=Cur then PutAt(BX,Y+H-3,'  '+S+'  ',A_SEL)
   else begin PutAt(BX,Y+H-3,'  '+S+'  ',A_BOX); PutAt(BX+2,Y+H-3,S[1],A_BOXKEY) end;
   BX:=BX+Length(S)+6
  end;
  Show(0,0);
  K:=ViewKey;
  case K of
   K_LEFT,K_STAB: Cur:=(Cur+NB-1) mod NB;
   K_RIGHT,K_TAB: Cur:=(Cur+1) mod NB;
   K_ESC: begin MsgBox:=-1; Exit end;
   K_ENTER,32: begin MsgBox:=Cur; Exit end
   else if (K>32) and (K<127) then begin
    C:=UpCase(Chr(K));
    for I:=0 to NB-1 do begin
     S:=Part(Buttons,I);
     if UpCase(S[1])=C then begin MsgBox:=I; Exit end
    end
   end
  end
 until False
end;

function InputBox(Title,Prompt:String; var Value:String; MaxLen:Integer):Boolean;
var W,X,Y,K,FW:Integer; S,Shown:String; Fresh:Boolean;
begin
 FW:=MaxLen; if FW>60 then FW:=60; if FW<20 then FW:=20;
 W:=FW+6; if Length(Prompt)+6>W then W:=Length(Prompt)+6; if Length(Title)+8>W then W:=Length(Title)+8;
 X:=(80-W) div 2+1; Y:=9; S:=Value; Fresh:=True;
 ViewBack;
 repeat
  Box(X,Y,W,7,Title);
  PutAt(X+3,Y+2,Prompt,A_BOX);
  if Length(S)>FW-1 then Shown:=Copy(S,Length(S)-FW+2,FW-1) else Shown:=S;
  PutPad(X+3,Y+3,FW,Shown,A_FIELD);
  PutAt(X+3,Y+5,'Enter',A_BOXKEY); PutAt(X+9,Y+5,'accept',A_BOX);
  PutAt(X+18,Y+5,'Esc',A_BOXKEY); PutAt(X+22,Y+5,'cancel',A_BOX);
  Show(X+3+Length(Shown),Y+3);
  K:=ViewKey;
  if K=K_ESC then begin InputBox:=False; Exit end
  else if K=K_ENTER then begin Value:=S; InputBox:=True; Exit end
  else if K=K_BS then begin if S<>'' then Delete(S,Length(S),1) end
  else if (K>=32) and (K<127) then begin
   (* the first letter typed replaces what was offered *)
   if Fresh then S:='';
   if Length(S)<MaxLen then S:=S+Chr(K)
  end;
  Fresh:=False
 until False
end;

function ListBox(Title:String; var Items:TItems; Count,Start:Integer):Integer;
var W,H,X,Y,I,Cur,Top,Rows,K:Integer; C:Char;
begin
 ListBox:=-1;
 if Count<=0 then Exit;
 W:=Length(Title)+8;
 for I:=0 to Count-1 do if Length(Items[I])+6>W then W:=Length(Items[I])+6;
 if W<30 then W:=30; if W>60 then W:=60;
 Rows:=Count; if Rows>14 then Rows:=14;
 H:=Rows+4; X:=(80-W) div 2+1; Y:=(25-H) div 2+1;
 Cur:=Start; if (Cur<0) or (Cur>=Count) then Cur:=0;
 Top:=0;
 ViewBack;
 repeat
  if Cur<Top then Top:=Cur;
  if Cur>=Top+Rows then Top:=Cur-Rows+1;
  Box(X,Y,W,H,Title);
  for I:=0 to Rows-1 do
   if Top+I=Cur then PutPad(X+2,Y+1+I,W-4,' '+Items[Top+I],A_SEL)
   else PutPad(X+2,Y+1+I,W-4,' '+Items[Top+I],A_BOX);
  if Top>0 then PutAt(X+W-2,Y+1,Chr(24),A_BOXDIM);
  if Top+Rows<Count then PutAt(X+W-2,Y+Rows,Chr(25),A_BOXDIM);
  PutAt(X+3,Y+H-2,'Enter',A_BOXKEY); PutAt(X+9,Y+H-2,'choose',A_BOX);
  PutAt(X+18,Y+H-2,'Esc',A_BOXKEY); PutAt(X+22,Y+H-2,'cancel',A_BOX);
  Show(0,0);
  K:=ViewKey;
  case K of
   K_UP: if Cur>0 then Dec(Cur);
   K_DOWN: if Cur<Count-1 then Inc(Cur);
   K_PGUP: begin Cur:=Cur-Rows; if Cur<0 then Cur:=0 end;
   K_PGDN: begin Cur:=Cur+Rows; if Cur>Count-1 then Cur:=Count-1 end;
   K_HOME: Cur:=0;
   K_END: Cur:=Count-1;
   K_ESC: Exit;
   K_ENTER: begin ListBox:=Cur; Exit end
   else if (K>32) and (K<127) then begin
    (* a letter goes to the next item that begins with it *)
    C:=UpCase(Chr(K));
    for I:=1 to Count do
     if (Items[(Cur+I) mod Count]<>'') and (UpCase(Items[(Cur+I) mod Count][1])=C) then begin
      Cur:=(Cur+I) mod Count; Break
     end
   end
  end
 until False
end;

function NoKey:Integer; {$IFDEF FPC}{$ELSE}far;{$ENDIF}
begin NoKey:=K_ESC end;

procedure NoBack; {$IFDEF FPC}{$ELSE}far;{$ENDIF}
begin end;

begin
 ViewKey:=NoKey; ViewBack:=NoBack
end.
