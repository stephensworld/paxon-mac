//
//  PAXON Packet Radio Terminal - macOS port
//
//  SPDX-License-Identifier: MIT
//  PAXON is licensed under the MIT License; see LICENSE.md in the project root.
//
//  Waitable objects as Windows has them: events and thread handles a thread can
//  wait for several of at once (WaitForMultipleObjects). The events of the RTL
//  cannot do that. List this unit after SyncObjs: its TEvent replaces that one.
//

unit PaxSync;

{$mode delphi}{$H+}


interface

uses
  Classes, SysUtils, SyncObjs;

const
  WAIT_OBJECT_0 = 0;
  WAIT_ABANDONED_0 = $80;
  WAIT_TIMEOUT = 258;
  WAIT_FAILED = Cardinal($FFFFFFFF);
  INFINITE = Cardinal($FFFFFFFF);

type
  PHandleArray = ^THandleArray;
  THandleArray = array [0..1023] of THandle;

  TEvent = class
  private
    FHandle: THandle;
  public
    constructor Create (EventAttributes: Pointer; aManualReset, InitialState: Boolean; const Name: String);
    destructor  Destroy; override;
    procedure   SetEvent;
    procedure   ResetEvent;
    function    WaitFor (Timeout: Cardinal): TWaitResult;
    property    Handle: THandle read FHandle;
  end;

  TSimpleEvent = class (TEvent)
  public
    constructor Create;
  end;

  // A thread with a handle that is signaled when the thread has ended (after OnTerminate).
  // The handle is valid as long as the object exists; DuplicateHandle keeps it longer.
  TPaxThread = class (TThread)
  private
    FEndHandle: THandle;
  protected
    procedure   DoTerminate; override;
  public
    constructor Create (CreateSuspended: Boolean);
    destructor  Destroy; override;
    property    Handle: THandle read FEndHandle;
  end;


function    CreateWaitObject (ManualReset, InitialState: Boolean): THandle;
function    DuplicateHandle (H: THandle): THandle;
function    CloseHandle (H: THandle): Boolean;
procedure   SignalWaitObject (H: THandle);
procedure   ResetWaitObject (H: THandle);

// Result: WAIT_OBJECT_0 + index of the first signaled object, WAIT_TIMEOUT, or
// WAIT_FAILED if one of the handles is not valid (any more).
function    WaitForHandles (Handles: PHandleArray; Count: Integer; Timeout: Cardinal): Cardinal;
function    WaitForMultipleObjects (const Handles: array of THandle; Timeout: Cardinal): Cardinal;
function    WaitForSingleObject (H: THandle; Timeout: Cardinal): Cardinal;

// A running thread cannot be aborted on macOS: always false, the thread keeps running.
function    TerminateThread (H: THandle; ExitCode: Cardinal): Boolean;


implementation

type
  TWaitObject = class
    Id: THandle;
    RefCount: Integer;
    Manual: Boolean;
    Signaled: Boolean;
  end;

var
  Lock: TRTLCriticalSection;
  Objects: TFPList;
  Waiters: TFPList;     // of PRTLEvent: one for each thread waiting at the moment
  LastId: THandle = 1000;


// Lock must be held
function    Find (H: THandle): TWaitObject;
var
  I: Integer;
begin
  for I := Objects.Count - 1 downto 0 do begin
    Result := TWaitObject (Objects[I]);
    if (Result.Id = H) then exit;
  end;
  Result := nil;
end;


function    CreateWaitObject (ManualReset, InitialState: Boolean): THandle;
var
  O: TWaitObject;
begin
  O := TWaitObject.Create;
  O.RefCount := 1;
  O.Manual := ManualReset;
  O.Signaled := InitialState;
  EnterCriticalSection (Lock);
  try
    Inc (LastId);
    O.Id := LastId;
    Objects.Add (O);
    Result := O.Id;
  finally
    LeaveCriticalSection (Lock);
  end;
end;


function    DuplicateHandle (H: THandle): THandle;
var
  O: TWaitObject;
begin
  EnterCriticalSection (Lock);
  try
    O := Find (H);
    if (O = nil) then begin
      Result := 0;
    end else begin
      Inc (O.RefCount);
      Result := H;
    end;
  finally
    LeaveCriticalSection (Lock);
  end;
end;


procedure   WakeWaiters;
var
  I: Integer;
begin
  for I := 0 to Waiters.Count - 1 do RTLEventSetEvent (PRTLEvent (Waiters[I]));
end;


function    CloseHandle (H: THandle): Boolean;
var
  O: TWaitObject;
begin
  EnterCriticalSection (Lock);
  try
    O := Find (H);
    Result := (O <> nil);
    if (Result) then begin
      Dec (O.RefCount);
      if (O.RefCount <= 0) then begin
        Objects.Remove (O);
        O.Free;
        WakeWaiters;      // whoever waits for it gets WAIT_FAILED
      end;
    end;
  finally
    LeaveCriticalSection (Lock);
  end;
end;


procedure   SignalWaitObject (H: THandle);
var
  O: TWaitObject;
begin
  EnterCriticalSection (Lock);
  try
    O := Find (H);
    if (O <> nil) then begin
      O.Signaled := true;
      WakeWaiters;
    end;
  finally
    LeaveCriticalSection (Lock);
  end;
end;


procedure   ResetWaitObject (H: THandle);
var
  O: TWaitObject;
begin
  EnterCriticalSection (Lock);
  try
    O := Find (H);
    if (O <> nil) then O.Signaled := false;
  finally
    LeaveCriticalSection (Lock);
  end;
end;


function    WaitForHandles (Handles: PHandleArray; Count: Integer; Timeout: Cardinal): Cardinal;
var
  Start, Elapsed: QWord;
  Mine: PRTLEvent;
  O: TWaitObject;
  I: Integer;
begin
  Start := GetTickCount64;
  Mine := nil;
  EnterCriticalSection (Lock);
  try
    while (true) do begin
      for I := 0 to Count - 1 do begin
        O := Find (Handles^[I]);
        if (O = nil) then begin
          Result := WAIT_FAILED;
          exit;
        end;
        if (O.Signaled) then begin
          if (not O.Manual) then O.Signaled := false;
          Result := WAIT_OBJECT_0 + Cardinal (I);
          exit;
        end;
      end;
      Elapsed := GetTickCount64 - Start;
      if (Timeout <> INFINITE) and (Elapsed >= Timeout) then begin
        Result := WAIT_TIMEOUT;
        exit;
      end;
      if (Mine = nil) then begin
        Mine := RTLEventCreate;
        Waiters.Add (Mine);
      end;
      RTLEventResetEvent (Mine);
      LeaveCriticalSection (Lock);
      try
        if (Timeout = INFINITE) then RTLEventWaitFor (Mine) else RTLEventWaitFor (Mine, Timeout - Elapsed);
      finally
        EnterCriticalSection (Lock);
      end;
    end;
  finally
    if (Mine <> nil) then begin
      Waiters.Remove (Mine);
      RTLEventDestroy (Mine);
    end;
    LeaveCriticalSection (Lock);
  end;
end;


function    WaitForMultipleObjects (const Handles: array of THandle; Timeout: Cardinal): Cardinal;
begin
  if (Length (Handles) = 0) then begin
    if (Timeout <> INFINITE) then Sleep (Timeout);
    Result := WAIT_TIMEOUT;
  end else begin
    Result := WaitForHandles (PHandleArray (@Handles[0]), Length (Handles), Timeout);
  end;
end;


function    WaitForSingleObject (H: THandle; Timeout: Cardinal): Cardinal;
begin
  Result := WaitForHandles (PHandleArray (@H), 1, Timeout);
end;


function    TerminateThread (H: THandle; ExitCode: Cardinal): Boolean;
begin
  Result := false;
end;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


constructor TEvent.Create (EventAttributes: Pointer; aManualReset, InitialState: Boolean; const Name: String);
begin
  inherited Create;
  FHandle := CreateWaitObject (aManualReset, InitialState);
end;


destructor  TEvent.Destroy;
begin
  CloseHandle (FHandle);
  inherited;
end;


constructor TSimpleEvent.Create;
begin
  inherited Create (nil, true, false, '');
end;


procedure   TEvent.SetEvent;
begin
  SignalWaitObject (FHandle);
end;


procedure   TEvent.ResetEvent;
begin
  ResetWaitObject (FHandle);
end;


function    TEvent.WaitFor (Timeout: Cardinal): TWaitResult;
begin
  case WaitForSingleObject (FHandle, Timeout) of
    WAIT_OBJECT_0: Result := wrSignaled;
    WAIT_TIMEOUT: Result := wrTimeout;
    else Result := wrError;
  end;
end;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


constructor TPaxThread.Create (CreateSuspended: Boolean);
begin
  // before the thread starts
  FEndHandle := CreateWaitObject (true, false);
  inherited Create (CreateSuspended);
end;


destructor  TPaxThread.Destroy;
begin
  inherited;
  SignalWaitObject (FEndHandle);
  CloseHandle (FEndHandle);
end;


procedure   TPaxThread.DoTerminate;
begin
  try
    inherited;
  finally
    SignalWaitObject (FEndHandle);
  end;
end;


initialization

  InitCriticalSection (Lock);
  Objects := TFPList.Create;
  Waiters := TFPList.Create;

end.
