//
//  PAXON Packet Radio Terminal - macOS port
//
//  Replacements for the parts of the Windows API that the LCL does not provide:
//  thread message queues, last-error handling and a few file helpers.
//
//  SPDX-License-Identifier: MIT
//  PAXON is licensed under the MIT License; see LICENSE.md in the project root.
//

unit PaxWin;

{$mode delphi}{$H+}

interface

uses
  Classes, SysUtils, SyncObjs, LCLType, LCLIntf, LMessages, Messages, Forms, Controls;

const
  WAIT_OBJECT_0 = 0;
  WAIT_TIMEOUT = 258;
  WAIT_FAILED = Cardinal($FFFFFFFF);
  INFINITE = Cardinal($FFFFFFFF);
  PM_NOREMOVE = 0;
  PM_REMOVE = 1;
  ERROR_ALREADY_EXISTS = 183;
  ERROR_FILE_EXISTS = 80;
  WM_QUIT = $0012;

function    GetLastError: Integer;
procedure   SetLastError (E: Integer);
function    MoveToTrash (const FileName: String): Boolean;
function    MoveFileNoReplace (const ExistingName, NewName: String): Boolean;
function    CreateNewFile (const FileName: String): Boolean;

// Thread message queues (PostThreadMessage/PeekMessage/GetMessage with window 0).
// In the main thread PeekMessage is passed on to the LCL.
function    PostThreadMessage (ThreadId: TThreadID; Msg: Cardinal; wParam: WPARAM; lParam: LPARAM): Boolean;
function    PeekMessage (var Msg: TMsg; Wnd: HWND; MsgFilterMin, MsgFilterMax, RemoveMsg: Cardinal): Boolean;
function    GetMessage (var Msg: TMsg; Wnd: HWND; MsgFilterMin, MsgFilterMax: Cardinal): Boolean;
// Waits until a message is in the queue of the calling thread or the time is up.
function    WaitThreadMessage (Timeout: Cardinal): Boolean;
// Creates the queue of the calling thread; RemoveThreadQueue frees it again.
procedure   CreateThreadQueue;
procedure   RemoveThreadQueue;

// Message-only windows: a method that receives messages in the main thread.
type
  TWndMethod = procedure (var Msg: TMessage) of object;

function    AllocateHWnd (Method: TWndMethod): HWND;
procedure   DeallocateHWnd (Wnd: HWND);
function    DefWindowProc (Wnd: HWND; Msg: Cardinal; wParam: WPARAM; lParam: LPARAM): LRESULT;
function    IsWindow (Wnd: HWND): Boolean;

// PostMessage and SendMessage may be called from any thread; the message is
// always handled in the main thread. SendMessage waits for the result.
function    PostMessage (Wnd: HWND; Msg: Cardinal; wParam: WPARAM; lParam: LPARAM): Boolean;
function    SendMessage (Wnd: HWND; Msg: Cardinal; wParam: WPARAM; lParam: LPARAM): LRESULT;

// Terminates the process at once, without finalization.
procedure   ExitProcess (ExitCode: Integer);

implementation

uses
  BaseUnix, FileUtil, LazFileUtils;

threadvar
  LastErr: Integer;

type
  TMsgWindow = class
    Method: TWndMethod;
  end;

  // A message on its way to the main thread
  TPendingMsg = class
    Wnd: HWND;
    Msg: Cardinal;
    wParam: WPARAM;
    lParam: LPARAM;
    Result: LRESULT;
    procedure   Deliver;
    procedure   DeliverAsync (Data: PtrInt);
  end;

  TThreadQueue = class
    ThreadId: TThreadID;
    Msgs: array of TMsg;
    Event: TEvent;
    constructor Create (aThreadId: TThreadID);
    destructor  Destroy; override;
  end;

var
  QueueLock: SyncObjs.TCriticalSection;
  Queues: TList;
  MsgWindows: TList;        // protected by QueueLock


function    FindMsgWindow (Wnd: HWND): TMsgWindow;
begin
  QueueLock.Enter;
  try
    if (MsgWindows.IndexOf (Pointer (Wnd)) >= 0) then Result := TMsgWindow (Pointer (Wnd)) else Result := nil;
  finally
    QueueLock.Leave;
  end;
end;


function    AllocateHWnd (Method: TWndMethod): HWND;
var
  W: TMsgWindow;
begin
  W := TMsgWindow.Create;
  W.Method := Method;
  QueueLock.Enter;
  try
    MsgWindows.Add (W);
  finally
    QueueLock.Leave;
  end;
  Result := HWND (Pointer (W));
end;


procedure   DeallocateHWnd (Wnd: HWND);
var
  W: TMsgWindow;
begin
  QueueLock.Enter;
  try
    if (MsgWindows.Remove (Pointer (Wnd)) >= 0) then W := TMsgWindow (Pointer (Wnd)) else W := nil;
  finally
    QueueLock.Leave;
  end;
  W.Free;
end;


function    IsWindow (Wnd: HWND): Boolean;
begin
  Result := (Wnd <> 0) and ((FindMsgWindow (Wnd) <> nil) or (FindControl (Wnd) <> nil));
end;


function    DefWindowProc (Wnd: HWND; Msg: Cardinal; wParam: WPARAM; lParam: LPARAM): LRESULT;
begin
  Result := 0;
end;


// runs in the main thread
procedure   TPendingMsg.Deliver;
var
  W: TMsgWindow;
  M: TMessage;
begin
  Result := 0;
  W := FindMsgWindow (Wnd);
  if (W <> nil) then begin
    FillChar (M, SizeOf (M), 0);
    M.Msg := Msg;
    M.WParam := wParam;
    M.LParam := lParam;
    W.Method (M);
    Result := M.Result;
  end else if (FindControl (Wnd) <> nil) then begin
    Result := LCLIntf.SendMessage (Wnd, Msg, wParam, lParam);
  end;
end;


procedure   TPendingMsg.DeliverAsync (Data: PtrInt);
begin
  try
    Deliver;
  finally
    Free;
  end;
end;


function    PostMessage (Wnd: HWND; Msg: Cardinal; wParam: WPARAM; lParam: LPARAM): Boolean;
var
  P: TPendingMsg;
begin
  Result := (Wnd <> 0) and (Application <> nil) and (not Application.Terminated);
  if (not Result) then exit;
  P := TPendingMsg.Create;
  P.Wnd := Wnd;
  P.Msg := Msg;
  P.wParam := wParam;
  P.lParam := lParam;
  Application.QueueAsyncCall (P.DeliverAsync, 0);
end;


function    SendMessage (Wnd: HWND; Msg: Cardinal; wParam: WPARAM; lParam: LPARAM): LRESULT;
var
  P: TPendingMsg;
begin
  P := TPendingMsg.Create;
  try
    P.Wnd := Wnd;
    P.Msg := Msg;
    P.wParam := wParam;
    P.lParam := lParam;
    if (GetCurrentThreadId = MainThreadID) then begin
      P.Deliver;
    end else begin
      TThread.Synchronize (nil, P.Deliver);
    end;
    Result := P.Result;
  finally
    P.Free;
  end;
end;


procedure   ExitProcess (ExitCode: Integer);
begin
  fpExit (ExitCode);
end;


constructor TThreadQueue.Create (aThreadId: TThreadID);
begin
  inherited Create;
  ThreadId := aThreadId;
  Event := TEvent.Create (nil, true, false, '');
end;


destructor  TThreadQueue.Destroy;
begin
  Event.Free;
  inherited;
end;


// QueueLock must be held
function    FindQueue (aThreadId: TThreadID): TThreadQueue;
var
  I: Integer;
begin
  for I := 0 to Queues.Count - 1 do begin
    Result := TThreadQueue (Queues[I]);
    if (Result.ThreadId = aThreadId) then exit;
  end;
  Result := nil;
end;


procedure   CreateThreadQueue;
begin
  QueueLock.Enter;
  try
    if (FindQueue (GetCurrentThreadId) = nil) then Queues.Add (TThreadQueue.Create (GetCurrentThreadId));
  finally
    QueueLock.Leave;
  end;
end;


procedure   RemoveThreadQueue;
var
  Q: TThreadQueue;
begin
  QueueLock.Enter;
  try
    Q := FindQueue (GetCurrentThreadId);
    if (Q <> nil) then begin
      Queues.Remove (Q);
      Q.Free;
    end;
  finally
    QueueLock.Leave;
  end;
end;


function    PostThreadMessage (ThreadId: TThreadID; Msg: Cardinal; wParam: WPARAM; lParam: LPARAM): Boolean;
var
  Q: TThreadQueue;
  N: Integer;
begin
  QueueLock.Enter;
  try
    Q := FindQueue (ThreadId);
    Result := (Q <> nil);
    if (Result) then begin
      N := Length (Q.Msgs);
      SetLength (Q.Msgs, N + 1);
      FillChar (Q.Msgs[N], SizeOf (TMsg), 0);
      Q.Msgs[N].message := Msg;
      Q.Msgs[N].wParam := wParam;
      Q.Msgs[N].lParam := lParam;
      Q.Event.SetEvent;
    end;
  finally
    QueueLock.Leave;
  end;
end;


function    TakeMessage (var Msg: TMsg; MsgFilterMin, MsgFilterMax: Cardinal; Remove: Boolean): Boolean;
var
  Q: TThreadQueue;
  I, J: Integer;
begin
  Result := false;
  QueueLock.Enter;
  try
    Q := FindQueue (GetCurrentThreadId);
    if (Q = nil) then exit;
    for I := 0 to High (Q.Msgs) do begin
      if ((MsgFilterMin = 0) and (MsgFilterMax = 0))
      or ((Q.Msgs[I].message >= MsgFilterMin) and (Q.Msgs[I].message <= MsgFilterMax)) then begin
        Msg := Q.Msgs[I];
        if (Remove) then begin
          for J := I to High (Q.Msgs) - 1 do Q.Msgs[J] := Q.Msgs[J + 1];
          SetLength (Q.Msgs, Length (Q.Msgs) - 1);
          if (Length (Q.Msgs) = 0) then Q.Event.ResetEvent;
        end;
        Result := true;
        exit;
      end;
    end;
  finally
    QueueLock.Leave;
  end;
end;


function    PeekMessage (var Msg: TMsg; Wnd: HWND; MsgFilterMin, MsgFilterMax, RemoveMsg: Cardinal): Boolean;
begin
  if (GetCurrentThreadId = MainThreadID) then begin
    Result := LCLIntf.PeekMessage (Msg, Wnd, MsgFilterMin, MsgFilterMax, RemoveMsg);
  end else begin
    Result := TakeMessage (Msg, MsgFilterMin, MsgFilterMax, (RemoveMsg and PM_REMOVE) <> 0);
  end;
end;


function    WaitThreadMessage (Timeout: Cardinal): Boolean;
var
  Q: TThreadQueue;
  E: TEvent;
begin
  QueueLock.Enter;
  try
    Q := FindQueue (GetCurrentThreadId);
    if (Q = nil) then E := nil else E := Q.Event;
  finally
    QueueLock.Leave;
  end;
  if (E = nil) then begin
    Sleep (Timeout);
    Result := false;
  end else begin
    // the queue belongs to the calling thread, so E stays valid here
    Result := (E.WaitFor (Timeout) = wrSignaled);
  end;
end;


function    GetMessage (var Msg: TMsg; Wnd: HWND; MsgFilterMin, MsgFilterMax: Cardinal): Boolean;
begin
  while (not TakeMessage (Msg, MsgFilterMin, MsgFilterMax, true)) do WaitThreadMessage (100);
  Result := (Msg.message <> WM_QUIT);
end;


function    GetLastError: Integer;
begin
  Result := LastErr;
end;


procedure   SetLastError (E: Integer);
begin
  LastErr := E;
end;


function    MoveToTrash (const FileName: String): Boolean;
var
  Trash, Target: String;
  I: Integer;
begin
  Trash := IncludeTrailingPathDelimiter (GetUserDir) + '.Trash/';
  Target := Trash + ExtractFileName (FileName);
  I := 1;
  while (FileExists (Target)) do begin
    Target := Trash + ChangeFileExt (ExtractFileName (FileName), '') + ' ' + IntToStr (I) + ExtractFileExt (FileName);
    Inc (I);
  end;
  Result := RenameFile (FileName, Target);
  if (not Result) then Result := SysUtils.DeleteFile (FileName);
end;


function    MoveFileNoReplace (const ExistingName, NewName: String): Boolean;
begin
  if (FileExists (NewName)) or (DirectoryExists (NewName)) then begin
    LastErr := ERROR_ALREADY_EXISTS;
    Result := false;
    exit;
  end;
  Result := RenameFile (ExistingName, NewName);
  if (not Result) then begin
    // other volume: copy and delete
    Result := CopyFile (ExistingName, NewName, [cffPreserveTime]) and SysUtils.DeleteFile (ExistingName);
    if (not Result) then LastErr := fpgeterrno;
  end;
end;


function    CreateNewFile (const FileName: String): Boolean;
var
  H: cint;
begin
  H := fpOpen (FileName, O_RDWR or O_CREAT or O_EXCL, &644);
  Result := (H >= 0);
  if (Result) then fpClose (H) else LastErr := ERROR_FILE_EXISTS;
end;


initialization

  QueueLock := SyncObjs.TCriticalSection.Create;
  Queues := TList.Create;
  MsgWindows := TList.Create;

end.
