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


unit ConfigU;

{$mode delphi}{$H+}


interface


uses
  Classes, LCLIntf, LCLType, Types, PaxWin, SysUtils, LMessages, Messages, SyncObjs, PaxSync, Registry, Forms, Graphics, InterfacesU, GlobalU;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


const
  MonitorStatus = 2;
  MonitorInformation = 4;
  MonitorInformationContent = 8;
  MonitorUnproto = 16;
  MonitorLocal = 64;
  MonitorInformationBinary = 128;
  MonitorPort = 256;

  MonitorEnabled = MonitorStatus or MonitorInformation or MonitorUnproto;

type
  TColorType = (ct_output_background,
                ct_output_connstat,
                ct_output_received,
                ct_output_sent,
                ct_output_local,
                ct_input_background,
                ct_input_new,
                ct_input_sent,
                ct_monitor_background,
                ct_monitor_header_received,
                ct_monitor_header_sent,
                ct_monitor_data,
                ct_monitor_local);

const
  DefaultColors: array [TColorType] of TColor = ($FFFFFF,
                                                 $000000,
                                                 $7F0000,
                                                 $00009F,
                                                 $7F6C00,
                                                 $FFFFFF,
                                                 $000000,
                                                 $0000C0,
                                                 $FFFFFF,
                                                 $7F0000,
                                                 $00009F,
                                                 $007F00,
                                                 $606060);

type

  TConfig = class
  private

    FMonitor: Cardinal;
    FFontSize: string;

    Registry: TRegistry;

    FCriticalSection: TCriticalSection;

    function    ValueExists  (Root: DWord; const Key: string; const ValueName: string): boolean;

    function    ReadString   (Root: DWord; const Key: string; const ValueName: string): string;
    procedure   WriteString  (Root: DWord; const Key: string; const ValueName: String; const Value: string);

    function    ReadBoolean  (Root: DWord; const Key: string; const ValueName: string; DefaultValue: Boolean = false): Boolean;
    procedure   WriteBoolean (Root: DWord; const Key: string; const ValueName: string; Value: Boolean);

    function    ReadInteger  (Root: DWord; const Key: string; const ValueName: string; DefaultValue: Integer): Integer; overload;
    function    ReadInteger  (Root: DWord; const Key: string; const ValueName: string): Integer; overload;
    procedure   WriteInteger (Root: DWord; const Key: string; const ValueName: string; Value: Integer);

    function    GetSplashScreen: Boolean;
    procedure   SetSplashScreen (Value: Boolean);

    function    GetMonitor: Cardinal;
    procedure   SetMonitor (Value: Cardinal);

    function    GetPGPCollectPublicKeys: Boolean;
    procedure   SetPGPCollectPublicKeys (const Value: Boolean);

    procedure   SetPGPDetailedOutput (const Value: Boolean);
    function    GetPGPDetailedOutput: Boolean;

    function    GetPGPComment: string;
    procedure   SetPGPComment (const Value: string);

    function    GetSendSID: Boolean;
    procedure   SetSendSID (const Value: Boolean);

    function    GetHideSentSID: Boolean;
    procedure   SetHideSentSID (const Value: Boolean);

    function    GetHideReceivedSID: Boolean;
    procedure   SetHideReceivedSID (const Value: Boolean);

    function    GetFontSize: string;
    procedure   SetFontSize (const Value: string);

    function    GetHighColor: Boolean;
    procedure   SetHighColor (const Value: Boolean);

    procedure   SetTimestamp (const Value: Boolean);
    function    GetTimestamp: Boolean;

    procedure   SetChannels (const Value: Integer);
    function    GetChannels: Integer;

    function    GetIncomingConnect: TIncomingConnect;
    procedure   SetIncomingConnect (const Value: TIncomingConnect);

    function    GetColor (ColorType: TColorType): TColor;
    procedure   SetColor (ColorType: TColorType; const Value: TColor);

    function    GetInputHeight: Integer;
    procedure   SetInputHeight (const Value: Integer);

    function    GetMonitorHeight: Integer;
    procedure   SetMonitorHeight (const Value: Integer);


    function    GetToolbarText: Integer;
    procedure   SetToolbarText (const Value: Integer);

    function    GetLocalEcho: Boolean;
    procedure   SetLocalEcho (const Value: Boolean);

    function    GetDirty: Boolean;
    procedure   SetDirty (const Value: Boolean);

    function    GetForceDatabaseCheck: Boolean;
    procedure   SetForceDatabaseCheck (const Value: Boolean);

    function    GetUIDestination: string;
    procedure   SetUIDestination (const Value: string);

    function    GetUIPort: string;
    procedure   SetUIPort (const Value: string);

    function    GetUIMycall: string;
    procedure   SetUIMycall (const Value: string);

    function    GetConsoleRows: Integer;
    procedure   SetConsoleRows (const Value: Integer);

  public

    procedure   AfterConstruction; override;
    procedure   BeforeDestruction; override;

    property    SplashScreen: Boolean read GetSplashScreen write SetSplashScreen;
    property    Monitor: Cardinal read GetMonitor write SetMonitor;
    property    PGPCollectPublicKeys: Boolean read GetPGPCollectPublicKeys write SetPGPCollectPublicKeys;
    property    PGPDetailedOutput: Boolean read GetPGPDetailedOutput write SetPGPDetailedOutput;
    property    PGPComment: string read GetPGPComment write SetPGPComment;
    property    SendSID: Boolean read GetSendSID write SetSendSID;
    property    HideSentSID: Boolean read GetHideSentSID write SetHideSentSID;
    property    HideReceivedSID: Boolean read GetHideReceivedSID write SetHideReceivedSID;
    property    FontSize: string read GetFontSize write SetFontSize;
    property    HighColor: Boolean read GetHighColor write SetHighColor;
    property    Timestamp: Boolean read GetTimestamp write SetTimestamp;
    property    IncomingConnect: TIncomingConnect read GetIncomingConnect write SetIncomingConnect;
    property    Channels: Integer read GetChannels write SetChannels;
    property    Color [ColorType: TColorType]: TColor read GetColor write SetColor;
    property    MonitorHeight: Integer read GetMonitorHeight write SetMonitorHeight;
    property    InputHeight: Integer read GetInputHeight write SetInputHeight;
    property    ToolbarText: Integer read GetToolbarText write SetToolbarText;
    property    LocalEcho: Boolean read GetLocalEcho write SetLocalEcho;
    property    Dirty: Boolean read GetDirty write SetDirty;
    property    ForceDatabaseCheck: Boolean read GetForceDatabaseCheck write SetForceDatabaseCheck;
    property    UIDestination: String read GetUIDestination write SetUIDestination;
    property    UIPort: String read GetUIPort write SetUIPort;
    property    UIMyCall: String read GetUIMyCall write SetUIMyCall;
    property    ConsoleRows: Integer read GetConsoleRows write SetConsoleRows;

  end;


var
  Config: TConfig;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


implementation


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


uses
  DebOutU;


const
  HKCU = HKEY_CURRENT_USER;
  HKLM = HKEY_LOCAL_MACHINE;
  RootKey = 'Software\Ulf Haueisen\' + ApplicationName;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
// Import old settings from HKEY_LOCAL_MACHINE
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


// The import of settings of older Windows versions (HKEY_LOCAL_MACHINE, VirtualStore,
// German registry names) does not apply to macOS: there are no older installations.

////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


procedure   TConfig.AfterConstruction;
var
  S: string;
  M: Cardinal;
begin

  inherited;

  FCriticalSection := TCriticalSection.Create;
  Registry := TRegistry.create (KEY_READ or KEY_WRITE);


  M := MonitorStatus or MonitorInformation or MonitorInformationContent or MonitorUnproto or MonitorLocal or MonitorPort;
  S := ReadString (HKCU, '', 'Monitor');
  FMonitor := StrToIntDef (S, M);
  if (FMonitor = 1) then FMonitor := M;

  FFontSize := '';

end;


procedure   TConfig.BeforeDestruction;
begin
  WriteString (HKCU, '', 'Monitor', IntToStr (FMonitor));
  Registry.free;
  FCriticalSection.Free;
  inherited;
end;


// Alle Registry-Zugriffe laufen über diese Grundfunktionen und teilen sich ein
// TRegistry-Objekt (RootKey, CurrentKey). Sie sperren deshalb selbst: Lesen
// Verbindungs- und Hauptthread gleichzeitig, schloss sonst der eine den
// Schlüssel des anderen, und es kam der Standardwert statt der Einstellung
// zurück. Die Sperre ist wiedereintrittsfähig (Getter, die schon sperren).

function    TConfig.ValueExists (Root: DWord; const Key: string; const ValueName: string): boolean;
begin
  FCriticalSection.Enter;
  try
    Registry.RootKey := Root;
    Registry.OpenKey (RootRegKey + Key, true);
    result := Registry.ValueExists (ValueName);
    Registry.CloseKey;
  finally
    FCriticalSection.Leave;
  end;
end;


function    TConfig.ReadString (Root: DWord; const Key: string; const ValueName: string): string;
begin
  result := '';
  FCriticalSection.Enter;
  try
    Registry.RootKey := Root;
    if (Registry.OpenKey (RootRegKey + Key, true)) then begin
      try
        result := Registry.ReadString (ValueName);
      except
      end;
      Registry.CloseKey;
    end;
  finally
    FCriticalSection.Leave;
  end;
end;


procedure   TConfig.WriteString (Root: DWord; const Key: string; const ValueName: string; const Value: string);
begin
  FCriticalSection.Enter;
  try
    Registry.RootKey := Root;
    if (Registry.OpenKey (RootRegKey + Key, true)) then begin
      try
        Registry.WriteString (ValueName, Value);
      except
      end;
      Registry.CloseKey;
    end;
  finally
    FCriticalSection.Leave;
  end;
end;


function    TConfig.ReadBoolean (Root: DWord; const Key: string; const ValueName: string; DefaultValue: Boolean = false): Boolean;
var
  S: string;
begin
  S := ReadString (Root, Key, ValueName);
  if (S = '') then begin
    Result := DefaultValue;
  end else begin
    Result := (S = '1');
  end;
end;


procedure   TConfig.WriteBoolean (Root: DWord; const Key: string; const ValueName: string; Value: Boolean);
var
  S: string;
begin
  if (Value) then S := '1' else S := '0';
  WriteString (Root, Key, ValueName, S);
end;


function    TConfig.ReadInteger (Root: DWord; const Key: String; const ValueName: string; DefaultValue: Integer): Integer;
begin
  try
    result := ReadInteger (Root, Key, ValueName);
  except
    result := DefaultValue;
  end;
end;


function    TConfig.ReadInteger (Root: DWord; const Key: String; const ValueName: string): Integer;
begin
  result := 0;
  FCriticalSection.Enter;
  try
    Registry.RootKey := Root;
    if (Registry.OpenKey (RootRegKey + Key, true)) then begin
      try
        result := Registry.ReadInteger (ValueName);
      finally
        Registry.CloseKey;
      end;
    end else begin
      raise ERegistryException.Create ('Can not open key');
    end;
  finally
    FCriticalSection.Leave;
  end;
end;


procedure   TConfig.WriteInteger (Root: DWord; const Key: String; const ValueName: string; Value: Integer);
begin
  FCriticalSection.Enter;
  try
    Registry.RootKey := Root;
    if (Registry.OpenKey (RootRegKey + Key, true)) then begin
      try
        Registry.WriteInteger (ValueName, Value);
      finally
        Registry.CloseKey;
      end;
    end else begin
      raise ERegistryException.Create ('Can not open key');
    end;
  finally
    FCriticalSection.Leave;
  end;
end;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////#


function    TConfig.GetSplashScreen: Boolean;
begin
  FCriticalSection.Enter;
  try
    result := ReadBoolean (HKCU, '', 'SplashScreen', true);
  finally
    FCriticalSection.Leave;
  end;
end;


procedure   TConfig.SetSplashScreen (Value: Boolean);
begin
  FCriticalSection.Enter;
  try
    WriteBoolean (HKCU, '', 'SplashScreen', Value);
  finally
    FCriticalSection.Leave;
  end;
end;


function    TConfig.GetMonitor: Cardinal;
begin
  FCriticalSection.Enter;
  try
    Result := FMonitor;
  finally
    FCriticalSection.Leave;
  end;
end;


procedure   TConfig.SetMonitor (Value: Cardinal);
begin
  FCriticalSection.Enter;
  try
    if (Value <> FMonitor) then begin
      FMonitor := Value;
    end;
  finally
    FCriticalSection.Leave;
  end;
end;


function    TConfig.GetPGPCollectPublicKeys: Boolean;
begin
  FCriticalSection.Enter;
  try
    result := ReadBoolean (HKCU, '\PGP', 'CollectPublicKeys', true);
  finally
    FCriticalSection.Leave;
  end;
end;


procedure   TConfig.SetPGPCollectPublicKeys (const Value: Boolean);
begin
  FCriticalSection.Enter;
  try
    WriteBoolean (HKCU, '\PGP', 'CollectPublicKeys', Value);
  finally
    FCriticalSection.Leave;
  end;
end;


function    TConfig.GetPGPDetailedOutput: Boolean;
begin
  FCriticalSection.Enter;
  try
    result := ReadBoolean (HKCU, '\PGP', 'DetailedOutput', false);
  finally
    FCriticalSection.Leave;
  end;
end;


procedure   TConfig.SetPGPDetailedOutput (const Value: Boolean);
begin
  FCriticalSection.Enter;
  try
    WriteBoolean (HKCU, '\PGP', 'DetailedOutput', Value);
  finally
    FCriticalSection.Leave;
  end;
end;


function    TConfig.GetPGPComment: string;
begin
  FCriticalSection.Enter;
  try
    result := ReadString (HKCU, '\PGP', 'Comment');
  finally
    FCriticalSection.Leave;
  end;
end;


procedure   TConfig.SetPGPComment (const Value: string);
begin
  FCriticalSection.Enter;
  try
    WriteString (HKCU, '\PGP', 'Comment', Value);
  finally
    FCriticalSection.Leave;
  end;
end;


function    TConfig.GetSendSID: Boolean;
begin
  FCriticalSection.Enter;
  try
    result := ReadBoolean (HKCU, '\SID', 'SendSID', true);
  finally
    FCriticalSection.Leave;
  end;
end;


procedure   TConfig.SetSendSID (const Value: Boolean);
begin
  FCriticalSection.Enter;
  try
    WriteBoolean (HKCU, '\SID', 'SendSID', Value);
  finally
    FCriticalSection.Leave;
  end;
end;


function    TConfig.GetHideSentSID: Boolean;
begin
  FCriticalSection.Enter;
  try
    result := ReadBoolean (HKCU, '\SID', 'HideSentSID', true);
  finally
    FCriticalSection.Leave;
  end;
end;


procedure   TConfig.SetHideSentSID (const Value: Boolean);
begin
  FCriticalSection.Enter;
  try
    WriteBoolean (HKCU, '\SID', 'HideSentSID', Value);
  finally
    FCriticalSection.Leave;
  end;
end;


function    TConfig.GetHideReceivedSID: Boolean;
begin
  FCriticalSection.Enter;
  try
    result := ReadBoolean (HKCU, '\SID', 'HideReceivedSID', true);
  finally
    FCriticalSection.Leave;
  end;
end;


procedure   TConfig.SetHideReceivedSID (const Value: Boolean);
begin
  FCriticalSection.Enter;
  try
    WriteBoolean (HKCU, '\SID', 'HideReceivedSID', Value);
  finally
    FCriticalSection.Leave;
  end;
end;


function    TConfig.GetFontSize: string;
const
  Fonts: array[1..6] of string = ('07x09', '08x09', '08x12', '08x13', '08x15', '10x18');
var
  N: Integer;
  B: Boolean;
begin
  FCriticalSection.Enter;
  try
    if (FFontSize = '') then begin
      FFontSize := ReadString (HKCU, '', 'Font');
      for N := Low(Fonts) to High (Fonts) do begin
        B := false;
        if (FFontSize = Fonts[N]) then begin
          B := true;
          break;
        end;
      end;
      if (not B) then begin
        FFontSize := '08x12';
      end;
    end;
    result := FFontSize;
  finally
    FCriticalSection.Leave;
  end;
end;


procedure   TConfig.SetFontSize (const Value: string);
begin
  FCriticalSection.Enter;
  try
    FFontSize := Value;
    WriteString (HKCU, '', 'Font', FFontSize);
  finally
    FCriticalSection.Leave;
  end;
end;


function    TConfig.GetHighColor: Boolean;
begin
  result := ReadBoolean (HKCU, '', 'HighColor', GlobalU.HighColor);
end;


procedure   TConfig.SetHighColor (const Value: Boolean);
begin
  WriteBoolean (HKCU, '', 'HighColor', Value);
end;


function    TConfig.GetTimestamp: Boolean;
begin
  result := ReadBoolean (HKCU, '', 'Timestamp', false);
end;


procedure   TConfig.SetTimestamp (const Value: Boolean);
begin
  WriteBoolean (HKCU, '', 'Timestamp', Value);
end;


function    TConfig.GetIncomingConnect: TIncomingConnect;
var
  S: string;
begin
  FCriticalSection.Enter;
  try
    S := ReadString (HKCU, '', 'IncomingConnects');
  finally
    FCriticalSection.Leave;
  end;
  if (S = '2') then begin
    result := ic_ignore;
  end else if (S = '3') then begin
    result := ic_busy;
  end else begin
    result := ic_accept;
  end;
end;


procedure   TConfig.SetIncomingConnect (const Value: TIncomingConnect);
var
  S: string;
begin
  case Value of
    ic_accept: S := '1';
    ic_ignore: S := '2';
    ic_busy:   S := '3';
    else       S := '';
  end;
  FCriticalSection.Enter;
  try
    WriteString (HKCU, '', 'IncomingConnects', S);
  finally
    FCriticalSection.Leave;
  end;
end;


function    TConfig.GetChannels: Integer;
begin
  result := ReadInteger (HKCU, '', 'Channels', 8);
end;


procedure   TConfig.SetChannels (const Value: Integer);
begin
  WriteInteger (HKCU, '', 'Channels', Value);
end;


function    TConfig.GetColor (ColorType: TColorType): TColor;
var
  ValueName: String;
begin
  ValueName := Format ('%2.2d', [Ord (ColorType)]);
  if (ValueExists (HKCU, '\Colors', ValueName)) then begin
    result := TColor (ReadInteger (HKCU, '\Colors', ValueName, DefaultColors [ColorType]));
  end else begin
    result := DefaultColors [ColorType];
  end;
end;


procedure   TConfig.SetColor (ColorType: TColorType; const Value: TColor);
var
  ValueName: String;
begin
  ValueName := Format ('%2.2d', [Ord (ColorType)]);
  WriteInteger (HKCU, '\Colors', ValueName, Integer(Value));
end;


function    TConfig.GetInputHeight: Integer;
begin
  result := ReadInteger (HKCU, '\Windows\Main', 'InputHeight', 64);
end;


procedure   TConfig.SetInputHeight (const Value: Integer);
begin
  WriteInteger (HKCU, '\Windows\Main', 'InputHeight', Value);
end;


function    TConfig.GetMonitorHeight: Integer;
begin
  result := ReadInteger (HKCU, '\Windows\Main', 'MonitorHeight', 64);
end;


procedure   TConfig.SetMonitorHeight (const Value: Integer);
begin
  WriteInteger (HKCU, '\Windows\Main', 'MonitorHeight', Value);
end;


function    TConfig.GetToolbarText: Integer;
begin
  result := ReadInteger (HKCU, '\Toolbar', 'Text', 1);
end;


procedure   TConfig.SetToolbarText(const Value: Integer);
begin
  WriteInteger (HKCU, '\Toolbar', 'Text', Value);
end;


function    TConfig.GetLocalEcho: Boolean;
begin
  result := ReadBoolean (HKCU, '', 'LocalEcho', true);
end;


procedure   TConfig.SetLocalEcho (const Value: Boolean);
begin
  WriteBoolean (HKCU, '', 'LocalEcho', Value);
end;


function    TConfig.GetDirty: Boolean;
begin
  result := ReadBoolean (HKCU, '', 'Dirty', false);
end;


procedure   TConfig.SetDirty (const Value: Boolean);
begin
  WriteBoolean (HKCU, '', 'Dirty', Value);
end;


function    TConfig.GetForceDatabaseCheck: Boolean;
begin
  result := ReadBoolean (HKCU, '', 'ForceDatabaseCheck', false);
end;


procedure   TConfig.SetForceDatabaseCheck (const Value: Boolean);
begin
  WriteBoolean (HKCU, '', 'ForceDatabaseCheck', Value);
end;


function    TConfig.GetUIDestination: string;
begin
  FCriticalSection.Enter;
  try
    result := ReadString (HKCU, '\UI', 'Destination');
  finally
    FCriticalSection.Leave;
  end;
end;


procedure   TConfig.SetUIDestination (const Value: string);
begin
  FCriticalSection.Enter;
  try
    WriteString (HKCU, '\UI', 'Destination', Value);
  finally
    FCriticalSection.Leave;
  end;
end;


function    TConfig.GetUIPort: string;
begin
  FCriticalSection.Enter;
  try
    result := ReadString (HKCU, '\UI', 'Port');
  finally
    FCriticalSection.Leave;
  end;
end;


procedure   TConfig.SetUIPort (const Value: string);
begin
  FCriticalSection.Enter;
  try
    WriteString (HKCU, '\UI', 'Port', Value);
  finally
    FCriticalSection.Leave;
  end;
end;


function    TConfig.GetUIMycall: string;
begin
  FCriticalSection.Enter;
  try
    result := ReadString (HKCU, '\UI', 'MyCall');
  finally
    FCriticalSection.Leave;
  end;
end;


procedure   TConfig.SetUIMycall (const Value: string);
begin
  FCriticalSection.Enter;
  try
    WriteString (HKCU, '\UI', 'MyCall', Value);
  finally
    FCriticalSection.Leave;
  end;
end;


function TConfig.GetConsoleRows: Integer;
begin
  result := ReadInteger (HKCU, '', 'ConsoleRows', 1250);
end;


procedure TConfig.SetConsoleRows (const Value: Integer);
begin
  WriteInteger (HKCU, '', 'ConsoleRows', Value);
end;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


end.

