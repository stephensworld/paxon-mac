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


unit SynchronizeU;

{$mode delphi}{$H+}


interface


uses
  LCLIntf, LCLType, Types, PaxWin, LMessages, Messages, Classes, SysUtils;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


procedure   Synchronize (aMethod: TThreadMethod);


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


implementation


uses
  DebOutU, SyncObjs, PaxSync, UnhandledExceptionU;


//
//  macOS port: the Windows version sends a message to a hidden window of the
//  main thread. Here TThread.Synchronize does the same.
//

type
  TSyncCall = class
    Method: TThreadMethod;
    procedure   Run;
  end;


procedure   TSyncCall.Run;
begin
  try
    Method;
  except
    on E: Exception do ShowUnhandledException (E, 'SYNCHRONIZE', 'TSyncCall.Run');
  end;
end;


procedure   Synchronize (aMethod: TThreadMethod);
var
  C: TSyncCall;
begin
  if (GetCurrentThreadID = MainThreadID) then begin
    aMethod;
  end else begin
    C := TSyncCall.Create;
    try
      C.Method := aMethod;
      TThread.Synchronize (nil, C.Run);
    finally
      C.Free;
    end;
  end;
end;


end.
