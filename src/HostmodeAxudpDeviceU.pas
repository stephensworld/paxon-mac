//
//  PAXON Packet Radio Terminal - macOS port
//
//  SPDX-License-Identifier: MIT
//  PAXON is licensed under the MIT License; see LICENSE.md in the project root.
//
//  AXUDP as a device: AX.25 frames in UDP datagrams to a station given by address
//  and port (a node, a digipeater, another program). The AX.25 protocol runs in
//  this program (Ax25TncU); to the hostmode logic it looks like a TNC.
//

unit HostmodeAxudpDeviceU;

{$mode delphi}{$H+}


interface


uses
  LCLIntf, LCLType, Types, PaxWin, Classes, SysUtils, LMessages, Messages, Forms, Controls, SyncObjs, PaxSync, DebOutU,
  HostmodeAxudpDeviceSettingsU, GlobalU, InterfacesU, DeviceU, HostmodeDeviceU, Ax25TncU;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

type

  THostmodeAxudpDeviceParameter = class (THostmodeDeviceParameter)
    Host: String;
    Port: Integer;             // where the other station listens
    LocalPort: Integer;        // where we listen
  end;


  THostmodeAxudpDevice = class (THostmodeDevice)
  private

    FTnc: TAx25Tnc;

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
    function    FixedDeviceName: String; override;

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
  Registry;

const
  DefaultPort = 10093;


// A number for the station that stays the same: part of the IDs of the radio channels
function    StationID (const Host: String; Port: Integer): Integer;
var
  I: Integer;
  H: Cardinal;
  S: String;
begin
  S := LowerCase (Host) + ':' + IntToStr (Port);
  H := 0;
  for I := 1 to Length (S) do H := (H * 31 + Ord (S[I])) and $FFFFFF;
  Result := 20000 + Integer (H mod 9000);
end;


function    ParamText (P: THostmodeAxudpDeviceParameter): String;
begin
  if (P.Host = '') then Result := '-' else Result := Format ('%s:%d', [P.Host, P.Port]);
end;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


class function THostmodeAxudpDevice.Name: string;
begin
  Result := 'AXUDP';
end;


function    THostmodeAxudpDevice.FixedDeviceName: String;
begin
  Result := 'AXUDP';
end;


procedure   THostmodeAxudpDevice.AfterConstruction;
begin
  inherited;
  with (FParam as THostmodeAxudpDeviceParameter) do begin
    Host := '';
    Port := DefaultPort;
    LocalPort := DefaultPort;
  end;
  FTnc := TAx25Tnc.Create;
end;


procedure   THostmodeAxudpDevice.BeforeDestruction;
begin
  inherited;
  FreeAndNil (FTnc);
end;


function    THostmodeAxudpDevice.ParameterClass: THostmodeDeviceParameterClass;
begin
  result := THostmodeAxudpDeviceParameter;
end;


function    THostmodeAxudpDevice.CommOpen: Boolean;
const
  MethodName = 'CommOpen';
var
  H: String;
  P, L: Integer;
begin
  DebOut (self, MethodName, 'begin...');
  // runs in the device thread: read the parameters under the lock (ApplySettings)
  LockParam;
  try
    H := (FParam as THostmodeAxudpDeviceParameter).Host;
    P := (FParam as THostmodeAxudpDeviceParameter).Port;
    L := (FParam as THostmodeAxudpDeviceParameter).LocalPort;
  finally
    UnlockParam;
  end;
  Result := FTnc.Open (H, P, L);
  if (not Result) then begin
    DebOut (self, MethodName, FTnc.LastError);
    SetStatus (gs_error, FTnc.LastError);
  end;
  DebOut (self, MethodName, 'end.');
end;


function    THostmodeAxudpDevice.CommClose: Boolean;
begin
  Result := FTnc.Opened;
  FTnc.Close;
end;


function    THostmodeAxudpDevice.CommRead (var Buffer; nNumberOfBytesToRead: DWORD; var lpNumberOfBytesRead: DWORD): Boolean;
begin
  lpNumberOfBytesRead := 0;
  Result := FTnc.Opened;
  if (not Result) or (nNumberOfBytesToRead = 0) then exit;
  lpNumberOfBytesRead := FTnc.HostRead (Buffer, nNumberOfBytesToRead);
  // nothing there: as a timeout of a port (the answers come at once, so only a resync gets here)
  if (lpNumberOfBytesRead = 0) then Sleep (5);
end;


function    THostmodeAxudpDevice.CommWrite (const Buffer; nNumberOfBytesToWrite: DWORD;
                                            var lpNumberOfBytesWritten: DWORD): Boolean;
begin
  lpNumberOfBytesWritten := 0;
  Result := FTnc.Opened;
  if (not Result) then exit;
  FTnc.HostWrite (Buffer, nNumberOfBytesToWrite);
  lpNumberOfBytesWritten := nNumberOfBytesToWrite;
end;


procedure   THostmodeAxudpDevice.CommPurge;
begin
  FTnc.Purge;
end;


function    THostmodeAxudpDevice.CommOpened: Boolean;
begin
  Result := (FTnc <> nil) and (FTnc.Opened);
end;


function    THostmodeAxudpDevice.SetTimeouts (aResync: Boolean): Boolean;
begin
  Result := true;
end;


function    THostmodeAxudpDevice.SettingsDialog (AOwner: TComponent): Integer;
var
  P: THostmodeAxudpDeviceParameter;
begin

  with THostmodeAxudpDeviceSettingsForm.Create (AOwner) do begin

    try

      if (FNewParam = nil) then
        P := (FParam as THostmodeAxudpDeviceParameter)
      else
        P := (FNewParam as THostmodeAxudpDeviceParameter);

      HostEdit.Text := P.Host;
      PortEdit.Text := IntToStr (P.Port);
      LocalPortEdit.Text := IntToStr (P.LocalPort);

      InitMemo.Lines.Clear;
      InitMemo.Lines.Assign (P.TncInit);

      DeinitMemo.Lines.Clear;
      DeinitMemo.Lines.Assign (P.TncDeinit);

      Result := ShowModal;

      if (Result = mrOk) then begin

        if (FNewParam = nil) then FNewParam := ParameterClass.Create;

        // what is not a port number keeps the previous value (P)
        with FNewParam as THostmodeAxudpDeviceParameter do begin
          Host := Trim (HostEdit.Text);
          Port := StrToIntDef (Trim (PortEdit.Text), P.Port);
          if (Port < 1) or (Port > 65535) then Port := P.Port;
          LocalPort := StrToIntDef (Trim (LocalPortEdit.Text), P.LocalPort);
          if (LocalPort < 1) or (LocalPort > 65535) then LocalPort := P.LocalPort;
          DeviceID := StationID (Host, Port);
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


procedure   THostmodeAxudpDevice.CancelSettings;
begin
  if (assigned (FNewParam)) then begin
    FNewParam.free;
    FNewParam := nil;
    UpdateParamText;
  end;
end;


procedure   THostmodeAxudpDevice.ApplySettings;
const
  MethodName = 'ApplySettings';
var
  Reset: Boolean;
  TNCInitChanged: Boolean;
  A, B: THostmodeAxudpDeviceParameter;

begin

  DebOut (self, MethodName, 'begin...');

  if (assigned (FNewParam)) then begin
    A := FParam as THostmodeAxudpDeviceParameter;
    B := FNewParam as THostmodeAxudpDeviceParameter;
    Reset := (A.Host <> B.Host) or (A.Port <> B.Port) or (A.LocalPort <> B.LocalPort) or (Status <> gs_ready);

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

    if (CommOpened) then begin
      DeInit;
    end;
    RegKey := '';
    Init;

  end;

  UpdateParamText;

  DebOut (self, MethodName, 'end.');

end;


procedure THostmodeAxudpDevice.Init;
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
        with (FParam as THostmodeAxudpDeviceParameter) do begin
          try
            Host := Registry.ReadString ('Host');
          except
          end;
          try
            Port := Registry.ReadInteger ('Port');
          except
          end;
          try
            LocalPort := Registry.ReadInteger ('LocalPort');
          except
          end;
          DeviceID := StationID (Host, Port);
        end;
        Registry.CloseKey;
      end;
    finally
      Registry.free;
    end;
  end;
  Debout (self, MethodName, 'end.');
end;


procedure   THostmodeAxudpDevice.Save;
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
      Registry.WriteString ('Host', (FParam as THostmodeAxudpDeviceParameter).Host);
      Registry.WriteInteger ('Port', (FParam as THostmodeAxudpDeviceParameter).Port);
      Registry.WriteInteger ('LocalPort', (FParam as THostmodeAxudpDeviceParameter).LocalPort);
      Registry.CloseKey;
    end;
  finally
    Registry.free;
  end;
  DebOut (self, MethodName, 'end.');
end;


procedure   THostmodeAxudpDevice.UpdateParamText;
begin
  if (FNewParam = nil) then begin
    if (Status <> gs_inactive) then begin
      ParameterText := ParamText (FParam as THostmodeAxudpDeviceParameter);
    end else begin
      ParameterText := '-';
    end;
  end else begin
    ParameterText := ParamText (FNewParam as THostmodeAxudpDeviceParameter);
  end;
end;


initialization

  DebOut ('THostmodeAxudpDevice.initialization: begin...');
  RegisterDevice (THostmodeAxudpDevice);
  DebOut ('THostmodeAxudpDevice.initialization: end.');

end.
