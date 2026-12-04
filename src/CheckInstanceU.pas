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


unit CheckInstanceU;

{$mode delphi}{$H+}


interface


uses
  LCLIntf, LCLType, Types, PaxWin, LMessages, Messages, LanguagesU;


const
  wm_activate_instance = WM_USER + $4021;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


implementation


uses
  BaseUnix, Unix, DebOutU, Classes, SysUtils, GlobalU;


//
//  macOS port: an exclusive lock on a file in the application data folder shows
//  whether Paxon is already running (launching the app bundle a second time only
//  activates the running one anyway; this covers a start from the command line).
//

var
  // Holds the instance lock until the program ends.
  LockFile: cint = -1;


procedure   InitPrevInstance;
begin
  LockFile := fpOpen (ApplicationDataPath + 'Paxon.lock', O_RDWR or O_CREAT, &644);
  if (LockFile >= 0) then begin
    if (fpFlock (LockFile, LOCK_EX or LOCK_NB) <> 0) then begin
      WriteLn (StdErr, 'Paxon is already running.');
      Halt (2);
    end;
  end;
end;


procedure   FinalizePrevInstance;
begin
  if (LockFile >= 0) then begin
    fpClose (LockFile);
    LockFile := -1;
  end;
end;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


initialization

  InitPrevInstance;

finalization

  FinalizePrevInstance;

end.
