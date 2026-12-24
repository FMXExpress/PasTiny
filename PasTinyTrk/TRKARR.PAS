unit TRKARR;
(* PasTinyTrk: the arranger.  One sentence becomes a whole song:

       write me an acid christmas song
       a techno song of silent night at 140 bpm

   A sentence that names no tune gets one invented by rule (see Invent).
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
 MoodFile:String;                          (* the mood expert, MOOD.BIN; '' or missing: keywords choose *)
 ArrTake:Integer;                          (* 0: the tune a sentence always gets; another number, another tune for it *)
(* The tunes of the file by their first names, with commas between; '' if there are none. *)
function TuneNames(TuneFile:String):String;
(* Is this sentence a request for a whole song?  It is if it says song,
   carol, tune, music, melody or piece, names a tune, or has a word that tunes share, such as christmas. *)
function WantsSong(Request,TuneFile:String):Boolean;
(* False and ArrWhy if no tune could be had.  Emit must be a far procedure. *)
function Arrange(Request,TuneFile:String; Emit:TEmit):Boolean;

implementation
uses BEATLANG,TRKASK,MOODLANG;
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
 WantsSong:=True;
 if Has(Q,'song') or Has(Q,'carol') or Has(Q,'tune') or Has(Q,'music') or Has(Q,'melody') or Has(Q,'piece') then Exit;
 WantsSong:=False;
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


(* ------------------------------------------------------------------ *)
(* A tune that is in no table.  Nothing here is learned; it is the way
   tunes have long been made by rule:

     chords    one of a few progressions that are known to work, the
               canon's (C G A E F C F G) among them
     rhythm    each bar one of a few patterns of note lengths; a phrase
               ends on long notes
     notes     where a half bar begins, a note of the bar's chord; between,
               steps of the scale.  Only the white keys, so C major or A minor
     form      a phrase of four bars, the same phrase again over the next
               chords, a second phrase that starts higher, and the first
               again, ending on the key note

   The same motif (its rhythm and its ups and downs) is laid over each
   chord in turn, which is what a canon does.  The seed is the letters of
   the sentence, so a sentence always gives the same tune and another
   sentence another. *)
const
 NPROG=9; NMAJOR=5;
 Progs:array[0..NPROG-1] of String[8]=(
  'CGAEFCFG','CGAF','CAFG','CFAG','FGAC',          (* in C major *)
  'AFCG','AGFE','AFGA','ADFG');                    (* in A minor *)
 NRHY=11;
 Rhythms:array[0..NRHY-1] of String[12]=(
  '4444','6244','448','628','22444','42244','844','664','33244','88','2222224');
 (* which of them a tune of long notes, a mixed one and a busy one draw from *)
 Feels:array[1..3] of String[8]=('23679','0123578','04581:');     (* digits; ':' is 10 *)
 NEND=3;
 Endings:array[0..NEND-1] of String[4]=('88','C4','G');       (* lengths as letters of 0..9, A=10 ... G=16 *)
var Seed:Longint;

function Rnd(N:Integer):Integer;
begin
 Seed:=(Seed*1103515245+12345) and $7FFFFFFF;
 Rnd:=Integer((Seed shr 16) mod N)
end;

function LenOf(C:Char):Integer;
begin if C<='9' then LenOf:=Ord(C)-48 else LenOf:=Ord(C)-55 end;

(* A step of the white keys from c2 (0) as a note name; 13 is b3. *)
function DegStr(D:Integer):String;
const Keys:String[7]='cdefgab';
begin
 while D<2 do D:=D+7; while D>13 do D:=D-7;
 DegStr:=Keys[D mod 7+1]+Chr(50+D div 7)
end;

(* The note of the chord on Root (0 = C ... 6 = B) nearest to D. *)
function ChordTone(D,Root:Integer):Integer;
const Try:array[0..4] of ShortInt=(0,1,-1,2,-2);
var I,K:Integer;
begin
 ChordTone:=D;
 for I:=0 to 4 do begin
  K:=((D+Try[I]-Root) mod 7+7) mod 7;
  if (K=0) or (K=2) or (K=4) then begin ChordTone:=D+Try[I]; Exit end
 end
end;

type TMotif=record Rhy:array[0..3] of Byte; Step:array[0..3,0..7] of ShortInt end;

procedure NewMotif(var M:TMotif; Feel:Integer);
const Strong:array[0..5] of ShortInt=(-2,-1,0,1,1,2); Weak:array[0..4] of ShortInt=(-1,-1,1,1,0);
var B,I:Integer;
begin
 for B:=0 to 3 do begin
  M.Rhy[B]:=Ord(Feels[Feel][Rnd(Length(Feels[Feel]))+1])-48;
  for I:=0 to 7 do if I=0 then M.Step[B,I]:=Strong[Rnd(6)] else M.Step[B,I]:=Weak[Rnd(5)]
 end
end;

(* Motif M over the four chords from bar First.  The phrase starts near
   Start and, if Final, ends on the key note Tonic. *)
procedure Phrase(var M:TMotif; First,Start,Tonic:Integer; Final:Boolean);
var B,I,Pos,L,Cur,Root,E:Integer; R,S:String;
begin
 Cur:=Start; E:=Rnd(NEND);
 for B:=0 to 3 do begin
  Root:=(Ord(Chord[First+B][1])-Ord('C')+7) mod 7;
  if B=3 then R:=Endings[E] else R:=Rhythms[M.Rhy[B]];
  S:=''; Pos:=0;
  for I:=1 to Length(R) do begin
   L:=LenOf(R[I]);
   Cur:=Cur+M.Step[B,I-1];
   (* at the edge of the lead's range the tune turns back; it does not leap an octave *)
   while Cur>13 do Cur:=Cur-2; while Cur<2 do Cur:=Cur+2;
   if Pos mod 8=0 then begin
    Cur:=ChordTone(Cur,Root);
    if Cur>13 then Cur:=ChordTone(Cur-3,Root) else if Cur<2 then Cur:=ChordTone(Cur+3,Root)
   end;
   if Final and (B=3) and (I=Length(R)) then begin
    (* home: the key note nearest to where the tune is *)
    if Abs(Cur-Tonic)<=Abs(Cur-Tonic-7) then Cur:=Tonic else Cur:=Tonic+7;
    if Cur<2 then Cur:=Cur+7
   end;
   if S<>'' then S:=S+' ';
   S:=S+DegStr(Cur)+':'+Num(L); Pos:=Pos+L
  end;
  Tune[First+B]:=S
 end
end;

(* Fill Chord and Tune with sixteen bars.  Prog is the progression, or -1:
   then Minor says 0 the seed chooses, 1 major, 2 minor.  Feel is 1..3. *)
procedure Invent(Q:String; Prog,Minor,Feel:Integer; var Name:String);
var I,P,Tonic:Integer; A,B:TMotif; Pr:String;
begin
 Seed:=7; for I:=1 to Length(Q) do Seed:=(Seed*31+Ord(Q[I])) mod 2147483;
 if ArrTake<>0 then Seed:=(Seed+Longint(ArrTake)*7919) mod 2147483;
 for I:=1 to 3 do P:=Rnd(2);
 case Minor of
  1: P:=Rnd(NMAJOR);
  2: P:=NMAJOR+Rnd(NPROG-NMAJOR)
 else P:=Rnd(NPROG)
 end;
 if (Prog>=0) and (Prog<NPROG) then P:=Prog;
 if (Feel<1) or (Feel>3) then Feel:=2;
 Pr:=Progs[P]; if Length(Pr)=4 then Pr:=Pr+Pr;
 if P<NMAJOR then Tonic:=7 else Tonic:=5;
 Bars:=16;
 for I:=0 to 15 do Chord[I]:=Pr[I mod 8+1];
 Chord[15]:=DegStr(Tonic)[1]; Chord[15][1]:=UpCase(Chord[15][1]);
 NewMotif(A,Feel); NewMotif(B,Feel);
 Phrase(A,0,Tonic+2,Tonic,False);
 Phrase(A,4,Tonic+2,Tonic,False);
 Phrase(B,8,Tonic+4,Tonic,False);
 Phrase(A,12,Tonic+2,Tonic,True);
 Name:='tune '+Num(Integer(Seed mod 900)+100);
 if P<NMAJOR then Name:=Name+' in c' else Name:=Name+' in a minor'
end;

function Arrange(Request,TuneFile:String; Emit:TEmit):Boolean;
var Made,Mooded:Boolean; MProg,MFeel,MTempo:Integer; MLine:String; Q,Name,Style,Beat,Fill,NoKick,Line,S:String; Which,Tempo,Asked,I,J,V,E,NPat,P,B,Riff:Integer;
 Sure,AcidBass:Boolean; W,Rest:String; A1,A2:Integer;
begin
 Arrange:=False; Mooded:=False; Q:=CleanRequest(Request);
 Which:=PickTune(Q,TuneFile,Sure);
 (* a tune of the table if the sentence names one, or has a word that tunes
    share and does not ask for a new one; else one is invented *)
 Made:=not Sure and (not Tagged or Has(Q,'original') or Has(Q,'new song') or Has(Q,'new tune') or Has(Q,'invent')
  or Has(Q,'your own') or Has(Q,'made up'));
 if Made then begin
  I:=0;
  if Has(Q,'minor') or Has(Q,'dark') or Has(Q,'sad') or Has(Q,'acid') then I:=2;
  if Has(Q,'major') or Has(Q,'happy') or Has(Q,'bright') then I:=1;
  (* the mood expert reads the sentence and chooses the progression, how busy
     the tune is and the tempo; without it a few keywords do *)
  Mooded:=(MoodFile<>'') and AskMood(MoodFile,Q,MLine) and MoodParse(MLine,MProg,MFeel,MTempo);
  if Mooded then begin Invent(Q,MProg,0,MFeel,Name); Tempo:=MTempo; Emit('; mood '+MLine) end
  else begin Invent(Q,-1,I,2,Name); Tempo:=128; if Has(Q,'acid') then Tempo:=132 end
 end
 else if not ReadTune(TuneFile,Which,Name,Tempo) then begin ArrWhy:='the tune could not be read'; Exit end;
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
 if Made and Mooded then ArrWhy:=ArrWhy+' (the tune is invented, mood '+MLine+')'
 else if Made then ArrWhy:=ArrWhy+' (the tune is invented)'
 else if not Sure then ArrWhy:=ArrWhy+' (the tune was my choice)';
 Arrange:=True
end;

end.
