//
//  PAXON Packet Radio Terminal
//
//  Copyright 1996-2026 Ulf Haueisen <ulf@paxon.app>, Frankfurt, Germany
//
//  This file is part of PAXON.
//
//  SPDX-License-Identifier: MIT
//  PAXON is licensed under the MIT License; see LICENSE.md in the project root.
//


unit SoundsPCSpkU;

{$mode delphi}{$H+}


interface


uses
  LCLIntf, LCLType, Types, PaxWin, PaxSound;


var
  Sound: procedure (ToneFrequency, ToneDuration: Integer);


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


implementation


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


procedure SoundTone (ToneFrequency, ToneDuration: Integer);
// macOS has no PC speaker: the tone goes to the sound output.
begin
  Tone (ToneFrequency, ToneDuration);
end;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


initialization

  Sound := SoundTone;

end.

