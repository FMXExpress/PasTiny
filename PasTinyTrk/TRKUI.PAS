unit TRKUI;
(* PasTinyTrk: the tracker itself.  One 80 x 25 screen with a menu bar,
   and two views of the song under it:

     Compose   a box to say what is wanted ("happy acid tune", "no hats"),
               and under it what was asked and what was made of it
     Pattern   the 64 rows of four channels, and the song beside them

   Everything a typed command can do is in the menus (F10), which open
   boxes to choose a file, a device or a name.  A request can be taken
   back (Ctrl-Z): the song is put by as UNDO.MOD before each one.  A
   song that would replace the one in memory, and leaving with changes
   not saved, are asked about first.

   What is typed is a command (save, load, play, pattern 2, order 0 0 1,
   bar 3, melody e3 . g3 ...), a line of the beat language
   (=HOUSE:T128:-H), or anything else, which is a wish for a song or goes
   to the beat expert:

       fast techno beat with no hats and a fill  ->  =TECHNO:T160:-H:!FILL

   Without a screen (input from a file) the same lines are read as a
   script and what the answer line would say is printed, which is how the
   tracker is tested and how a song can be built from a text file.  A
   script presses keys with a line of "keys": that is how the screens,
   the menus and the boxes are tested.

   Dialect: Turbo Pascal 7, Delphi 1 and Free Pascal in TP mode. *)
{$IFDEF FPC}{$MODE TP}{$ENDIF}
{$R-}{$Q-}
interface
procedure Run;

implementation
uses TRKSYS,TRKVIEW,TRKSONG,TRKKIT,TRKMIX,TRKSND,TRKASK,BEATLANG,TRKARR;

const
 GRIDTOP=3; GRIDROWS=19; PANEL=58; MAXINPUT=250;
 A_TEXT=$07; A_DIM=$08; A_BEAT=$0F; A_BAR=$0E; A_ROW=$1F; A_CELL=$70; A_PLAY=$2F;
 A_ANSWER=$0E; A_HEAD=$0B;
 (* the colours of PasTiny: who speaks in magenta and cyan, what is said in yellow and mint *)
 A_YOU=$0D; A_ASK=$0E; A_TRK=$0B; A_GOT=$0A; A_MENU=$1F; A_MENUKEY=$1E; A_MENUDIM=$1B;
 A_STATUS=$30; A_STATKEY=$3F; A_STATON=$3E;
 ChanName:array[0..T_CHANS-1] of String[10]=('kick','drums','bass','melody');
 Hex:String[16]='0123456789ABCDEF';
 (* kick red, snare yellow, clap magenta, hats cyan, bass green, lead blue, acid magenta and red *)
 SmpColour:array[1..9] of Byte=($0C,$0E,$0D,$0B,$07,$0A,$09,$0D,$0C);
var
 CurPat,CurRow,CurChan,CurField,Octave,CurSmp,CurOrder:Integer;
 FromBar,ToBar:Integer;                (* where a beat is laid: bars 0..3 of the pattern *)
 Input,Answer,FileName:String;
 Kept,KeptLine:String;                          (* in a script: the answer before this one *)
 Prompting,Quit,HaveSound,Scripted,Dirty:Boolean;
 SeenRow,SeenPat:Integer;

const
 V_COMPOSE=0; V_PATTERN=1;
 NHIST=4; QMAX=255; NSNAP=16; K_SNAP=2000;
 UNDOFILE='UNDO.MOD';
var
 View:Integer;
 Modified:Boolean;                     (* the song is not as it was saved *)
 Live:Boolean;                         (* keys are being answered: boxes may ask, requests are put by for undo *)
 InArr:Boolean;                        (* the arranger is writing: its lines ask nothing *)
 Declined:Boolean;                     (* a box was answered with no *)
 HaveUndo,UndoMod:Boolean; UndoPat:Integer; UndoWhat:String[60]; UndoName:String;
 LastSong:String;                      (* the last wish for a song, for another take *)
 SameAgain:Boolean;                    (* another take is being written: do not ask again *)
 HistAsk:array[0..NHIST-1] of String[76]; HistGot:array[0..NHIST-1] of String[150]; HistN:Integer;
 (* keys a script has pressed and that have not been read yet *)
 Queue:array[0..QMAX] of Integer; QHead,QTail:Integer;
 SnapName:array[0..NSNAP-1] of String[12]; SnapN:Integer;
 (* watching the notes go in: the pattern before a line and after it, for a
    request (0) and for a line of the arranger inside it (1) *)
 Watch,Skip,SongMade:Boolean;
 Lvl:array[0..T_CHANS-1] of Integer;   (* how loud each channel is shown, of 1000 *)
 SplashSkip:Boolean;
 Shown,ShotAt:Longint; ShotName:String[12];   (* a script's picture of the show at its Nth note *)
 Was,Now:array[0..1] of TPattern;
const PACE=10;                         (* milliseconds a note, at least *)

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

const
 NMENU=5;
 MenuName:array[1..NMENU] of String[8]=('File','Song','Pattern','Sound','Help');
 MenuX:array[1..NMENU] of Integer=(5,11,17,26,33);

(* The top line: the menus, and to the right the song's title and file; a * for changes not saved. *)
procedure MenuBar(Open:Integer);
var M:Integer; S:String;
begin
 PutPad(1,1,80,'',A_MENU); PutAt(2,1,Chr(17)+Chr(16),A_MENUDIM);
 for M:=1 to NMENU do
  if M=Open then PutAt(MenuX[M],1,' '+MenuName[M]+' ',A_SEL)
  else begin PutAt(MenuX[M],1,' '+MenuName[M]+' ',A_MENU); PutAt(MenuX[M]+1,1,MenuName[M][1],A_MENUKEY) end;
 S:=FileName; if Modified then S:='* '+S;
 PutAt(80-Length(S),1,S,A_MENU);
 if Modified then PutAt(80-Length(S),1,'*',A_MENUKEY);
 if Song.Title<>'' then PutAt(77-Length(S)-Length(Song.Title),1,Song.Title,A_MENUDIM)
end;

(* The first tempo the song sets, or 0. *)
function SongTempo:Integer;
var I:Integer;
begin
 SongTempo:=0;
 for I:=0 to Song.Len-1 do if PatternTempo(Song.Order[I])<>0 then begin SongTempo:=PatternTempo(Song.Order[I]); Exit end
end;

function SongEmpty:Boolean;
var I:Integer;
begin
 SongEmpty:=False;
 for I:=0 to T_MAXPAT-1 do if Song.Pat[I]<>nil then Exit;
 SongEmpty:=True
end;

(* How loud each channel is shown: full when the row played has a note in it, falling after. *)
procedure Levels;
var C:Integer; P:PPattern;
begin
 if not Playing then begin for C:=0 to T_CHANS-1 do Lvl[C]:=0; Exit end;
 if (PlayRow=SeenRow) and (PlayPat=SeenPat) then Exit;
 P:=Song.Pat[PlayPat];
 for C:=0 to T_CHANS-1 do
  if (P<>nil) and (PlayRow>=0) and (PlayRow<T_ROWS) and (P^[PlayRow,C].Note<>0) then Lvl[C]:=1000
  else Lvl[C]:=Longint(Lvl[C])*7 div 10
end;

(* The panel at the right of the Compose screen: the four channels as
   bars, how far the song has played, the tempo, the sound and the expert. *)
procedure DrawMonitor;
const X=61; W=18;
 Short:array[0..T_CHANS-1] of String[4]=('KICK','DRUM','BASS','TUNE');
 Colour:array[0..T_CHANS-1] of Byte=($0A,$0B,$0D,$0E);
var C,V:Integer; S:String;
begin
 Frame(59,2,22,18,'MONITOR',A_FRAME);
 PutAt(X,3,'CHANNELS',A_DIM);
 for C:=0 to T_CHANS-1 do begin
  PutAt(X,4+C,Short[C],A_HEAD); Meter(X+5,4+C,W-5,Lvl[C],Colour[C],A_DIM)
 end;
 PutAt(X,9,'SONG',A_DIM);
 if SongEmpty then PutAt(X,10,'no song yet',A_TEXT)
 else begin
  S:=Song.Title; if S='' then S:='untitled';
  PutAt(X,10,Copy(S,1,W),A_BEAT);
  PutAt(X,11,Num(TopPattern+1,1)+' patterns, '+Num(Song.Len,1)+' long',A_TEXT)
 end;
 V:=0;
 if Playing and (Song.Len>0) then V:=(Longint(PlayOrder)*T_ROWS+PlayRow)*1000 div (Longint(Song.Len)*T_ROWS);
 Meter(X,12,W-5,V,$0A,A_DIM);
 if Playing then begin S:=Num(V div 10,1)+'%'; PutAt(X+W-Length(S),12,S,A_BEAT) end;
 PutAt(X,13,'TEMPO',A_DIM);
 if Playing then PutAt(X,14,Num(Tempo,1)+' bpm   '+Num(PlayPat,2)+':'+Num(PlayRow,2),A_TEXT)
 else if SongTempo<>0 then PutAt(X,14,Num(SongTempo,1)+' bpm',A_TEXT)
 else PutAt(X,14,'as you ask',A_TEXT);
 PutAt(X,15,'SOUND',A_DIM);
 S:=SndName; C:=Pos(', ',S);
 if (C>0) and (C<=W+1) then begin PutAt(X,16,Copy(S,1,C-1),A_TEXT); PutAt(X,17,Copy(S,C+2,W),A_TEXT) end
 else begin PutAt(X,16,Copy(S,1,W),A_TEXT); PutAt(X,17,Copy(S,W+1,W),A_TEXT) end;
 PutAt(X,18,'EXPERT',A_DIM);
 if AskReady then begin PutAt(X+8,18,Chr(254),A_GOT); PutAt(X+10,18,'ONLINE',A_GOT) end
 else PutAt(X+8,18,'not here',$0C)
end;

(* Keys and what they do along a line; S is "key what" parted by two spaces. *)
procedure KeyLine(X,Y:Integer; S:String; KeyAttr,WordAttr:Byte);
var P:Integer; Item:String;
begin
 while S<>'' do begin
  P:=Pos('  ',S); if P=0 then P:=Length(S)+1;
  Item:=Copy(S,1,P-1); Delete(S,1,P+1);
  P:=Pos(' ',Item);
  PutAt(X,Y,Copy(Item,1,P-1),KeyAttr); PutAt(X+P,Y,Copy(Item,P+1,40),WordAttr);
  X:=X+Length(Item)+2
 end
end;

procedure DrawCompose;
const TW=46;                           (* letters of a line of talk *)
 Tries:array[0..4] of String[40]=('acid christmas song','sad slow tune','techno silent night at 140 bpm',
  'make a house beat at 128 bpm','kick every 4 and snare on beats 2 and 4');
var I,N,X,Y,C:Integer; S:String;
 procedure Who(Y:Integer; Name:String; A:Byte);
 begin PutAt(4,Y,Name,A); PutAt(8,Y,Chr(175),A) end;
begin
 for I:=2 to 23 do PutPad(1,I,80,'',A_TEXT);
 Frame(1,2,57,18,'COMPOSE',A_FRAME);
 DrawMonitor;
 Frame(1,20,80,4,'DESCRIBE A SONG',A_FRAME);
 if HistN=0 then begin
  PutAt(4,4,'Hello!  Say what you want to hear in plain words,',A_DIM);
  PutAt(4,5,'and a small network writes a four channel song.',A_DIM);
  for I:=0 to 4 do begin Who(7+I,'YOU',A_YOU); PutAt(10,7+I,Tries[I],A_ASK) end;
  Who(13,'TRK',A_TRK); PutAt(10,13,'drums, bass, chords and a tune, as a .MOD file',A_GOT);
  PutAt(4,15,'F4 lists the styles, tunes and moods it knows.',A_DIM);
  PutAt(4,16,'F5 plays the song.  Ctrl-Z takes a request back.',A_DIM);
  PutAt(4,17,'F3 shows the notes.  F10 opens the menus.',A_DIM)
 end else begin
  N:=HistN; if N>NHIST then N:=NHIST;
  for I:=0 to N-1 do begin
   Y:=3+I*4;
   Who(Y,'YOU',A_YOU); PutAt(10,Y,Copy(HistAsk[(HistN-N+I) mod NHIST],1,TW),A_ASK);
   (* the answer on up to three lines, broken at spaces *)
   S:=HistGot[(HistN-N+I) mod NHIST];
   Who(Y+1,'TRK',A_TRK);
   for X:=1 to 3 do if S<>'' then begin
    C:=Length(S);
    if C>TW then begin C:=TW; while (C>20) and (S[C]<>' ') do Dec(C) end;
    PutAt(10,Y+X,Copy(S,1,C),A_GOT); Delete(S,1,C)
   end
  end
 end;
 if Length(Input)>72 then S:=Copy(Input,Length(Input)-71,72) else S:=Input;
 PutAt(3,21,Chr(16),A_YOU); PutAt(5,21,S,A_ASK);
 KeyLine(5,22,'F5 play  F8 stop  F7 another take  Ctrl-Z undo  Ctrl-S save  F3 notes',A_HEAD,A_TEXT);
 I:=Length(Input); if I>72 then I:=72;
 Show(5+I,21)
end;

procedure DrawPattern;
var I,R,C,X,A,FA:Integer; S:String; Cell:TCell; P:PPattern;
begin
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
  if I=CurSmp then A:=A_SEL else A:=SmpColour[I];
  if Song.Smp[I].Len>0 then PutAt(PANEL,8+I,Hex2(I)+' '+Song.Smp[I].Name,A)
 end;
 S:=SndName; PutAt(PANEL,18,Copy(S,1,22),A_DIM); PutAt(PANEL,19,Copy(S,23,22),A_DIM);
 if AskReady then S:='beat expert ready' else S:='no beat expert';
 PutAt(PANEL,20,S,A_DIM);
 S:=''; for I:=1 to 80 do S:=S+Chr(205);
 PutAt(1,22,S,$03);
 if Length(Input)>76 then S:=Copy(Input,Length(Input)-75,76) else S:=Input;
 PutPad(1,23,80,'  '+S,A_ASK); PutAt(1,23,Chr(16),A_YOU);
 if Prompting then begin
  I:=Length(Input); if I>76 then I:=76;
  Show(3+I,23)
 end else Show(0,0)
end;

(* The bottom line: keys bright, what they do beside them. *)
procedure StatusBar(S:String);
begin
 PutPad(1,25,80,'',A_STATUS); KeyLine(2,25,S,A_STATKEY,A_STATUS);
 if Playing and (View<>V_COMPOSE) then PutAt(73,25,Chr(14)+' '+Num(PlayPat,2)+':'+Num(PlayRow,2),A_STATON)
end;

procedure Draw; far;
begin
 Levels;
 MenuBar(0);
 PutPad(1,24,80,' '+Copy(Answer,1,79),A_ANSWER);
 if Prompting then StatusBar('Enter do it  Esc back to the pattern  a request, a command or a line of beats')
 else if View=V_COMPOSE then StatusBar('F1 Help  F2 Compose  F3 Pattern  F4 Ideas  F5 Play  F10 Menu  Alt-X Quit')
 else StatusBar('F1 Help  F2 Compose  F5 Song  F6 Pattern  F8 Stop  Enter Ask  F10 Menu');
 if View=V_COMPOSE then DrawCompose else DrawPattern;
 SeenRow:=PlayRow; SeenPat:=PlayPat; Dirty:=False
end;

(* The next key: one a script pressed, or one from the keyboard, with the
   sound kept going while it waits.  A script that has no more keys gets
   Esc, which leaves any box. *)
function NextKey:Integer; far;
var K:Integer;
begin
 while QHead<>QTail do begin
  K:=Queue[QHead]; QHead:=(QHead+1) mod (QMAX+1);
  if K>=K_SNAP then SaveScreen(SnapName[K-K_SNAP]+'.BIN')        (* a picture of the screen as it is now *)
  else begin NextKey:=K; Exit end
 end;
 if Scripted then begin NextKey:=K_ESC; Exit end;
 repeat SndPoll until KeyHit or Closing;
 if KeyHit then NextKey:=GetKey else begin Quit:=True; NextKey:=K_ESC end
end;

procedure Say(S:String);
begin Answer:=S; Dirty:=True end;

(* What the expert is doing, on the answer line; Esc stops it. *)
procedure ShowAsk(Reading:Boolean; Done,Total:Integer; var Part:String); far;
begin
 if Scripted then Exit;
 if Reading then Answer:='the beat expert is reading'
 else Answer:='the beat expert writes  '+Part;
 Draw;
 if Reading and (Total>0) then begin
  (* how far it has read, as a bar *)
  PutAt(30,24,Chr(222),A_HEAD); Meter(31,24,36,Longint(Done)*1000 div Total,$0A,A_DIM); PutAt(67,24,Chr(221),A_HEAD);
  PutAt(69,24,Num(Longint(Done)*100 div Total,1)+'%  ',A_BEAT); Show(0,0)
 end;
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
 'PasTinyTrk: describe a song and it is written; a four channel tracker underneath',
 '',
 'F2 Compose   type what you want and press Enter:',
 '   acid christmas song        sad slow tune        techno silent night',
 '   make a house beat at 128 bpm      fast techno beat with no hats and a fill',
 '   kick every 4 and snare on beats 2 and 4       bass c2 on the offbeats',
 '   F4 lists the styles, tunes and moods it knows.   F7 writes another take.',
 '   Ctrl-Z takes back the last thing asked for.',
 '',
 'F3 Pattern   arrows, PgUp, PgDn, Home, End, Tab move',
 '   z s x d c v g b h n j m   notes of the octave, q 2 w 3 e r 5 t 6 y 7 u the next',
 '   0-9 a-f in the sample and command columns     Del or . clears',
 '   [ ]  octave     < >  sample     - +  pattern     Space  play or stop',
 '',
 'F5 play the song   F6 play the pattern   F8 stop   F10 the menus   Alt-X quit',
 '',
 'The Compose box, and F9 or Enter in the pattern, also take commands:',
 '   =HOUSE:T128:-H:K/3:BC2/4+2:!FILL  a line of beats    save, load, wav NAME',
 '   pattern N   order 0 0 1 2   copy N   bar N, bar all   title TEXT   tempo 140',
 '   melody e3 . e3 . g3     melody every 4 from 32 c3 d3     sample 10 VOICE',
 '   acid c2 c2! c3~ . c2 g2!     fx 4 0-15 486 (4 vibrato, 7 tremolo, E9 retrigger,',
 '   EC cut, ED delay, E1 E2 fine slides)    device sb, adlib, speaker    rate 11025',
 'The patterns the expert starts from are in BEATS.TXT; add your own there.',
 'Press a key.');
var I:Integer;
begin
 for I:=1 to 25 do PutPad(1,I,80,'',A_TEXT);
 for I:=1 to 24 do
  if I=1 then PutAt(3,I+1,Lines[I],A_TRK)
  else if (Lines[I]<>'') and (Lines[I][1]<>' ') then PutAt(3,I+1,Lines[I],A_ASK)
  else PutAt(3,I+1,Lines[I],A_TEXT);
 Show(0,0);
 I:=NextKey;
 Dirty:=True
end;

(* The opening: green letters rain down the screen, and what they leave
   behind them is a music note and the name.  Then the bar of what is
   being made ready.  Any key goes straight on. *)
const
 NoteArt:array[0..9] of String[19]=(
  '      #############',
  '      #############',
  '      ##         ##',
  '      ##         ##',
  '      ##         ##',
  '      ##         ##',
  '   #####      #####',
  ' #######    #######',
  ' #######    #######',
  '  #####      ##### ');
 NoteCol:array[0..9] of Byte=(13,13,13,13,9,9,11,11,10,10);
 NOTE_X=31; NOTE_Y=2;
 LogoArt:array[0..4] of String[62]=(
  '####   ###   #### #####  ###  #   # #   #   ##### ####  #   # ',
  '#   # #   # #       #     #   ##  #  # #      #   #   # #  #  ',
  '####  #####  ###    #     #   # # #   #       #   ####  ###   ',
  '#     #   #     #   #     #   #  ##   #       #   #  #  #  #  ',
  '#     #   # ####    #    ###  #   #   #       #   #   # #   # ');
 LogoCol:array[0..4] of Byte=(11,11,9,13,13);
 LOGO_X=10; LOGO_Y=13; TRK_AT=44;      (* from this column of the name on, the letters are yellow *)
 Sub1='M O D   T R A C K E R';
 Sub2='songs from plain words   '#250'   four channels   '#250'   a 386 will do';

(* What stands at a cell of the picture. *)
procedure Pic(X,Y:Integer; var Ch:Char; var At:Byte);
begin
 Ch:=' '; At:=A_TEXT;
 if (Y>=NOTE_Y) and (Y<NOTE_Y+10) and (X>=NOTE_X) and (X<NOTE_X+19) then begin
  if NoteArt[Y-NOTE_Y][X-NOTE_X+1]='#' then begin Ch:=Chr(219); At:=NoteCol[Y-NOTE_Y] end
 end
 else if (Y>=LOGO_Y) and (Y<LOGO_Y+5) and (X>=LOGO_X) and (X<LOGO_X+62) then begin
  if LogoArt[Y-LOGO_Y][X-LOGO_X+1]='#' then begin
   Ch:=Chr(219); if X-LOGO_X>=TRK_AT then At:=14 else At:=LogoCol[Y-LOGO_Y]
  end
 end
 else if (Y=19) and (X>=30) and (X<30+Length(Sub1)) then begin Ch:=Sub1[X-29]; At:=A_BEAT end
 else if (Y=20) and (X>=11) and (X<11+Length(Sub2)) then begin Ch:=Sub2[X-10]; At:=A_DIM end
end;

(* Wait, unless a key was pressed: then nothing waits any more. *)
procedure Hold(Ms:Integer);
var T:Longint; K:Integer;
begin
 Show(0,0);
 if Scripted or SplashSkip then Exit;
 T:=Ticks;
 repeat until (Ticks-T>=Ms) or (Ticks<T) or KeyHit;
 if KeyHit then begin K:=GetKey; SplashSkip:=True end
end;

(* The rain, for Frames frames or (below 0) until all of the picture stands. *)
procedure Splash(Frames:Integer);
const TAIL=7;
var Col,Spd:array[1..80] of Integer; F,X,Y,K:Integer; Seed:Longint; Ch:Char; At:Byte; Busy:Boolean;
 function Rnd(N:Integer):Integer;
 begin
  Seed:=(Seed*1103515245+12345) and $7FFFFFFF;
  Rnd:=Integer((Seed shr 16) mod N)
 end;
begin
 for Y:=1 to 25 do PutPad(1,Y,80,'',A_TEXT);
 Seed:=1994; F:=0;
 for X:=1 to 80 do begin Col[X]:=-Rnd(22); Spd[X]:=1+Rnd(2) end;
 repeat
  Busy:=False;
  for X:=1 to 80 do if Col[X]-TAIL-1<=25 then begin
   Busy:=True; Y:=Col[X];
   if (Y>=1) and (Y<=25) then PutAt(X,Y,Chr(33+Rnd(90)),$0A);
   if (Y+1>=1) and (Y+1<=25) then PutAt(X,Y+1,Chr(33+Rnd(90)),$0F);
   (* behind the rain the picture is left standing *)
   for K:=TAIL to TAIL+1 do if (Y-K>=1) and (Y-K<=25) then begin
    Pic(X,Y-K,Ch,At); PutAt(X,Y-K,Ch,At)
   end;
   Inc(Col[X],Spd[X])
  end;
  Inc(F); Hold(30)
 until not Busy or SplashSkip or ((Frames>=0) and (F>=Frames));
 if (Frames>=0) and Busy then begin Show(0,0); Exit end;
 for Y:=1 to 25 do for X:=1 to 80 do begin Pic(X,Y,Ch,At); PutAt(X,Y,Ch,At) end;
 (* a gleam runs over the name *)
 if not Scripted then for X:=LOGO_X to LOGO_X+64 do begin
  for Y:=LOGO_Y to LOGO_Y+4 do begin
   Pic(X,Y,Ch,At); if Ch<>' ' then PutAt(X,Y,Ch,$0F);
   if X>LOGO_X+2 then begin Pic(X-3,Y,Ch,At); PutAt(X-3,Y,Ch,At) end
  end;
  Hold(8)
 end;
 for Y:=1 to 25 do for X:=1 to 80 do begin Pic(X,Y,Ch,At); PutAt(X,Y,Ch,At) end;
 Show(0,0)
end;

(* The bar under the picture: Done of Total made ready, and what the last was. *)
procedure BootBar(Done,Total:Integer; What:String; Good:Boolean);
var J,N:Integer;
begin
 N:=36*Done div Total;
 PutAt(21,22,Chr(222),A_HEAD);
 for J:=0 to 35 do
  if J>=N then PutAt(22+J,22,Chr(250),A_DIM)
  else if J*3<N then PutAt(22+J,22,Chr(219),$0B)
  else PutAt(22+J,22,Chr(219),$0A);
 PutAt(58,22,Chr(221),A_HEAD); PutAt(60,22,Num(100*Done div Total,1)+'%  ',A_BEAT);
 PutPad(1,23,80,'',A_TEXT);
 if What<>'' then begin
  PutAt(22,23,Chr(16),A_YOU); PutAt(24,23,Copy(What,1,26),A_TEXT);
  for J:=25+Length(Copy(What,1,26)) to 51 do PutAt(J,23,Chr(250),A_DIM);
  if Good then PutAt(53,23,'ONLINE',A_GOT) else PutAt(53,23,'ABSENT',$0C)
 end;
 if Done=Total then PutAt(33,24,Chr(16)+' SYSTEM  READY '+Chr(17),A_GOT);
 Hold(160)
end;

procedure Command(S:String); forward;

(* A line of the arranger's script: shown in a script, and done. *)
(* A line is carried out, and what it changed in the pattern is then shown
   going in, note by note from the top, on the Pattern screen.  Any key
   ends the show; the pattern is the same with it and without. *)
procedure Watched(Line:String; Level:Integer);
var P:PPattern; Pat,R,C,OldView,OldRow,OldChan:Integer; T:Longint; Said:String;
begin
 if not (Watch and Live) or Skip then begin Command(Line); Exit end;
 Pat:=CurPat; P:=Song.Pat[Pat];
 if P<>nil then Was[Level]:=P^ else FillChar(Was[Level],SizeOf(TPattern),0);
 Command(Line);
 P:=Song.Pat[Pat];
 if (CurPat<>Pat) or (P=nil) or ((Level=0) and SongMade) then Exit;
 Now[Level]:=P^; P^:=Was[Level];
 OldView:=View; OldRow:=CurRow; OldChan:=CurChan; Said:=Answer;
 View:=V_PATTERN; Answer:='writing   '+Copy(Line,1,50)+'   (any key skips)';
 for R:=0 to T_ROWS-1 do for C:=0 to T_CHANS-1 do
  if Longint(Now[Level][R,C])<>Longint(P^[R,C]) then begin
   P^[R,C]:=Now[Level][R,C];
   if not Skip then begin
    CurRow:=R; CurChan:=C; T:=Ticks; Draw;
    Inc(Shown); if Shown=ShotAt then SaveScreen(ShotName+'.BIN');
    if not Scripted then begin
     repeat until (Ticks-T>=PACE) or (Ticks<T) or KeyHit;
     if KeyHit then begin Skip:=True; T:=GetKey end
    end
   end
  end;
 View:=OldView; CurRow:=OldRow; CurChan:=OldChan; Answer:=Said; Dirty:=True
end;

procedure ArrLine(Line:String); far;
begin
 if Scripted then WriteLn('  ',Line);
 if Line[1]=';' then Exit;
 Answer:=''; Watched(Line,1);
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
 if Live and not SameAgain and not SongEmpty then
  if MsgBox('A new song','This writes a new song in place of the one in memory.|Ctrl-Z afterwards brings the old one back.','Write it|Cancel')<>0 then begin
   Declined:=True; Say('the song is as it was'); Exit
  end;
 MoodFile:=HomeDir+'MOOD.BIN';
 Pause(True); InArr:=True;
 F:=HomeDir+'TUNES.TXT';
 if not Arrange(Request,F,ArrLine) then begin
  F:='TUNES.TXT';
  if not Arrange(Request,F,ArrLine) then begin InArr:=False; Pause(False); Say(ArrWhy); Exit end
 end;
 InArr:=False; Pause(False);
 LastSong:=Request; SongMade:=True;
 CurPat:=1; CurRow:=0; Say('a song: '+ArrWhy)
end;

procedure TryQuit;
begin
 if Live and Modified then
  case MsgBox('Quit','The song has changes that are not saved.','Save and quit|Quit|Cancel') of
   0: begin Command('save'); Quit:=not Modified end;
   1: Quit:=True
  end
 else Quit:=True
end;

(* A line of keys from a script: names of keys, and anything else typed
   letter by letter.  snap:NAME writes the screen to NAME.BIN at that point. *)
procedure PushKeys(Rest:String);
const NK=29;
 Names:array[1..NK] of String[6]=('enter','esc','tab','up','down','left','right','home','end','pgup','pgdn',
  'space','bs','del','f1','f2','f3','f4','f5','f6','f7','f8','f9','f10','ctrl-s','ctrl-z','ctrl-o','ctrl-n','alt-x');
 Codes:array[1..NK] of Integer=(K_ENTER,K_ESC,K_TAB,K_UP,K_DOWN,K_LEFT,K_RIGHT,K_HOME,K_END,K_PGUP,K_PGDN,
  32,K_BS,K_DEL,K_F1,K_F2,K_F3,K_F4,K_F5,K_F6,K_F7,K_F8,K_F9,K_F10,K_CTRLS,K_CTRLZ,K_CTRLO,K_CTRLN,K_ALTX);
var W:String; I,K:Integer;
 procedure Push(K:Integer);
 begin
  if (QTail+1) mod (QMAX+1)<>QHead then begin Queue[QTail]:=K; QTail:=(QTail+1) mod (QMAX+1) end
 end;
begin
 if QHead=QTail then SnapN:=0;
 while Rest<>'' do begin
  W:=Word1(Rest); K:=0;
  for I:=1 to NK do if Lower(W)=Names[I] then K:=Codes[I];
  if K<>0 then Push(K)
  else if (Lower(Copy(W,1,5))='snap:') and (Length(W)>5) and (SnapN<NSNAP) then begin
   SnapName[SnapN]:=Upper(Copy(W,6,8)); Push(K_SNAP+SnapN); Inc(SnapN)
  end
  else for I:=1 to Length(W) do Push(Ord(W[I]))
 end
end;

procedure HandleKey(K:Integer); forward;


procedure Command(S:String);
var W,Rest,Line,Q:String; V,I,N:Integer; P,P2:PPattern;
begin
 while (S<>'') and (S[Length(S)] in [' ',#13,#9]) do Delete(S,Length(S),1);
 while (S<>'') and (S[1]=' ') do Delete(S,1,1);
 if S='' then Exit;
 Rest:=S; W:=Lower(Word1(Rest));
 if ((W='quit') or (W='exit')) and (Rest='') then begin if Live then TryQuit else Quit:=True end
 else if (W='help') and (Rest='') then begin if not Scripted then Help end
 else if W='save' then begin
  if Rest<>'' then FileName:=Upper(WithExt(Rest,'.MOD'));
  Pause(True);
  if SaveMod(FileName) then begin Modified:=False; Say('saved '+FileName) end else Say('could not write '+FileName);
  Pause(False)
 end
 else if (W='load') and (Rest<>'') and (Pos(' ',Rest)=0) then begin
  StopPlay;
  if LoadMod(WithExt(Rest,'.MOD')) then begin
   FileName:=Upper(WithExt(Rest,'.MOD')); CurPat:=Song.Order[0]; CurOrder:=0; CurRow:=0;
   Modified:=False; Say('loaded '+FileName)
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
  CurSmp:=K_LEAD; CurPat:=0; CurRow:=0; CurOrder:=0; FromBar:=0; ToBar:=3;
  if not InArr then begin Modified:=False; if Live then FileName:='SONG.MOD' end
 end
 else if (W='keys') and Scripted then begin
  (* a script presses keys: they are answered as on the screen, boxes and all *)
  PushKeys(Rest); Live:=True;
  while (QHead<>QTail) and not Quit do begin Draw; HandleKey(NextKey) end;
  Live:=False; Draw
 end
 else if (W='splash') and Scripted then begin
  (* the opening, as a picture in NAME.BIN: "splash 20 NAME" after 20 frames
     of rain, "splash NAME" whole with its bar *)
  Line:=Rest;
  if IsNumber(Word1(Line),V) then begin Splash(V); Rest:=Line end
  else begin Splash(-1); BootBar(3,4,'beat expert',AskReady); BootBar(4,4,'sound',True) end;
  if Rest<>'' then SaveScreen(Upper(Copy(Rest,1,8))+'.BIN')
 end
 else if (W='shot') and Scripted and IsNumber(Word1(Rest),V) and (Rest<>'') then begin
  (* a picture of the screen when the Vth note from now is shown going in *)
  Shown:=0; ShotAt:=V; ShotName:=Upper(Copy(Rest,1,8))
 end
 else if (W='undo') and (Rest='') then begin
  if not HaveUndo then Say('there is nothing to take back')
  else begin
   StopPlay;
   if LoadMod(UNDOFILE) then begin
    CurPat:=UndoPat; CurRow:=0; CurOrder:=0; FileName:=UndoName; Modified:=UndoMod; HaveUndo:=False;
    Say('taken back: '+UndoWhat)
   end else Say('could not read '+UNDOFILE)
  end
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
  K_ESC: StopPlay;
  K_ENTER: begin Prompting:=True; Input:='' end;
  32: if Playing then StopPlay else StartPlay(CurPat);
  K_DEL: begin
   P:=Pattern(CurPat);
   if P<>nil then with P^[CurRow,CurChan] do case CurField of
    0: begin Note:=0; Sample:=0 end;
    1: Sample:=0;
    2: begin Effect:=0; Param:=0 end
   end;
   Modified:=True; MoveRow(1)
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
       P^[CurRow,CurChan].Note:=N; P^[CurRow,CurChan].Sample:=CurSmp; Modified:=True; MoveRow(1)
      end
     end
    end else begin
     D:=Pos(UpCase(C),Hex)-1;
     if D>=0 then Modified:=True;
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

(* A line of the beat language in plain words: "=TECHNO:T160:-H:!FILL" is
   "techno pattern, 160 bpm, no hats, a fill in the last bar". *)
function Plain(Line:String):String;
var R,Item:String; P:Integer;

 function Track(C:Char):String;
 begin
  case C of
   'K': Track:='kick'; 'S': Track:='snare'; 'C': Track:='clap'; 'H': Track:='hats';
   'O': Track:='open hats'; 'B': Track:='bass'
   else Track:=C
  end
 end;

 (* /4+2,@6: every 4 steps from step 2, on step 6; a bass note stands before its hit *)
 function Hits(S:String):String;
 var R,H,Note,Steps:String; P,Q:Integer;
 begin
  R:=''; Steps:='';
  while S<>'' do begin
   P:=Pos(',',S); if P=0 then P:=Length(S)+1;
   H:=Copy(S,1,P-1); Delete(S,1,P);
   Note:='';
   while (H<>'') and not (H[1] in ['/','@']) do begin Note:=Note+H[1]; Delete(H,1,1) end;
   if Note<>'' then Note:=Note+' ';
   if (H<>'') and (H[1]='@') then begin
    if Steps<>'' then Steps:=Steps+', ';
    Steps:=Steps+Note+Copy(H,2,3)
   end else if H<>'' then begin
    if R<>'' then R:=R+' and ';
    Q:=Pos('+',H);
    if Q=0 then R:=R+Note+'every '+Copy(H,2,3)+' steps'
    else R:=R+Note+'every '+Copy(H,2,Q-2)+' steps from step '+Copy(H,Q+1,3)
   end
  end;
  if Steps<>'' then begin
   if R<>'' then R:=R+' and ';
   if Pos(',',Steps)>0 then R:=R+'on steps '+Steps else R:=R+'on step '+Steps
  end;
  Hits:=R
 end;

begin
 R:='';
 while Line<>'' do begin
  P:=Pos(':',Line); if P=0 then P:=Length(Line)+1;
  Item:=Copy(Line,1,P-1); Delete(Line,1,P);
  if Item<>'' then begin
   if R<>'' then R:=R+', ';
   case Item[1] of
    '=': R:=R+Lower(Copy(Item,2,20))+' pattern';
    'T': R:=R+Copy(Item,2,3)+' bpm';
    '-': if Length(Item)>1 then R:=R+'no '+Track(Item[2]);
    '!': if Item='!FILL' then R:=R+'a fill in the last bar' else if Item='!HALF' then R:=R+'half time' else R:=R+Item
    else R:=R+Track(Item[1])+' '+Hits(Copy(Item,2,255))
   end
  end
 end;
 Plain:=R
end;

(* Does this line change the song?  What does is put by for undo first. *)
function Changing(S:String):Boolean;
const Quiet=',splash,shot,save,play,stop,help,quit,exit,styles,tunes,show,device,rate,pattern,pat,bar,row,use,wav,undo,screen,keys,';
begin
 Changing:=Pos(','+Lower(Word1(S))+',',Quiet)=0
end;

(* The song as it is now goes into UNDO.MOD, for one step back. *)
procedure PutBy(What:String);
begin
 if not Live then Exit;
 Pause(True);
 HaveUndo:=SaveMod(UNDOFILE); UndoPat:=CurPat; UndoWhat:=Copy(What,1,60); UndoName:=FileName; UndoMod:=Modified;
 Pause(False)
end;

(* What was typed is done, and remembered with what came of it. *)
procedure Submit(S:String);
var Got,Line,First:String; Beat:TBeat; Changes:Boolean;
begin
 while (S<>'') and (S[1]=' ') do Delete(S,1,1);
 if S='' then Exit;
 Changes:=Changing(S);
 Line:=S; First:=Lower(Word1(Line));
 if Changes then PutBy(S);
 if S<>LastSong then ArrTake:=0;
 Answer:=''; Declined:=False; Skip:=False; SongMade:=False;
 if Changes then Watched(S,0) else Command(S);
 if Changes and not Declined and (First<>'load') and (First<>'new') then Modified:=True;
 Got:=Answer;
 (* the mood expert's own line is not for the list *)
 if Pos(', mood ',Got)>0 then Got:=Copy(Got,1,Pos(', mood ',Got)-1)+')';
 Line:=Got;
 if Copy(Line,1,16)='(second choice) ' then Delete(Line,1,16);
 if (Pos(' ',Line)=0) and (Line<>'') and Compile(Line,Beat) then Got:=Plain(Line)+'   '+Line;
 if Got<>'' then begin
  HistAsk[HistN mod NHIST]:=Copy(S,1,76); HistGot[HistN mod NHIST]:=Copy(Got,1,150); Inc(HistN);
  if HistN>=2*NHIST then HistN:=HistN-NHIST;
  if View=V_COMPOSE then Answer:=''          (* it stands in the list *)
 end;
 Dirty:=True
end;

(* A file of the folder, chosen from a list or typed; '' if none was. *)
function PickFile(Title,Ext:String):String;
var Files:TFileNames; Items:TItems; N,I,C:Integer; S:String;
begin
 PickFile:='';
 N:=ListFiles(Ext,Files);
 if N>V_MAXLIST-1 then N:=V_MAXLIST-1;
 (* by name; the file that undo keeps is not one to open *)
 C:=0;
 for I:=0 to N-1 do if Files[I]<>UNDOFILE then begin Files[C]:=Files[I]; Inc(C) end;
 N:=C;
 for I:=1 to N-1 do begin
  S:=Files[I]; C:=I;
  while (C>0) and (Files[C-1]>S) do begin Files[C]:=Files[C-1]; Dec(C) end;
  Files[C]:=S
 end;
 Items[0]:='(type a name)';
 for I:=0 to N-1 do Items[I+1]:=Files[I];
 if N=0 then C:=0 else C:=ListBox(Title,Items,N+1,1);
 if C<0 then Exit;
 if C>0 then begin PickFile:=Items[C]; Exit end;
 S:='';
 if InputBox(Title,'File name ('+Ext+' is added if you leave it off)',S,60) then PickFile:=S
end;

(* A name without its folder and ending, for the name a save offers. *)
function BaseName(S:String):String;
var I:Integer;
begin
 for I:=Length(S) downto 1 do if S[I] in ['\','/',':'] then begin Delete(S,1,I); Break end;
 if Pos('.',S)>0 then S:=Copy(S,1,Pos('.',S)-1);
 BaseName:=S
end;

const
 C_NEW=1; C_OPEN=2; C_SAVE=3; C_SAVEAS=4; C_WAV=5; C_QUIT=6;
 C_COMPOSE=10; C_PLAYSONG=11; C_STOP=12; C_TAKE=13; C_UNDO=14; C_TITLE=15; C_IDEAS=16; C_WATCH=17;
 C_EDIT=20; C_PLAYPAT=21; C_ASKBEAT=22; C_CLEAR=23; C_COPY=24; C_NEXTPAT=25; C_PREVPAT=26;
 C_DEVICE=30; C_RATE=31;
 C_HELP=40; C_CMD=41; C_ABOUT=42;
 NITEM=32;
type TMenuItem=record Menu:Byte; Text:String[24]; Key:String[7]; Id:Byte end;
const Items:array[1..NITEM] of TMenuItem=(
 (Menu:1; Text:'New song';            Key:'Ctrl-N'; Id:C_NEW),
 (Menu:1; Text:'Open...';             Key:'Ctrl-O'; Id:C_OPEN),
 (Menu:1; Text:'Save';                Key:'Ctrl-S'; Id:C_SAVE),
 (Menu:1; Text:'Save as...';          Key:'';       Id:C_SAVEAS),
 (Menu:1; Text:'-';                   Key:'';       Id:0),
 (Menu:1; Text:'Write a WAV file...'; Key:'';       Id:C_WAV),
 (Menu:1; Text:'-';                   Key:'';       Id:0),
 (Menu:1; Text:'Quit';                Key:'Alt-X';  Id:C_QUIT),
 (Menu:2; Text:'Describe a song';     Key:'F2';     Id:C_COMPOSE),
 (Menu:2; Text:'Ideas: what it knows...'; Key:'F4'; Id:C_IDEAS),
 (Menu:2; Text:'Another take';        Key:'F7';     Id:C_TAKE),
 (Menu:2; Text:'Undo the last request'; Key:'Ctrl-Z'; Id:C_UNDO),
 (Menu:2; Text:'-';                   Key:'';       Id:0),
 (Menu:2; Text:'Play the song';       Key:'F5';     Id:C_PLAYSONG),
 (Menu:2; Text:'Stop';                Key:'F8';     Id:C_STOP),
 (Menu:2; Text:'-';                   Key:'';       Id:0),
 (Menu:2; Text:'Title...';            Key:'';       Id:C_TITLE),
 (Menu:2; Text:'Watch it write: on/off'; Key:'';     Id:C_WATCH),
 (Menu:3; Text:'Show the notes';      Key:'F3';     Id:C_EDIT),
 (Menu:3; Text:'Play this pattern';   Key:'F6';     Id:C_PLAYPAT),
 (Menu:3; Text:'Ask for a beat...';   Key:'';       Id:C_ASKBEAT),
 (Menu:3; Text:'-';                   Key:'';       Id:0),
 (Menu:3; Text:'Next pattern';        Key:'+';      Id:C_NEXTPAT),
 (Menu:3; Text:'Previous pattern';    Key:'-';      Id:C_PREVPAT),
 (Menu:3; Text:'Copy to pattern...';  Key:'';       Id:C_COPY),
 (Menu:3; Text:'Empty this pattern';  Key:'';       Id:C_CLEAR),
 (Menu:4; Text:'Device...';           Key:'';       Id:C_DEVICE),
 (Menu:4; Text:'Mixing rate...';      Key:'';       Id:C_RATE),
 (Menu:5; Text:'Help';                Key:'F1';     Id:C_HELP),
 (Menu:5; Text:'Type a command';      Key:'F9';     Id:C_CMD),
 (Menu:5; Text:'-';                   Key:'';       Id:0),
 (Menu:5; Text:'About';               Key:'';       Id:C_ABOUT));

(* A word chosen from what the tracker knows is put into the Compose box. *)
procedure Ideas;
const NMOOD=9;
 Moods:array[1..NMOOD] of String[10]=('happy','bouncy','calm','sad','dark','epic','classical','hopeful','strange');
var L:TItems; N,I,C,P:Integer; S,W:String;
begin
 L[0]:='A style of beat'; L[1]:='A tune it knows'; L[2]:='A mood for a new tune';
 C:=ListBox('Ideas',L,3,0);
 if C<0 then Exit;
 N:=0;
 case C of
  0: for I:=1 to BankCount do if N<V_MAXLIST then begin L[N]:=Lower(Bank[I].Name); Inc(N) end;
  1: begin
      S:=TuneNames(HomeDir+'TUNES.TXT'); if S='' then S:=TuneNames('TUNES.TXT');
      while (S<>'') and (N<V_MAXLIST) do begin
       P:=Pos(',',S); if P=0 then P:=Length(S)+1;
       W:=Copy(S,1,P-1); Delete(S,1,P);
       while (W<>'') and (W[1]=' ') do Delete(W,1,1);
       if W<>'' then begin L[N]:=W; Inc(N) end
      end
     end;
  2: for I:=1 to NMOOD do begin L[N]:=Moods[I]; Inc(N) end
 end;
 if N=0 then begin Say('there is nothing to list'); Exit end;
 case C of
  0: I:=ListBox('Styles',L,N,0);
  1: I:=ListBox('Tunes',L,N,0)
  else I:=ListBox('Moods',L,N,0)
 end;
 if I<0 then Exit;
 View:=V_COMPOSE; Prompting:=False;
 if (Input<>'') and (Input[Length(Input)]<>' ') then Input:=Input+' ';
 Input:=Input+L[I];
 if (C=2) and (Pos('tune',Input)=0) and (Pos('song',Input)=0) then Input:=Input+' tune';
 Say('added to the box: go on typing, or press Enter')
end;

(* What a menu item, or its key, does. *)
procedure DoItem(Id:Integer);
const NDEV=5;
 DevText:array[0..NDEV-1] of String[30]=('Whatever is found','Sound Blaster','AdLib','PC speaker','No sound');
 DevWord:array[0..NDEV-1] of String[8]=('auto','sb','adlib','speaker','none');
 NRATE=4; Rates:array[0..NRATE-1] of Word=(8000,11025,16000,22050);
var S:String; L:TItems; I,V:Integer;
begin
 Dirty:=True;
 case Id of
  C_NEW: begin
   if Modified then
    if MsgBox('New song','The song has changes that are not saved.','Start anew|Cancel')<>0 then Exit;
   PutBy('new song'); Command('new'); HistN:=0; LastSong:=''; View:=V_COMPOSE
  end;
  C_OPEN: begin
   if Modified then
    if MsgBox('Open','The song has changes that are not saved.','Open another|Cancel')<>0 then Exit;
   S:=PickFile('Open a module','.MOD');
   if S<>'' then begin PutBy('open '+S); Command('load '+S) end
  end;
  C_SAVE: Command('save');
  C_SAVEAS: begin
   S:=BaseName(FileName);
   if InputBox('Save as','File name (.MOD is added)',S,60) and (S<>'') then Command('save '+S)
  end;
  C_WAV: begin
   S:=BaseName(FileName);
   if InputBox('Write a WAV file','File name (.WAV is added)',S,60) and (S<>'') then Command('wav '+S)
  end;
  C_QUIT: TryQuit;
  C_COMPOSE: begin View:=V_COMPOSE; Prompting:=False; Input:='' end;
  C_EDIT: begin View:=V_PATTERN; Prompting:=False; Input:='' end;
  C_PLAYSONG: StartPlay(-1);
  C_PLAYPAT: StartPlay(CurPat);
  C_STOP: StopPlay;
  C_TAKE:
   if LastSong='' then Say('ask for a song first; another take writes a different tune for the same words')
   else begin Inc(ArrTake); SameAgain:=True; Submit(LastSong); SameAgain:=False end;
  C_UNDO: Command('undo');
  C_TITLE: begin
   S:=Song.Title;
   if InputBox('Title','The title of the song',S,20) and (S<>'') then begin Command('title '+S); Modified:=True end
  end;
  C_IDEAS: Ideas;
  C_WATCH: begin
   Watch:=not Watch;
   if Watch then Say('the notes are shown going in; any key skips') else Say('songs are written without the show')
  end;
  C_ASKBEAT: begin
   S:='';
   if InputBox('Ask for a beat','What should the drums and the bass of this pattern do?',S,72) then Submit(S)
  end;
  C_CLEAR:
   if MsgBox('Empty this pattern','Every note of pattern '+Num(CurPat,1)+' goes.','Empty it|Cancel')=0 then Submit('clear');
  C_COPY: begin
   S:='';
   if InputBox('Copy this pattern','To which pattern (0 to '+Num(T_MAXPAT-1,1)+')?',S,20) then Submit('copy '+S)
  end;
  C_NEXTPAT: if CurPat<T_MAXPAT-1 then Inc(CurPat);
  C_PREVPAT: if CurPat>0 then Dec(CurPat);
  C_DEVICE: begin
   for I:=0 to NDEV-1 do L[I]:=DevText[I];
   I:=ListBox('Sound device',L,NDEV,SndWant);
   if I>=0 then Command('device '+DevWord[I])
  end;
  C_RATE: begin
   V:=NRATE-1;
   for I:=0 to NRATE-1 do begin L[I]:=Num(Rates[I],1)+' Hz'; if Rates[I]=MixRate then V:=I end;
   I:=ListBox('Mixing rate',L,NRATE,V);
   if I>=0 then Command('rate '+Num(Rates[I],1))
  end;
  C_HELP: Help;
  C_CMD:
   if View=V_COMPOSE then Say('type it in the box: commands work there too')
   else begin Prompting:=True; Input:='' end;
  C_ABOUT: I:=MsgBox('About','PasTinyTrk|A four channel MOD tracker that writes songs from plain words.|Part of PasTiny, MIT licence.','OK')
 end;
 Dirty:=True
end;

(* A menu is open: arrows move, Enter chooses, Esc closes. *)
procedure RunMenu(M:Integer);
var I,K,N,W,Cur,Y,Chosen:Integer; First:array[1..NMENU] of Integer; S:String; C:Char;

 function Count(M:Integer):Integer;
 var I,N:Integer;
 begin
  N:=0;
  for I:=1 to NITEM do if Items[I].Menu=M then Inc(N);
  Count:=N
 end;

 procedure Step(D:Integer);
 begin
  repeat Cur:=(Cur+D+N) mod N until Items[First[M]+Cur].Id<>0
 end;

begin
 for I:=NITEM downto 1 do First[Items[I].Menu]:=I;
 Cur:=0; Chosen:=0;
 repeat
  N:=Count(M); W:=0;
  for I:=0 to N-1 do with Items[First[M]+I] do if Length(Text)+Length(Key)+5>W then W:=Length(Text)+Length(Key)+5;
  Draw; MenuBar(M);
  Box(MenuX[M],2,W+2,N+2,'');
  for I:=0 to N-1 do with Items[First[M]+I] do begin
   Y:=3+I;
   if Id=0 then begin
    S:=Chr(199); while Length(S)<W+1 do S:=S+Chr(196); S:=S+Chr(182);
    PutAt(MenuX[M],Y,S,A_BOXFRAME)
   end else if I=Cur then begin
    PutPad(MenuX[M]+1,Y,W,' '+Text,A_SEL); PutAt(MenuX[M]+W-Length(Key),Y,Key,A_SEL)
   end else begin
    PutPad(MenuX[M]+1,Y,W,' '+Text,A_BOX); PutAt(MenuX[M]+2,Y,Text[1],A_BOXKEY);
    PutAt(MenuX[M]+W-Length(Key),Y,Key,A_BOXDIM)
   end
  end;
  Show(0,0);
  K:=NextKey;
  case K of
   K_UP: Step(-1);
   K_DOWN: Step(1);
   K_LEFT: begin M:=(M+NMENU-2) mod NMENU+1; Cur:=0 end;
   K_RIGHT: begin M:=M mod NMENU+1; Cur:=0 end;
   K_ESC,K_F10: Chosen:=-1;
   K_ENTER: Chosen:=Items[First[M]+Cur].Id
   else if (K>32) and (K<127) then begin
    C:=UpCase(Chr(K));
    for I:=0 to N-1 do with Items[First[M]+I] do if (Id<>0) and (Chosen=0) and (UpCase(Text[1])=C) then Chosen:=Id
   end
  end
 until Chosen<>0;
 Dirty:=True;
 if Chosen>0 then begin Draw; DoItem(Chosen) end
end;

procedure ComposeKey(K:Integer);
var S:String;
begin
 Dirty:=True;
 if K=K_ENTER then begin
  if Input<>'' then begin S:=Input; Input:=''; Submit(S) end
 end
 else if K=K_ESC then begin if Input<>'' then Input:='' else StopPlay end
 else if K=K_BS then begin if Input<>'' then Delete(Input,Length(Input),1) end
 else if K=K_UP then begin if HistN>0 then Input:=HistAsk[(HistN-1) mod NHIST] end
 else if K=K_TAB then View:=V_PATTERN
 else if (K>=32) and (K<127) and (Length(Input)<MAXINPUT) then Input:=Input+Chr(K)
end;

procedure PromptKey(K:Integer);
var S:String;
begin
 Dirty:=True;
 if K=K_ESC then begin Prompting:=False; Input:='' end
 else if K=K_ENTER then begin
  Prompting:=False; S:=Input; Input:=''; Submit(S)
 end
 else if K=K_BS then begin if Input<>'' then Delete(Input,Length(Input),1) end
 else if (K>=32) and (K<127) and (Length(Input)<MAXINPUT) then Input:=Input+Chr(K)
end;

(* A key on either view: the keys that mean the same everywhere first. *)
procedure HandleKey(K:Integer);
begin
 Dirty:=True;
 case K of
  K_F1: Help;
  K_F2: DoItem(C_COMPOSE);
  K_F3: DoItem(C_EDIT);
  K_F4: DoItem(C_IDEAS);
  K_F5: StartPlay(-1);
  K_F6: StartPlay(CurPat);
  K_F7: DoItem(C_TAKE);
  K_F8: StopPlay;
  K_F9: DoItem(C_CMD);
  K_F10,K_ALTF: RunMenu(1);
  K_ALTS: RunMenu(2);
  K_ALTP: RunMenu(3);
  K_ALTO: RunMenu(4);
  K_ALTH: RunMenu(5);
  K_ALTX: TryQuit;
  K_CTRLS: DoItem(C_SAVE);
  K_CTRLZ: DoItem(C_UNDO);
  K_CTRLO: DoItem(C_OPEN);
  K_CTRLN: DoItem(C_NEW)
  else if Prompting then PromptKey(K)
  else if View=V_COMPOSE then ComposeKey(K)
  else GridKey(K)
 end
end;

procedure Run;
var S:String; I:Integer;
begin
 CurPat:=0; CurRow:=0; CurChan:=0; CurField:=0; Octave:=2; CurSmp:=K_LEAD; CurOrder:=0;
 FromBar:=0; ToBar:=3; Input:=''; FileName:='SONG.MOD'; Prompting:=False; Quit:=False; Dirty:=True;
 Scripted:=not Interactive; Kept:=''; KeptLine:='';
 Modified:=False; Live:=False; InArr:=False; Declined:=False; HaveUndo:=False; LastSong:=''; SameAgain:=False;
 HistN:=0; QHead:=0; QTail:=0; SnapN:=0; ArrTake:=0; Watch:=True; Shown:=0; ShotAt:=0; Skip:=False; SongMade:=False; ViewKey:=NextKey; ViewBack:=Draw;
 if Scripted then View:=V_PATTERN else View:=V_COMPOSE;
 SplashSkip:=False; for I:=0 to T_CHANS-1 do Lvl[I]:=0;
 if not Scripted then begin SysOpen; Splash(-1); BootBar(0,4,'',True) end;
 if not LoadBank(HomeDir+'BEATS.TXT') and not LoadBank('BEATS.TXT') then begin
  if not Scripted then SysClose;
  Fatal('BEATS.TXT, the beat bank, is missing or has a line that is not a pattern.')
 end;
 if not Scripted then BootBar(1,4,'beat bank, '+Num(BankCount,1)+' styles',True);
 NewSong;
 if not MakeKit then begin if not Scripted then SysClose; Fatal('not enough memory.') end;
 if not Scripted then BootBar(2,4,'drum kit, 9 samples',True);
 AskShow:=ShowAsk;
 if not AskOpen(HomeDir+'BEAT.BIN') then AskOpen('BEAT.BIN');
 if not Scripted then BootBar(3,4,'beat expert',AskReady);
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
  HaveSound:=SndOpen; Live:=True;
  BootBar(4,4,Copy(SndName,1,26),HaveSound); Hold(500);
  while KeyHit do I:=GetKey;
  Answer:='Type what you want and press Enter.  F1 is help, F10 the menus.';
  repeat
   SndPoll;
   if Playing and ((PlayRow<>SeenRow) or (PlayPat<>SeenPat)) then begin
    (* follow the song with the screen *)
    if PlayPat<>CurPat then CurPat:=PlayPat;
    Dirty:=True
   end;
   if Dirty then Draw;
   if KeyHit then HandleKey(GetKey)
  until Quit or Closing;
  StopPlay; SndClose; SysClose
 end;
 AskClose
end;

end.
