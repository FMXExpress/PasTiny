unit TRKUI;
(* PasTinyTrk: the tracker itself.  One 80 x 25 screen:

     the pattern on the left, 64 rows of four channels
     the song on the right: pattern, order, tempo, samples, sound, expert
     a line to type on, a line that answers, a line of keys

   What is typed on the line is a command (save, load, play, pattern 2,
   order 0 0 1, bar 3, melody e3 . g3 ...), a line of the beat language
   (=HOUSE:T128:-H), or anything else, which goes to the beat expert:

       fast techno beat with no hats and a fill  ->  =TECHNO:T160:-H:!FILL

   and the line it writes is laid into the pattern on the screen.

   Without a screen (input from a file) the same lines are read as a
   script and what the answer line would say is printed, which is how the
   tracker is tested and how a song can be built from a text file.

   Dialect: Turbo Pascal 7, Delphi 1 and Free Pascal in TP mode. *)
{$IFDEF FPC}{$MODE TP}{$ENDIF}
{$R-}{$Q-}
interface
procedure Run;

implementation
uses TRKSYS,TRKSONG,TRKKIT,TRKMIX,TRKSND,TRKASK,BEATLANG,TRKARR;

const
 GRIDTOP=3; GRIDROWS=19; PANEL=58; MAXINPUT=250;
 A_TEXT=$07; A_DIM=$08; A_BEAT=$0F; A_BAR=$0E; A_ROW=$1F; A_CELL=$70; A_PLAY=$2F;
 A_TITLE=$30; A_KEYS=$70; A_ANSWER=$0E; A_HEAD=$0B;
 ChanName:array[0..T_CHANS-1] of String[10]=('kick','drums','bass','melody');
 Hex:String[16]='0123456789ABCDEF';
 (* kick red, snare yellow, clap magenta, hats cyan, bass green, lead blue, acid magenta and red *)
 SmpColour:array[1..9] of Byte=($0C,$0E,$0D,$0B,$03,$0A,$09,$0D,$0C);
var
 CurPat,CurRow,CurChan,CurField,Octave,CurSmp,CurOrder:Integer;
 FromBar,ToBar:Integer;                (* where a beat is laid: bars 0..3 of the pattern *)
 Input,Answer,FileName:String;
 Kept,KeptLine:String;                          (* in a script: the answer before this one *)
 Prompting,Quit,HaveSound,Scripted,Dirty:Boolean;
 SeenRow,SeenPat:Integer;

function Num(V:Longint; W:Integer):String;
var S:String;
begin Str(V,S); while Length(S)<W do S:='0'+S; Num:=S end;

function Hex2(V:Byte):String;
begin Hex2:=Hex[V shr 4+1]+Hex[V and 15+1] end;

function Lower(S:String):String;
var I:Integer;
begin
 for I:=1 to Length(S) do if (S[I]>='A') and (S[I]<='Z') then S[I]:=Chr(Ord(S[I])+32);
 Lower:=S
end;

function Upper(S:String):String;
var I:Integer;
begin
 for I:=1 to Length(S) do S[I]:=UpCase(S[I]);
 Upper:=S
end;

(* The first word of S, taken off it. *)
function Word1(var S:String):String;
var P:Integer;
begin
 while (S<>'') and (S[1]=' ') do Delete(S,1,1);
 P:=Pos(' ',S);
 if P=0 then begin Word1:=S; S:='' end
 else begin Word1:=Copy(S,1,P-1); Delete(S,1,P) end;
 while (S<>'') and (S[1]=' ') do Delete(S,1,1)
end;

function IsNumber(S:String; var V:Integer):Boolean;
var Code:Integer;
begin Val(S,V,Code); IsNumber:=(S<>'') and (Code=0) end;

function CellText(var C:TCell):String;
var S:String;
begin
 S:=NoteText(C.Note)+' ';
 if C.Sample=0 then S:=S+'..' else S:=S+Hex2(C.Sample);
 if (C.Effect=0) and (C.Param=0) then S:=S+' ...' else S:=S+' '+Hex[C.Effect and 15+1]+Hex2(C.Param);
 CellText:=S
end;

(* The tempo a pattern sets on its first row, or 0. *)
function PatternTempo(N:Integer):Integer;
begin
 PatternTempo:=0;
 if (Song.Pat[N]<>nil) and (Song.Pat[N]^[0,0].Effect=$F) and (Song.Pat[N]^[0,0].Param>=32) then
  PatternTempo:=Song.Pat[N]^[0,0].Param
end;

procedure Draw;
var I,R,C,X,A,FA:Integer; S:String; Cell:TCell; P:PPattern;
begin
 PutPad(1,1,80,' PasTinyTrk   '+Song.Title,A_TITLE);
 PutAt(81-Length(FileName)-1,1,FileName,A_TITLE);
 S:='   ';
 for C:=0 to T_CHANS-1 do begin S:=S+' '+ChanName[C]; while Length(S)<3+(C+1)*13 do S:=S+' ' end;
 PutPad(1,2,PANEL-1,S,A_HEAD);
 P:=Song.Pat[CurPat];
 for I:=0 to GRIDROWS-1 do begin
  R:=CurRow-GRIDROWS div 2+I;
  if (R<0) or (R>=T_ROWS) then PutPad(1,GRIDTOP+I,PANEL-1,'',A_TEXT)
  else begin
   if R mod 16=0 then A:=A_BAR else if R mod 4=0 then A:=A_BEAT else A:=A_TEXT;
   if R=CurRow then A:=A_ROW;
   if Playing and (PlayPat=CurPat) and (PlayRow=R) then A:=A_PLAY;
   PutAt(1,GRIDTOP+I,Num(R,2)+' ',A);
   for C:=0 to T_CHANS-1 do begin
    if P=nil then FillChar(Cell,SizeOf(Cell),0) else Cell:=P^[R,C];
    S:=CellText(Cell); X:=4+C*13;
    PutAt(X,GRIDTOP+I,' '+S+' '+Chr(179),A);
    (* a colour for each instrument, and one for commands, on the row's own background *)
    if Cell.Sample<>0 then begin
     if Cell.Sample<=9 then FA:=SmpColour[Cell.Sample] else FA:=$0F;
     if (A and $F0)=$20 then FA:=$0F;
     if Cell.Note<>0 then PutAt(X+1,GRIDTOP+I,Copy(S,1,3),(A and $F0) or FA);
     PutAt(X+5,GRIDTOP+I,Copy(S,5,2),(A and $F0) or FA)
    end;
    if (Cell.Effect<>0) or (Cell.Param<>0) then PutAt(X+8,GRIDTOP+I,Copy(S,8,3),(A and $F0) or $0A);
    if (R=CurRow) and (C=CurChan) and not Prompting then begin
     FA:=A_CELL;
     case CurField of
      0: PutAt(X+1,GRIDTOP+I,Copy(S,1,3),FA);
      1: PutAt(X+5,GRIDTOP+I,Copy(S,5,2),FA);
      2: PutAt(X+8,GRIDTOP+I,Copy(S,8,3),FA)
     end
    end
   end;
   PutAt(56,GRIDTOP+I,'  ',A_TEXT)
  end
 end;
 (* the song *)
 for I:=2 to 22 do PutPad(PANEL,I,80-PANEL+1,'',A_TEXT);
 PutAt(PANEL,3,'Pattern '+Num(CurPat,2)+'   bars '+Chr(49+FromBar)+'-'+Chr(49+ToBar),A_BEAT);
 S:='Order';
 for I:=0 to Song.Len-1 do if Length(S)<60 then S:=S+' '+Num(Song.Order[I],1);
 PutAt(PANEL,4,Copy(S,1,22),A_TEXT); if Length(S)>22 then PutAt(PANEL,5,Copy(S,23,22),A_TEXT);
 if Playing then S:='Playing '+Num(PlayPat,2)+':'+Num(PlayRow,2)+'  '+Num(Tempo,1)+' bpm'
 else if PatternTempo(CurPat)<>0 then S:='Tempo '+Num(PatternTempo(CurPat),1)+' bpm'
 else S:='Tempo as before';
 PutAt(PANEL,6,S,A_TEXT);
 PutAt(PANEL,7,'Octave '+Chr(48+Octave)+'   Sample '+Hex2(CurSmp),A_TEXT);
 for I:=1 to 9 do begin
  if I=CurSmp then A:=A_BEAT else A:=SmpColour[I] and 7;
  if (I<>CurSmp) and (A=1) then A:=9;
  if Song.Smp[I].Len>0 then PutAt(PANEL,8+I,Hex2(I)+' '+Song.Smp[I].Name,A)
 end;
 S:=SndName; PutAt(PANEL,18,Copy(S,1,22),A_DIM); PutAt(PANEL,19,Copy(S,23,22),A_DIM);
 if AskReady then S:='beat expert ready' else S:='no beat expert';
 PutAt(PANEL,20,S,A_DIM);
 S:=''; for I:=1 to 80 do S:=S+Chr(196);
 PutAt(1,22,S,A_DIM);
 if Length(Input)>76 then S:=Copy(Input,Length(Input)-75,76) else S:=Input;
 PutPad(1,23,80,'> '+S,A_BEAT);
 PutPad(1,24,80,Copy(Answer,1,80),A_ANSWER);
 if Prompting then S:=' Enter: do it   Esc: back to the pattern   type a request, a command or a line'
 else S:=' F1 help F2 save F3 load F5 song F6 pattern F8 stop  Enter ask a beat  F10 quit';
 PutPad(1,25,80,S,A_KEYS);
 if Prompting then begin
  I:=Length(Input); if I>76 then I:=76;
  Show(3+I,23)
 end else Show(0,0);
 SeenRow:=PlayRow; SeenPat:=PlayPat; Dirty:=False
end;

procedure Say(S:String);
begin Answer:=S; Dirty:=True end;

(* What the expert is doing, on the answer line; Esc stops it. *)
procedure ShowAsk(Reading:Boolean; Done,Total:Integer; var Part:String); far;
begin
 if Scripted then Exit;
 if Reading then Answer:='the beat expert is reading  '+Num(Done,1)+'/'+Num(Total,1)
 else Answer:='the beat expert writes  '+Part;
 Draw;
 while KeyHit do if GetKey=K_ESC then AskCancel:=True
end;

procedure StartPlay(OnePat:Integer);
begin
 SndStop;
 if OnePat>=0 then PlayStart(0,0,OnePat,True) else PlayStart(CurOrder,0,-1,True);
 if HaveSound then SndStart else Say('playing without sound: '+SndName);
 Dirty:=True
end;

procedure StopPlay;
begin SndStop; PlayStop; Dirty:=True end;

(* A script cannot wait for a key: with a device named, it plays the song
   once through (a pattern once round) and then goes on to its next line. *)
procedure PlayOut(OnePat:Integer);
var Row,Rows:Integer;
begin
 SndStop;
 if OnePat>=0 then PlayStart(0,0,OnePat,True) else PlayStart(0,0,-1,False);
 SndStart; Row:=-1; Rows:=0;
 while Playing and ((OnePat<0) or (Rows<=T_ROWS)) do begin
  SndPoll;
  if PlayRow<>Row then begin Row:=PlayRow; Inc(Rows) end
 end;
 StopPlay
end;

(* The sound is stopped while nothing polls it, and goes on afterwards. *)
procedure Pause(Really:Boolean);
begin
 if not (Playing and HaveSound) then Exit;
 if Really then SndStop else SndStart
end;

function WithExt(S,Ext:String):String;
var I:Integer; Dot:Boolean;
begin
 Dot:=False;
 for I:=1 to Length(S) do begin
  if S[I]='.' then Dot:=True;
  if S[I] in ['\','/',':'] then Dot:=False
 end;
 if Dot then WithExt:=S else WithExt:=S+Ext
end;

(* A note as typed (c2, f#3) to 1..36, or 0. *)
function NoteOfText(S:String):Integer;
const Semi:array['a'..'g'] of Byte=(9,11,0,2,4,5,7);
var N:Integer;
begin
 NoteOfText:=0; S:=Lower(S);
 if (Length(S)<2) or (Length(S)>3) or (S[1]<'a') or (S[1]>'g') then Exit;
 N:=Semi[S[1]];
 if Length(S)=3 then begin if S[2]<>'#' then Exit; Inc(N) end;
 if (S[Length(S)]<'1') or (S[Length(S)]>'3') then Exit;
 NoteOfText:=N+(Ord(S[Length(S)])-49)*12+1
end;

(* melody [every N] [from R] notes: a note, or . for nothing, every N rows of the melody channel *)
procedure Melody(Rest:String);
var W:String; Every,Row,N,V,Count:Integer; P:PPattern;
begin
 Every:=2; Row:=FromBar*16; Count:=0;
 P:=Pattern(CurPat); if P=nil then begin Say('no memory for the pattern'); Exit end;
 while Rest<>'' do begin
  W:=Lower(Word1(Rest));
  if (W='every') and IsNumber(Copy(Rest,1,Pos(' ',Rest+' ')-1),V) and (V>=1) and (V<=16) then begin
   Every:=V; W:=Word1(Rest)
  end else if (W='from') and IsNumber(Copy(Rest,1,Pos(' ',Rest+' ')-1),V) and (V>=0) and (V<T_ROWS) then begin
   Row:=V; W:=Word1(Rest)
  end else if W='clear' then begin
   for N:=FromBar*16 to ToBar*16+15 do begin P^[N,K_MELODY].Note:=0; P^[N,K_MELODY].Sample:=0 end
  end else begin
   if W<>'.' then begin
    N:=NoteOfText(W);
    if N=0 then begin Say('"'+W+'" is not a note: c1 to b3, or . for nothing'); Exit end;
    if Row<T_ROWS then begin P^[Row,K_MELODY].Note:=N; P^[Row,K_MELODY].Sample:=CurSmp; Inc(Count) end
   end;
   Row:=Row+Every
  end
 end;
 Say('melody: '+Num(Count,1)+' notes in pattern '+Num(CurPat,1))
end;

(* acid [up N] [down N] notes: an acid line on the bass channel, a note a row.
   c2 is a note, c2! an accented one, c2~ a slide to it from the note before,
   . a rest that cuts the sound and - a row left to ring.  The notes given are
   said again until the bars are full, so sixteen of them are a riff. *)
procedure Acid(Rest:String);
const A_MAX=64; A_REST=0; A_HOLD=255;
var W:String; Shift,V,N,I,Count,Row:Integer; P:PPattern; After:Boolean;
 Nt:array[0..A_MAX-1] of Byte; Fl:array[0..A_MAX-1] of Byte;
begin
 Shift:=0; Count:=0;
 P:=Pattern(CurPat); if P=nil then begin Say('no memory for the pattern'); Exit end;
 while Rest<>'' do begin
  W:=Lower(Word1(Rest));
  if ((W='up') or (W='down')) and IsNumber(Copy(Rest,1,Pos(' ',Rest+' ')-1),V) and (V>=0) and (V<=24) then begin
   if W='up' then Shift:=V else Shift:=-V; W:=Word1(Rest)
  end else if W<>'' then begin
   if Count>=A_MAX then begin Say('an acid line is at most 64 notes'); Exit end;
   Fl[Count]:=0;
   if W='.' then Nt[Count]:=A_REST else if W='-' then Nt[Count]:=A_HOLD
   else begin
    while (W<>'') and (W[Length(W)] in ['!','~']) do begin
     if W[Length(W)]='!' then Fl[Count]:=Fl[Count] or 1 else Fl[Count]:=Fl[Count] or 2;
     Delete(W,Length(W),1)
    end;
    N:=NoteOfText(W);
    if N=0 then begin Say('"'+W+'" is not a note: c1 to b3, . for a rest, - to hold'); Exit end;
    N:=N+Shift; while N<1 do N:=N+12; while N>T_NOTES do N:=N-12;
    Nt[Count]:=N
   end;
   Inc(Count)
  end
 end;
 if Count=0 then begin Say('acid c2 c2! c3~ . c2 ...   a note a row'); Exit end;
 After:=False; I:=0;
 for Row:=FromBar*16 to ToBar*16+15 do begin
  FillChar(P^[Row,K_ACIDCHAN],SizeOf(TCell),0);
  if Nt[I]=A_REST then begin P^[Row,K_ACIDCHAN].Effect:=$C; After:=False end
  else if Nt[I]<>A_HOLD then begin
   P^[Row,K_ACIDCHAN].Note:=Nt[I];
   if (Fl[I] and 1)<>0 then P^[Row,K_ACIDCHAN].Sample:=K_ACCENT else P^[Row,K_ACIDCHAN].Sample:=K_ACID;
   if ((Fl[I] and 2)<>0) and After then begin
    P^[Row,K_ACIDCHAN].Effect:=3; P^[Row,K_ACIDCHAN].Param:=$30
   end;
   After:=True
  end;
  Inc(I); if I>=Count then I:=0
 end;
 Say('acid: '+Num(Count,1)+' steps over bars '+Chr(49+FromBar)+'-'+Chr(49+ToBar)+' of pattern '+Num(CurPat,1))
end;

(* Whether what follows "acid" is a line of notes and not a request ("acid beat at 130 bpm"). *)
function AcidLine(Rest:String):Boolean;
var W:String;
begin
 W:=Lower(Word1(Rest));
 while (W<>'') and (W[Length(W)] in ['!','~']) do Delete(W,Length(W),1);
 AcidLine:=(W='up') or (W='down') or (W='.') or (W='-') or (NoteOfText(W)<>0)
end;

(* A pattern as text, for scripts: one line a channel, a letter a row. *)
procedure Listing;
const Mark:String[10]='KSCHOBLAA?';
var C,R:Integer; S:String; P:PPattern;
begin
 P:=Song.Pat[CurPat];
 WriteLn('  pattern ',CurPat,' tempo ',PatternTempo(CurPat));
 for C:=0 to T_CHANS-1 do begin
  S:='';
  for R:=0 to T_ROWS-1 do
   if (P=nil) or (P^[R,C].Note=0) then S:=S+'.'
   else if P^[R,C].Sample in [1..9] then S:=S+Mark[P^[R,C].Sample] else S:=S+'?';
  WriteLn('  ',C+1,' ',S)
 end
end;

procedure LayLine(Line,Note:String);
var Beat:TBeat;
begin
 if not Compile(Line,Beat) then begin Say('"'+Line+'" is not a line of the beat language'); Exit end;
 if not LayBeat(Beat,CurPat,FromBar,ToBar) then begin Say('no memory for the pattern'); Exit end;
 Say(Note+Line)
end;

procedure Help;
const Lines:array[1..24] of String[78]=(
 'PasTinyTrk: a four channel tracker that takes beats in plain words',
 '',
 'In the pattern   arrows, PgUp, PgDn, Home, End, Tab move',
 '   z s x d c v g b h n j m   notes of the octave, q 2 w 3 e r 5 t 6 y 7 u the next',
 '   0-9 a-f in the sample and command columns     Del or . clears',
 '   [ ]  octave     < >  sample     - +  pattern     Space  play or stop',
 '',
 'Enter opens the line.  A whole song:  acid christmas song    techno silent night',
 'or what the drums and the bass should do:',
 '   make a house beat at 128 bpm          fast techno beat with no hats',
 '   kick every 4 and snare on beats 2 and 4     bass c2 on the offbeats',
 '   dnb groove with a fill                tempo 140',
 'or a line of the beat language:  =HOUSE:T128:-H:K/3:BC2/4+2:!FILL',
 'or a command:',
 '   save NAME    load NAME    wav NAME    new    clear    quit',
 '   pattern N    order 0 0 1 2    copy N (this pattern to N)    bar N, bar all',
 '   play, play song, stop    rate 11025    device auto, sb, adlib, speaker, none',
 '   melody e3 . e3 . e3 . . .     a note every 2 rows of channel 4',
 '   melody every 4 from 32 c3 d3 e3   sample 10 VOICE: a WAV file for melody',
 '   fx 4 0-15 486    a command on rows of a channel: 4 vibrato, 7 tremolo,',
 '   E9 retrigger, EC cut, ED delay, E1 E2 fine slides, EA EB fine volume',
 '   acid c2 c2! c3~ . c2 g2!   a 303 line     styles, tunes: what can be asked for',
 'The patterns the expert starts from are in BEATS.TXT; add your own there.',
 'Press a key.');
var I:Integer;
begin
 for I:=1 to 25 do PutPad(1,I,80,'',A_TEXT);
 for I:=1 to 24 do if I=1 then PutAt(3,I+1,Lines[I],A_BEAT) else PutAt(3,I+1,Lines[I],A_TEXT);
 Show(0,0);
 repeat SndPoll until KeyHit or Closing;
 if KeyHit then I:=GetKey;
 Dirty:=True
end;

procedure Command(S:String); forward;

(* A line of the arranger's script: shown in a script, and done. *)
procedure ArrLine(Line:String); far;
begin
 if Scripted then WriteLn('  ',Line);
 if Line[1]=';' then Exit;
 Answer:=''; Command(Line);
 if Scripted and (Pos(' beat at ',Line)>0) and (Answer<>'') then WriteLn('  ',Answer)
end;

(* Does the sentence speak of a beat: a track, a tempo, a step?  What does
   not is taken as a wish for a song, in the style it names if it names one. *)
function BeatTalk(Raw,Q:String):Boolean;
const NW=24; TEMPOWORDS=21;
 Words:array[1..NW] of String[8]=('kick','kicks','snare','snares','clap','claps','hat','hats','bass',
  'step','steps','beat','beats','bar','fill','offbeats','groove','drum','drums','pattern',
  'tempo','bpm','faster','slower');
var I,Spaces:Integer;
begin
 BeatTalk:=True; Spaces:=0;
 for I:=1 to Length(Q) do if Q[I]=' ' then Inc(Spaces);
 (* a line of the beat language that went wrong is not a wish for a song *)
 for I:=1 to Length(Raw) do if Raw[I] in ['/','@','=',':','!','+'] then Exit;
 for I:=1 to NW do if Pos(' '+Words[I]+' ',' '+Q+' ')>0 then
  (* a tempo is beat talk only when little else is said: "tempo 140", "a bit faster" *)
  if (I<TEMPOWORDS) or (Spaces<=2) then Exit;
 BeatTalk:=False
end;

(* song ..., or a sentence that asks for one: the arranger writes a script and it is done. *)
procedure MakeSong(Request:String);
var F:String;
begin
 MoodFile:=HomeDir+'MOOD.BIN';
 Pause(True);
 F:=HomeDir+'TUNES.TXT';
 if not Arrange(Request,F,ArrLine) then begin
  F:='TUNES.TXT';
  if not Arrange(Request,F,ArrLine) then begin Pause(False); Say(ArrWhy); Exit end
 end;
 Pause(False);
 CurPat:=1; CurRow:=0; Say('a song: '+ArrWhy)
end;

procedure Command(S:String);
var W,Rest,Line,Q:String; V,I,N:Integer; P,P2:PPattern;
begin
 while (S<>'') and (S[Length(S)] in [' ',#13,#9]) do Delete(S,Length(S),1);
 while (S<>'') and (S[1]=' ') do Delete(S,1,1);
 if S='' then Exit;
 Rest:=S; W:=Lower(Word1(Rest));
 if ((W='quit') or (W='exit')) and (Rest='') then Quit:=True
 else if (W='help') and (Rest='') then begin if not Scripted then Help end
 else if W='save' then begin
  if Rest<>'' then FileName:=Upper(WithExt(Rest,'.MOD'));
  Pause(True);
  if SaveMod(FileName) then Say('saved '+FileName) else Say('could not write '+FileName);
  Pause(False)
 end
 else if (W='load') and (Rest<>'') and (Pos(' ',Rest)=0) then begin
  StopPlay;
  if LoadMod(WithExt(Rest,'.MOD')) then begin
   FileName:=Upper(WithExt(Rest,'.MOD')); CurPat:=Song.Order[0]; CurOrder:=0; CurRow:=0;
   Say('loaded '+FileName)
  end else Say('could not read '+WithExt(Rest,'.MOD')+' as a four channel module')
 end
 else if (W='wav') and (Pos(' ',Rest)=0) then begin
  StopPlay;
  if Rest='' then Rest:='SONG';
  if RenderWav(WithExt(Rest,'.WAV'),900) then Say('wrote '+Upper(WithExt(Rest,'.WAV')))
  else Say('could not write '+WithExt(Rest,'.WAV'))
 end
 else if (W='new') and (Rest='') then begin
  StopPlay; NewSong;
  if not MakeKit then Say('no memory for the kit') else Say('a new song');
  CurSmp:=K_LEAD; CurPat:=0; CurRow:=0; CurOrder:=0; FromBar:=0; ToBar:=3
 end
 else if (W='clear') and (Rest='') then begin ClearPattern(CurPat); Say('pattern '+Num(CurPat,1)+' is empty') end
 else if (W='stop') and (Rest='') then begin StopPlay; Say('stopped') end
 else if (W='play') and ((Rest='') or (Lower(Rest)='pattern')) then begin
  if Scripted and HaveSound then begin PlayOut(CurPat); Say('played pattern '+Num(CurPat,1)+' on '+SndName) end
  else begin StartPlay(CurPat); if HaveSound then Say('playing pattern '+Num(CurPat,1)) end
 end
 else if (W='play') and (Lower(Rest)='song') then begin
  if Scripted and HaveSound then begin PlayOut(-1); Say('played the song on '+SndName) end
  else begin StartPlay(-1); if HaveSound then Say('playing the song') end
 end
 else if ((W='pattern') or (W='pat')) and IsNumber(Rest,V) then begin
  if (V<0) or (V>=T_MAXPAT) then Say('patterns are 0 to '+Num(T_MAXPAT-1,1))
  else begin CurPat:=V; Say('pattern '+Num(V,1)) end
 end
 else if (W='copy') and IsNumber(Rest,V) then begin
  if (V<0) or (V>=T_MAXPAT) or (V=CurPat) then Say('copy to which pattern?')
  else begin
   P:=Pattern(CurPat); P2:=Pattern(V);
   if (P=nil) or (P2=nil) then Say('no memory for the pattern')
   else begin P2^:=P^; Say('pattern '+Num(CurPat,1)+' copied to '+Num(V,1)) end
  end
 end
 else if (W='bar') and (Lower(Rest)='all') then begin FromBar:=0; ToBar:=3; Say('beats go into all four bars') end
 else if (W='bar') and IsNumber(Rest,V) and (V>=1) and (V<=4) then begin
  FromBar:=V-1; ToBar:=V-1; Say('beats go into bar '+Num(V,1))
 end
 else if (W='rate') and IsNumber(Rest,V) and (V>=4000) and (V<=22050) then begin
  StopPlay; SndClose; MixRate:=V; HaveSound:=SndOpen; Say(SndName)
 end
 else if (W='device') and (Pos(' ',Rest)=0) and (Pos(','+Lower(Rest)+',',',auto,sb,adlib,speaker,none,')>0) then begin
  (* which card plays; a script has no sound until it names one *)
  StopPlay; SndClose;
  if Lower(Rest)='auto' then SndWant:=SND_AUTO else if Lower(Rest)='sb' then SndWant:=SND_BLASTER
  else if Lower(Rest)='adlib' then SndWant:=SND_ADLIB else if Lower(Rest)='speaker' then SndWant:=SND_SPEAKER
  else SndWant:=SND_NONE;
  HaveSound:=SndOpen; Say(SndName)
 end
 else if (W='order') and ((Rest='') or (Rest[1] in ['0'..'9'])) then begin
  N:=0; Line:=Rest;
  while (Line<>'') and (N<128) do
   if IsNumber(Word1(Line),V) and (V>=0) and (V<T_MAXPAT) then begin Song.Order[N]:=V; Inc(N) end
   else begin Say('the order is pattern numbers from 0 to '+Num(T_MAXPAT-1,1)); Exit end;
  if N>0 then begin Song.Len:=N; if CurOrder>=N then CurOrder:=0 end;
  Line:='order';
  for I:=0 to Song.Len-1 do if Length(Line)<70 then Line:=Line+' '+Num(Song.Order[I],1);
  Say(Line)
 end
 else if (W='title') and (Rest<>'') then begin Song.Title:=Copy(Rest,1,20); Say('title: '+Song.Title) end
 else if (W='sample') and (Rest<>'') then begin
  (* sample 10 VOICE: VOICE.WAV becomes sample 10, and melody plays it *)
  Line:=Word1(Rest);
  if not IsNumber(Line,V) or (V<10) or (V>T_MAXSMP) or (Rest='') then Say('sample N NAME: N from 10 to 31, NAME a WAV file')
  else if LoadWav(V,WithExt(Rest,'.WAV'),Line) then begin
   Song.Smp[V].Name:=Copy(Lower(Rest),1,22); CurSmp:=V;
   Say('sample '+Num(V,1)+' is '+WithExt(Rest,'.WAV')+', '+Num(Song.Smp[V].Len,1)+' bytes; melody now plays it (c3 as recorded)')
  end else Say(WithExt(Rest,'.WAV')+': '+Line)
 end
 else if W='fx' then begin
  (* fx 4 0 486, fx 2 12-15 E93: a command of three hex digits on rows of a channel *)
  Line:=Word1(Rest); Q:=Word1(Rest); N:=-1; I:=-1;
  if IsNumber(Line,V) and (V>=1) and (V<=T_CHANS) and (Length(Rest)=3) then begin
   if Pos('-',Q)>0 then begin
    if IsNumber(Copy(Q,1,Pos('-',Q)-1),N) and IsNumber(Copy(Q,Pos('-',Q)+1,3),I) then else N:=-1
   end else if IsNumber(Q,N) then I:=N else N:=-1
  end;
  if (N<0) or (I<N) or (I>=T_ROWS) or (Pos(UpCase(Rest[1]),Hex)=0) or (Pos(UpCase(Rest[2]),Hex)=0) or (Pos(UpCase(Rest[3]),Hex)=0)
  then Say('fx CHANNEL ROW COMMAND, such as fx 4 0 486 or fx 2 12-15 E93')
  else begin
   P:=Pattern(CurPat);
   if P=nil then Say('no memory for the pattern') else begin
    for V:=N to I do begin
     P^[V,Ord(Line[1])-49].Effect:=Pos(UpCase(Rest[1]),Hex)-1;
     P^[V,Ord(Line[1])-49].Param:=(Pos(UpCase(Rest[2]),Hex)-1)*16+Pos(UpCase(Rest[3]),Hex)-1
    end;
    Say('command '+Upper(Rest)+' on channel '+Line+', rows '+Num(N,1)+' to '+Num(I,1))
   end
  end
 end
 else if (W='use') and IsNumber(Rest,V) and (V>=1) and (V<=T_MAXSMP) then begin
  if Song.Smp[V].Len=0 then Say('there is no sample '+Num(V,1)) else begin CurSmp:=V; Say('melody plays sample '+Num(V,1)+', '+Song.Smp[V].Name) end
 end
 else if (W='tunes') and (Rest='') then begin
  Line:=TuneNames(HomeDir+'TUNES.TXT'); if Line='' then Line:=TuneNames('TUNES.TXT');
  if Line='' then Say('TUNES.TXT is missing') else Say('tunes: '+Line)
 end
 else if (W='styles') and (Rest='') then begin
  Line:='styles:';
  for I:=1 to BankCount do if Length(Line)+Length(Bank[I].Name)<240 then Line:=Line+' '+Lower(Bank[I].Name);
  Say(Line)
 end
 else if (W='song') and (Rest<>'') then MakeSong(Rest)
 else if W='melody' then Melody(Rest)
 else if (W='acid') and AcidLine(Rest) then Acid(Rest)
 else if (W='show') and (Rest='') then begin if Scripted then Listing end
 else if (W='row') and IsNumber(Rest,V) and (V>=0) and (V<T_ROWS) then CurRow:=V
 else if (W='screen') and (Rest<>'') then begin
  (* the picture a script leaves: the screen as it would be, as 4000 bytes *)
  Answer:=Kept; Input:=KeptLine; Draw; Input:=''; SaveScreen(WithExt(Rest,'.BIN')); Say('the screen is in '+WithExt(Rest,'.BIN'))
 end
 else begin
  (* a line of the beat language as it stands, or a request for the expert *)
  Line:=Upper(S);
  if (Pos(' ',S)=0) and (LineState(Line)=2) then LayLine(Line,'')
  else begin
   Q:=CleanRequest(S);
   (* not a command and not a line: a wish for a song, or a request for the beat expert *)
   if WantsSong(S,HomeDir+'TUNES.TXT') or WantsSong(S,'TUNES.TXT') or not BeatTalk(S,Q) then MakeSong(S)
   else if Length(Q)>72 then Say('that is too long for the expert: 72 letters at most')
   else if Q='' then Say('?')
   else if not AskReady then Say(AskWhy+'; type a line such as =HOUSE:T120')
   else begin
    Pause(True);
    if Ask(Q,Line) then begin
     if AskSecond then LayLine(Line,'(second choice) ') else LayLine(Line,'')
    end else Say('not understood ('+AskWhy+').  Try: acid christmas song / make a house beat at 128 bpm / kick every 4 / styles / tunes');
    Pause(False)
   end
  end
 end
end;

procedure MoveRow(D:Integer);
begin
 CurRow:=CurRow+D;
 if CurRow<0 then CurRow:=0 else if CurRow>=T_ROWS then CurRow:=T_ROWS-1
end;

procedure GridKey(K:Integer);
const Low:String[12]='zsxdcvgbhnjm'; High:String[12]='q2w3er5t6y7u';
var P:PPattern; N,D,V:Integer; C:Char;
begin
 Dirty:=True;
 case K of
  K_UP: MoveRow(-1);
  K_DOWN: MoveRow(1);
  K_PGUP: MoveRow(-16);
  K_PGDN: MoveRow(16);
  K_HOME: CurRow:=0;
  K_END: CurRow:=T_ROWS-1;
  K_TAB: CurChan:=(CurChan+1) mod T_CHANS;
  K_STAB: CurChan:=(CurChan+T_CHANS-1) mod T_CHANS;
  K_RIGHT: if CurField<2 then Inc(CurField) else begin CurField:=0; CurChan:=(CurChan+1) mod T_CHANS end;
  K_LEFT: if CurField>0 then Dec(CurField) else begin CurField:=2; CurChan:=(CurChan+T_CHANS-1) mod T_CHANS end;
  K_F1: Help;
  K_F2: begin Prompting:=True; Input:='save '+FileName end;
  K_F4: begin SaveScreen('SCREEN.BIN'); Say('the screen is in SCREEN.BIN') end;
  K_F3: begin Prompting:=True; Input:='load ' end;
  K_F5: StartPlay(-1);
  K_F6: StartPlay(CurPat);
  K_F8,K_ESC: StopPlay;
  K_F9,K_ENTER: begin Prompting:=True; Input:='' end;
  K_F10,K_ALTX: Quit:=True;
  32: if Playing then StopPlay else StartPlay(CurPat);
  K_DEL: begin
   P:=Pattern(CurPat);
   if P<>nil then with P^[CurRow,CurChan] do case CurField of
    0: begin Note:=0; Sample:=0 end;
    1: Sample:=0;
    2: begin Effect:=0; Param:=0 end
   end;
   MoveRow(1)
  end
  else if (K>=32) and (K<127) then begin
   C:=Chr(K); if (C>='A') and (C<='Z') then C:=Chr(K+32);
   if C='[' then begin if Octave>1 then Dec(Octave) end
   else if C=']' then begin if Octave<3 then Inc(Octave) end
   else if C='<' then begin if CurSmp>1 then Dec(CurSmp) end
   else if C='>' then begin if CurSmp<T_MAXSMP then Inc(CurSmp) end
   else if (C='+') or (C='=') then begin if CurPat<T_MAXPAT-1 then Inc(CurPat) end
   else if C='-' then begin if CurPat>0 then Dec(CurPat) end
   else if C='.' then GridKey(K_DEL)
   else begin
    P:=Pattern(CurPat); if P=nil then Exit;
    if CurField=0 then begin
     N:=Pos(C,Low); if N=0 then begin N:=Pos(C,High); if N>0 then N:=N+12 end;
     if N>0 then begin
      N:=N+(Octave-1)*12;
      if N<=T_NOTES then begin
       P^[CurRow,CurChan].Note:=N; P^[CurRow,CurChan].Sample:=CurSmp; MoveRow(1)
      end
     end
    end else begin
     D:=Pos(UpCase(C),Hex)-1;
     if D>=0 then with P^[CurRow,CurChan] do
      if CurField=1 then begin
       V:=((Sample shl 4) or D) and $FF; if V>T_MAXSMP then V:=D; Sample:=V
      end else begin
       V:=((Word(Effect) shl 8) or Param) shl 4 or D;
       Effect:=(V shr 8) and 15; Param:=V and 255
      end
    end
   end
  end
 end
end;

procedure PromptKey(K:Integer);
begin
 Dirty:=True;
 if K=K_ESC then begin Prompting:=False; Input:='' end
 else if K=K_ENTER then begin
  Prompting:=False; Command(Input); Input:=''
 end
 else if K=K_BS then begin if Input<>'' then Delete(Input,Length(Input),1) end
 else if (K>=32) and (K<127) and (Length(Input)<MAXINPUT) then Input:=Input+Chr(K)
 else if (K=K_F10) or (K=K_ALTX) then Quit:=True
end;

procedure Run;
var S:String;
begin
 CurPat:=0; CurRow:=0; CurChan:=0; CurField:=0; Octave:=2; CurSmp:=K_LEAD; CurOrder:=0;
 FromBar:=0; ToBar:=3; Input:=''; FileName:='SONG.MOD'; Prompting:=False; Quit:=False; Dirty:=True;
 Scripted:=not Interactive; Kept:=''; KeptLine:='';
 if not LoadBank(HomeDir+'BEATS.TXT') and not LoadBank('BEATS.TXT') then begin
  Fatal('BEATS.TXT, the beat bank, is missing or has a line that is not a pattern.')
 end;
 NewSong;
 if not MakeKit then Fatal('not enough memory.');
 AskShow:=ShowAsk;
 if not AskOpen(HomeDir+'BEAT.BIN') then AskOpen('BEAT.BIN');
 if Scripted then begin
  HaveSound:=False;
  while not Eof and not Quit do begin
   ReadLn(S);
   if (S<>'') and (S[1]<>';') then begin
    Answer:=''; WriteLn('> ',S); Command(S);
    if Answer<>'' then begin WriteLn(Answer); Kept:=Answer; KeptLine:=S end
   end
  end
 end else begin
  SysOpen;
  HaveSound:=SndOpen;
  Answer:='Enter, then type: acid christmas song   or   make a house beat at 128 bpm   (F1: help)';
  repeat
   SndPoll;
   if Playing and ((PlayRow<>SeenRow) or (PlayPat<>SeenPat)) then begin
    (* follow the song with the screen *)
    if PlayPat<>CurPat then CurPat:=PlayPat;
    Dirty:=True
   end;
   if Dirty then Draw;
   if KeyHit then begin
    if Prompting then PromptKey(GetKey) else GridKey(GetKey)
   end
  until Quit or Closing;
  StopPlay; SndClose; SysClose
 end;
 AskClose
end;

end.
