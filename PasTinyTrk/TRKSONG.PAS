unit TRKSONG;
(* PasTinyTrk: the song.  Four channels, patterns of 64 rows, 31 samples
   and an order list, as in a ProTracker module, which is also the file
   format: SaveMod writes a standard "M.K." file that any player reads,
   and LoadMod reads one back.

   A sample is at most 60,000 bytes and a pattern is allocated when it is
   first used, so nothing here is larger than a 64 KB segment and the unit
   is the same for Free Pascal (DOS, 32 bit) and Delphi 1 (Windows 3.1).

   Dialect: Turbo Pascal 7, Delphi 1 and Free Pascal in TP mode. *)
{$IFDEF FPC}{$MODE TP}{$ENDIF}
{$R-}{$Q-}
interface
const
 T_ROWS=64; T_CHANS=4; T_MAXPAT=64; T_MAXSMP=31; T_MAXLEN=60000; T_NOTES=36;
 (* Amiga periods of the 36 notes, C-1 to B-3 *)
 Periods:array[1..T_NOTES] of Word=(
  856,808,762,720,678,640,604,570,538,508,480,453,
  428,404,381,360,339,320,302,285,269,254,240,226,
  214,202,190,180,170,160,151,143,135,127,120,113);
type
 (* Note 0: none, else 1..36.  Sample 0: none.  Effect and Param as in a module. *)
 TCell=record Note,Sample,Effect,Param:Byte end;
 TPattern=array[0..T_ROWS-1,0..T_CHANS-1] of TCell; PPattern=^TPattern;
 TSampleData=array[0..T_MAXLEN-1] of ShortInt; PSampleData=^TSampleData;
 TSample=record
  Name:String[22]; Len,LoopStart,LoopLen:Word; Volume:Byte; Data:PSampleData
 end;
 TSong=record
  Title:String[20];
  Len:Integer;                                   (* entries of Order in use *)
  Order:array[0..127] of Byte;
  Pat:array[0..T_MAXPAT-1] of PPattern;          (* nil: never used, plays as empty *)
  Smp:array[1..T_MAXSMP] of TSample
 end;
var Song:TSong;

procedure NewSong;
(* The pattern, allocated and emptied if it was not there.  nil: no memory. *)
function Pattern(N:Integer):PPattern;
procedure ClearPattern(N:Integer);
(* The highest pattern the song needs in its file. *)
function TopPattern:Integer;
(* Give sample N room for Len bytes of silence.  False: no memory or too long. *)
function AllocSample(N:Integer; Len:Word):Boolean;
procedure FreeSample(N:Integer);
function NoteText(Note:Byte):String;
function SaveMod(FileName:String):Boolean;
function LoadMod(FileName:String):Boolean;

implementation

procedure FreeSample(N:Integer);
begin
 with Song.Smp[N] do begin
  if Data<>nil then FreeMem(Data,Len);
  Data:=nil; Len:=0; LoopStart:=0; LoopLen:=0; Volume:=0; Name:=''
 end
end;

function AllocSample(N:Integer; Len:Word):Boolean;
begin
 AllocSample:=False; FreeSample(N);
 if (Len=0) or (Len>T_MAXLEN) then Exit;
 {$IFNDEF FPC}if MaxAvail<Len then Exit;{$ENDIF}
 GetMem(Song.Smp[N].Data,Len);
 if Song.Smp[N].Data=nil then Exit;
 FillChar(Song.Smp[N].Data^,Len,0);
 Song.Smp[N].Len:=Len; Song.Smp[N].Volume:=64;
 AllocSample:=True
end;

function Pattern(N:Integer):PPattern;
begin
 Pattern:=nil;
 if (N<0) or (N>=T_MAXPAT) then Exit;
 if Song.Pat[N]=nil then begin
  {$IFNDEF FPC}if MaxAvail<SizeOf(TPattern) then Exit;{$ENDIF}
  GetMem(Song.Pat[N],SizeOf(TPattern));
  if Song.Pat[N]<>nil then FillChar(Song.Pat[N]^,SizeOf(TPattern),0)
 end;
 Pattern:=Song.Pat[N]
end;

procedure ClearPattern(N:Integer);
begin
 if (N>=0) and (N<T_MAXPAT) and (Song.Pat[N]<>nil) then FillChar(Song.Pat[N]^,SizeOf(TPattern),0)
end;

procedure NewSong;
var I:Integer;
begin
 for I:=1 to T_MAXSMP do FreeSample(I);
 for I:=0 to T_MAXPAT-1 do if Song.Pat[I]<>nil then begin
  FreeMem(Song.Pat[I],SizeOf(TPattern)); Song.Pat[I]:=nil
 end;
 Song.Title:=''; Song.Len:=1; FillChar(Song.Order,SizeOf(Song.Order),0)
end;

function NoteText(Note:Byte):String;
const Names:array[0..11] of String[2]=('C-','C#','D-','D#','E-','F-','F#','G-','G#','A-','A#','B-');
begin
 if (Note=0) or (Note>T_NOTES) then NoteText:='---'
 else NoteText:=Names[(Note-1) mod 12]+Chr(49+(Note-1) div 12)
end;

(* The highest pattern the song needs in its file. *)
function TopPattern:Integer;
var I,Top:Integer;
begin
 Top:=0;
 for I:=0 to Song.Len-1 do if Song.Order[I]>Top then Top:=Song.Order[I];
 for I:=0 to T_MAXPAT-1 do if (Song.Pat[I]<>nil) and (I>Top) then Top:=I;
 TopPattern:=Top
end;

type TRowBytes=array[0..T_CHANS*4-1] of Byte;

function SaveMod(FileName:String):Boolean;
var F:File; Head:array[0..1083] of Byte; I,J,R,C,P:Integer; Per:Word; Row:TRowBytes; Done:Word;
 Cell:TCell; Ok:Boolean;
begin
 SaveMod:=False;
 FillChar(Head,SizeOf(Head),0);
 for I:=1 to Length(Song.Title) do Head[I-1]:=Ord(Song.Title[I]);
 for I:=1 to T_MAXSMP do with Song.Smp[I] do begin
  P:=20+(I-1)*30;
  for J:=1 to Length(Name) do Head[P+J-1]:=Ord(Name[J]);
  Head[P+22]:=Hi(Word(Len shr 1)); Head[P+23]:=Lo(Word(Len shr 1));
  Head[P+25]:=Volume;
  Head[P+26]:=Hi(Word(LoopStart shr 1)); Head[P+27]:=Lo(Word(LoopStart shr 1));
  if LoopLen<2 then Head[P+29]:=1
  else begin Head[P+28]:=Hi(Word(LoopLen shr 1)); Head[P+29]:=Lo(Word(LoopLen shr 1)) end
 end;
 Head[950]:=Song.Len; Head[951]:=127;
 for I:=0 to 127 do Head[952+I]:=Song.Order[I];
 (* A module holds as many patterns as the highest number among all 128
    entries says, so the entries after the song's end name the highest
    pattern in use: one that is not in the order yet is kept that way. *)
 for I:=Song.Len to 127 do Head[952+I]:=TopPattern;
 Head[1080]:=Ord('M'); Head[1081]:=Ord('.'); Head[1082]:=Ord('K'); Head[1083]:=Ord('.');
 Assign(F,FileName); {$I-}Rewrite(F,1);{$I+}
 if IOResult<>0 then Exit;
 {$I-}
 BlockWrite(F,Head,SizeOf(Head),Done); Ok:=Done=SizeOf(Head);
 for P:=0 to TopPattern do for R:=0 to T_ROWS-1 do begin
  for C:=0 to T_CHANS-1 do begin
   if Song.Pat[P]=nil then FillChar(Cell,SizeOf(Cell),0) else Cell:=Song.Pat[P]^[R,C];
   if (Cell.Note>=1) and (Cell.Note<=T_NOTES) then Per:=Periods[Cell.Note] else Per:=0;
   Row[C*4]:=(Cell.Sample and $F0) or Hi(Per);
   Row[C*4+1]:=Lo(Per);
   Row[C*4+2]:=((Cell.Sample and 15) shl 4) or (Cell.Effect and 15);
   Row[C*4+3]:=Cell.Param
  end;
  BlockWrite(F,Row,SizeOf(Row),Done); if Done<>SizeOf(Row) then Ok:=False
 end;
 for I:=1 to T_MAXSMP do with Song.Smp[I] do if Len>=2 then begin
  BlockWrite(F,Data^,Len and $FFFE,Done); if Done<>(Len and $FFFE) then Ok:=False
 end;
 Close(F);
 {$I+}
 SaveMod:=(IOResult=0) and Ok
end;

function NoteOf(Per:Word):Byte;
var I,Best:Integer; D,BestD:Integer;
begin
 NoteOf:=0; if Per=0 then Exit;
 Best:=1; BestD:=32767;
 for I:=1 to T_NOTES do begin
  D:=Abs(Integer(Periods[I])-Integer(Per));
  if D<BestD then begin BestD:=D; Best:=I end
 end;
 NoteOf:=Best
end;

function LoadMod(FileName:String):Boolean;
var F:File; Head:array[0..1083] of Byte; I,J,R,C,P,Top:Integer; Row:TRowBytes; Done:Word;
 Tag:String[4]; Lens:array[1..T_MAXSMP] of Longint; Keep:Word; Size,Need:Longint; PP:PPattern;
begin
 LoadMod:=False;
 FileMode:=0; Assign(F,FileName); {$I-}Reset(F,1);{$I+}
 if IOResult<>0 then Exit;
 {$I-}BlockRead(F,Head,SizeOf(Head),Done); Size:=FileSize(F);{$I+}
 Tag:='    '; for I:=1 to 4 do Tag[I]:=Chr(Head[1079+I]);
 if (IOResult<>0) or (Done<>SizeOf(Head)) or
    not ((Tag='M.K.') or (Tag='M!K!') or (Tag='FLT4') or (Tag='4CHN')) then begin Close(F); Exit end;
 Top:=0;
 for I:=0 to 127 do if Head[952+I]>Top then Top:=Head[952+I];
 if (Top>=T_MAXPAT) or (Head[950]<1) or (Head[950]>128) then begin Close(F); Exit end;
 (* the whole file must be there before the song in hand is given up *)
 Need:=1084+Longint(Top+1)*T_ROWS*T_CHANS*4;
 for I:=1 to T_MAXSMP do begin
  P:=20+(I-1)*30; Lens[I]:=(Longint(Head[P+22])*256+Head[P+23])*2; Need:=Need+Lens[I]
 end;
 if Size<Need then begin Close(F); Exit end;
 NewSong;
 Song.Title:='';
 for I:=0 to 19 do if Head[I]>=32 then Song.Title:=Song.Title+Chr(Head[I]);
 Song.Len:=Head[950];
 for I:=0 to 127 do Song.Order[I]:=Head[952+I];
 {$I-}
 for P:=0 to Top do begin
  PP:=Pattern(P);
  for R:=0 to T_ROWS-1 do begin
   BlockRead(F,Row,SizeOf(Row),Done);
   if PP<>nil then for C:=0 to T_CHANS-1 do with PP^[R,C] do begin
    Note:=NoteOf(Word(Row[C*4] and 15)*256+Row[C*4+1]);
    Sample:=(Row[C*4] and $F0) or (Row[C*4+2] shr 4);
    if Sample>T_MAXSMP then Sample:=0;
    Effect:=Row[C*4+2] and 15; Param:=Row[C*4+3]
   end
  end
 end;
 for I:=1 to T_MAXSMP do begin
  P:=20+(I-1)*30;
  if Lens[I]>=2 then begin
   if Lens[I]>T_MAXLEN then Keep:=T_MAXLEN else Keep:=Lens[I];
   if AllocSample(I,Keep) then BlockRead(F,Song.Smp[I].Data^,Keep,Done) else Keep:=0;
   Seek(F,FilePos(F)+Lens[I]-Keep)                (* what was too long, or did not fit *)
  end;
  with Song.Smp[I] do begin
   Name:=''; for J:=0 to 21 do if Head[P+J]>=32 then Name:=Name+Chr(Head[P+J]);
   if Len>0 then begin
    Volume:=Head[P+25]; if Volume>64 then Volume:=64;
    LoopStart:=(Word(Head[P+26])*256+Head[P+27])*2;
    LoopLen:=(Word(Head[P+28])*256+Head[P+29])*2;
    if (LoopLen<=2) or (Longint(LoopStart)+LoopLen>Len) then begin LoopStart:=0; LoopLen:=0 end
   end
  end
 end;
 Close(F);
 {$I+}
 LoadMod:=IOResult=0
end;

var I:Integer;
begin
 FillChar(Song,SizeOf(Song),0);
 for I:=0 to T_MAXPAT-1 do Song.Pat[I]:=nil;
 for I:=1 to T_MAXSMP do Song.Smp[I].Data:=nil;
 Song.Len:=1
end.
