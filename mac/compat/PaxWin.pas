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
  Classes, SysUtils, SyncObjs, PaxSync, LCLType, LCLIntf, LMessages, Messages, Forms, Controls, ExtCtrls, Graphics, ImgList;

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
  WM_TIMER = $0113;
  QS_SENDMESSAGE = $0040;
  QS_ALLEVENTS = $04BF;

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
// Waits for one of the objects (see PaxSync) or a message for the calling thread:
// then the result is WAIT_OBJECT_0 + Count. In the main thread it returns after
// 10 ms at the latest with that result, so that the caller can run CheckSynchronize.
function    MsgWaitForMultipleObjects (Count: Integer; const Handles; WaitAll: Boolean; Timeout, WakeMask: Cardinal): Cardinal;
// Messages of a thread queue have no window: nothing to do outside the main thread.
procedure   DispatchMessage (const Msg: TMsg);
// Creates the queue of the calling thread; RemoveThreadQueue frees it again.
procedure   CreateThreadQueue;
procedure   RemoveThreadQueue;

// Message-only windows: a method that receives messages in the main thread.
type
  TWndMethod = procedure (var Msg: TMessage) of object;

  // The VCL's name for the component
  TApplicationEvents = class (TApplicationProperties)
  end;

  TWndProcFunc = function (Window: HWND; Message: Cardinal; wParam: WPARAM; lParam: LPARAM): LRESULT;

function    AllocateHWnd (Method: TWndMethod): HWND;
procedure   DeallocateHWnd (Wnd: HWND);
// A message-only window with a window procedure and one pointer of user data
// (GetWindowLong/SetWindowLong with index 0), as the Windows version registers them.
function    CreateMsgWindow (Proc: TWndProcFunc; UserData: Pointer): HWND;
function    DestroyWindow (Wnd: HWND): Boolean;
function    GetWindowLong (Wnd: HWND; Index: Integer): PtrInt;
function    SetWindowLong (Wnd: HWND; Index: Integer; Value: PtrInt): PtrInt;
// Timers of message-only windows send WM_TIMER to the window. Other windows: LCL.
function    SetTimer (Wnd: HWND; IDEvent: UINT_PTR; Elapse: Cardinal; TimerFunc: TTimerProc): UINT_PTR;
function    KillTimer (Wnd: HWND; IDEvent: UINT_PTR): Boolean;
function    DefWindowProc (Wnd: HWND; Msg: Cardinal; wParam: WPARAM; lParam: LPARAM): LRESULT;
function    IsWindow (Wnd: HWND): Boolean;

// PostMessage and SendMessage may be called from any thread; the message is
// always handled in the main thread. SendMessage waits for the result.
function    PostMessage (Wnd: HWND; Msg: Cardinal; wParam: WPARAM; lParam: LPARAM): Boolean;
function    SendMessage (Wnd: HWND; Msg: Cardinal; wParam: WPARAM; lParam: LPARAM): LRESULT;

// Terminates the process at once, without finalization.
// Text on the radio channel is one byte per character (Windows-1252), text of
// the user interface is UTF-8.
// ToAir: UTF-8 to Windows-1252. Text that is not valid UTF-8 or plain ASCII is
// returned unchanged, so text that already is in the channel's coding passes.
function    ToAir (const S: String): String;
function    AirToUTF8 (const S: String): String;
// Windows-1252 to the DOS code page 437, byte by byte (Src and Dst may be the same)
procedure   CharToOem (Src, Dst: PChar);
// Gives the control the focus if that is possible now (its form is shown); never raises
procedure   TryFocus (C: TWinControl);
function    IsPositiveResult (ModalResult: TModalResult): Boolean;
function    MessageBeep (Kind: Cardinal): Boolean;
// Upper case in place; the text is one byte per character (Windows-1252)
function    CharUpper (P: PChar): PChar;
function    IsCharAlphaNumeric (C: Char): Boolean;
procedure   ExitProcess (ExitCode: Integer);

// Fills an image list from a bitmap resource holding the images side by side;
// MaskColor is the transparent colour.
procedure   LoadImageStrip (List: TCustomImageList; const ResName: String; ImageWidth, ImageHeight: Integer; MaskColor: TColor);

implementation

uses
  BaseUnix, FileUtil, LazFileUtils, LazUTF8, LConvEncoding, LResources, ComCtrls;

threadvar
  LastErr: Integer;

type
  TMsgWindow = class
    Id: HWND;
    Method: TWndMethod;
    Proc: TWndProcFunc;
    UserData: PtrInt;
    Timers: TList;              // of TTimer; Tag = timer id. Main thread only.
    Elapse: Cardinal;           // parameters of a SetTimer call on its way to the main thread
    TimerId: UINT_PTR;
    destructor  Destroy; override;
    procedure   TimerTimer (Sender: TObject);
    procedure   DoSetTimer;
    procedure   DoKillTimer;
    procedure   DoFreeTimers;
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


var
  LastWindowId: PtrUInt = 0;


// Handles of message-only windows are odd numbers, so they can be told from the
// handles of the LCL (pointers), and are never used twice.
function    FindMsgWindow (Wnd: HWND): TMsgWindow;
var
  I: Integer;
begin
  Result := nil;
  if ((Wnd and 1) = 0) then exit;
  QueueLock.Enter;
  try
    for I := 0 to MsgWindows.Count - 1 do begin
      if (TMsgWindow (MsgWindows[I]).Id = Wnd) then begin
        Result := TMsgWindow (MsgWindows[I]);
        exit;
      end;
    end;
  finally
    QueueLock.Leave;
  end;
end;


function    NewMsgWindow: TMsgWindow;
begin
  Result := TMsgWindow.Create;
  QueueLock.Enter;
  try
    Inc (LastWindowId);
    Result.Id := HWND ((LastWindowId shl 1) or 1);
    MsgWindows.Add (Result);
  finally
    QueueLock.Leave;
  end;
end;


function    AllocateHWnd (Method: TWndMethod): HWND;
var
  W: TMsgWindow;
begin
  W := NewMsgWindow;
  W.Method := Method;
  Result := W.Id;
end;


function    CreateMsgWindow (Proc: TWndProcFunc; UserData: Pointer): HWND;
var
  W: TMsgWindow;
begin
  W := NewMsgWindow;
  W.UserData := PtrInt (UserData);
  W.Proc := Proc;
  Result := W.Id;
end;


function    DestroyWindow (Wnd: HWND): Boolean;
var
  W: TMsgWindow;
begin
  W := FindMsgWindow (Wnd);
  Result := (W <> nil);
  if (not Result) then exit;
  QueueLock.Enter;
  try
    MsgWindows.Remove (W);
  finally
    QueueLock.Leave;
  end;
  // the timers belong to the main thread
  if (GetCurrentThreadId = MainThreadID) then W.DoFreeTimers else TThread.Synchronize (nil, W.DoFreeTimers);
  W.Free;
end;


procedure   DeallocateHWnd (Wnd: HWND);
begin
  DestroyWindow (Wnd);
end;


function    GetWindowLong (Wnd: HWND; Index: Integer): PtrInt;
var
  W: TMsgWindow;
begin
  W := FindMsgWindow (Wnd);
  if (W <> nil) and (Index = 0) then Result := W.UserData else Result := 0;
end;


function    SetWindowLong (Wnd: HWND; Index: Integer; Value: PtrInt): PtrInt;
var
  W: TMsgWindow;
begin
  Result := 0;
  W := FindMsgWindow (Wnd);
  if (W <> nil) and (Index = 0) then begin
    Result := W.UserData;
    W.UserData := Value;
  end;
end;


destructor  TMsgWindow.Destroy;
begin
  DoFreeTimers;
  inherited;
end;


procedure   TMsgWindow.DoFreeTimers;
var
  I: Integer;
begin
  if (Timers <> nil) then begin
    for I := 0 to Timers.Count - 1 do TObject (Timers[I]).Free;
    FreeAndNil (Timers);
  end;
end;


procedure   TMsgWindow.TimerTimer (Sender: TObject);
begin
  // the window may be destroyed while its procedure runs: go through the handle
  SendMessage (Id, WM_TIMER, (Sender as TTimer).Tag, 0);
end;


procedure   TMsgWindow.DoSetTimer;
var
  I: Integer;
  T: TTimer;
begin
  if (Timers = nil) then Timers := TList.Create;
  T := nil;
  for I := 0 to Timers.Count - 1 do begin
    if (UINT_PTR (TTimer (Timers[I]).Tag) = TimerId) then T := TTimer (Timers[I]);
  end;
  if (T = nil) then begin
    T := TTimer.Create (nil);
    T.Tag := PtrInt (TimerId);
    T.OnTimer := TimerTimer;
    Timers.Add (T);
  end;
  T.Enabled := false;
  if (Elapse < 1) then T.Interval := 1 else T.Interval := Elapse;
  T.Enabled := true;
end;


procedure   TMsgWindow.DoKillTimer;
var
  I: Integer;
begin
  if (Timers = nil) then exit;
  for I := Timers.Count - 1 downto 0 do begin
    if (UINT_PTR (TTimer (Timers[I]).Tag) = TimerId) then begin
      TObject (Timers[I]).Free;
      Timers.Delete (I);
    end;
  end;
end;


function    SetTimer (Wnd: HWND; IDEvent: UINT_PTR; Elapse: Cardinal; TimerFunc: TTimerProc): UINT_PTR;
var
  W: TMsgWindow;
begin
  W := FindMsgWindow (Wnd);
  if (W = nil) then begin
    Result := LCLIntf.SetTimer (Wnd, IDEvent, Elapse, TimerFunc);
  end else begin
    W.TimerId := IDEvent;
    W.Elapse := Elapse;
    if (GetCurrentThreadId = MainThreadID) then W.DoSetTimer else TThread.Synchronize (nil, W.DoSetTimer);
    Result := IDEvent;
    if (Result = 0) then Result := 1;
  end;
end;


function    KillTimer (Wnd: HWND; IDEvent: UINT_PTR): Boolean;
var
  W: TMsgWindow;
begin
  W := FindMsgWindow (Wnd);
  if (W = nil) then begin
    Result := ((Wnd and 1) = 0) and (Wnd <> 0) and LCLIntf.KillTimer (Wnd, IDEvent);
  end else begin
    W.TimerId := IDEvent;
    if (GetCurrentThreadId = MainThreadID) then W.DoKillTimer else TThread.Synchronize (nil, W.DoKillTimer);
    Result := true;
  end;
end;


function    IsWindow (Wnd: HWND): Boolean;
begin
  if ((Wnd and 1) <> 0) then Result := (FindMsgWindow (Wnd) <> nil) else Result := (Wnd <> 0) and (FindControl (Wnd) <> nil);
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
    if (assigned (W.Proc)) then begin
      Result := W.Proc (Wnd, Msg, wParam, lParam);
    end else begin
      FillChar (M, SizeOf (M), 0);
      M.Msg := Msg;
      M.WParam := wParam;
      M.LParam := lParam;
      W.Method (M);
      Result := M.Result;
    end;
  end else if ((Wnd and 1) = 0) and (FindControl (Wnd) <> nil) then begin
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


procedure   LoadImageStrip (List: TCustomImageList; const ResName: String; ImageWidth, ImageHeight: Integer; MaskColor: TColor);
var
  Strip, One: TBitmap;
  I: Integer;
begin
  List.Clear;
  if (List.AllocBy < 1) then List.AllocBy := 4;
  List.Width := ImageWidth;
  List.Height := ImageHeight;
  Strip := TBitmap.Create;
  One := TBitmap.Create;
  try
    Strip.LoadFromResourceName (HInstance, ResName);
    One.SetSize (ImageWidth, ImageHeight);
    for I := 0 to Strip.Width div ImageWidth - 1 do begin
      One.Canvas.CopyRect (Rect (0, 0, ImageWidth, ImageHeight), Strip.Canvas,
                           Rect (I * ImageWidth, 0, (I + 1) * ImageWidth, ImageHeight));
      List.AddMasked (One, MaskColor);
    end;
  finally
    One.Free;
    Strip.Free;
  end;
end;


function    CharUpper (P: PChar): PChar;
begin
  Result := P;
  if (P = nil) then exit;
  while (P^ <> #0) do begin
    case P^ of
      'a'..'z', #$E0..#$F6, #$F8..#$FE: P^ := Chr (Ord (P^) - 32);
    end;
    Inc (P);
  end;
end;


function    IsCharAlphaNumeric (C: Char): Boolean;
begin
  Result := C in ['0'..'9', 'A'..'Z', 'a'..'z', #$C0..#$D6, #$D8..#$F6, #$F8..#$FF];
end;


function    ToAir (const S: String): String;
var
  I: Integer;
  HasHigh: Boolean;
begin
  Result := S;
  HasHigh := false;
  for I := 1 to Length (S) do begin
    if (S[I] >= #$80) then begin
      HasHigh := true;
      break;
    end;
  end;
  if (not HasHigh) then exit;
  if (FindInvalidUTF8Codepoint (PChar(S), Length (S)) >= 0) then exit;
  Result := UTF8ToCP1252 (S);
end;


function    AirToUTF8 (const S: String): String;
begin
  Result := CP1252ToUTF8 (S);
end;


var
  OemTable: array [Char] of Char;
  OemTableReady: Boolean = false;


procedure   CharToOem (Src, Dst: PChar);
var
  C: Char;
  S: String;
begin
  if (not OemTableReady) then begin
    for C := #0 to #255 do begin
      OemTable[C] := C;
      if (C >= #$80) then begin
        S := UTF8ToCP437 (CP1252ToUTF8 (C));
        if (Length (S) = 1) and (S[1] <> '?') then OemTable[C] := S[1] else OemTable[C] := '?';
      end;
    end;
    OemTableReady := true;
  end;
  if (Src = nil) or (Dst = nil) then exit;
  while (Src^ <> #0) do begin
    Dst^ := OemTable[Src^];
    Inc (Src);
    Inc (Dst);
  end;
  Dst^ := #0;
end;


procedure   TryFocus (C: TWinControl);
var
  Form: TCustomForm;
begin
  if (C = nil) then exit;
  Form := GetParentForm (C);
  if (Form = nil) or (not Form.Visible) then exit;
  try
    if (C.CanFocus) then C.SetFocus;
  except
  end;
end;


function    IsPositiveResult (ModalResult: TModalResult): Boolean;
begin
  Result := (ModalResult = mrOk) or (ModalResult = mrYes) or (ModalResult = mrAll) or (ModalResult = mrYesToAll);
end;


function    MessageBeep (Kind: Cardinal): Boolean;
begin
  SysUtils.Beep;
  Result := true;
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


function    MsgWaitForMultipleObjects (Count: Integer; const Handles; WaitAll: Boolean; Timeout, WakeMask: Cardinal): Cardinal;
var
  H: array [0..63] of THandle;
  Q: TThreadQueue;
  N: Integer;
begin
  if (Count > 62) then Count := 62;
  if (Count > 0) then Move (Handles, H[0], Count * SizeOf (THandle));
  N := Count;
  if (GetCurrentThreadId = MainThreadID) then begin
    if (Timeout > 10) then Timeout := 10;
    if (N = 0) then begin
      Sleep (Timeout);
      Result := WAIT_OBJECT_0;
    end else begin
      Result := WaitForHandles (PHandleArray (@H[0]), N, Timeout);
      if (Result = WAIT_TIMEOUT) then Result := WAIT_OBJECT_0 + Cardinal (Count);
    end;
    exit;
  end;
  QueueLock.Enter;
  try
    Q := FindQueue (GetCurrentThreadId);
    // the queue belongs to the calling thread, so its event stays valid
    if (Q <> nil) then begin
      H[N] := Q.Event.Handle;
      Inc (N);
    end;
  finally
    QueueLock.Leave;
  end;
  if (N = 0) then begin
    if (Timeout <> INFINITE) then Sleep (Timeout);
    Result := WAIT_TIMEOUT;
  end else begin
    Result := WaitForHandles (PHandleArray (@H[0]), N, Timeout);
  end;
end;


procedure   DispatchMessage (const Msg: TMsg);
begin
  // the LCL has no DispatchMessage; messages for its windows never get here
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

  RegisterClass (TApplicationEvents);
  RegisterClass (TPage);

  // Properties of the VCL in the form files that the LCL does not have
  RegisterPropertyToSkip (TCustomForm, 'TextHeight', 'VCL', '');
  RegisterPropertyToSkip (TCustomForm, 'OldCreateOrder', 'VCL', '');
  RegisterPropertyToSkip (TCustomForm, 'PrintScale', 'VCL', '');
  RegisterPropertyToSkip (TControl, 'DesignSize', 'VCL', '');
  RegisterPropertyToSkip (TControl, 'IsControl', 'VCL', '');
  RegisterPropertyToSkip (TControl, 'Ctl3D', 'VCL', '');
  RegisterPropertyToSkip (TControl, 'ParentCtl3D', 'VCL', '');
  RegisterPropertyToSkip (TControl, 'Locked', 'VCL', '');
  RegisterPropertyToSkip (TCustomListView, 'FullDrag', 'VCL', '');
  RegisterPropertyToSkip (TPage, 'Caption', 'VCL', '');

  QueueLock := SyncObjs.TCriticalSection.Create;
  Queues := TList.Create;
  MsgWindows := TList.Create;

end.
