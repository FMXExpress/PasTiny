unit TRKSND;
(* PasTinyTrk: sound out.  The tracker calls SndPoll many times a second
   from its main loop, and SndPoll hands the card as many bytes from
   TRKMIX.Mix as it has played since the last call.  Nothing here runs
   inside an interrupt, so the mixer and the song need no locking and the
   same player works on every system.

     DOS, Free Pascal go32v2   Sound Blaster 2.0 or later (or compatible):
                               8 bit auto-initialised DMA, set by BLASTER
                               AdLib (OPL2) at port 388, four FM voices
                               the PC speaker, one square wave
     Windows 3.1, Delphi 1     waveOut of MMSYSTEM, four buffers
     anything else             no device; SndOpen says so

   The AdLib card and the speaker cannot play samples: for them SndPoll
   moves the song on a tick at a time (TRKMIX.PlayTick) and TRKFM says
   what to send.  The time comes from counter 0 of the timer chip, read
   and not hooked; SndStart sets it to count straight down (mode 2) and
   SndStop puts back the square wave the BIOS sets (mode 3).  The clock
   of DOS runs on as before.  A poll must come at least every 55 ms,
   or the song falls behind by what was missed.

   While no one polls (the beat expert is thinking, a file is written) the
   tracker stops the sound first.

   Dialect: Turbo Pascal 7, Delphi 1 and Free Pascal in TP mode. *)
{$IFDEF FPC}{$MODE TP}{$ENDIF}
{$IFDEF VER80}{$DEFINE TRKWIN}{$ENDIF}
{$IFDEF WIN16}{$DEFINE TRKWIN}{$ENDIF}
{$R-}{$Q-}
interface
const SND_AUTO=0; SND_BLASTER=1; SND_ADLIB=2; SND_SPEAKER=3; SND_NONE=4;
(* Which device SndOpen is to look for.  SND_AUTO takes the first that is there, in this order. *)
var SndWant:Integer;
(* Find the device.  False if there is none; SndName then says why. *)
function SndOpen:Boolean;
procedure SndClose;
(* Start sending what TRKMIX plays; stop, and be silent. *)
procedure SndStart;
procedure SndStop;
procedure SndPoll;
function SndName:String;

implementation
uses TRKMIX{$IFDEF GO32V2},Go32,Dos,TRKSYS,TRKFM{$ENDIF}{$IFDEF TRKWIN},WinTypes,WinProcs,MMSystem{$ENDIF};
var Name:String[60]; Open,Running:Boolean;

function SndName:String;
begin SndName:=Name end;

{$IFDEF GO32V2}
(* ------------------------------------------------------------------ *)
(* Sound Blaster.  The card plays one buffer of DOS memory round and    *)
(* round; SndPoll reads from the DMA chip how far it has come and       *)
(* writes that many new bytes behind it.                                *)
const BUFSIZE=4096;
 PagePort:array[0..3] of Word=($87,$83,$81,$82);
var Kind:Integer; AskedRate:Word; Base,Irq,Dma:Word; DosSeg,DosSel,BufOfs:Word; WritePos,LastPlay:Word; OldMask:Byte;
 Work:array[0..BUFSIZE-1] of Byte;

procedure Wait(Ms:Integer);
var T:Longint;
begin T:=Ticks; repeat until Ticks-T>=Ms end;

function DspWrite(V:Byte):Boolean;
var N:Word;
begin
 N:=0;
 while ((InPortB(Base+$C) and $80)<>0) and (N<60000) do Inc(N);
 OutPortB(Base+$C,V); DspWrite:=N<60000
end;

function DspRead(var V:Byte):Boolean;
var N:Word;
begin
 N:=0;
 while ((InPortB(Base+$E) and $80)=0) and (N<60000) do Inc(N);
 V:=InPortB(Base+$A); DspRead:=N<60000
end;

function DspReset:Boolean;
var V:Byte;
begin
 OutPortB(Base+6,1); Wait(5); OutPortB(Base+6,0); Wait(5);
 DspReset:=DspRead(V) and (V=$AA)
end;

(* A number after letter C in BLASTER=A220 I5 D1; hexadecimal for the address. *)
function Setting(S:String; C:Char; Hex:Boolean; Def:Word):Word;
var I,J,D:Integer; V:Word;
begin
 Setting:=Def;
 for I:=1 to Length(S)-1 do if (UpCase(S[I])=C) and ((I=1) or (S[I-1]=' ')) then begin
  V:=0; J:=I+1;
  while J<=Length(S) do begin
   D:=Pos(UpCase(S[J]),'0123456789ABCDEF')-1;
   if (D<0) or (not Hex and (D>9)) then J:=Length(S);
   if (D>=0) and (Hex or (D<=9)) then if Hex then V:=V*16+D else V:=V*10+D;
   Inc(J)
  end;
  Setting:=V; Exit
 end
end;

(* How far the card has played into the buffer. *)
function PlayPos:Word;
var Lo1,Hi1,Lo2,Hi2:Byte; Count:Word;
begin
 repeat
  OutPortB($0C,0); Lo1:=InPortB(Dma*2+1); Hi1:=InPortB(Dma*2+1);
  OutPortB($0C,0); Lo2:=InPortB(Dma*2+1); Hi2:=InPortB(Dma*2+1)
 until Hi1=Hi2;
 Count:=Word(Hi2)*256+Lo2;                   (* bytes still to go, less one *)
 if Count>=BUFSIZE then Count:=BUFSIZE-1;
 PlayPos:=BUFSIZE-1-Count
end;

(* The next N bytes of the song into the card's buffer at WritePos. *)
procedure Feed(N:Word);
var First:Word;
begin
 if N=0 then Exit;
 if N>BUFSIZE then N:=BUFSIZE;
 Mix(Work,N);
 First:=BUFSIZE-WritePos; if First>N then First:=N;
 DosMemPut(DosSeg,BufOfs+WritePos,Work,First);
 if N>First then DosMemPut(DosSeg,BufOfs,Work[First],N-First);
 WritePos:=(WritePos+N) mod BUFSIZE
end;

function SbOpen:Boolean;
var S:String; R:Longint; Lin:Longint; V1,V2:Byte;
begin
 SbOpen:=False;
 S:=GetEnv('BLASTER');
 if S='' then begin Name:='no sound: BLASTER is not set'; Exit end;
 Base:=Setting(S,'A',True,$220); Irq:=Setting(S,'I',False,5); Dma:=Setting(S,'D',False,1);
 if (Dma>3) or (Dma=2) or (Irq>15) then begin Name:='no sound: BLASTER has a setting I cannot use'; Exit end;
 if not DspReset then begin Name:='no sound: no Sound Blaster answers'; Exit end;
 DspWrite($E1);
 if not (DspRead(V1) and DspRead(V2)) or (V1<2) then begin
  Name:='no sound: the card is older than Sound Blaster 2.0'; Exit
 end;
 (* twice the room, so that one half does not cross a 64 KB page of the DMA chip *)
 R:=global_dos_alloc(BUFSIZE*2);
 if R=0 then begin Name:='no sound: no DOS memory'; Exit end;
 DosSeg:=Word(R shr 16); DosSel:=Word(R and $FFFF);
 Lin:=Longint(DosSeg)*16; BufOfs:=0;
 if (Lin and $FFFF)+BUFSIZE>$10000 then BufOfs:=BUFSIZE;
 Str(MixRate,S);
 Name:='Sound Blaster '+Chr(48+V1)+'.'+Chr(48+V2 div 10)+Chr(48+V2 mod 10)+', '+S+' Hz';
 SbOpen:=True
end;

procedure SbStart;
var Lin:Longint; I:Integer;
begin
 (* the card takes its rate as 1000000 / n for a whole n: mix at exactly that
    (22222 for 22050), or every note would be a little sharp *)
 AskedRate:=MixRate; MixRate:=1000000 div (1000000 div MixRate);
 WritePos:=0; Feed(BUFSIZE); WritePos:=0; LastPlay:=0;
 (* the card's interrupt is not used: keep it from the BIOS while playing *)
 if Irq<8 then begin OldMask:=InPortB($21); OutPortB($21,OldMask or (1 shl Irq)) end
 else begin OldMask:=InPortB($A1); OutPortB($A1,OldMask or (1 shl (Irq-8))) end;
 Lin:=Longint(DosSeg)*16+BufOfs;
 OutPortB($0A,4 or Dma);                       (* mask the channel *)
 OutPortB($0C,0);
 OutPortB($0B,$58 or Dma);                     (* single mode, auto-initialise, memory to card *)
 OutPortB(Dma*2,Lin and 255); OutPortB(Dma*2,(Lin shr 8) and 255);
 OutPortB(PagePort[Dma],(Lin shr 16) and 255);
 OutPortB(Dma*2+1,(BUFSIZE-1) and 255); OutPortB(Dma*2+1,(BUFSIZE-1) shr 8);
 OutPortB($0A,Dma);
 DspWrite($D1);                                (* speaker on *)
 DspWrite($40); DspWrite(256-1000000 div AskedRate);
 DspWrite($48); DspWrite((BUFSIZE-1) and 255); DspWrite((BUFSIZE-1) shr 8);
 DspWrite($1C)                                 (* 8 bit auto-initialised output *)
end;

procedure SbStop;
begin
 DspWrite($D0); DspWrite($DA); DspWrite($D3);
 OutPortB($0A,4 or Dma);
 DspReset;
 InPortB(Base+$E);
 if Irq<8 then OutPortB($21,OldMask) else OutPortB($A1,OldMask);
 MixRate:=AskedRate
end;

procedure SbPoll;
var P:Word;
begin
 InPortB(Base+$E);                             (* let the card raise its next interrupt *)
 P:=PlayPos;
 Feed((P+BUFSIZE-LastPlay) mod BUFSIZE); LastPlay:=P
end;

(* ------------------------------------------------------------------ *)
(* AdLib and the speaker: the ports, and the time.                      *)
var LastPit:Word; Owed:Longint;

(* The chip wants 3.3 microseconds after the register number and 23 after
   the value.  A read of its port takes a microsecond or more on the bus
   whatever the processor, so the waits are counted in reads. *)
procedure AdlibOut(Reg,Value:Byte);
var I:Integer;
begin
 OutPortB($388,Reg); for I:=1 to 6 do InPortB($388);
 OutPortB($389,Value); for I:=1 to 35 do InPortB($388)
end;

(* The card is there if its first timer runs out when started. *)
function AdlibThere:Boolean;
var A,B:Byte; I:Integer;
begin
 AdlibOut(4,$60); AdlibOut(4,$80);
 A:=InPortB($388);
 AdlibOut(2,$FF); AdlibOut(4,$21);
 for I:=1 to 300 do InPortB($388);
 B:=InPortB($388);
 AdlibOut(4,$60); AdlibOut(4,$80);
 AdlibThere:=((A and $E0)=0) and ((B and $E0)=$C0)
end;

(* Timer 2 drives the speaker; bits 0 and 1 of port 61 let it through. *)
procedure SpeakerOut(Divisor:Word);
begin
 if Divisor=0 then OutPortB($61,InPortB($61) and $FC)
 else begin
  OutPortB($43,$B6); OutPortB($42,Lo(Divisor)); OutPortB($42,Hi(Divisor));
  OutPortB($61,InPortB($61) or 3)
 end
end;

function PitNow:Word;
var L,H:Byte;
begin
 OutPortB($43,0); L:=InPortB($40); H:=InPortB($40);
 PitNow:=Word(H)*256+L
end;

procedure NoteStart;
begin
 OutPortB($43,$34); OutPortB($40,0); OutPortB($40,0);
 LastPit:=PitNow;
 if Tempo<32 then Owed:=93217 else Owed:=2982955 div Tempo;   (* the first tick at once *)
 if Kind=SND_ADLIB then FmReset else SpkReset
end;

procedure NoteStop;
begin
 if Kind=SND_ADLIB then FmReset else SpkReset;
 OutPortB($43,$36); OutPortB($40,0); OutPortB($40,0)
end;

procedure NotePoll;
var N:Word; Len:Longint; Done:Integer;
begin
 N:=PitNow; Owed:=Owed+Word(LastPit-N); LastPit:=N;
 Done:=0;
 repeat
  if Tempo<32 then Len:=93217 else Len:=2982955 div Tempo;  (* a tick is 2.5 / Tempo seconds of 1193182 counts *)
  if Owed<Len then Done:=-1
  else begin
   Owed:=Owed-Len; Inc(Done);
   if Done>=4 then Owed:=0;                                 (* too far behind: do not race to catch up *)
   if Playing then begin
    PlayTick;
    if Kind=SND_ADLIB then FmTick else SpkTick
   end else if Kind=SND_ADLIB then FmReset else SpkReset
  end
 until (Done<0) or (Done>=4);
 if Kind=SND_SPEAKER then SpkPoll
end;

function SndOpen:Boolean;
var Why:String;
begin
 SndOpen:=False; Open:=False; Running:=False; Kind:=SND_NONE;
 if SndWant=SND_NONE then begin Name:='no sound: switched off'; Exit end;
 if (SndWant=SND_AUTO) or (SndWant=SND_BLASTER) then
  if SbOpen then Kind:=SND_BLASTER else if SndWant=SND_BLASTER then Exit;
 Why:=Name;
 if (Kind=SND_NONE) and ((SndWant=SND_AUTO) or (SndWant=SND_ADLIB)) then
  if AdlibThere then begin Kind:=SND_ADLIB; Name:='AdLib, four FM voices' end
  else if SndWant=SND_ADLIB then begin Name:='no sound: no AdLib card answers at port 388'; Exit end;
 if Kind=SND_NONE then begin Kind:=SND_SPEAKER; Name:='PC speaker, one voice' end;
 FmOut:=AdlibOut; SpkOut:=SpeakerOut;
 Open:=True; SndOpen:=True
end;

procedure SndStart;
begin
 if not Open or Running then Exit;
 if Kind=SND_BLASTER then SbStart else NoteStart;
 Running:=True
end;

procedure SndStop;
begin
 if not Running then Exit;
 if Kind=SND_BLASTER then SbStop else NoteStop;
 Running:=False
end;

procedure SndPoll;
begin
 if not Running then Exit;
 if Kind=SND_BLASTER then SbPoll else NotePoll
end;

procedure SndClose;
begin
 SndStop;
 if Open and (Kind=SND_BLASTER) then global_dos_free(DosSel);
 Open:=False
end;
{$ELSE}
{$IFDEF TRKWIN}
(* ------------------------------------------------------------------ *)
(* Windows 3.1: four buffers go round.  SndPoll refills each one that   *)
(* the driver has marked as played and writes it again.                 *)
const NBUF=4; BUFLEN=2048;
var Wave:HWaveOut; Hdr:array[0..NBUF-1] of PWaveHdr; HdrMem,DataMem:array[0..NBUF-1] of THandle;

function SndOpen:Boolean;
var Fmt:TPCMWaveFormat; I:Integer; S:String;
begin
 SndOpen:=False; Open:=False; Running:=False;
 if waveOutGetNumDevs=0 then begin Name:='no sound: Windows has no wave device'; Exit end;
 Fmt.wf.wFormatTag:=WAVE_FORMAT_PCM; Fmt.wf.nChannels:=1;
 Fmt.wf.nSamplesPerSec:=MixRate; Fmt.wf.nAvgBytesPerSec:=MixRate; Fmt.wf.nBlockAlign:=1;
 Fmt.wBitsPerSample:=8;
 if waveOutOpen(@Wave,Word(WAVE_MAPPER),@Fmt.wf,0,0,0)<>0 then begin
  Name:='no sound: the wave device would not open'; Exit
 end;
 for I:=0 to NBUF-1 do begin
  HdrMem[I]:=GlobalAlloc(GMEM_MOVEABLE or GMEM_SHARE or GMEM_ZEROINIT,SizeOf(TWaveHdr));
  DataMem[I]:=GlobalAlloc(GMEM_MOVEABLE or GMEM_SHARE,BUFLEN);
  if (HdrMem[I]=0) or (DataMem[I]=0) then begin
   waveOutClose(Wave); Name:='no sound: no memory for the buffers'; Exit
  end;
  Hdr[I]:=PWaveHdr(GlobalLock(HdrMem[I]));
  Hdr[I]^.lpData:=GlobalLock(DataMem[I]); Hdr[I]^.dwBufferLength:=BUFLEN
 end;
 Str(MixRate,S); Name:='Windows wave out, '+S+' Hz';
 Open:=True; SndOpen:=True
end;

procedure SndStart;
var I:Integer;
begin
 if not Open or Running then Exit;
 for I:=0 to NBUF-1 do begin
  Mix(Hdr[I]^.lpData^,BUFLEN);
  Hdr[I]^.dwFlags:=0;
  waveOutPrepareHeader(Wave,Hdr[I],SizeOf(TWaveHdr));
  waveOutWrite(Wave,Hdr[I],SizeOf(TWaveHdr))
 end;
 Running:=True
end;

procedure SndPoll;
var I:Integer;
begin
 if not Running then Exit;
 for I:=0 to NBUF-1 do if (Hdr[I]^.dwFlags and WHDR_DONE)<>0 then begin
  Mix(Hdr[I]^.lpData^,BUFLEN);
  Hdr[I]^.dwFlags:=Hdr[I]^.dwFlags and not WHDR_DONE;
  waveOutWrite(Wave,Hdr[I],SizeOf(TWaveHdr))
 end
end;

procedure SndStop;
var I:Integer;
begin
 if not Running then Exit;
 waveOutReset(Wave);
 for I:=0 to NBUF-1 do waveOutUnprepareHeader(Wave,Hdr[I],SizeOf(TWaveHdr));
 Running:=False
end;

procedure SndClose;
var I:Integer;
begin
 SndStop;
 if Open then begin
  waveOutClose(Wave);
  for I:=0 to NBUF-1 do begin
   GlobalUnlock(DataMem[I]); GlobalFree(DataMem[I]); GlobalUnlock(HdrMem[I]); GlobalFree(HdrMem[I])
  end
 end;
 Open:=False
end;
{$ELSE}
(* ------------------------------------------------------------------ *)
function SndOpen:Boolean;
begin Name:='no sound on this system'; Open:=False; SndOpen:=False end;
procedure SndStart; begin end;
procedure SndStop; begin end;
procedure SndPoll; begin end;
procedure SndClose; begin end;
{$ENDIF}
{$ENDIF}

begin
 Name:='no sound'; Open:=False; Running:=False; SndWant:=SND_AUTO
end.
