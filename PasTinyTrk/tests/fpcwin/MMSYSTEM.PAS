unit MMSystem;
(* A stand-in for the part of Delphi 1's MMSystem that TRKSND uses, so that
   Free Pascal's Win16 compiler, which has no such unit, can check TRKWIN.
   Delphi 1 uses its own MMSystem and never sees this file. *)
{$MODE TP}
interface
uses WinTypes;
const WAVE_MAPPER=-1; WAVE_FORMAT_PCM=1; WHDR_DONE=1;
type
 HWaveOut=THandle; PHWaveOut=^HWaveOut;
 PWaveHdr=^TWaveHdr;
 TWaveHdr=record
  lpData:PChar; dwBufferLength,dwBytesRecorded,dwUser,dwFlags,dwLoops:Longint;
  lpNext:PWaveHdr; reserved:Longint
 end;
 PWaveFormat=^TWaveFormat;
 TWaveFormat=record
  wFormatTag,nChannels:Word; nSamplesPerSec,nAvgBytesPerSec:Longint; nBlockAlign:Word
 end;
 TPCMWaveFormat=record wf:TWaveFormat; wBitsPerSample:Word end;
function waveOutGetNumDevs:Word; far; external 'MMSYSTEM';
function waveOutOpen(lphWaveOut:PHWaveOut; uDeviceID:Word; lpFormat:PWaveFormat; dwCallback,dwInstance,dwFlags:Longint):Word; far; external 'MMSYSTEM';
function waveOutClose(hWaveOut:HWaveOut):Word; far; external 'MMSYSTEM';
function waveOutPrepareHeader(hWaveOut:HWaveOut; lpWaveOutHdr:PWaveHdr; uSize:Word):Word; far; external 'MMSYSTEM';
function waveOutUnprepareHeader(hWaveOut:HWaveOut; lpWaveOutHdr:PWaveHdr; uSize:Word):Word; far; external 'MMSYSTEM';
function waveOutWrite(hWaveOut:HWaveOut; lpWaveOutHdr:PWaveHdr; uSize:Word):Word; far; external 'MMSYSTEM';
function waveOutReset(hWaveOut:HWaveOut):Word; far; external 'MMSYSTEM';
implementation
end.
