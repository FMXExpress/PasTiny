unit TRKFM;
(* PasTinyTrk: the song for cards that make their own notes.

   A module is samples, and an AdLib card or the PC speaker cannot play
   samples.  So each sample is given an instrument of the card instead,
   chosen by the sample's name: the kit's nine names (kick, snare, clap,
   closed hat, open hat, bass, lead, acid, acid accent) have one each, and
   any other sample is a plain held tone if it loops and a plucked one if
   it does not.  A module from elsewhere therefore plays with the right
   notes and the wrong sounds.

     AdLib (OPL2)   the four channels on four of the chip's nine voices;
                    slides, vibrato, arpeggio, volume and tremolo follow
                    the song tick by tick.  The bass and the acid line
                    are a saw through a filter that closes, which FM
                    does not have: the modulator is turned down a step
                    each tick instead, bright to dull, and a second
                    voice an octave below gives the weight
     PC speaker     one square wave.  A drum has it for the ticks it lasts
                    (the kick falls in pitch, the others are a rattle of
                    random pitches); otherwise the notes that sound take
                    turns, a tick each

   This unit only decides what to send.  The caller gives it FmOut and
   SpkOut to send with, which is how it is tested without the hardware:
   after each TRKMIX.PlayTick call FmTick or SpkTick, and SpkPoll as often
   as possible in between.

   Whole numbers only.
   Dialect: Turbo Pascal 7, Delphi 1 and Free Pascal in TP mode. *)
{$IFDEF FPC}{$MODE TP}{$ENDIF}
{$R-}{$Q-}
interface
uses TRKSONG,TRKMIX;
const
 I_TONE=0; I_KICK=1; I_SNARE=2; I_CLAP=3; I_HAT=4; I_OPEN=5; I_BASS=6; I_LEAD=7; I_ACID=8; I_ACCENT=9; I_PLUCK=10;
type
 TFmOut=procedure(Reg,Value:Byte);
 TSpkOut=procedure(Divisor:Word);          (* 1193182 / Hz for timer 2; 0 is silence *)
var FmOut:TFmOut; SpkOut:TSpkOut;
(* Which instrument sample S (1..T_MAXSMP) is played with. *)
function Instrument(S:Integer):Integer;
(* The pitch of a channel in sixteenths of a Hz. *)
function Hz16(Inst:Integer; Period:Integer):Longint;
procedure FmReset;
procedure FmTick;
procedure SpkReset;
procedure SpkTick;
procedure SpkPoll;

implementation

function Has(const S,Word:String):Boolean;
begin Has:=Pos(Word,S)>0 end;

function Instrument(S:Integer):Integer;
var N:String; I:Integer;
begin
 Instrument:=I_PLUCK;
 if (S<1) or (S>T_MAXSMP) then Exit;
 N:=Song.Smp[S].Name;
 for I:=1 to Length(N) do if (N[I]>='A') and (N[I]<='Z') then N[I]:=Chr(Ord(N[I])+32);
 if Has(N,'kick') then Instrument:=I_KICK
 else if Has(N,'snare') then Instrument:=I_SNARE
 else if Has(N,'clap') then Instrument:=I_CLAP
 else if Has(N,'open hat') then Instrument:=I_OPEN
 else if Has(N,'hat') then Instrument:=I_HAT
 else if Has(N,'bass') then Instrument:=I_BASS
 else if Has(N,'accent') then Instrument:=I_ACCENT
 else if Has(N,'acid') then Instrument:=I_ACID
 else if Has(N,'lead') then Instrument:=I_LEAD
 else if Song.Smp[S].LoopLen>2 then Instrument:=I_TONE
end;

(* A sample is played at 3546895 / Period bytes a second.  The kit's bass
   and acid are 64 bytes a cycle and its lead 32; of a sample from
   elsewhere nothing is known, and 32 is what most are cut to. *)
function Hz16(Inst:Integer; Period:Integer):Longint;
var Cycle:Longint;
begin
 if Period<57 then Period:=57;
 if (Inst=I_BASS) or (Inst=I_ACID) or (Inst=I_ACCENT) then Cycle:=64 else Cycle:=32;
 Hz16:=56750320 div (Longint(Period)*Cycle)
end;

function Drum(Inst:Integer):Boolean;
begin Drum:=(Inst>=I_KICK) and (Inst<=I_OPEN) end;

(* ------------------------------------------------------------------ *)
(* AdLib                                                                *)
type TPatch=record MChar,MLvl,MAD,MSR,CChar,CLvl,CAD,CSR,Feed,Step,Top:Byte end;
const
 (* modulator, then carrier: multiplier and held or not, level, attack and
    decay, sustain and release; then feedback.  The drums are noise made
    by a modulator that feeds on itself. *)
 Patch:array[0..10] of TPatch=(
  (MChar:$21;MLvl:$1A;MAD:$F2;MSR:$22; CChar:$21;CLvl:$02;CAD:$F2;CSR:$26; Feed:$06;Step:0;Top:$00),   (* tone, held *)
  (MChar:$01;MLvl:$0C;MAD:$F8;MSR:$F8; CChar:$01;CLvl:$00;CAD:$F7;CSR:$F7; Feed:$08;Step:0;Top:$00),   (* kick *)
  (MChar:$0F;MLvl:$00;MAD:$F7;MSR:$F7; CChar:$01;CLvl:$00;CAD:$F8;CSR:$F8; Feed:$0E;Step:0;Top:$00),   (* snare *)
  (MChar:$0E;MLvl:$00;MAD:$F8;MSR:$F8; CChar:$02;CLvl:$04;CAD:$F9;CSR:$F8; Feed:$0E;Step:0;Top:$00),   (* clap *)
  (MChar:$0F;MLvl:$00;MAD:$FA;MSR:$FA; CChar:$0C;CLvl:$12;CAD:$FB;CSR:$FB; Feed:$0E;Step:0;Top:$00),   (* closed hat *)
  (MChar:$0F;MLvl:$00;MAD:$F7;MSR:$F7; CChar:$0C;CLvl:$16;CAD:$F7;CSR:$F7; Feed:$0E;Step:0;Top:$00),   (* open hat *)
  (MChar:$21;MLvl:$16;MAD:$F0;MSR:$0F; CChar:$01;CLvl:$00;CAD:$F5;CSR:$F5; Feed:$08;Step:2;Top:$2A),   (* bass: the modulator is held and turned down by hand *)
  (MChar:$01;MLvl:$18;MAD:$F4;MSR:$F4; CChar:$01;CLvl:$01;CAD:$F4;CSR:$F4; Feed:$0C;Step:0;Top:$00),   (* lead *)
  (MChar:$21;MLvl:$12;MAD:$F0;MSR:$0F; CChar:$01;CLvl:$02;CAD:$F4;CSR:$F5; Feed:$0A;Step:2;Top:$2C),   (* acid *)
  (MChar:$21;MLvl:$0A;MAD:$F0;MSR:$0F; CChar:$01;CLvl:$00;CAD:$F4;CSR:$F5; Feed:$0C;Step:2;Top:$28),   (* acid accent: brighter, and slower to close *)
  (MChar:$01;MLvl:$18;MAD:$F5;MSR:$F5; CChar:$01;CLvl:$02;CAD:$F5;CSR:$F6; Feed:$06;Step:0;Top:$00));  (* plucked *)
 (* the chip's level is in steps of 0.75 dB down; this is volume 0..64 in those *)
 Quiet:array[0..64] of Byte=(63,48,40,35,32,30,27,26,24,23,21,20,19,18,18,17,16,15,15,14,13,13,12,12,11,11,10,10,10,9,9,8,8,8,7,7,7,6,6,6,5,5,5,5,4,4,4,4,3,3,3,3,2,2,2,2,2,1,1,1,1,1,0,0,0);
 ModOp:array[0..T_CHANS-1] of Byte=(0,1,2,8);
 SubOp:array[0..T_CHANS-1] of Byte=(9,10,16,17);            (* the second voice of a channel is the chip's voice 4 + channel *)
 SUBQUIET=0;                                               (* how much quieter the second voice is: not at all *)
 (* what the drums are played at, in Hz; the kick falls through its three in its first ticks *)
 KickHz:array[0..2] of Word=(150,90,55);
type TFmChan=record Inst:Integer; Key,Sub:Boolean; Age:Integer; LastF:Word; LastLvl,LastMod:Byte end;
var Fm:array[0..T_CHANS-1] of TFmChan;

procedure FmReset;
var R,C:Integer;
begin
 for R:=1 to $F5 do FmOut(R,0);
 FmOut($01,$20);                                           (* the chip's other wave shapes may be asked for *)
 for C:=0 to T_CHANS-1 do begin Fm[C].Inst:=-1; Fm[C].Key:=False; Fm[C].Sub:=False; Fm[C].LastMod:=255; Fm[C].Age:=0; Fm[C].LastF:=$FFFF; Fm[C].LastLvl:=255 end
end;

(* The chip's number for a pitch: 10 bits and an octave, with the key bit above. *)
function FNumber(H:Longint):Word;
var N:Longint; Block:Integer;
begin
 if H>96000 then H:=96000;
 N:=(H*4096) div 3107;                                     (* Hz * 2^20 / 49716, in sixteenths *)
 Block:=0;
 while (N>=1024) and (Block<7) do begin N:=N shr 1; Inc(Block) end;
 if N>1023 then N:=1023;
 FNumber:=N or (Block shl 10)
end;

procedure FmTick;
var C,I:Integer; V:TVoice; F:Word; H:Longint; Lvl,M:Byte;

 procedure KeyOff(C:Integer);
 begin
  with Fm[C] do begin
   if Key then begin
    FmOut($B0+C,(LastF shr 8) and $1F);
    if Sub then FmOut($B4+C,(LastF shr 8) and $1F)
   end;
   Key:=False
  end
 end;

begin
 for C:=0 to T_CHANS-1 do with Fm[C] do begin
  Voice(C,V);
  if V.Fresh then begin
   (* let go of the old note, change the instrument if the sample changed, strike *)
   KeyOff(C);
   I:=Instrument(V.Smp);
   if I<>Inst then begin
    Inst:=I;
    FmOut($20+ModOp[C],Patch[I].MChar); FmOut($23+ModOp[C],Patch[I].CChar);
    FmOut($40+ModOp[C],Patch[I].MLvl);
    FmOut($60+ModOp[C],Patch[I].MAD);   FmOut($63+ModOp[C],Patch[I].CAD);
    FmOut($80+ModOp[C],Patch[I].MSR);   FmOut($83+ModOp[C],Patch[I].CSR);
    FmOut($C0+C,Patch[I].Feed);
    Sub:=Patch[I].Step<>0;
    if Sub then begin
     (* the same sound with its carrier at half the pitch *)
     FmOut($20+SubOp[C],Patch[I].MChar); FmOut($23+SubOp[C],Patch[I].CChar and $F0);
     FmOut($60+SubOp[C],Patch[I].MAD);   FmOut($63+SubOp[C],Patch[I].CAD);
     FmOut($80+SubOp[C],Patch[I].MSR);   FmOut($83+SubOp[C],Patch[I].CSR);
     FmOut($C4+C,Patch[I].Feed)
    end;
    LastLvl:=255; LastMod:=255
   end;
   Age:=0; LastF:=$FFFF
  end else Inc(Age);
  if Inst<0 then begin end
  else if not V.Sounding and not V.Fresh then begin
   KeyOff(C)
  end else begin
   Lvl:=Patch[Inst].CLvl+Quiet[V.Vol];
   if Lvl>63 then Lvl:=63;
   if Lvl<>LastLvl then begin
    FmOut($43+ModOp[C],Lvl);
    if Sub then if Lvl+SUBQUIET>63 then FmOut($43+SubOp[C],63) else FmOut($43+SubOp[C],Lvl+SUBQUIET);
    LastLvl:=Lvl
   end;
   if Sub then begin
    (* the filter closing: the modulator a step down for each tick the note has sounded *)
    if Age>20 then M:=Patch[Inst].Top else M:=Patch[Inst].MLvl+Age*Patch[Inst].Step;
    if M>Patch[Inst].Top then M:=Patch[Inst].Top;
    if M<>LastMod then begin FmOut($40+ModOp[C],M); FmOut($40+SubOp[C],M); LastMod:=M end
   end;
   case Inst of
    I_KICK: if Age<=2 then H:=Longint(KickHz[Age])*16 else H:=Longint(KickHz[2])*16;
    I_SNARE: H:=220*16;
    I_CLAP: H:=300*16;
    I_HAT,I_OPEN: H:=800*16
    else H:=Hz16(Inst,V.Period)
   end;
   F:=FNumber(H);
   if (F<>LastF) or V.Fresh then begin
    FmOut($A0+C,F and 255);
    FmOut($B0+C,((F shr 8) and $1F) or $20);
    if Sub then begin FmOut($A4+C,F and 255); FmOut($B4+C,((F shr 8) and $1F) or $20) end;
    LastF:=F; Key:=True
   end
  end
 end
end;

(* ------------------------------------------------------------------ *)
(* PC speaker                                                           *)
const
 (* how many ticks a drum has the speaker, and between which pitches it rattles *)
 DrumTicks:array[I_KICK..I_OPEN] of Integer=(3,2,2,1,2);
 DrumLow:array[I_KICK..I_OPEN] of Word=(0,1200,1800,6000,5000);
 DrumHigh:array[I_KICK..I_OPEN] of Word=(0,4500,6000,10000,9000);
 KickSpk:array[0..2] of Word=(220,140,80);
var SpkAge:array[0..T_CHANS-1] of Integer; Turn:Integer; RattleLo,RattleHi:Word; SpkSeed:Longint; LastDiv:Word;

procedure Send(D:Word);
begin
 if D<>LastDiv then begin SpkOut(D); LastDiv:=D end
end;

procedure SpkReset;
var C:Integer;
begin
 for C:=0 to T_CHANS-1 do SpkAge[C]:=1000;
 Turn:=0; RattleLo:=0; RattleHi:=0; SpkSeed:=1; LastDiv:=1; Send(0)
end;

procedure SpkPoll;
var Hz:Longint;
begin
 if RattleHi=0 then Exit;
 SpkSeed:=SpkSeed*1103515245+12345;
 Hz:=RattleLo+((SpkSeed shr 16) and $7FFF) mod (RattleHi-RattleLo);
 Send(1193182 div Hz)
end;

procedure SpkTick;
var C,I,N,Best,BestInst:Integer; V:TVoice; H,D:Longint;
begin
 RattleHi:=0; Best:=-1; BestInst:=0;
 (* a drum that is still within its ticks; the kick before the others *)
 for C:=0 to T_CHANS-1 do begin
  Voice(C,V);
  if V.Fresh then SpkAge[C]:=0 else if SpkAge[C]<1000 then Inc(SpkAge[C]);
  I:=Instrument(V.Smp);
  if Drum(I) and (V.Vol>0) and (SpkAge[C]<DrumTicks[I]) and ((Best<0) or (I<BestInst)) then begin Best:=C; BestInst:=I end
 end;
 if Best>=0 then begin
  if BestInst=I_KICK then Send(1193182 div KickSpk[SpkAge[Best]])
  else begin RattleLo:=DrumLow[BestInst]; RattleHi:=DrumHigh[BestInst]; SpkPoll end;
  Exit
 end;
 (* the notes that sound take turns *)
 for N:=1 to T_CHANS do begin
  C:=(Turn+N) mod T_CHANS;
  Voice(C,V); I:=Instrument(V.Smp);
  if V.Sounding and not Drum(I) then begin
   Turn:=C; H:=Hz16(I,V.Period);
   if H<320 then H:=320;                                   (* 20 Hz: below that the timer cannot count *)
   D:=19090912 div H;
   if D>65535 then D:=65535 else if D<60 then D:=60;
   Send(D); Exit
  end
 end;
 Send(0)
end;

procedure NoFm(Reg,Value:Byte); {$IFDEF FPC}{$ELSE}far;{$ENDIF}
begin end;
procedure NoSpk(Divisor:Word); {$IFDEF FPC}{$ELSE}far;{$ENDIF}
begin end;

begin
 FmOut:=NoFm; SpkOut:=NoSpk
end.
