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

// NSSound is used in the main thread only: a thread that has played a sound itself
// brings the program down when it ends. Other threads hand their request to the
// main thread and wait there for the sound to end.
type
  TSoundPlayer = objcclass (NSObject)
    FileName: NSString;       // in: the file to play, or
    Data: NSData;             // in: the sound itself
    Sound: NSSound;           // out: the playing sound, nil if it could not be played
    Duration: Integer;        // out: ms
    procedure start (Sender: id); message 'start:';
    procedure finish (Sender: id); message 'finish:';
  end;

var
  AsyncSound: NSSound = nil;    // main thread only


procedure   TSoundPlayer.start (Sender: id);
begin
  if (Data <> nil) then Sound := NSSound.alloc.initWithData (Data)
  else Sound := NSSound.alloc.initWithContentsOfFile_byReference (FileName, true);
  if (Sound = nil) then exit;
  Duration := Round (Sound.duration * 1000);
  if (not Sound.play) then begin
    Sound.release;
    Sound := nil;
  end;
end;


procedure   TSoundPlayer.finish (Sender: id);
begin
  if (Sound <> nil) then begin
    Sound.stop;
    Sound.release;
    Sound := nil;
  end;
end;


procedure   StopAsync (Sender: id);
begin
  if (AsyncSound <> nil) then begin
    AsyncSound.stop;
    AsyncSound.release;
    AsyncSound := nil;
  end;
end;


// Plays and waits for the end (Wait) or keeps the sound as the asynchronous one,
// which only the main thread may ask for.
function    Play (FileName: NSString; Data: NSData; Wait: Boolean; MaxTime: Integer): Boolean;
var
  P: TSoundPlayer;
  Main: Boolean;
begin
  Main := NSThread.currentThread.isMainThread;
  P := TSoundPlayer.alloc.init;
  P.FileName := FileName;
  P.Data := Data;
  if (Main) then P.start (nil) else P.performSelectorOnMainThread_withObject_waitUntilDone (objcselector ('start:'), nil, true);
  Result := (P.Sound <> nil);
  if (Result) then begin
    if (Wait) then begin
      if (MaxTime <= 0) or (P.Duration < MaxTime) then MaxTime := P.Duration;
      Sleep (MaxTime);
      if (Main) then P.finish (nil) else P.performSelectorOnMainThread_withObject_waitUntilDone (objcselector ('finish:'), nil, true);
    end else begin
      AsyncSound := P.Sound;
    end;
  end;
  P.release;
end;


function    PlaySound (FileName: PChar; Module: PtrUInt; Flags: Cardinal): Boolean;
var
  Pool: NSAutoreleasePool;
  Async: Boolean;
begin
  Result := false;
  Pool := NSAutoreleasePool.alloc.init;
  try
    // asynchronous sounds are those of the dialogs, in the main thread
    Async := ((Flags and SND_ASYNC) <> 0) and (NSThread.currentThread.isMainThread);
    if (Async) then StopAsync (nil);
    if (FileName = nil) or (FileName^ = #0) then exit;
    Result := Play (NSString.stringWithUTF8String (FileName), nil, not Async, 0);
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
    if (not Play (nil, NSData.dataWithBytes_length (@B[0], Length (B)), true, Duration)) then Sleep (Duration);
  finally
    Pool.release;
  end;
end;


end.
