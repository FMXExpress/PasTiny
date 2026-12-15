unit MOODLANG;
(* PasTinyTrk: the line the mood expert writes, and its guide.

       P6:R1:T78     P 0..8  the chord progression a tune is invented over
                     R 1..3  long notes, mixed, short notes
                     T       the tempo, 60 to 220

   MoodViable is the guide for the network: it lets it write only such a
   line, and, when the sentence gave a tempo (MoodTempo), only that tempo.

   Dialect: Turbo Pascal 7, Delphi 1 and Free Pascal in TP mode. *)
{$IFDEF FPC}{$MODE TP}{$ENDIF}
{$R-}{$Q-}{$F+}
interface
var MoodTempo:Integer;                     (* the tempo the sentence gave, or 0 *)
(* 0 not a line, 1 the start of one, 2 a whole line. *)
function MoodState(S:String):Integer;
function MoodViable(var Answer:String; C:Char):Boolean; far;
function MoodParse(S:String; var Prog,Feel,Tempo:Integer):Boolean;
(* A number from 60 to 220 in a cleaned sentence (the last one), or 0. *)
function TempoIn(Q:String):Integer;

implementation

function MoodState(S:String):Integer;
const Head:String[7]='P0:R0:T';
var I,V,E:Integer; N,Want:String;
begin
 MoodState:=0;
 for I:=1 to Length(S) do if I<=7 then begin
  case I of
   2: if (S[I]<'0') or (S[I]>'8') then Exit;
   5: if (S[I]<'1') or (S[I]>'3') then Exit;
  else if S[I]<>Head[I] then Exit
  end
 end;
 MoodState:=1;
 if Length(S)<=7 then Exit;
 N:=Copy(S,8,255); MoodState:=0;
 if Length(N)>3 then Exit;
 for I:=1 to Length(N) do if (N[I]<'0') or (N[I]>'9') then Exit;
 if MoodTempo<>0 then begin
  Str(MoodTempo,Want);
  if Copy(Want,1,Length(N))<>N then Exit;
  if N=Want then MoodState:=2 else MoodState:=1;
  Exit
 end;
 Val(N,V,E);
 case Length(N) of
  1: if N[1]>='1' then MoodState:=1;
  2: if V>=60 then MoodState:=2 else if (V>=10) and (V<=22) then MoodState:=1;
  3: if (V>=100) and (V<=220) then MoodState:=2
 end
end;

function MoodViable(var Answer:String; C:Char):Boolean;
begin
 if C=#0 then MoodViable:=MoodState(Answer)=2
 else if Length(Answer)>=12 then MoodViable:=False
 else MoodViable:=MoodState(Answer+C)>=1
end;

function MoodParse(S:String; var Prog,Feel,Tempo:Integer):Boolean;
var E:Integer;
begin
 MoodParse:=False;
 if MoodState(S)<>2 then Exit;
 Prog:=Ord(S[2])-48; Feel:=Ord(S[5])-48; Val(Copy(S,8,3),Tempo,E);
 MoodParse:=E=0
end;

function TempoIn(Q:String):Integer;
var W:String; P,V,E:Integer;
begin
 TempoIn:=0;
 while Q<>'' do begin
  P:=Pos(' ',Q);
  if P=0 then begin W:=Q; Q:='' end else begin W:=Copy(Q,1,P-1); Delete(Q,1,P) end;
  Val(W,V,E);
  if (E=0) and (V>=60) and (V<=220) then TempoIn:=V
 end
end;

begin
 MoodTempo:=0
end.
