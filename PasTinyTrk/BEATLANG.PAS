unit BEATLANG;
(* PasTinyTrk: the beat language.

   The beat expert (BEAT.BIN) turns a typed request into one line of edits:

       fast dnb groove no hats kick on steps 0 6 and 10 with a fill
       =DNB:T160:-H:K@0,@6,@10:!FILL

       =NAME        start from that pattern of the bank (BEATS.TXT)
       T n          tempo, 60 to 220 beats a minute
       K S C H O    set kick, snare, clap, closed hat, open hat: then hits
       B            set the bass; every hit has its note in front (C2, D#1)
       /p   /p+o    a hit every p steps, from step 0 or from step o
       @s           one hit on step s
       ,            more hits for the same track
       -K           take a track out
       !HALF !FILL  half time; two snare hits at the end of the bar

   A bar is 16 steps, 0 to 15.  The expert never writes a pattern, only
   the name of one: the patterns are data in BEATS.TXT, and this unit looks
   them up, applies the edits and gives the bar as cells for the tracker.

   The unit also holds the guide for guided writing (Viable: can this
   line still become a valid one?) and the checks on a finished line.

   Dialect: Turbo Pascal 7, Delphi 1 and Free Pascal in TP mode. *)
{$IFDEF FPC}{$MODE TP}{$ENDIF}
interface
const
 BL_STEPS=16; BL_TRACKS=6; BL_MAXBANK=48;
 BL_KICK=0; BL_SNARE=1; BL_CLAP=2; BL_HAT=3; BL_OPEN=4; BL_BASS=5;
 TrackLetters:String[BL_TRACKS]='KSCHOB';
type
 TBody=String[80];
 TRow=array[0..BL_STEPS-1] of Byte;
 TBeat=record
  Tempo:Integer;                                (* 0: not said *)
  Touched:array[0..BL_TRACKS-1] of Boolean;     (* the line set or removed this track *)
  (* 0 nothing; drums 1 a hit; bass 1..36, semitones from C1 plus one *)
  Cell:array[0..BL_TRACKS-1] of TRow;
  (* !FILL: the snare of Cell has the fill; Plain is the snare without it,
     for the bars of a pattern that come before the last *)
  Fill:Boolean; Plain:TRow
 end;
 (* Words: what a request calls the pattern, cleaned, with commas between *)
 TBankEntry=record Name:String[12]; Line:String[100]; Words:String[60] end;
var
 Bank:array[1..BL_MAXBANK] of TBankEntry; BankCount:Integer;
 (* The request being answered, cleaned.  The guide reads it: a line may
    only start from a pattern the request names, and only set a tempo the
    request gives.  Empty: the guide knows of no request and allows both. *)
 GuideRequest:String;

(* Read the bank.  False if the file cannot be read or holds a bad line. *)
function LoadBank(FileName:String):Boolean;
function FindStyle(Name:String):Integer;
(* Does the request ask for pattern J by one of its words? *)
function Named(var Request:String; J:Integer):Boolean;
(* What the expert is asked: small letters, digits, '#' and single spaces. *)
function CleanRequest(S:String):String;
(* 0: cannot become a valid line; 1: a start of one; 2: a whole line. *)
function LineState(S:String):Integer;
(* The guide for TNYNET: may C be added to Answer (C=#0: may it end here)? *)
function Viable(var Answer:String; C:Char):Boolean; far;
(* Apply a whole valid line.  False if it is not one. *)
function Compile(Line:String; var Beat:TBeat):Boolean;
(* A finished line against the request it answers; Why says what is wrong. *)
function Passes(Request,Line:String; var Why:String):Boolean;
(* One track of a beat as 16 letters, for listings and tests. *)
function TrackText(var Beat:TBeat; Track:Integer):String;
function NoteName(N:Byte):String;

implementation

function FindStyle(Name:String):Integer;
var I:Integer;
begin
 FindStyle:=0;
 for I:=1 to BankCount do if Bank[I].Name=Name then begin FindStyle:=I; Exit end
end;

(* Is W a whole word of the request? *)
function HasWord(Q,W:String):Boolean;
begin HasWord:=Pos(' '+W+' ',' '+Q+' ')>0 end;

function Named(var Request:String; J:Integer):Boolean;
var S:String; P:Integer;
begin
 Named:=True; S:=Bank[J].Words;
 repeat
  P:=Pos(',',S);
  if P=0 then begin if HasWord(Request,S) then Exit end
  else begin
   if HasWord(Request,Copy(S,1,P-1)) then Exit;
   Delete(S,1,P)
  end
 until P=0;
 Named:=False
end;

(* Does the request ask for any pattern of the bank? *)
function NamesAny(var Request:String):Boolean;
var J:Integer;
begin
 NamesAny:=True;
 for J:=1 to BankCount do if Named(Request,J) then Exit;
 NamesAny:=False
end;

function CleanRequest(S:String):String;
var I:Integer; C:Char; R:String;
begin
 R:='';
 for I:=1 to Length(S) do begin
  C:=S[I];
  if (C>='A') and (C<='Z') then C:=Chr(Ord(C)+32);
  if not (((C>='a') and (C<='z')) or ((C>='0') and (C<='9')) or (C='#')) then C:=' ';
  if (C<>' ') or ((R<>'') and (R[Length(R)]<>' ')) then R:=R+C
 end;
 while (R<>'') and (R[Length(R)]=' ') do Delete(R,Length(R),1);
 CleanRequest:=R
end;

(* A number of one or two digits from Lo to Hi, no leading zero.
   0 no, 1 could become one, 2 is one. *)
function NumState(S:String; Lo,Hi:Integer):Integer;
var V,I:Integer;
begin
 NumState:=0;
 if S='' then begin NumState:=1; Exit end;
 if Length(S)>2 then Exit;
 for I:=1 to Length(S) do if (S[I]<'0') or (S[I]>'9') then Exit;
 if (Length(S)=2) and (S[1]='0') then Exit;
 V:=0; for I:=1 to Length(S) do V:=V*10+Ord(S[I])-48;
 if (V>=Lo) and (V<=Hi) then NumState:=2
 else if (Length(S)=1) and (V>=1) and (V*10<=Hi) then NumState:=1
end;

(* /p, /p+o or @s *)
function HitState(S:String):Integer;
var P,A,B:Integer;
begin
 HitState:=0;
 if S='' then begin HitState:=1; Exit end;
 if S[1]='@' then HitState:=NumState(Copy(S,2,255),0,15)
 else if S[1]='/' then begin
  P:=Pos('+',S);
  if P=0 then HitState:=NumState(Copy(S,2,255),1,16)
  else begin
   A:=NumState(Copy(S,2,P-2),1,16); B:=NumState(Copy(S,P+1,255),0,15);
   if A=2 then HitState:=B
  end
 end
end;

(* a note (C2, D#1) and then a hit *)
function BassHitState(S:String):Integer;
var I:Integer;
begin
 BassHitState:=0;
 if S='' then begin BassHitState:=1; Exit end;
 if (S[1]<'A') or (S[1]>'G') then Exit;
 I:=2;
 if (I<=Length(S)) and (S[I]='#') then begin
  if S[1] in ['E','B'] then Exit;
  Inc(I)
 end;
 if I>Length(S) then begin BassHitState:=1; Exit end;
 if (S[I]<'1') or (S[I]>'3') then Exit;
 if I=Length(S) then BassHitState:=1 else BassHitState:=HitState(Copy(S,I+1,255))
end;

(* hits with commas between them *)
function HitsState(S:String; Bass:Boolean):Integer;
var P,St:Integer;
begin
 HitsState:=0;
 repeat
  P:=Pos(',',S);
  if P=0 then begin
   if Bass then HitsState:=BassHitState(S) else HitsState:=HitState(S)
  end else begin
   if Bass then St:=BassHitState(Copy(S,1,P-1)) else St:=HitState(Copy(S,1,P-1));
   if St<>2 then Exit;
   Delete(S,1,P)
  end
 until P=0
end;

function TempoState(S:String):Integer;
var V,I:Integer;
begin
 TempoState:=0;
 if S='' then begin TempoState:=1; Exit end;
 if (Length(S)>3) or (S[1]='0') then Exit;
 for I:=1 to Length(S) do if (S[I]<'0') or (S[I]>'9') then Exit;
 V:=0; for I:=1 to Length(S) do V:=V*10+Ord(S[I])-48;
 case Length(S) of
  1: TempoState:=1;
  2: if V>=60 then TempoState:=2 else if (V>=10) and (V<=22) then TempoState:=1;
  3: if (V>=100) and (V<=220) then TempoState:=2
 end
end;

(* A tempo the line sets must be one the request gives: its number, or 80
   for "slow" and 160 for "fast".  0, 1 or 2 like the other states. *)
function AskedTempo(S:String):Integer;
var Q,W:String; P,St,Best:Integer;
begin
 AskedTempo:=TempoState(S);
 if (GuideRequest='') or (S='') or (TempoState(S)=0) then Exit;
 Best:=0; Q:=GuideRequest;
 if HasWord(Q,'slow') then Q:=Q+' 80';
 if HasWord(Q,'fast') then Q:=Q+' 160';
 repeat
  P:=Pos(' ',Q);
  if P=0 then W:=Q else begin W:=Copy(Q,1,P-1); Delete(Q,1,P) end;
  if TempoState(W)=2 then begin
   if W=S then St:=2 else if Copy(W,1,Length(S))=S then St:=1 else St:=0;
   if St>Best then Best:=St
  end
 until P=0;
 AskedTempo:=Best
end;

function WordState(S,W:String):Integer;
begin
 if S=W then WordState:=2
 else if Copy(W,1,Length(S))=S then WordState:=1
 else WordState:=0
end;

function StyleState(S:String):Integer;
var I,St:Integer;
begin
 St:=0;
 for I:=1 to BankCount do begin
  if (GuideRequest='') or Named(GuideRequest,I) then
   if Bank[I].Name=S then St:=2
   else if (St=0) and (Copy(Bank[I].Name,1,Length(S))=S) then St:=1
 end;
 StyleState:=St
end;

function TrackOf(C:Char):Integer;
begin TrackOf:=Pos(C,TrackLetters)-1 end;

(* Own: an item of the expert's line, not of a pattern in the bank *)
function ItemState(S:String; Own:Boolean):Integer;
var A,B:Integer;
begin
 ItemState:=0;
 if S='' then begin ItemState:=1; Exit end;
 case S[1] of
  '=': ItemState:=StyleState(Copy(S,2,255));
  'T': if Own then ItemState:=AskedTempo(Copy(S,2,255)) else ItemState:=TempoState(Copy(S,2,255));
  '-': if Length(S)=1 then ItemState:=1
       else if (Length(S)=2) and (TrackOf(S[2])>=0) then ItemState:=2;
  '!': begin
        A:=WordState(Copy(S,2,255),'HALF'); B:=WordState(Copy(S,2,255),'FILL');
        if A>B then ItemState:=A else ItemState:=B
       end;
  'B': ItemState:=HitsState(Copy(S,2,255),True);
  'K','S','C','H','O': ItemState:=HitsState(Copy(S,2,255),False)
 end
end;

function LineOf(S:String; Own:Boolean):Integer;
var P:Integer; First:Boolean;
begin
 LineOf:=0; First:=True;
 (* a line that answers a request starts from a pattern exactly when the request names one *)
 if Own and (GuideRequest<>'') and (S<>'') and ((S[1]='=')<>NamesAny(GuideRequest)) then Exit;
 repeat
  P:=Pos(':',S);
  if (S<>'') and (S[1]='=') and not First then Exit;       (* a pattern only starts a line *)
  if P=0 then LineOf:=ItemState(S,Own)
  else begin
   if ItemState(Copy(S,1,P-1),Own)<>2 then Exit;
   Delete(S,1,P); First:=False
  end
 until P=0
end;

function LineState(S:String):Integer;
begin LineState:=LineOf(S,True) end;

function Viable(var Answer:String; C:Char):Boolean;
begin
 if C=#0 then Viable:=LineState(Answer)=2
 else if Length(Answer)>=120 then Viable:=False
 else Viable:=LineState(Answer+C)>=1
end;

(* The tracks while a line is applied: their hits as text, as written, so
   that !HALF and !FILL see what the bank or the line said. *)
type TWork=record Tempo:Integer; Has,Touched:array[0..BL_TRACKS-1] of Boolean;
 Body:array[0..BL_TRACKS-1] of TBody;
 FillAt:Integer end;        (* the length of the snare's hits before a fill was added, or -1 *)

function ApplyItems(S:String; var W:TWork; Depth:Integer):Boolean;
var P,J,T:Integer; It:String; V,Code:Integer;
begin
 ApplyItems:=False;
 repeat
  P:=Pos(':',S);
  if P=0 then It:=S else begin It:=Copy(S,1,P-1); Delete(S,1,P) end;
  if It='' then Exit;
  case It[1] of
   '=': begin
         J:=FindStyle(Copy(It,2,255));
         if (J=0) or (Depth>0) then Exit;
         W.Tempo:=0; W.FillAt:=-1;
         for T:=0 to BL_TRACKS-1 do begin W.Has[T]:=False; W.Touched[T]:=True; W.Body[T]:='' end;
         if not ApplyItems(Bank[J].Line,W,1) then Exit
        end;
   'T': begin Val(Copy(It,2,255),V,Code); if Code<>0 then Exit; W.Tempo:=V end;
   '-': begin
         T:=TrackOf(It[2]); if T<0 then Exit; W.Has[T]:=False; W.Body[T]:=''; W.Touched[T]:=True;
         if T=BL_SNARE then W.FillAt:=-1
        end;
   '!': if It='!HALF' then begin
         for T:=BL_SNARE to BL_CLAP do if W.Has[T] and (W.Body[T]='/8+4') then begin
          W.Body[T]:='/16+8'; W.Touched[T]:=True
         end
        end else if It='!FILL' then begin
         if W.FillAt<0 then W.FillAt:=Length(W.Body[BL_SNARE]);
         if W.Has[BL_SNARE] then W.Body[BL_SNARE]:=W.Body[BL_SNARE]+',@14,@15'
         else begin W.Has[BL_SNARE]:=True; W.Body[BL_SNARE]:='@14,@15' end;
         W.Touched[BL_SNARE]:=True
        end else Exit;
   else begin
    T:=TrackOf(It[1]); if T<0 then Exit;
    W.Has[T]:=True; W.Body[T]:=Copy(It,2,255); W.Touched[T]:=True;
    if T=BL_SNARE then W.FillAt:=-1
   end
  end
 until P=0;
 ApplyItems:=True
end;

function NumAt(var S:String; var I:Integer):Integer;
var V:Integer;
begin
 V:=0;
 while (I<=Length(S)) and (S[I]>='0') and (S[I]<='9') do begin V:=V*10+Ord(S[I])-48; Inc(I) end;
 NumAt:=V
end;

(* The hits of one track into its 16 cells. *)
procedure Lay(Body:TBody; Bass:Boolean; var Row:TRow);
const Semi:array['A'..'G'] of Byte=(9,11,0,2,4,5,7);
var I,P,O,S:Integer; Mark:Byte; Str:String;
begin
 Str:=Body; I:=1;
 while I<=Length(Str) do begin
  Mark:=1;
  if Bass then begin
   Mark:=Semi[Str[I]]; Inc(I);
   if Str[I]='#' then begin Inc(Mark); Inc(I) end;
   Mark:=Mark+(Ord(Str[I])-49)*12+1; Inc(I)
  end;
  if Str[I]='@' then begin
   Inc(I); S:=NumAt(Str,I); if S<BL_STEPS then Row[S]:=Mark
  end else begin
   Inc(I); P:=NumAt(Str,I); O:=0;
   if (I<=Length(Str)) and (Str[I]='+') then begin Inc(I); O:=NumAt(Str,I) end;
   S:=O;
   if P>0 then while S<BL_STEPS do begin Row[S]:=Mark; Inc(S,P) end
  end;
  Inc(I)                                                  (* the comma *)
 end
end;

function Compile(Line:String; var Beat:TBeat):Boolean;
var W:TWork; T:Integer; Keep:String;
begin
 Compile:=False; FillChar(Beat,SizeOf(Beat),0);
 Keep:=GuideRequest; GuideRequest:=''; T:=LineOf(Line,True); GuideRequest:=Keep;
 if T<>2 then Exit;
 W.Tempo:=0; W.FillAt:=-1;
 for T:=0 to BL_TRACKS-1 do begin W.Has[T]:=False; W.Touched[T]:=False; W.Body[T]:='' end;
 if not ApplyItems(Line,W,0) then Exit;
 Beat.Tempo:=W.Tempo;
 for T:=0 to BL_TRACKS-1 do begin
  Beat.Touched[T]:=W.Touched[T];
  if W.Has[T] then Lay(W.Body[T],T=BL_BASS,Beat.Cell[T])
 end;
 if W.FillAt>=0 then begin Beat.Fill:=True; Lay(Copy(W.Body[BL_SNARE],1,W.FillAt),False,Beat.Plain) end;
 Compile:=True
end;

function NoteName(N:Byte):String;
const Names:array[0..11] of String[2]=('C','C#','D','D#','E','F','F#','G','G#','A','A#','B');
begin
 if N=0 then NoteName:='' else NoteName:=Names[(N-1) mod 12]+Chr(49+(N-1) div 12)
end;

function TrackText(var Beat:TBeat; Track:Integer):String;
var S:Integer; R:String;
begin
 R:='';
 for S:=0 to BL_STEPS-1 do
  if Beat.Cell[Track][S]=0 then R:=R+'.'
  else if Track<>BL_BASS then R:=R+'x'
  else begin if R<>'' then R:=R+' '; R:=R+NoteName(Beat.Cell[Track][S])+'@'+Chr(48+S div 10)+Chr(48+S mod 10) end;
 TrackText:=R
end;

(* The whole numbers written in a line, without the octaves of its notes. *)
procedure LineNumbers(var Line:String; var N:array of Integer; var Count:Integer);
var I,V:Integer;
begin
 Count:=0; I:=1;
 while I<=Length(Line) do
  if (Line[I]>='0') and (Line[I]<='9') then begin
   if (I>1) and ((Line[I-1]='#') or ((Line[I-1]>='A') and (Line[I-1]<='G') and (I>2) and
      ((Line[I-2]='B') or (Line[I-2]=',')))) then Inc(I)                 (* C2, D#1 *)
   else begin
    V:=NumAt(Line,I);
    if Count<=High(N) then begin N[Count]:=V; Inc(Count) end
   end
  end else Inc(I)
end;

function Passes(Request,Line:String; var Why:String):Boolean;
var Beat:TBeat; S,W,Prev,Q:String; P,J,K,V,Code,Count:Integer; Beats,Found,WithStyle:Boolean;
 N:array[0..39] of Integer; Need:array[0..BL_TRACKS-1] of Boolean;
begin
 Passes:=False; Why:='';
 if Line='' then begin Why:='no line'; Exit end;
 if not Compile(Line,Beat) then begin Why:='not a line of the language'; Exit end;
 WithStyle:=Line[1]='=';
 (* a pattern the request names must be used, and one it does not name must not *)
 if WithStyle then begin
  P:=Pos(':',Line); if P=0 then P:=Length(Line)+1;
  J:=FindStyle(Copy(Line,2,P-2));
  if not Named(Request,J) then begin Why:='that pattern was not asked for'; Exit end
 end else if NamesAny(Request) then begin Why:='the pattern that was named is missing'; Exit end;
 (* a tempo the line sets must be one the request gives; slow and fast are 80 and 160 *)
 P:=0;
 if Line[1]='T' then P:=2 else if Pos(':T',Line)>0 then P:=Pos(':T',Line)+2;
 if P>0 then begin
  S:=''; while (P<=Length(Line)) and (Line[P]>='0') and (Line[P]<='9') do begin S:=S+Line[P]; Inc(P) end;
  if not (HasWord(Request,S) or ((S='80') and HasWord(Request,'slow'))
     or ((S='160') and HasWord(Request,'fast'))) then begin Why:='tempo '+S+' was not asked for'; Exit end
 end
 else if HasWord(Request,'bpm') or HasWord(Request,'tempo') then begin Why:='the tempo is missing'; Exit end;
 (* Word by word: every number typed must be in the line ("beats 2 and 4"
    are steps 4 and 12), every note typed too, and a track that is named
    must be set or taken out.  The words of the pattern's own name are not
    tracks ("drum and bass"). *)
 Q:=Request;
 if WithStyle then begin
  S:=Bank[J].Words+',';
  while S<>'' do begin
   P:=Pos(',',S); W:=Copy(S,1,P-1); Delete(S,1,P);
   K:=Pos(' '+W+' ',' '+Q+' ');
   if K>0 then begin Delete(Q,K,Length(W)); Insert('*',Q,K) end
  end
 end;
 LineNumbers(Line,N,Count);
 for K:=0 to BL_TRACKS-1 do Need[K]:=False;
 Beats:=False; Prev:=''; Q:=Q+' ';
 while Q<>'' do begin
  P:=Pos(' ',Q); W:=Copy(Q,1,P-1); Delete(Q,1,P);
  Val(W,V,Code);
  if (Code=0) and (W<>'') then begin
   if Beats then V:=(V-1)*4;
   Found:=False;
   for K:=0 to Count-1 do if (N[K]=V) and not Found then begin N[K]:=-1; Found:=True end;
   if not Found then begin Why:='the number '+W+' is missing'; Exit end
  end
  else begin
   (* "on beats 2 and 4", but not "a rock beat 120 bpm" *)
   if W<>'and' then Beats:=((W='beat') or (W='beats')) and (Prev='on');
   if (Length(W)>=2) and (Length(W)<=3) and (W[1]>='a') and (W[1]<='g') and (W[Length(W)]>='1')
      and (W[Length(W)]<='3') and ((Length(W)=2) or (W[2]='#')) then begin
    S:=W; S[1]:=UpCase(S[1]);
    if Pos(S,Line)=0 then begin Why:='the note '+W+' is missing'; Exit end
   end;
   if (W='kick') then Need[BL_KICK]:=True;
   if (W='snare') then Need[BL_SNARE]:=True;
   if (W='clap') or (W='claps') then Need[BL_CLAP]:=True;
   if (W='hat') or (W='hats') or (W='hihat') or (W='hihats') then
    if Prev='open' then Need[BL_OPEN]:=True else Need[BL_HAT]:=True;
   if (W='bass') or (W='bassline') then Need[BL_BASS]:=True;
   if W='fill' then begin
    if (Prev='snare') and (Pos(':S',':'+Line)=0) and (Pos('-S',Line)=0) then Need[BL_SNARE]:=False;
    if Pos('!FILL',Line)=0 then begin Why:='the fill is missing'; Exit end
   end
  end;
  Prev:=W
 end;
 (* and the other way round: what the line does must be something the
    request speaks of, so that a request about nothing the tracker knows
    is not answered with a beat *)
 S:=Line+':';
 while S<>'' do begin
  P:=Pos(':',S); W:=Copy(S,1,P-1); Delete(S,1,P);
  Found:=True;
  if W='!FILL' then Found:=HasWord(Request,'fill')
  else if W='!HALF' then Found:=(Pos('half',Request)>0)
  else if (W[1]<>'=') and (W[1]<>'T') then begin
   if W[1]='-' then K:=TrackOf(W[2]) else K:=TrackOf(W[1]);
   case K of
    BL_KICK: Found:=(Pos('kick',Request)>0) or HasWord(Request,'floor');
    BL_SNARE: Found:=Pos('snare',Request)>0;
    BL_CLAP: Found:=Pos('clap',Request)>0;
    BL_HAT: Found:=Pos('hat',Request)>0;
    BL_OPEN: Found:=Pos('open',Request)>0;
    BL_BASS: Found:=(Pos('bass',Request)>0) or (Pos('drums',Request)>0)
   end
  end;
  if not Found then begin Why:='nothing was said about '+W; Exit end
 end;
 for K:=0 to BL_TRACKS-1 do if Need[K] then begin
  S:=TrackLetters[K+1];
  if (Pos(':'+S,':'+Line)=0) and (Pos('-'+S,Line)=0) then begin
   Why:='nothing is done about the track '+S; Exit
  end
 end;
 Passes:=True
end;

function LoadBank(FileName:String):Boolean;
var F:Text; S,Name,Rest,One,Words:String; P,Err:Integer; T:Integer;
begin
 LoadBank:=False; BankCount:=0;
 Assign(F,FileName); {$I-}Reset(F); Err:=IOResult;{$I+}
 if Err<>0 then Exit;
 while not Eof(F) do begin
  ReadLn(F,S);
  while (S<>'') and (S[Length(S)] in [' ',#13,#9]) do Delete(S,Length(S),1);
  if (S<>'') and (S[1]<>';') then begin
   P:=Pos(' ',S);
   if (P<2) or (P>13) or (BankCount=BL_MAXBANK) then begin Close(F); Exit end;
   Name:=Copy(S,1,P-1); Delete(S,1,P);
   for T:=1 to Length(Name) do if not (Name[T] in ['A'..'Z','0'..'9']) then begin Close(F); Exit end;
   (* a pattern is a line without a style of its own *)
   P:=Pos(' ',S);
   if P=0 then begin Words:=Name; for T:=1 to Length(Words) do if Words[T]>='A' then Words[T]:=Chr(Ord(Words[T])+32) end
   else begin
    (* the words: cleaned one by one, commas kept *)
    Rest:=Copy(S,P+1,255); S:=Copy(S,1,P-1); Words:='';
    repeat
     T:=Pos(',',Rest);
     if T=0 then One:=CleanRequest(Rest) else begin One:=CleanRequest(Copy(Rest,1,T-1)); Delete(Rest,1,T) end;
     if One<>'' then begin if Words<>'' then Words:=Words+','; Words:=Words+One end
    until T=0;
    if (Words='') or (Length(Words)>60) then begin Close(F); Exit end
   end;
   if (LineOf(S,False)<>2) or (Pos('=',S)>0) or (FindStyle(Name)<>0) then begin Close(F); Exit end;
   Inc(BankCount); Bank[BankCount].Name:=Name; Bank[BankCount].Line:=S; Bank[BankCount].Words:=Words
  end
 end;
 Close(F);
 LoadBank:=BankCount>0
end;

begin
 BankCount:=0; GuideRequest:=''
end.
