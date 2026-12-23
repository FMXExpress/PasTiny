unit TRKMIX;
(* PasTinyTrk: the player and the mixer.

   PlayStart sets the song going and Mix fills a buffer with the next
   bytes of sound: 8 bit, unsigned, mono, MixRate bytes a second.  The
   sound drivers (TRKSND) call Mix when the card wants more; RenderWav
   calls it to write a song to a .WAV file, which is also how the player
   is tested without a sound card.

   A card that makes its own notes (AdLib, the PC speaker) cannot take
   bytes.  For those PlayTick moves the song on by one tick without
   mixing, and Voice tells what each channel is doing then.

   Whole numbers only.  Commands played: 0 arpeggio, 1 and 2 slide up and
   down, 9 sample offset, A volume slide, B jump, C volume, D pattern
   break, F speed and tempo.

   Dialect: Turbo Pascal 7, Delphi 1 and Free Pascal in TP mode. *)
{$IFDEF FPC}{$MODE TP}{$ENDIF}
{$R-}{$Q-}
interface
uses TRKSONG;
const MIXCHUNK=256;
type TByteBuf=array[0..65519] of Byte; PByteBuf=^TByteBuf;
var
 MixRate:Word;                 (* 4000 to 22050; set before PlayStart *)
 Playing:Boolean;
 PlayOrder,PlayRow:Integer;    (* where the player is, for the screen *)
 PlayPat:Integer;
 Tempo,Speed:Integer;          (* beats a minute, ticks a row *)

(* From the order entry and row given.  OnePat>=0 plays that pattern round
   and round; Loop makes the song start again at its end. *)
procedure PlayStart(FromOrder,FromRow,OnePat:Integer; Loop:Boolean);
procedure PlayStop;
(* The next Count bytes.  Silence (128) once the song is over. *)
procedure Mix(var Buf; Count:Word);
(* The song once through, or at most MaxSeconds.  False if the file could not be written. *)
function RenderWav(FileName:String; MaxSeconds:Integer):Boolean;

(* What a channel does in the tick PlayTick has just begun. *)
type TVoice=record
 Sounding:Boolean;             (* a sample is running and its volume is not 0 *)
 Fresh:Boolean;                (* the note was struck in this tick *)
 Smp:Byte;                     (* its sample, 1..T_MAXSMP, or 0 *)
 Period:Integer;               (* as slides, vibrato and arpeggio have bent it *)
 Vol:Integer                   (* 0..64, tremolo counted *)
end;
(* One tick on, which lasts 2500 / Tempo milliseconds.  Mix must not be called in between. *)
procedure PlayTick;
procedure Voice(C:Integer; var V:TVoice);

implementation

type TChan=record
 Data:PSampleData; Len,LoopS,LoopL:Word;
 Pos:Longint; Frac,StepF:Word; StepI:Word;
 Vol:Integer; Period:Integer; Note:Byte; Active:Boolean;
 Eff,Par:Byte;
 Target:Integer; Glide:Byte;            (* command 3: the period slid to, and how fast *)
 OutVol:Integer;                        (* Vol as it sounds in this tick: tremolo moves it *)
 VibPos,VibSpd,VibDep,TremPos,TremSpd,TremDep:Byte;
 Late,LateSmp:Byte;                     (* ED: the note that waits, and its sample *)
 Smp:Byte; Heard:Integer; Fresh:Boolean (* for Voice: the sample, the period as bent, a note just struck *)
end;
var Ch:array[0..T_CHANS-1] of TChan;
 Tick:Integer; Left:Longint;              (* bytes left in the tick *)
 Single:Integer; Again:Boolean;
 NextOrder,NextRow:Integer; Jump:Boolean;
 Acc:array[0..MIXCHUNK-1] of Integer;

procedure SetPeriod(var C:TChan; Per:Integer);
var Hz:Longint;
begin
 if Per<57 then Per:=57 else if Per>1712 then Per:=1712;
 C.Heard:=Per;
 Hz:=3546895 div Per;
 C.StepI:=Hz div MixRate;
 C.StepF:=((Hz mod MixRate) shl 16) div MixRate
end;

procedure PlayStop;
var I:Integer;
begin
 Playing:=False;
 for I:=0 to T_CHANS-1 do Ch[I].Active:=False
end;

procedure PlayStart(FromOrder,FromRow,OnePat:Integer; Loop:Boolean);
var I:Integer;
begin
 PlayStop;
 if MixRate<4000 then MixRate:=4000 else if MixRate>22050 then MixRate:=22050;
 for I:=0 to T_CHANS-1 do begin FillChar(Ch[I],SizeOf(TChan),0); Ch[I].Data:=nil end;
 Tempo:=125; Speed:=6; Tick:=0; Left:=0; Single:=OnePat; Again:=Loop; Jump:=False;
 if (FromOrder<0) or (FromOrder>=Song.Len) then FromOrder:=0;
 if (FromRow<0) or (FromRow>=T_ROWS) then FromRow:=0;
 PlayOrder:=FromOrder; PlayRow:=FromRow;
 if Single>=0 then PlayPat:=Single else PlayPat:=Song.Order[PlayOrder];
 Playing:=True
end;

(* A quarter turn and back, as ProTracker has it: vibrato and tremolo read it. *)
const Wave:array[0..31] of Byte=(0,24,49,74,97,120,141,161,180,197,212,224,235,244,250,253,
 255,253,250,244,235,224,212,197,180,161,141,120,97,74,49,24);

(* Start the note of a cell with the sample the channel holds. *)
procedure Trigger(var C:TChan; N:Byte);
begin
 C.Note:=N; C.Period:=Periods[N]; SetPeriod(C,C.Period);
 C.Pos:=0; C.Frac:=0; C.Active:=(C.Data<>nil) and (C.Len>0); C.Target:=C.Period;
 C.VibPos:=0; C.TremPos:=0; C.Fresh:=True
end;

procedure TakeSample(var C:TChan; S:Byte);
begin
 C.Smp:=S; C.Data:=Song.Smp[S].Data; C.Len:=Song.Smp[S].Len;
 C.LoopS:=Song.Smp[S].LoopStart; C.LoopL:=Song.Smp[S].LoopLen;
 C.Vol:=Song.Smp[S].Volume
end;

procedure Louder(var C:TChan; By:Integer);
begin
 C.Vol:=C.Vol+By;
 if C.Vol>64 then C.Vol:=64 else if C.Vol<0 then C.Vol:=0
end;

(* The row at tick 0: notes, samples and the commands that act at once. *)
procedure StartRow;
var C:Integer; P:PPattern; Cell:TCell; X,Y:Byte;
begin
 if Single>=0 then PlayPat:=Single else PlayPat:=Song.Order[PlayOrder];
 if PlayPat<T_MAXPAT then P:=Song.Pat[PlayPat] else P:=nil;
 Jump:=False; NextOrder:=PlayOrder+1; NextRow:=0;
 for C:=0 to T_CHANS-1 do with Ch[C] do begin
  if P=nil then FillChar(Cell,SizeOf(Cell),0) else Cell:=P^[PlayRow,C];
  Eff:=Cell.Effect; Par:=Cell.Param; X:=Par shr 4; Y:=Par and 15; Late:=0;
  if ((Eff=3) or (Eff=5)) and Active and (Cell.Note>=1) and (Cell.Note<=T_NOTES) then begin
   (* a slide to the note: the sound goes on, only its loudness is the new sample's *)
   Target:=Periods[Cell.Note]; Note:=Cell.Note;
   if (Cell.Sample>=1) and (Cell.Sample<=T_MAXSMP) then Vol:=Song.Smp[Cell.Sample].Volume;
   Cell.Note:=0; Cell.Sample:=0
  end;
  if (Eff=3) and (Par<>0) then Glide:=Par;
  if (Eff=$E) and (X=$D) and (Y>0) and (Cell.Note>=1) and (Cell.Note<=T_NOTES) then begin
   (* ED: the note waits Y ticks; if the row is shorter than that it is not played *)
   Late:=Cell.Note; LateSmp:=Cell.Sample; Cell.Note:=0; Cell.Sample:=0
  end;
  if (Cell.Sample>=1) and (Cell.Sample<=T_MAXSMP) then TakeSample(Ch[C],Cell.Sample);
  if (Cell.Note>=1) and (Cell.Note<=T_NOTES) then Trigger(Ch[C],Cell.Note)
  else if Period<>0 then SetPeriod(Ch[C],Period);          (* what vibrato or arpeggio bent comes back *)
  case Eff of
   $4: begin if X<>0 then VibSpd:=X; if Y<>0 then VibDep:=Y end;
   $7: begin if X<>0 then TremSpd:=X; if Y<>0 then TremDep:=Y end;
   $9: if Active and (Cell.Note<>0) then begin
        Pos:=Longint(Par)*256; if Pos>=Len then Active:=False
       end;
   $B: begin NextOrder:=Par; NextRow:=0; Jump:=True end;
   $C: begin Vol:=Par; if Vol>64 then Vol:=64 end;
   $D: begin
        NextRow:=X*10+Y; if NextRow>=T_ROWS then NextRow:=0;
        Jump:=True
       end;
   $E: case X of
        $1: if Period<>0 then begin Period:=Period-Y; if Period<113 then Period:=113; SetPeriod(Ch[C],Period) end;
        $2: if Period<>0 then begin Period:=Period+Y; if Period>856 then Period:=856; SetPeriod(Ch[C],Period) end;
        $A: Louder(Ch[C],Y);
        $B: Louder(Ch[C],-Y);
        $C: if Y=0 then Vol:=0
       end;
   $F: if Par<>0 then if Par<32 then Speed:=Par else Tempo:=Par
  end;
  OutVol:=Vol
 end
end;

(* The ticks of a row after the first: slides, arpeggio, vibrato, tremolo and the E commands that count ticks. *)
procedure OtherTick;
var C,N,D:Integer; X,Y:Byte;

 procedure Slide(var C:TChan);
 begin
  if C.Target=0 then Exit;
  if C.Period<C.Target then begin C.Period:=C.Period+C.Glide; if C.Period>C.Target then C.Period:=C.Target end
  else begin C.Period:=C.Period-C.Glide; if C.Period<C.Target then C.Period:=C.Target end;
  SetPeriod(C,C.Period)
 end;

 (* the pitch wavers about the note; the note itself (Period) is not moved *)
 procedure Vibrato(var C:TChan);
 var D:Integer;
 begin
  if C.Period=0 then Exit;
  D:=(Integer(Wave[C.VibPos and 31])*C.VibDep) div 128;
  if C.VibPos>=32 then D:=-D;
  SetPeriod(C,C.Period+D);
  C.VibPos:=(C.VibPos+C.VibSpd) and 63
 end;

 procedure VolSlide(var C:TChan);
 begin
  if (C.Par shr 4)<>0 then Louder(C,C.Par shr 4) else Louder(C,-(C.Par and 15))
 end;

begin
 for C:=0 to T_CHANS-1 do with Ch[C] do begin
  X:=Par shr 4; Y:=Par and 15;
  case Eff of
   $0: if (Par<>0) and (Note<>0) then begin
        N:=Note;
        case Tick mod 3 of 1: N:=N+X; 2: N:=N+Y end;
        if N>T_NOTES then N:=T_NOTES;
        SetPeriod(Ch[C],Periods[N])
       end;
   $1: begin Period:=Period-Par; if Period<113 then Period:=113; SetPeriod(Ch[C],Period) end;
   $2: begin Period:=Period+Par; if Period>856 then Period:=856; SetPeriod(Ch[C],Period) end;
   $3: Slide(Ch[C]);
   $4: Vibrato(Ch[C]);
   $5: begin Slide(Ch[C]); VolSlide(Ch[C]) end;
   $6: begin Vibrato(Ch[C]); VolSlide(Ch[C]) end;
   $A: VolSlide(Ch[C]);
   $E: case X of
        $9: if (Y<>0) and (Tick mod Y=0) and (Data<>nil) and (Len>0) then begin Pos:=0; Frac:=0; Active:=True; Fresh:=True end;
        $C: if Tick=Y then Vol:=0;
        $D: if (Late<>0) and (Tick=Y) then begin
             if (LateSmp>=1) and (LateSmp<=T_MAXSMP) then TakeSample(Ch[C],LateSmp);
             Trigger(Ch[C],Late); Late:=0
            end
       end
  end;
  OutVol:=Vol;
  if Eff=$7 then begin
   (* tremolo: the loudness wavers about the volume, which is not moved *)
   D:=(Integer(Wave[TremPos and 31])*TremDep) div 64;
   if TremPos>=32 then OutVol:=Vol-D else OutVol:=Vol+D;
   if OutVol>64 then OutVol:=64 else if OutVol<0 then OutVol:=0;
   TremPos:=(TremPos+TremSpd) and 63
  end
 end
end;

(* Move to the next tick; at the end of a row, to the next row. *)
procedure Advance;
begin
 if Tick=0 then StartRow else OtherTick;
 Inc(Tick);
 if Tick>=Speed then begin
  Tick:=0;
  if Jump then begin
   PlayRow:=NextRow;
   if Single<0 then PlayOrder:=NextOrder
  end else begin
   Inc(PlayRow);
   if PlayRow>=T_ROWS then begin PlayRow:=0; if Single<0 then Inc(PlayOrder) end
  end;
  if (Single<0) and (PlayOrder>=Song.Len) then begin
   PlayOrder:=0;
   if not Again then Playing:=False
  end
 end;
 Left:=(Longint(MixRate)*5) div (Longint(Tempo)*2)
end;

(* Add N bytes of one channel to Acc. *)
procedure AddChan(var C:TChan; N:Integer);
var J:Integer; F:Longint;
begin
 for J:=0 to N-1 do begin
  Acc[J]:=Acc[J]+C.Data^[C.Pos]*C.OutVol;
  F:=Longint(C.Frac)+C.StepF;
  C.Frac:=F and $FFFF; C.Pos:=C.Pos+C.StepI+(F shr 16);
  if C.Pos>=C.Len then
   if C.LoopL>2 then begin
    repeat C.Pos:=C.Pos-C.LoopL until C.Pos<Longint(C.LoopS)+C.LoopL;
    if C.Pos<0 then C.Pos:=0;
    C.Len:=C.LoopS+C.LoopL
   end else begin C.Active:=False; Exit end
 end
end;

procedure Mix(var Buf; Count:Word);
var Out:PByteBuf; Done:Word; N,J,C,V:Integer;
begin
 Out:=@Buf; Done:=0;
 while Done<Count do begin
  if not Playing then begin FillChar(Out^[Done],Count-Done,128); Exit end;
  if Left<=0 then begin
   Advance;
   if not Playing then begin FillChar(Out^[Done],Count-Done,128); Exit end
  end;
  N:=MIXCHUNK;
  if N>Left then N:=Left;
  if N>Count-Done then N:=Count-Done;
  for J:=0 to N-1 do Acc[J]:=0;
  for C:=0 to T_CHANS-1 do if Ch[C].Active and (Ch[C].OutVol>0) then AddChan(Ch[C],N);
  for J:=0 to N-1 do begin
   (* four channels at full volume are 4 * 127 * 64; halve that and clip *)
   V:=Acc[J] div 128+128;
   if V<0 then V:=0 else if V>255 then V:=255;
   Out^[Done+J]:=V
  end;
  Inc(Done,N); Left:=Left-N
 end
end;

procedure PlayTick;
var C:Integer;
begin
 if not Playing then Exit;
 for C:=0 to T_CHANS-1 do with Ch[C] do begin
  (* the tick that is over: the sample has run on by as many bytes as Mix would have played *)
  if Active and (Heard<>0) then begin
   Pos:=Pos+((3546895 div Heard)*5) div (Longint(Tempo)*2);
   if Pos>=Len then
    if LoopL>2 then begin
     repeat Pos:=Pos-LoopL until Pos<Longint(LoopS)+LoopL;
     if Pos<0 then Pos:=0;
     Len:=LoopS+LoopL
    end else Active:=False
  end;
  Fresh:=False
 end;
 Advance; Left:=0
end;

procedure Voice(C:Integer; var V:TVoice);
begin
 V.Sounding:=Playing and Ch[C].Active and (Ch[C].OutVol>0);
 V.Fresh:=Playing and Ch[C].Fresh and Ch[C].Active;
 V.Smp:=Ch[C].Smp; V.Period:=Ch[C].Heard; V.Vol:=Ch[C].OutVol
end;

function RenderWav(FileName:String; MaxSeconds:Integer):Boolean;
var F:File; Head:array[0..43] of Byte; Buf:array[0..1023] of Byte; Total,Limit:Longint; Done:Word;
 procedure Put32(At:Integer; V:Longint);
 begin
  Head[At]:=V and 255; Head[At+1]:=(V shr 8) and 255; Head[At+2]:=(V shr 16) and 255; Head[At+3]:=(V shr 24) and 255
 end;
const Tags:String[44]='RIFF....WAVEfmt ....................data....';
var I:Integer;
begin
 RenderWav:=False;
 Assign(F,FileName); {$I-}Rewrite(F,1);{$I+}
 if IOResult<>0 then Exit;
 for I:=0 to 43 do Head[I]:=Ord(Tags[I+1]);
 {$I-}BlockWrite(F,Head,44,Done);
 Total:=0; Limit:=Longint(MaxSeconds)*MixRate;
 PlayStart(0,0,-1,False);
 while Playing and (Total<Limit) do begin
  Mix(Buf,SizeOf(Buf));
  BlockWrite(F,Buf,SizeOf(Buf),Done); Total:=Total+SizeOf(Buf)
 end;
 PlayStop;
 Put32(4,36+Total); Put32(16,16); Head[20]:=1; Head[21]:=0; Head[22]:=1; Head[23]:=0;
 Put32(24,MixRate); Put32(28,MixRate); Head[32]:=1; Head[33]:=0; Head[34]:=8; Head[35]:=0;
 Put32(40,Total);
 Seek(F,0); BlockWrite(F,Head,44,Done); Close(F);{$I+}
 RenderWav:=IOResult=0
end;

begin
 MixRate:=22050; Playing:=False; PlayOrder:=0; PlayRow:=0; PlayPat:=0; Tempo:=125; Speed:=6
end.
