unit TRKKIT;
(* PasTinyTrk: the built-in kit, and how a beat becomes rows.

   MakeKit computes six samples (kick, snare, clap, closed hat, open hat,
   bass) with whole numbers only, so the tracker needs no sample files and
   no coprocessor.  The drums are made to be played at C-3; the bass is 64
   bytes a cycle, so C-1 on the grid sounds as the C two octaves below
   middle C and the three octaves of the beat language fit the module's
   three.

   LayBeat writes a compiled beat (BEATLANG.TBeat) into a pattern.  A bar
   of 16 steps is 16 rows, so a pattern is four bars; the beat goes into
   the bars asked for, and a fill into the last of them only.  The six
   tracks share three channels and leave the fourth for a melody:

       1 kick     2 snare, clap and hats     3 bass     4 free

   Where two tracks of channel 2 meet on a step, the snare wins, then the
   clap, then the open hat.  A seventh sample, a lead, is for the melody.  Two more, plain
   and accented, are an acid line, which takes the bass channel.

   Only the tracks the beat line touched are rewritten, and a hit that an
   earlier line laid keeps a shared step it would have won, so a beat can
   be built a line at a time, and "no hats" or
   "kick every 3" changes one thing in a pattern and leaves the rest.

   Dialect: Turbo Pascal 7, Delphi 1 and Free Pascal in TP mode. *)
{$IFDEF FPC}{$MODE TP}{$ENDIF}
{$R-}{$Q-}
interface
uses TRKSONG,BEATLANG;
const
 K_KICK=1; K_SNARE=2; K_CLAP=3; K_HAT=4; K_OPEN=5; K_BASS=6; K_LEAD=7; K_ACID=8; K_ACCENT=9;
 K_ACIDCHAN=2;                                           (* an acid line takes the bass channel *)
 K_MELODY=3;                                              (* the channel the beats leave free *)
 K_DRUMNOTE=25;                                           (* C-3 *)
 TrackSample:array[0..BL_TRACKS-1] of Byte=(K_KICK,K_SNARE,K_CLAP,K_HAT,K_OPEN,K_BASS);
 TrackChan:array[0..BL_TRACKS-1] of Byte=(0,1,1,1,1,2);
(* False if there was no memory for a sample. *)
function MakeKit:Boolean;
(* A WAV file as sample N: a voice, a hit, anything recorded.  PCM of 8 or 16
   bits, any rate, the first channel; it is brought to the 16574 Hz of C-3, so
   that note plays it as recorded, and cut at 60000 bytes (3.6 s).  Why says
   what was wrong with the file. *)
function LoadWav(N:Integer; FileName:String; var Why:String):Boolean;
(* Into bars FromBar to ToBar (0..3) of the pattern.  False if the pattern could not be had. *)
function LayBeat(var Beat:TBeat; Pat,FromBar,ToBar:Integer):Boolean;

implementation

var Sine:array[0..255] of Integer;        (* -32767..32767 *)
 Seed:Longint;

procedure MakeSine;
var I:Integer; S,C:Longint;
begin
 (* a circle walked in 256 steps of 2 pi / 256, which is 1608 / 65536 *)
 S:=0; C:=32767;
 for I:=0 to 255 do begin
  Sine[I]:=S;
  S:=S+(C*1608) div 65536; C:=C-(S*1608) div 65536
 end
end;

(* Noise from -128 to 127. *)
function Noise:Integer;
begin
 Seed:=Seed*1103515245+12345;
 Noise:=Integer((Seed shr 16) and 255)-128
end;

function Clip(V:Longint):ShortInt;
begin
 if V>127 then V:=127 else if V<-128 then V:=-128;
 Clip:=V
end;

(* The acid line: a saw of 64 bytes a cycle through a filter that rings and
   closes fast, which is the squelch.  Open is where the filter starts and
   Damp how little it rings, both of 256. *)
function MakeAcid(Smp:Integer; Open,Damp:Longint):Boolean;
var I:Word; V,F,Env,Amp,Low,Band,High:Longint; D:PSampleData;
begin
 MakeAcid:=False;
 if not AllocSample(Smp,6400) then Exit;
 D:=Song.Smp[Smp].Data; Env:=65536; Amp:=65536; Low:=0; Band:=0;
 for I:=0 to 6399 do begin
  V:=(Longint(I and 63)-32)*640;                           (* the saw, -20480..19840 *)
  F:=22+(Open*(Env div 256)) div 256;                      (* the filter closes with Env *)
  Low:=Low+(F*Band) div 256;
  High:=V-Low-(Damp*Band) div 256;
  Band:=Band+(F*High) div 256;
  D^[I]:=Clip(((Low div 256)*(Amp div 256)) div 300);
  Env:=Env-Env div 420; Amp:=Amp-Amp div 4000
 end;
 MakeAcid:=True
end;

function MakeKit:Boolean;
var I:Word; Ph,Env,Env2,F,V,Low,Prev,N:Longint; D:PSampleData;
begin
 MakeKit:=False; MakeSine; Seed:=1;
 Song.Smp[K_KICK].Name:='kick'; Song.Smp[K_SNARE].Name:='snare'; Song.Smp[K_CLAP].Name:='clap';
 (* kick: a sine that falls from 200 Hz to 45 Hz and dies away; at C-3 a byte is 1/16574 s *)
 if not AllocSample(K_KICK,4200) then Exit;
 Song.Smp[K_KICK].Name:='kick';
 D:=Song.Smp[K_KICK].Data; Ph:=0; Env:=65536; Env2:=65536;
 for I:=0 to 4199 do begin
  F:=45+(155*Env2) div 65536;
  Ph:=Ph+F*1012;                                          (* 256 * 65536 / 16574 for one Hz *)
  V:=(Longint(Sine[(Ph shr 16) and 255])*Env) div 65536;
  D^[I]:=Clip(V div 270);
  Env:=Env-Env div 1400; Env2:=Env2-Env2 div 260
 end;
 (* snare: noise over a 190 Hz body *)
 if not AllocSample(K_SNARE,3400) then Exit;
 Song.Smp[K_SNARE].Name:='snare';
 D:=Song.Smp[K_SNARE].Data; Ph:=0; Env:=65536; Env2:=65536;
 for I:=0 to 3399 do begin
  Ph:=Ph+190*1012;
  V:=(Longint(Sine[(Ph shr 16) and 255])*Env2) div 65536 div 500+(Noise*Env) div 87000;
  D^[I]:=Clip(V);
  Env:=Env-Env div 700; Env2:=Env2-Env2 div 350
 end;
 (* clap: three short bursts of thinned noise, then a tail *)
 if not AllocSample(K_CLAP,3400) then Exit;
 Song.Smp[K_CLAP].Name:='clap';
 D:=Song.Smp[K_CLAP].Data; Env:=65536; Prev:=0;
 for I:=0 to 3399 do begin
  if (I=170) or (I=340) or (I=510) then Env:=65536;
  N:=Noise; V:=((N-Prev)*Env) div 110000; Prev:=N;
  D^[I]:=Clip(V);
  if I<510 then Env:=Env-Env div 60 else Env:=Env-Env div 600
 end;
 (* hats: the difference of noise, which leaves the top; short and long *)
 if not AllocSample(K_HAT,900) then Exit;
 Song.Smp[K_HAT].Name:='closed hat'; Song.Smp[K_HAT].Volume:=64;
 D:=Song.Smp[K_HAT].Data; Env:=65536; Prev:=0;
 for I:=0 to 899 do begin
  N:=Noise; V:=((N-Prev)*Env) div 90000; Prev:=N;
  D^[I]:=Clip(V); Env:=Env-Env div 130
 end;
 if not AllocSample(K_OPEN,5200) then Exit;
 Song.Smp[K_OPEN].Name:='open hat'; Song.Smp[K_OPEN].Volume:=48;
 D:=Song.Smp[K_OPEN].Data; Env:=65536; Prev:=0;
 for I:=0 to 5199 do begin
  N:=Noise; V:=((N-Prev)*Env) div 90000; Prev:=N;
  D^[I]:=Clip(V); Env:=Env-Env div 1300
 end;
 (* bass: a saw of 64 bytes a cycle through a filter that closes as the note dies *)
 if not AllocSample(K_BASS,6400) then Exit;
 Song.Smp[K_BASS].Name:='bass';
 D:=Song.Smp[K_BASS].Data; Env:=65536; Low:=0;
 for I:=0 to 6399 do begin
  V:=(Longint(I and 63)-32)*3;                             (* -96..93 *)
  if (I and 63)<32 then V:=V+24 else V:=V-24;              (* and a little square *)
  F:=6000+(Env*625) div 1024;                              (* the filter: 6000..46000 of 65536 *)
  Low:=Low+((V*256-Low)*(F div 256)) div 256;
  D^[I]:=Clip(((Low div 256)*(16384+(Env*3) div 4)) div 65536);
  Env:=Env-Env div 1500
 end;
 (* lead: two saws a little apart, 32 bytes a cycle, for the melody *)
 if not AllocSample(K_LEAD,12000) then Exit;
 Song.Smp[K_LEAD].Name:='lead'; Song.Smp[K_LEAD].Volume:=44;
 D:=Song.Smp[K_LEAD].Data; Env:=65536; Ph:=0; F:=0;
 for I:=0 to 11999 do begin
  Ph:=Ph+2048; F:=F+2066;
  V:=(((Ph shr 8) and 255)-128)+(((F shr 8) and 255)-128);
  D^[I]:=Clip((V*(Env div 256)) div 600);
  Env:=Env-Env div 5000
 end;
 if not MakeAcid(K_ACID,150,56) then Exit;
 Song.Smp[K_ACID].Name:='acid'; Song.Smp[K_ACID].Volume:=40;
 if not MakeAcid(K_ACCENT,215,30) then Exit;
 Song.Smp[K_ACCENT].Name:='acid accent'; Song.Smp[K_ACCENT].Volume:=64;
 MakeKit:=True
end;

function LoadWav(N:Integer; FileName:String; var Why:String):Boolean;
const BUF=2048; C3RATE=16574;
var F:File; Head:array[0..11] of Byte; Fmt:array[0..15] of Byte; B:array[0..BUF-1] of Byte;
 Got,At,Have:Word; Size,Rate,Frames,OutLen,Acc,I,Left:Longint; Chans,Bits,Step:Integer; Found:Boolean;
 V:ShortInt; D:PSampleData;

 function L4(var X; O:Integer):Longint;
 var P:array[0..15] of Byte absolute X;
 begin L4:=Longint(P[O]) or (Longint(P[O+1]) shl 8) or (Longint(P[O+2]) shl 16) or (Longint(P[O+3]) shl 24) end;

 (* the next frame of the data chunk as -128..127; silence past its end *)
 procedure NextFrame;
 begin
  if Left<=0 then begin V:=0; Exit end;
  if At+Step>Have then begin
   {$I-}BlockRead(F,B,(BUF div Step)*Step,Have);{$I+}
   if IOResult<>0 then Have:=0;
   At:=0; if Have<Step then begin Left:=0; V:=0; Exit end
  end;
  if Bits=8 then V:=ShortInt(B[At] xor 128) else V:=ShortInt(B[At+1]);
  At:=At+Step; Dec(Left)
 end;

begin
 LoadWav:=False; Why:='it could not be opened';
 if (N<1) or (N>T_MAXSMP) then begin Why:='samples are 1 to 31'; Exit end;
 FileMode:=0; Assign(F,FileName); {$I-}Reset(F,1);{$I+}
 if IOResult<>0 then Exit;
 Why:='it is not a WAV file of plain 8 or 16 bit sound';
 {$I-}BlockRead(F,Head,12,Got);{$I+}
 if (IOResult<>0) or (Got<>12) or (Head[0]<>Ord('R')) or (Head[8]<>Ord('W')) then begin Close(F); Exit end;
 Found:=False; Rate:=0; Chans:=0; Bits:=0; Size:=0;
 while not Found do begin
  {$I-}BlockRead(F,Head,8,Got);{$I+}
  if (IOResult<>0) or (Got<>8) then begin Close(F); Exit end;
  Size:=L4(Head,4);
  if (Head[0]=Ord('f')) and (Head[1]=Ord('m')) then begin
   {$I-}BlockRead(F,Fmt,16,Got);{$I+}
   if (IOResult<>0) or (Got<>16) or (Fmt[0]<>1) or (Fmt[1]<>0) then begin Close(F); Exit end;
   Chans:=Fmt[2]; Rate:=L4(Fmt,4); Bits:=Fmt[14];
   {$I-}Seek(F,FilePos(F)+Size-16+(Size and 1));{$I+}
   if IOResult<>0 then begin Close(F); Exit end
  end
  else if (Head[0]=Ord('d')) and (Head[1]=Ord('a')) then Found:=True
  else begin
   {$I-}Seek(F,FilePos(F)+Size+(Size and 1));{$I+}
   if IOResult<>0 then begin Close(F); Exit end
  end
 end;
 if (Chans<1) or (Chans>2) or ((Bits<>8) and (Bits<>16)) or (Rate<4000) or (Rate>48000) then begin Close(F); Exit end;
 Step:=Chans*(Bits div 8); Frames:=Size div Step;
 (* as many bytes as the sound lasts at C-3's rate *)
 OutLen:=(Frames div Rate)*C3RATE+((Frames mod Rate)*C3RATE) div Rate;
 if OutLen>T_MAXLEN then OutLen:=T_MAXLEN;
 OutLen:=OutLen and not 1;                                (* a module counts a sample in pairs of bytes *)
 if OutLen<2 then begin Why:='it holds no sound'; Close(F); Exit end;
 if not AllocSample(N,OutLen) then begin Why:='there is no memory for it'; Close(F); Exit end;
 D:=Song.Smp[N].Data; At:=0; Have:=0; Left:=Frames; Acc:=0;
 NextFrame;
 for I:=0 to OutLen-1 do begin
  D^[I]:=V;
  Acc:=Acc+Rate;
  while Acc>=C3RATE do begin Acc:=Acc-C3RATE; NextFrame end
 end;
 Close(F);
 Song.Smp[N].Volume:=64; Why:=''; LoadWav:=True
end;

function LayBeat(var Beat:TBeat; Pat,FromBar,ToBar:Integer):Boolean;
const Turn:array[0..BL_TRACKS-1] of Byte=(BL_KICK,BL_HAT,BL_OPEN,BL_CLAP,BL_SNARE,BL_BASS);
 Rank:array[0..31] of Byte=(0,0,4,3,1,2,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0);   (* by sample *)
var P:PPattern; K,T,Bar,S,R,C:Integer; V,Smp:Byte;
begin
 LayBeat:=False; P:=Pattern(Pat); if P=nil then Exit;
 if FromBar<0 then FromBar:=0;
 if ToBar>T_ROWS div BL_STEPS-1 then ToBar:=T_ROWS div BL_STEPS-1;
 (* what the touched tracks had goes first: a track is known by its sample *)
 for T:=0 to BL_TRACKS-1 do if Beat.Touched[T] then begin
  C:=TrackChan[T]; Smp:=TrackSample[T];
  for R:=FromBar*BL_STEPS to ToBar*BL_STEPS+BL_STEPS-1 do
   if P^[R,C].Sample=Smp then begin P^[R,C].Note:=0; P^[R,C].Sample:=0 end
 end;
 (* then the new hits, the track that wins a shared step last *)
 for K:=0 to BL_TRACKS-1 do begin
  T:=Turn[K]; C:=TrackChan[T]; Smp:=TrackSample[T];
  if Beat.Touched[T] then for Bar:=FromBar to ToBar do for S:=0 to BL_STEPS-1 do begin
   V:=Beat.Cell[T][S];
   if (T=BL_SNARE) and Beat.Fill and (Bar<ToBar) then V:=Beat.Plain[S];
   (* a hit laid by an earlier line stays if it would have won the step: the
      snare over the clap, over the open hat, over the closed one *)
   if (V<>0) and (C=1) and (Rank[P^[Bar*BL_STEPS+S,C].Sample]>Rank[Smp]) then V:=0;
   if V<>0 then begin
    R:=Bar*BL_STEPS+S;
    if T=BL_BASS then P^[R,C].Note:=V else P^[R,C].Note:=K_DRUMNOTE;
    P^[R,C].Sample:=Smp
   end
  end
 end;
 (* the tempo is an F command on the first row of the pattern *)
 if Beat.Tempo<>0 then begin P^[0,0].Effect:=$F; P^[0,0].Param:=Beat.Tempo end;
 LayBeat:=True
end;

end.
