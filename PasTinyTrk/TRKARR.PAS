unit TRKARR;
(* PasTinyTrk: the arranger.  One sentence becomes a whole song:

       write me an acid christmas song
       a techno song of silent night at 140 bpm

   The arranger does not ask a network for the tune, and does not ask one
   how a song is built.  Tunes are a table, TUNES.TXT, as beats are; the
   sentence only picks from it:

     the tune    by its name, or by a word such as "christmas" that several
                 tunes share, and then the letters of the sentence choose
     the style   a pattern of BEATS.TXT that the sentence names, or house
     the tempo   a number from 60 to 220 in the sentence, or the tune's own
     the bass    an acid line if the sentence says acid, else the root of
                 each chord on the offbeats

   What comes out is a script, the same lines a person would type: the
   drums as requests in plain words, which the tracker gives to the beat
   expert (when there is none: as lines of the beat language), and the
   notes as acid and melody lines.  Emit is called with each line.  The
   song is: the riff without the kick, the tune, a
   breakdown, the tune again, and the first pattern to end.

   TUNES.TXT:   =NAME tempo names | words shared with other tunes
                CHORD note:length note:length ...        a bar a line
   A length is in sixteenths and a bar holds sixteen; r is a rest.  CHORD is
   a root (C, F#, ...) or two of them for the two halves of the bar.

   Dialect: Turbo Pascal 7, Delphi 1 and Free Pascal in TP mode. *)
{$IFDEF FPC}{$MODE TP}{$ENDIF}
{$R-}{$Q-}
interface
type TEmit=procedure(Line:String);
var ArrWhy:String;                         (* why no song was made, or what was chosen *)
(* The tunes of the file by their first names, with commas between; '' if there are none. *)
function TuneNames(TuneFile:String):String;
(* Is this sentence a request for a whole song?  It is if it says song or
   carol, names a tune, or has a word that tunes share, such as christmas. *)
function WantsSong(Request,TuneFile:String):Boolean;
(* False and ArrWhy if no tune could be had.  Emit must be a far procedure. *)
function Arrange(Request,TuneFile:String; Emit:TEmit):Boolean;

implementation
uses BEATLANG,TRKASK;
const
 MAXBARS=32;
 Riffs:array[0..2] of String[64]=(
  'c2 c2! c3~ . c2 g2 c2! . c3 c2~ . a#2! c2 g2~ c3! c2',     (* the tune's riff *)
  'c2 . c2 c3! . c2 . c2! c2 . c3~ c2~ . c2 a#2! g2~',        (* a sparser one *)
  'c2! - - c3~ - - c2~ - c2 c2 c3! - a#2~ - g2~ -');          (* long slides *)
type TBarText=String[100];
var Tagged:Boolean;                        (* PickTune: the sentence had a word tunes share *)
 Chord:array[0..MAXBARS-1] of String[4];
 Tune:array[0..MAXBARS-1] of TBarText;
 Bars:Integer;

function Num(V:Integer):String;
var S:String;
begin Str(V,S); Num:=S end;

function Has(Q,W:String):Boolean;
begin Has:=(W<>'') and (Pos(' '+W+' ',' '+Q+' ')>0) end;

(* Does Q hold one of the phrases of List, which has commas between them? *)
function HasAny(Q,List:String):Boolean;
var P:Integer;
begin
 HasAny:=True;
 repeat
  P:=Pos(',',List);
  if P=0 then begin if Has(Q,CleanRequest(List)) then Exit end
  else begin
   if Has(Q,CleanRequest(Copy(List,1,P-1))) then Exit;
   Delete(List,1,P)
  end
 until P=0;
 HasAny:=False
end;

function Word1(var S:String):String;
var P:Integer;
begin
 while (S<>'') and (S[1]=' ') do Delete(S,1,1);
 P:=Pos(' ',S);
 if P=0 then begin Word1:=S; S:='' end
 else begin Word1:=Copy(S,1,P-1); Delete(S,1,P) end
end;

(* A header line "=NAME tempo names | words" taken apart. *)
function Header(S:String; var Name:String; var Tempo:Integer; var Names,Tags:String):Boolean;
var W:String; E,P:Integer;
begin
 Header:=False;
 if (S='') or (S[1]<>'=') then Exit;
 Delete(S,1,1); Name:=Word1(S); W:=Word1(S); Val(W,Tempo,E);
 if (E<>0) or (Tempo<60) or (Tempo>220) or (Name='') then Exit;
 P:=Pos('|',S);
 if P=0 then begin Names:=S; Tags:='' end
 else begin Names:=Copy(S,1,P-1); Tags:=Copy(S,P+1,255) end;
 Header:=True
end;

(* Which tune of the file the sentence asks for: its number from 1, or 0.
   Sure is whether the sentence named it. *)
function PickTune(Q,TuneFile:String; var Sure:Boolean):Integer;
var F:Text; S,Name,Names,Tags:String; Tempo,N,ByName,NTag,Sum,I,K:Integer;
begin
 PickTune:=0; Sure:=False; ByName:=0; NTag:=0; N:=0; Tagged:=False;
 Assign(F,TuneFile); {$I-}Reset(F);{$I+}
 if IOResult<>0 then Exit;
 while not Eof(F) do begin
  ReadLn(F,S);
  if Header(S,Name,Tempo,Names,Tags) then begin
   Inc(N);
   if (ByName=0) and HasAny(Q,Names) then ByName:=N;
   if HasAny(Q,Tags) then Inc(NTag)
  end
 end;
 Close(F);
 if N=0 then Exit;
 Tagged:=NTag>0;
 if ByName<>0 then begin PickTune:=ByName; Sure:=True; Exit end;
 (* no name: the letters of the sentence choose, among the tunes whose
    shared words it has, or among them all *)
 Sum:=0; for I:=1 to Length(Q) do Sum:=(Sum+Ord(Q[I])) mod 1000;
 if NTag=0 then begin PickTune:=Sum mod N+1; Exit end;
 K:=Sum mod NTag+1; N:=0;
 Reset(F);
 while not Eof(F) do begin
  ReadLn(F,S);
  if Header(S,Name,Tempo,Names,Tags) then begin
   Inc(N);
   if HasAny(Q,Tags) then begin Dec(K); if K=0 then PickTune:=N end
  end
 end;
 Close(F)
end;

function TuneNames(TuneFile:String):String;
var F:Text; S,Name,Names,Tags,R:String; Tempo:Integer;
begin
 TuneNames:=''; R:='';
 Assign(F,TuneFile); {$I-}Reset(F);{$I+}
 if IOResult<>0 then Exit;
 while not Eof(F) do begin
  ReadLn(F,S);
  if Header(S,Name,Tempo,Names,Tags) then begin
   if Pos(',',Names)>0 then Names:=Copy(Names,1,Pos(',',Names)-1);
   Names:=CleanRequest(Names);
   if Length(R)+Length(Names)<230 then begin if R<>'' then R:=R+', '; R:=R+Names end
  end
 end;
 Close(F); TuneNames:=R
end;

function WantsSong(Request,TuneFile:String):Boolean;
var Q:String; Sure:Boolean;
begin
 Q:=CleanRequest(Request);
 WantsSong:=Has(Q,'song') or Has(Q,'carol');
 if not (Has(Q,'song') or Has(Q,'carol')) then
  if PickTune(Q,TuneFile,Sure)<>0 then WantsSong:=Sure or Tagged
end;

(* Read tune number Want: its bars into Chord and Tune. *)
function ReadTune(TuneFile:String; Want:Integer; var Name:String; var Tempo:Integer):Boolean;
(* Name is what the tune is called: the first of its names *)
var F:Text; S,N2,Names,Tags:String; T,N:Integer; Mine:Boolean;
begin
 ReadTune:=False; Bars:=0; N:=0; Mine:=False;
 Assign(F,TuneFile); {$I-}Reset(F);{$I+}
 if IOResult<>0 then Exit;
 while not Eof(F) do begin
  ReadLn(F,S);
  while (S<>'') and (S[Length(S)] in [' ',#13]) do Delete(S,Length(S),1);
  if (S<>'') and (S[1]<>';') then
   if Header(S,N2,T,Names,Tags) then begin
    Inc(N); Mine:=N=Want;
    if Mine then begin
     Tempo:=T; if Pos(',',Names)>0 then Names:=Copy(Names,1,Pos(',',Names)-1);
     Name:=CleanRequest(Names)
    end
   end else if Mine and (Bars<MAXBARS) then begin
    Chord[Bars]:=Word1(S); Tune[Bars]:=S; Inc(Bars)
   end
 end;
 Close(F);
 ReadTune:=Bars>0
end;

(* A note such as c2 or a#1 to semitones from c1, or -1. *)
function NoteNum(S:String):Integer;
const Semi:array['a'..'g'] of Byte=(9,11,0,2,4,5,7);
var N:Integer;
begin
 NoteNum:=-1;
 if (Length(S)<2) or (Length(S)>3) or (S[1]<'a') or (S[1]>'g') then Exit;
 N:=Semi[S[1]];
 if Length(S)=3 then begin if S[2]<>'#' then Exit; Inc(N) end;
 if (S[Length(S)]<'1') or (S[Length(S)]>'3') then Exit;
 NoteNum:=N+(Ord(S[Length(S)])-49)*12
end;

function NoteStr(N:Integer):String;
const Names:array[0..11] of String[2]=('c','c#','d','d#','e','f','f#','g','g#','a','a#','b');
begin
 while N<0 do N:=N+12; while N>35 do N:=N-12;
 NoteStr:=Names[N mod 12]+Chr(49+N div 12)
end;

(* How far a chord's root is from C, going down for the upper half of the octave. *)
function RootShift(var S:String):Integer;
const Semi:array['A'..'G'] of Byte=(9,11,0,2,4,5,7);
var N:Integer;
begin
 RootShift:=0;
 if (S='') or (UpCase(S[1])<'A') or (UpCase(S[1])>'G') then begin S:=''; Exit end;
 N:=Semi[UpCase(S[1])]; Delete(S,1,1);
 if (S<>'') and (S[1]='#') then begin Inc(N); Delete(S,1,1) end;
 if N>5 then N:=N-12;
 RootShift:=N
end;

(* The two halves of a bar: one root for both, or two. *)
procedure Shifts(C:String; var A,B:Integer);
begin
 A:=RootShift(C);
 if C<>'' then B:=RootShift(C) else B:=A
end;

(* A riff moved to the chord of bar B: sixteen places as an acid line. *)
function RiffLine(Riff,B:Integer):String;
var S,W,Tail,Line:String; I,A1,A2,N:Integer;
begin
 Shifts(Chord[B],A1,A2); S:=Riffs[Riff]; Line:='acid';
 for I:=0 to 15 do begin
  W:=Word1(S); Tail:='';
  while (W<>'') and (W[Length(W)] in ['!','~']) do begin Tail:=W[Length(W)]+Tail; Delete(W,Length(W),1) end;
  N:=NoteNum(W);
  if N>=0 then begin if I<8 then W:=NoteStr(N+A1) else W:=NoteStr(N+A2) end;
  Line:=Line+' '+W+Tail
 end;
 RiffLine:=Line
end;

(* The tune of bar B as a melody line that starts at row Row; '' if the bar is silent or wrong. *)
function TuneLine(B,Row:Integer):String;
var S,W,Line:String; P,L,E,I,Total:Integer; Any:Boolean;
begin
 TuneLine:=''; S:=Tune[B]; Line:='melody every 1 from '+Num(Row); Total:=0; Any:=False;
 while S<>'' do begin
  W:=Word1(S); P:=Pos(':',W);
  if P>0 then begin
   Val(Copy(W,P+1,3),L,E); W:=Copy(W,1,P-1);
   if (E<>0) or (L<1) or (Total+L>16) then Exit;
   if W='r' then W:='.' else if NoteNum(W)<0 then Exit else Any:=True;
   Line:=Line+' '+W; for I:=2 to L do Line:=Line+' .';
   Total:=Total+L
  end
 end;
 if Any then TuneLine:=Line
end;

function Arrange(Request,TuneFile:String; Emit:TEmit):Boolean;
var Q,Name,Style,Beat,Fill,NoKick,Line,S:String; Which,Tempo,Asked,I,J,V,E,NPat,P,B,Riff:Integer;
 Sure,AcidBass:Boolean; W,Rest:String; A1,A2:Integer;
begin
 Arrange:=False; Q:=CleanRequest(Request);
 Which:=PickTune(Q,TuneFile,Sure);
 if Which=0 then begin ArrWhy:='there is no tune to arrange: '+TuneFile+' is missing or empty'; Exit end;
 if not ReadTune(TuneFile,Which,Name,Tempo) then begin ArrWhy:='the tune could not be read'; Exit end;
 (* the style: a pattern of the bank that the sentence names *)
 Style:=''; Line:='';
 for J:=1 to BankCount do if (Style='') and Named(Q,J) then begin
  Line:='='+Bank[J].Name; Style:=Bank[J].Words; if Pos(',',Style)>0 then Style:=Copy(Style,1,Pos(',',Style)-1)
 end;
 AcidBass:=Has(Q,'acid') or Has(Q,'303');
 if Style='' then begin Style:='house'; Line:='=HOUSE' end;
 (* the tempo: a number the sentence gives *)
 Rest:=Q; Asked:=0;
 while Rest<>'' do begin
  W:=Word1(Rest); Val(W,V,E);
  if (E=0) and (V>=60) and (V<=220) then Asked:=V
 end;
 if Asked<>0 then Tempo:=Asked;
 (* whole patterns: the bars that are missing rest on the first chord *)
 while (Bars mod 4<>0) and (Bars<MAXBARS) do begin Chord[Bars]:=Chord[0]; Tune[Bars]:=''; Inc(Bars) end;
 NPat:=Bars div 4;
 if Style[1] in ['a','e','i','o','u'] then Beat:='make an ' else Beat:='make a ';
 Beat:=Beat+Style+' beat at '+Num(Tempo)+' bpm'; Fill:=Beat+' with a fill'; NoKick:=Beat+' with no kick';
 if not AskReady then begin
  (* no beat expert: the same three beats as lines of the beat language *)
  Beat:=Line+':T'+Num(Tempo); Fill:=Beat+':!FILL'; NoKick:=Beat+':-K'
 end;
 Emit('new');
 Emit('title '+Name+' '+Style);
 (* the drums: three requests to the beat expert, copied to the patterns that share them *)
 Emit('pattern 1'); Emit(Beat);
 for P:=2 to NPat-1 do Emit('copy '+Num(P));
 if NPat>1 then begin Emit('pattern '+Num(NPat)); Emit(Fill) end;
 Emit('pattern 0'); Emit(NoKick);
 Emit('copy '+Num(NPat+1));
 (* the notes: pattern 0 the riff alone, 1 to NPat the tune, NPat+1 the breakdown *)
 for P:=0 to NPat+1 do begin
  Emit('pattern '+Num(P));
  for I:=0 to 3 do begin
   if (P>=1) and (P<=NPat) then B:=(P-1)*4+I else B:=I;
   if (P=0) or (P=NPat+1) then Riff:=2 else if (NPat>2) and (P=NPat) then Riff:=1 else Riff:=0;
   Emit('bar '+Num(I+1));
   if AcidBass then Emit(RiffLine(Riff,B))
   else begin
    Shifts(Chord[B],A1,A2); S:=NoteStr(12+A1);
    for J:=1 to Length(S) do S[J]:=UpCase(S[J]);
    Emit('B'+S+'/4+2')
   end;
   if P>0 then begin S:=TuneLine(B,I*16); if S<>'' then Emit(S) end
  end;
  Emit('bar all')
 end;
 S:='order 0';
 for P:=1 to NPat do S:=S+' '+Num(P);
 S:=S+' '+Num(NPat+1);
 for P:=1 to NPat do S:=S+' '+Num(P);
 Emit(S+' 0');
 Emit('pattern 1');
 ArrWhy:=Name+' as '+Style+' at '+Num(Tempo)+' bpm, '+Num(NPat+2)+' patterns';
 if AcidBass then ArrWhy:=ArrWhy+', an acid line';
 if not Sure then ArrWhy:=ArrWhy+' (the tune was my choice)';
 Arrange:=True
end;

end.
