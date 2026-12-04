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


unit HostmodeSerialDeviceU;

{$mode delphi}{$H+}


interface


uses
  LCLIntf, LCLType, Types, PaxWin, Classes, SysUtils, LMessages, Messages, Forms, Controls, SyncObjs, PaxSync, DebOutU, HostmodeSerialDeviceSettingsU, GlobalU, InterfacesU, DeviceU, HostmodeDeviceU;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

type

  THostmodeSerialDeviceParameter = class (THostmodeDeviceParameter)
    // macOS: the device file of the port, e.g. /dev/cu.usbserial-1420
    CommPort: String;
    CommBaudrate: Integer;
  end;


  THostmodeSerialDevice = class (THostmodeDevice)
  private

    FComm: Integer;                 // file descriptor, -1 = closed
    // as the COMMTIMEOUTS of Windows, in ms
    FReadIntervalTimeout, FReadTimeoutMultiplier, FReadTimeoutConstant: Integer;
    FWriteTimeoutMultiplier, FWriteTimeoutConstant: Integer;

  protected

    function    ParameterClass: THostmodeDeviceParameterClass; override;

    function    CommOpen: Boolean; override;
    function    CommClose: Boolean; override;
    function    CommWrite (const Buffer; nNumberOfBytesToWrite: DWORD; var lpNumberOfBytesWritten: DWORD): Boolean; override;
    function    CommRead (var Buffer; nNumberOfBytesToRead: DWORD; var lpNumberOfBytesRead: DWORD): Boolean; override;
    procedure   CommPurge; override;

    function    CommOpened: Boolean; override;

    function    SetTimeouts (aResync: Boolean): Boolean; override;
    procedure   UpdateParamText; override;

  public

    class function Name: string; override;
    procedure   AfterConstruction; override;
    procedure   BeforeDestruction; override;
    procedure   Init; override;
    procedure   Save; override;
    procedure   CancelSettings; override;
    function    SettingsDialog (AOwner: TComponent): Integer; override;
    procedure   ApplySettings; override;

  end;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


implementation

uses
  Registry, BaseUnix, Unix, termio;

const
  invalid_handle_value = -1;


// The serial ports of the system: the call-out devices /dev/cu.*
procedure   ListSerialPorts (List: TStrings);
var
  SR: TSearchRec;
  SL: TStringList;
begin
  SL := TStringList.Create;
  try
    if (FindFirst ('/dev/cu.*', faAnyFile, SR) = 0) then begin
      try
        repeat
          SL.Add ('/dev/' + SR.Name);
        until (FindNext (SR) <> 0);
      finally
        FindClose (SR);
      end;
    end;
    SL.Sort;
    List.Assign (SL);
  finally
    SL.Free;
  end;
end;


// '/dev/cu.usbserial-1420' -> 'usbserial-1420'
function    PortDisplayName (const Port: String): String;
begin
  Result := Port;
  if (Copy (Result, 1, 8) = '/dev/cu.') then Delete (Result, 1, 8);
  if (Result = '') then Result := '-';
end;


// A number for the port that stays the same: part of the IDs of the radio channels
function    PortID (const Port: String): Integer;
var
  I: Integer;
  H: Cardinal;
begin
  H := 0;
  for I := 1 to Length (Port) do H := (H * 31 + Ord (Port[I])) and $FFFFFF;
  Result := 1000 + Integer (H mod 9000);
end;


function    TickMs: QWord;
begin
  Result := GetTickCount64;
end;


// Waits until the descriptor can be read (or written); false after Timeout ms
function    WaitFd (Fd: Integer; ForWrite: Boolean; Timeout: Integer): Boolean;
var
  FDS: TFDSet;
  TV: TTimeVal;
  R: Integer;
begin
  if (Timeout < 0) then Timeout := 0;
  repeat
    fpFD_ZERO (FDS);
    fpFD_SET (Fd, FDS);
    TV.tv_sec := Timeout div 1000;
    TV.tv_usec := (Timeout mod 1000) * 1000;
    if (ForWrite) then R := fpSelect (Fd + 1, nil, @FDS, nil, @TV) else R := fpSelect (Fd + 1, @FDS, nil, nil, @TV);
  until (R >= 0) or (fpGetErrNo <> ESysEINTR);
  Result := (R > 0);
end;

const
  Baudrates: array[0..6] of Integer = (4800, 9600, 19200, 38400, 57600, 115200, 230400);


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


class function THostmodeSerialDevice.Name: string;
begin
  Result := 'Hostmode';
end;


procedure   THostmodeSerialDevice.AfterConstruction;
begin
  inherited;
  with (FParam as THostmodeSerialDeviceParameter) do begin
    CommPort := '';
    CommBaudrate := 38400;
  end;
  FComm := invalid_handle_value;
  SetTimeouts (false);
end;


procedure   THostmodeSerialDevice.BeforeDestruction;
begin
  inherited;
end;


function    THostmodeSerialDevice.ParameterClass: THostmodeDeviceParameterClass;
begin
  result := THostmodeSerialDeviceParameter;
end;


function    THostmodeSerialDevice.CommOpen: Boolean;
const
  MethodName = 'CommOpen';

var
  T: Termios;
  S: string;
  Error: Boolean;
  Baudrate: Integer;
  Flags, Lines: Integer;

begin

  DebOut (self, MethodName, 'begin...');
  Error := false;

  // runs in the device thread: read the parameters under the lock (ApplySettings)
  LockParam;
  try
    S := (FParam as THostmodeSerialDeviceParameter).CommPort;
    Baudrate := (FParam as THostmodeSerialDeviceParameter).CommBaudrate;
  finally
    UnlockParam;
  end;

  FComm := invalid_handle_value;

  if (S = '') then begin
    Debout (self, MethodName, 'Kein Anschluss ausgewählt');
    Error := true;
  end;

  if (not Error) then begin
    // O_NONBLOCK: do not wait for the carrier line while opening
    FComm := fpOpen (S, O_RDWR or O_NOCTTY or O_NONBLOCK);
    if (FComm < 0) then begin
      Debout (self, MethodName, 'open fehlgeschlagen: ' + SysErrorMessage (fpGetErrNo));
      FComm := invalid_handle_value;
      Error := true;
    end;
  end;

  if (not Error) then begin
    if (IsATTY (FComm) <> 1) then begin
      Debout (self, MethodName, 'Keine Schnittstelle');
      Error := true;
    end;
  end;

  if (not Error) then begin
    // nobody else may open the port meanwhile
    fpIOCtl (FComm, TIOCEXCL, nil);
    Flags := fpFcntl (FComm, F_GETFL);
    if (Flags >= 0) then fpFcntl (FComm, F_SETFL, Flags and (not O_NONBLOCK));
    SetTimeouts (false);
  end;

  if (not Error) then begin
    FillChar (T, SizeOf (T), 0);
    if (TCGetAttr (FComm, T) <> 0) then begin
      Debout (self, MethodName, 'tcgetattr fehlgeschlagen');
      Error := true;
    end;
  end;

  if (not Error) then begin
    // 8 data bits, no parity, 1 stop bit, no flow control, no processing of the data
    CFMakeRaw (T);
    T.c_cflag := (T.c_cflag and (not (CSIZE or PARENB or CSTOPB or CRTSCTS))) or CS8 or CREAD or CLOCAL;
    T.c_iflag := T.c_iflag and (not (IXON or IXOFF or IXANY));
    // read returns at once with what is there; the timeouts are done in CommRead
    T.c_cc[VMIN] := 0;
    T.c_cc[VTIME] := 0;
    // on macOS the speed constants are the speeds themselves
    CFSetISpeed (T, Baudrate);
    CFSetOSpeed (T, Baudrate);
    if (TCSetAttr (FComm, TCSANOW, T) <> 0) then begin
      Debout (self, MethodName, 'tcsetattr fehlgeschlagen: ' + SysErrorMessage (fpGetErrNo));
      Error := true;
    end;
  end;

  if (not Error) then begin
    // DTR and RTS on, as the Windows version sets them
    Lines := TIOCM_DTR or TIOCM_RTS;
    fpIOCtl (FComm, TIOCMBIS, @Lines);
    TCFlush (FComm, TCIOFLUSH);
  end;

  if (Error) then begin
    if (FComm <> invalid_handle_value) then begin
      fpClose (FComm);
      FComm := invalid_handle_value;
    end;
    SetStatus (gs_error, SOpeningPort);
  end;

  Result := not Error;

  DebOut (self, MethodName, 'end.');

end;


function    THostmodeSerialDevice.CommClose: Boolean;
begin
  Result := false;
  if (not (FComm = invalid_handle_value)) then begin
    // no tcdrain: it waits without limit if the device does not take the data
    fpClose (FComm);
    FComm := invalid_handle_value;
    Result := true;
  end;
end;


function    THostmodeSerialDevice.CommRead (var Buffer; nNumberOfBytesToRead: DWORD; var lpNumberOfBytesRead: DWORD): Boolean;
// As ReadFile with COMMTIMEOUTS: returns when all bytes are there, when the total
// time (multiplier * bytes + constant) is over, or when no further byte followed
// within the interval time. A timeout is not an error.
var
  Fd, Wait: Integer;
  Deadline, Now: QWord;
  P: PByte;
  N: TSsize;
begin
  lpNumberOfBytesRead := 0;
  Fd := FComm;
  Result := (Fd <> invalid_handle_value);
  if (not Result) or (nNumberOfBytesToRead = 0) then exit;
  P := @Buffer;
  Deadline := TickMs + QWord (FReadTimeoutMultiplier) * nNumberOfBytesToRead + QWord (FReadTimeoutConstant);
  while (lpNumberOfBytesRead < nNumberOfBytesToRead) do begin
    Now := TickMs;
    if (Now >= Deadline) then break;
    Wait := Deadline - Now;
    if (lpNumberOfBytesRead > 0) and (FReadIntervalTimeout > 0) and (FReadIntervalTimeout < Wait) then begin
      Wait := FReadIntervalTimeout;
    end;
    if (not WaitFd (Fd, false, Wait)) then begin
      if (lpNumberOfBytesRead > 0) and (FReadIntervalTimeout > 0) then break;
      continue;
    end;
    N := fpRead (Fd, P[lpNumberOfBytesRead], nNumberOfBytesToRead - lpNumberOfBytesRead);
    if (N > 0) then begin
      Inc (lpNumberOfBytesRead, N);
    end else if (N = 0) or ((fpGetErrNo <> ESysEINTR) and (fpGetErrNo <> ESysEAGAIN)) then begin
      // the device is gone (USB adapter pulled)
      Result := false;
      SetLastError (fpGetErrNo);
      break;
    end;
  end;
end;


function    THostmodeSerialDevice.CommWrite (const Buffer; nNumberOfBytesToWrite: DWORD;
                                             var lpNumberOfBytesWritten: DWORD): Boolean;
var
  Fd: Integer;
  Deadline, Now: QWord;
  P: PByte;
  N: TSsize;
begin
  lpNumberOfBytesWritten := 0;
  Fd := FComm;
  Result := (Fd <> invalid_handle_value);
  if (not Result) or (nNumberOfBytesToWrite = 0) then exit;
  P := @Buffer;
  Deadline := TickMs + QWord (FWriteTimeoutMultiplier) * nNumberOfBytesToWrite + QWord (FWriteTimeoutConstant);
  while (lpNumberOfBytesWritten < nNumberOfBytesToWrite) do begin
    Now := TickMs;
    if (Now >= Deadline) then break;
    if (not WaitFd (Fd, true, Deadline - Now)) then continue;
    N := fpWrite (Fd, P[lpNumberOfBytesWritten], nNumberOfBytesToWrite - lpNumberOfBytesWritten);
    if (N > 0) then begin
      Inc (lpNumberOfBytesWritten, N);
    end else if (fpGetErrNo <> ESysEINTR) and (fpGetErrNo <> ESysEAGAIN) then begin
      Result := false;
      SetLastError (fpGetErrNo);
      break;
    end;
  end;
end;


function    THostmodeSerialDevice.SettingsDialog (AOwner: TComponent): Integer;
var
  P: THostmodeSerialDeviceParameter;
  N: Integer;

begin

  with THostmodeSerialDeviceSettingsForm.Create (AOwner) do begin

    try

      if (FNewParam = nil) then
        P := (FParam as THostmodeSerialDeviceParameter)
      else
        P := (FNewParam as THostmodeSerialDeviceParameter);

      with P do begin

        // The serial ports present now; the configured one stays in the list even
        // if its adapter is not plugged in at the moment.
        with PortComboBox do begin
          ListSerialPorts (Items);
          if (CommPort <> '') and (Items.IndexOf (CommPort) < 0) then Items.Add (CommPort);
          ItemIndex := Items.IndexOf (CommPort);
        end;

        // A baud rate from the registry that is not in the list is added, so that
        // the drop-down list can show it and OK keeps it.
        with BaudrateCombobox do begin
          Items.Clear;
          for N := 0 to High (Baudrates) do begin
            Items.Add (IntToStr(Baudrates[N]));
            if (CommBaudrate = Baudrates[N]) then ItemIndex := N;
          end;
          if (ItemIndex < 0) and (CommBaudrate > 0) then begin
            ItemIndex := Items.Add (IntToStr (CommBaudrate));
          end;
        end;

        InitMemo.Lines.Clear;
        InitMemo.Lines.Assign (TncInit);

        DeinitMemo.Lines.Clear;
        DeinitMemo.Lines.Assign (TncDeinit);

      end;

      Result := ShowModal;

      if (Result = mrOk) then begin

        if (FNewParam = nil) then FNewParam := ParameterClass.Create;

        // nothing selected: keep the previous value (P)
        with FNewParam as THostmodeSerialDeviceParameter do begin
          if (PortComboBox.ItemIndex >= 0) then begin
            CommPort := PortComboBox.Items[PortComboBox.ItemIndex];
          end else begin
            CommPort := P.CommPort;
          end;
          DeviceID := PortID (CommPort);
          if (BaudrateCombobox.ItemIndex >= 0) then begin
            CommBaudrate := StrToIntDef (BaudrateCombobox.Items[BaudrateCombobox.ItemIndex], 38400);
          end else begin
            CommBaudrate := P.CommBaudrate;
          end;
          TncInit.Assign (InitMemo.Lines);
          TncDeinit.Assign (DeinitMemo.Lines);
        end;

      end;

    finally

      Free;

    end;

    UpdateParamText;

  end;

end;


procedure   THostmodeSerialDevice.CancelSettings;
begin
  if (assigned (FNewParam)) then begin
    FNewParam.free;
    FNewParam := nil;
    UpdateParamText;
  end;
end;


procedure   THostmodeSerialDevice.ApplySettings;
const
  MethodName = 'ApplySettings';
var
  Reset: Boolean;
  TNCInitChanged: Boolean;

begin

  DebOut (self, MethodName, 'begin...');

  if (assigned (FNewParam)) then begin
    Reset := ((FParam as THostmodeSerialDeviceParameter).CommPort <> (FNewParam as THostmodeSerialDeviceParameter).CommPort) or
      ((FParam as THostmodeSerialDeviceParameter).CommBaudrate <> (FNewParam as THostmodeSerialDeviceParameter).CommBaudrate) or
      (Status <> gs_ready);

    TNCInitChanged := not (FParam.TncInit.Equals (FNewParam.TncInit));

    ReplaceParam (FNewParam);
    FNewParam := nil;

    if (TNCInitChanged) and (assigned (FThread)) then begin
      ThreadMessage (msg_initparameter, 0, 0);
    end;

  end else begin

    Reset := (Status <> gs_ready);

  end;

  if (Reset) then begin

    if (FComm <> invalid_handle_value) then begin
      DeInit;
    end;
    RegKey := '';
    Init;

  end;

  UpdateParamText;

  DebOut (self, MethodName, 'end.');

end;


procedure THostmodeSerialDevice.Init;
const
  MethodName = 'Init';
var
  Registry: TRegistry;
begin
  inherited;
  Debout (self, MethodName, 'begin...');
  if (FRegKey <> '') then begin
    Registry := TRegistry.Create (KEY_READ);
    try
      Registry.RootKey := HKEY_CURRENT_USER;
      if (Registry.OpenKey (FRegKey, false)) then begin
        try
          with (FParam as THostmodeSerialDeviceParameter) do begin
            CommPort := Registry.ReadString ('Port');
            DeviceID := PortID (CommPort);
          end;
        except
        end;
        try
          with (FParam as THostmodeSerialDeviceParameter) do begin
            CommBaudrate := Registry.ReadInteger ('Baudrate');
          end;
        except
        end;
        Registry.CloseKey;
      end;
    finally
      Registry.free;
    end;
  end;
  Debout (self, MethodName, 'end.');
end;


procedure   THostmodeSerialDevice.Save;
const
  MethodName = 'Save';
var
  Registry: TRegistry;
begin
  inherited;
  DebOut (self, MethodName, 'begin...');
  Registry := TRegistry.Create (KEY_READ or KEY_WRITE);
  try
    Registry.RootKey := HKEY_CURRENT_USER;
    if (Registry.OpenKey (FRegKey, true)) then begin
      Registry.WriteString ('Port', (FParam as THostmodeSerialDeviceParameter).CommPort);
      Registry.WriteInteger ('Baudrate', (FParam as THostmodeSerialDeviceParameter).CommBaudrate);
      Registry.CloseKey;
    end;
  finally
    Registry.free;
  end;
  DebOut (self, MethodName, 'end.');
end;


function    THostmodeSerialDevice.SetTimeouts (aResync: Boolean): Boolean;
// The values of the Windows version; CommRead and CommWrite apply them.
begin
  if (aResync) then begin
    FReadIntervalTimeout    :=   0;
    FReadTimeoutMultiplier  :=   5;
    FReadTimeoutConstant    :=  50;
    FWriteTimeoutMultiplier :=   5;
    FWriteTimeoutConstant   := 500;
  end else begin
    FReadIntervalTimeout    := 500;
    FReadTimeoutMultiplier  :=  50;
    FReadTimeoutConstant    := 500;
    FWriteTimeoutMultiplier :=  50;
    FWriteTimeoutConstant   := 500;
  end;
  Result := true;
end;


procedure   THostmodeSerialDevice.UpdateParamText;
begin
  if (FNewParam = nil) then begin
    if (Status <> gs_inactive) then begin
      ParameterText := Format ('%s, %d',
                               [PortDisplayName ((FParam as THostmodeSerialDeviceParameter).CommPort),
                                (FParam as THostmodeSerialDeviceParameter).CommBaudrate]);
    end else begin
      ParameterText := '-';
    end;
  end else begin
    ParameterText := Format ('%s, %d',
                             [PortDisplayName ((FNewParam as THostmodeSerialDeviceParameter).CommPort),
                              (FNewParam as THostmodeSerialDeviceParameter).CommBaudrate]);
  end;
end;


procedure   THostmodeSerialDevice.CommPurge;
begin
  if (FComm <> invalid_handle_value) then TCFlush (FComm, TCIOFLUSH);
end;


function    THostmodeSerialDevice.CommOpened: Boolean;
begin
  result := (FComm <> invalid_handle_value);
end;


initialization

  DebOut ('THostmodeSerialDevice.initialization: begin...');
  RegisterDevice (THostmodeSerialDevice);
  DebOut ('THostmodeSerialDevice.initialization: end.');

end.

