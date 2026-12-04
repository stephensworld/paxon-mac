//
//  PAXON Packet Radio Terminal - macOS port
//
//  SPDX-License-Identifier: MIT
//  PAXON is licensed under the MIT License; see LICENSE.md in the project root.
//
//  Sound output through NSSound: sound files (stand-in for PlaySound of MMSystem)
//  and plain tones (stand-in for the PC speaker).
//

unit PaxSound;

{$mode delphi}{$H+}
{$modeswitch objectivec1}


interface


const
  SND_SYNC = 0;
  SND_ASYNC = 1;
  SND_NODEFAULT = 2;
  SND_FILENAME = $20000;


// Plays a sound file. With SND_SYNC the call returns when the sound has ended.
// An empty name stops the sound started last with SND_ASYNC.
function    PlaySound (FileName: PChar; Module: PtrUInt; Flags: Cardinal): Boolean;

// Plays a tone of the given frequency (Hz) and duration (ms) and waits for its end.
procedure   Tone (Frequency, Duration: Integer);

// Asks for the user's attention while another program is in front (the Dock icon
// bounces): the stand-in for the flashing task bar button.
procedure   RequestUserAttention;


implementation

uses
  SysUtils, CocoaAll;

var
  AsyncSound: NSSound = nil;    // main thread only


procedure   WaitFor (Snd: NSSound; MaxTime: Integer);
var
  T: Integer;
begin
  T := 0;
  while (Snd.isPlaying) and (T < MaxTime) do begin
    Sleep (5);
    Inc (T, 5);
  end;
end;


function    PlaySound (FileName: PChar; Module: PtrUInt; Flags: Cardinal): Boolean;
var
  Pool: NSAutoreleasePool;
  Snd: NSSound;
begin
  Result := false;
  Pool := NSAutoreleasePool.alloc.init;
  try
    if ((Flags and SND_ASYNC) <> 0) and (AsyncSound <> nil) then begin
      AsyncSound.stop;
      AsyncSound.release;
      AsyncSound := nil;
    end;
    if (FileName = nil) or (FileName^ = #0) then exit;
    Snd := NSSound.alloc.initWithContentsOfFile_byReference (NSString.stringWithUTF8String (FileName), true);
    if (Snd = nil) then exit;
    Result := Snd.play;
    if ((Flags and SND_ASYNC) <> 0) then begin
      AsyncSound := Snd;
    end else begin
      if (Result) then WaitFor (Snd, Round (Snd.duration * 1000) + 500);
      Snd.release;
    end;
  finally
    Pool.release;
  end;
end;


procedure   RequestUserAttention;
begin
  NSApp.requestUserAttention (NSInformationalRequest);
end;


procedure   Tone (Frequency, Duration: Integer);
// A square wave as the PC speaker made it, as WAV file in memory: 8 bit, mono
const
  Rate = 22050;
  Volume = 24;
type
  THeader = packed record
    Riff: array [0..3] of AnsiChar;
    Size: LongWord;
    Wave: array [0..3] of AnsiChar;
    Fmt: array [0..3] of AnsiChar;
    FmtSize: LongWord;
    Format, Channels: Word;
    SampleRate, ByteRate: LongWord;
    BlockAlign, Bits: Word;
    Data: array [0..3] of AnsiChar;
    DataSize: LongWord;
  end;
var
  Pool: NSAutoreleasePool;
  Snd: NSSound;
  B: array of Byte;
  H: THeader;
  I, N, Half: Integer;
begin
  if (Frequency < 20) or (Duration < 1) then begin
    if (Duration > 0) then Sleep (Duration);
    exit;
  end;
  N := Int64 (Rate) * Duration div 1000;
  Half := Rate div (2 * Frequency);
  if (Half < 1) then Half := 1;
  H.Riff := 'RIFF'; H.Size := SizeOf (H) - 8 + N; H.Wave := 'WAVE'; H.Fmt := 'fmt '; H.FmtSize := 16;
  H.Format := 1; H.Channels := 1; H.SampleRate := Rate; H.ByteRate := Rate; H.BlockAlign := 1; H.Bits := 8;
  H.Data := 'data'; H.DataSize := N;
  SetLength (B, SizeOf (H) + N);
  Move (H, B[0], SizeOf (H));
  for I := 0 to N - 1 do begin
    if (Odd (I div Half)) then B[SizeOf (H) + I] := 128 - Volume else B[SizeOf (H) + I] := 128 + Volume;
  end;
  Pool := NSAutoreleasePool.alloc.init;
  try
    Snd := NSSound.alloc.initWithData (NSData.dataWithBytes_length (@B[0], Length (B)));
    if (Snd <> nil) then begin
      if (Snd.play) then WaitFor (Snd, Duration + 200) else Sleep (Duration);
      Snd.stop;
      Snd.release;
    end else begin
      Sleep (Duration);
    end;
  finally
    Pool.release;
  end;
end;


end.
