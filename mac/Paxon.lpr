program Paxon;

{$mode delphi}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  Interfaces, Forms, SysUtils,
  ConnectCommandU,
  CommandU,
  BinSplitPartU,
  BoxListU,
  CheckInstanceU,
  ConfigU,
  ConnectionsListU,
  CrcU,
  ReceiveFilePostprocessorU,
  SendFileDlgU,
  SendFilePreprocessorU,
  SendFileQueueU,
  SendFilePartsSelectionDlgU,
  SendFileU,
  SendFileTemplatesDlgU,
  SendFileTemplatesU,
  OverwriteAppendFileFormU,
  DebOutU,
  GeneralSettingsU,
  DisplaySettingsU,
  FileSettingsU,
  ExtendedSettingsU,
  DeviceSettingsU,
  AddDeviceU,
  SoundSettingsU,
  MonitorSettingsU,
  RemoteCommandSettingsU,
  CallsignSettingsU,
  TextSettingsU,
  SettingsU,
  FileStreamUlfU,
  FormU,
  RadioChannelU,
  DeviceStatusU,
  DevicesU,
  HostmodeSerialDeviceSettingsU,
  HostmodeSerialDeviceU,
  HostmodeAxudpDeviceSettingsU,
  HostmodeAxudpDeviceU,
  Ax25TncU,
  HostmodeDeviceStatisticsU,
  HostmodeDeviceU,
  DeviceU,
  GlobalU,
  MainU,
  HintU,
  InfoU,
  InterfacesU,
  ChannelsU,
  ChannelU,
  SoundsConstsU,
  SoundsFormU,
  SoundsU,
  MD5U,
  MessageboxU,
  MyCallsU,
  MyCallU,
  FolderU,
  PGPClassU,
  PublisherU,
  QueueU,
  RegexU,
  RemoteCommandsFormU,
  RemoteCommandsU,
  SplashU,
  LanguagesU,
  SsidIteratorU,
  StationDatabaseDlgU,
  StationDatabaseEditDlgU,
  StationDatabaseEntryU,
  StationDatabasePasswordDlgU,
  StationDatabaseProgressU,
  StationDatabaseU,
  StatusU,
  SynchronizeU,
  TextsConstsU,
  TextsFormU,
  TextsU,
  UnhandledExceptionU,
  Connection7PlusReceiveU,
  ConnectionAbstractU,
  ConnectionAutobinReceiveU,
  ConnectionAutobinSendU,
  ConnectionDidaditReceiveBlockListU,
  ConnectionDidaditReceiveU,
  ConnectionDidaditSendU,
  ConnectionDidaditU,
  ConnectionGoTextReceiveU,
  ConnectionStandardU,
  ConnectionTextSendU,
  ConnectionU,
  PGPCheckU,
  ColorButtonUlfU,
  ComboBoxUlfU,
  ConsoleU,
  DragTextU,
  ListView4StateCheckU,
  MemoUlfU,
  MLCBRB,
  PageControlUlf,
  PanelUlfU,
  RicheditPaxonU,
  PaxFormCheck,
  PaxLinkTest;




{$R ../src/Resources-Global.res}


begin

  if (GetEnvironmentVariable ('PAXON_CHECKFORMS') <> '') then begin
    Forms.Application.Initialize;
    {$I checkforms.inc}
    Halt (0);
  end;

  // Initialize the main thread for COM/OLE (ShellExecute, structured storage of the
  // station database, drag & drop). Previously ComObj did this as a side effect via ComServ.

  try
    Forms.Application.Initialize;
        Forms.Application.ShowMainForm := false;
    Forms.Application.Title := 'Paxon';
  except
    on E: Exception do begin
      ShowUnhandledException (E, 'PROJECT', 'INIT');
      raise;
    end;
  end;

  try
    Forms.Application.CreateForm(TMainWindow, MainWindow);
  except
    on E: Exception do begin
      ShowUnhandledException (E, 'PROJECT', 'CREATEFORM');
      raise;
    end;
  end;

  InstallSnapshot;
  InstallLinkTest;

  try
    Forms.Application.Run;
  except
    on E: Exception do begin
      ShowUnhandledException (E, 'PROJECT', 'RUN');
      raise;
    end;
  end;

end.

