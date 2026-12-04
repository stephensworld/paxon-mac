//
//  PAXON Packet Radio Terminal - macOS port
//
//  SPDX-License-Identifier: MIT
//
//  Development aid: loads the form resource of each form class and reports what
//  the LCL cannot read (properties of the VCL it does not have). Run with the
//  environment variable PAXON_CHECKFORMS set.
//

unit PaxFormCheck;

{$mode delphi}{$H+}
{$modeswitch objectivec1}

interface

uses
  Classes, SysUtils, Forms, LResources;

procedure   CheckForm (C: TComponentClass);

// Development aid: with the environment variable PAXON_SNAPSHOT=<path> the visible
// forms are saved as <path><n>.png every few seconds.
procedure   InstallSnapshot;


implementation

uses
  ExtCtrls, Graphics, Controls, Menus, LCLProc, LCLIntf, CocoaAll, PaxWin, PaxCtrls, PaxSound, InterfacesU, ChannelsU, DevicesU, DeviceU;

type
  TSnapshot = class
    Timer: TTimer;
    Path: String;
    Ticks: Integer;
    procedure   Tick (Sender: TObject);
    procedure   RunAction (Data: PtrInt);
  end;

var
  Snapshot: TSnapshot = nil;


procedure   TSnapshot.RunAction (Data: PtrInt);
// PAXON_ACTION=<name of an action of the main form>: executed once, to look at its dialog
var
  C: TComponent;
begin
  // PAXON_ACTION=DeviceDialog: the properties of the first device
  if (GetEnvironmentVariable ('PAXON_ACTION') = 'DeviceDialog') then begin
    if (assigned (DeviceList)) and (DeviceList.Quantity > 0) then DeviceList.DeviceItem[0].SettingsDialog (Application.MainForm);
    exit;
  end;
  C := Application.MainForm.FindComponent (GetEnvironmentVariable ('PAXON_ACTION'));
  if (C is TBasicAction) then TBasicAction (C).Execute else WriteLn (StdErr, 'ACTION not found');
end;


// PAXON_TAB=<n>: shows page n of the first page control of every other form
procedure   SelectTab (W: TWinControl; N: Integer);
var
  I: Integer;
begin
  for I := 0 to W.ControlCount - 1 do begin
    if (W.Controls[I] is TPageControl) then begin
      with TPageControl (W.Controls[I]) do if (N < PageCount) then SelectPage (Pages[N]);
      exit;
    end;
    if (W.Controls[I] is TWinControl) then SelectTab (TWinControl (W.Controls[I]), N);
  end;
end;


// PAXON_SOUNDTEST=<sound file>: plays it and a tone as the program does, from a thread
type
  TSoundTest = class (TThread)
    procedure   Execute; override;
  end;

var
  SoundResult: String = '';

procedure   TSoundTest.Execute;
var
  T: QWord;
  B: Boolean;
  R: String;
begin
  try
  T := GetTickCount64;
  B := PlaySound (PChar (GetEnvironmentVariable ('PAXON_SOUNDTEST')), 0, SND_SYNC or SND_FILENAME or SND_NODEFAULT);
  R := 'file: ' + BoolToStr (B, true) + ' ' + IntToStr (GetTickCount64 - T) + ' ms';
  T := GetTickCount64;
  Tone (523, 80);
  Tone (698, 80);
  SoundResult := R + ', tones: ' + IntToStr (GetTickCount64 - T) + ' ms';
  except
    on E: Exception do SoundResult := 'EXCEPTION ' + E.ClassName + ': ' + E.Message;
  end;
end;


// PAXON_PRINTPDF=<file>: writes some text to the current channel and prints it into
// a PDF file instead of to a printer
procedure   PrintTest;
var
  K: IChannel;
  C: TComponent;
  I: Integer;
  D: NSMutableDictionary;
begin
  D := NSPrintInfo.sharedPrintInfo.dictionary;
  D.setObject_forKey (NSPrintSaveJob, NSPrintJobDisposition);
  D.setObject_forKey (NSURL.fileURLWithPath (NSString.stringWithUTF8String (PChar (GetEnvironmentVariable ('PAXON_PRINTPDF')))),
                      NSPrintJobSavingURL);
  K := ChannelList.CurrentChannel;
  K.WriteOutput (15, '*** Drucktest: Verbunden mit DB0XYZ' + #13);
  for I := 1 to 3 do begin
    K.WriteOutput (10, ToAir (Format ('Empfangene Zeile %d: Grüße aus Köln, Maße in µm, äöüßÄÖÜ', [I])) + #13);
    K.WriteOutput (1, Format ('Gesendete Zeile %d', [I]) + #13);
  end;
  C := Application.MainForm.FindComponent ('ActionPrint');
  (C as TBasicAction).Execute;
  WriteLn (StdErr, 'PRINT done');
  Flush (StdErr);
end;


// PAXON_MENU=1: lists the native menu of the main form
procedure   DumpMenu (M: TMenuItem; const Indent: String);
var
  I: Integer;
begin
  for I := 0 to M.Count - 1 do begin
    WriteLn (StdErr, 'MENU ', Indent, M.Items[I].Caption, ' [', ShortCutToText (M.Items[I].ShortCut), ']',
             BoolToStr (M.Items[I].Enabled, '', ' (aus)'), BoolToStr (M.Items[I].Visible, '', ' (unsichtbar)'));
    DumpMenu (M.Items[I], Indent + '    ');
  end;
end;


procedure   TSnapshot.Tick (Sender: TObject);
var
  I: Integer;
  Bmp: TBitmap;
  Png: TPortableNetworkGraphic;
  F: TCustomForm;
begin
  Inc (Ticks);
  if (Ticks = 1) and (GetEnvironmentVariable ('PAXON_ACTION') <> '') then Application.QueueAsyncCall (RunAction, 0);
  if (SoundResult <> '') then begin
    WriteLn (StdErr, 'SOUND ', SoundResult);
    Flush (StdErr);
    SoundResult := '';
  end;
  if (Ticks = 2) and (GetEnvironmentVariable ('PAXON_SOUNDTEST') <> '') then begin
    with TSoundTest.Create (true) do begin
      FreeOnTerminate := true;
      Start;
    end;
  end;
  if (Ticks = 2) and (GetEnvironmentVariable ('PAXON_PRINTPDF') <> '') then begin
    try
      PrintTest;
    except
      on E: Exception do begin
        WriteLn (StdErr, 'EXCEPTION PRINT ', E.ClassName, ': ', E.Message);
        Flush (StdErr);
      end;
    end;
  end;
  if (Ticks = 2) and (GetEnvironmentVariable ('PAXON_MENU') <> '') then begin
    if (Application.MainForm.Menu = nil) then WriteLn (StdErr, 'MENU none') else DumpMenu (Application.MainForm.Menu.Items, '');
    Flush (StdErr);
  end;
  if (Ticks = 3) and (GetEnvironmentVariable ('PAXON_TAB') <> '') then begin
    for I := 0 to Screen.FormCount - 1 do begin
      F := Screen.Forms[I];
      if (F.Visible) and (F <> Application.MainForm) then begin
        try
          SelectTab (F, StrToIntDef (GetEnvironmentVariable ('PAXON_TAB'), 0));
        except
          on E: Exception do WriteLn (StdErr, 'EXCEPTION TAB ', E.ClassName, ': ', E.Message);
        end;
      end;
    end;
  end;
  for I := 0 to Screen.FormCount - 1 do begin
    F := Screen.Forms[I];
    if (not F.Visible) then continue;
    try
      Bmp := F.GetFormImage;
      try
        Png := TPortableNetworkGraphic.Create;
        try
          Png.Assign (Bmp);
          Png.SaveToFile (Path + F.Name + GetEnvironmentVariable ('PAXON_TAB') + '.png');
        finally
          Png.Free;
        end;
      finally
        Bmp.Free;
      end;
    except
      on E: Exception do WriteLn (StdErr, 'SNAPSHOT ', F.Name, ': ', E.Message);
    end;
  end;
end;


procedure   InstallSnapshot;
begin
  if (GetEnvironmentVariable ('PAXON_SNAPSHOT') = '') or (Snapshot <> nil) then exit;
  Snapshot := TSnapshot.Create;
  Snapshot.Path := GetEnvironmentVariable ('PAXON_SNAPSHOT');
  Snapshot.Timer := TTimer.Create (nil);
  Snapshot.Timer.Interval := 2000;
  Snapshot.Timer.OnTimer := Snapshot.Tick;
  Snapshot.Timer.Enabled := true;
end;


type
  TChecker = class
    FormName: String;
    procedure   PropertyNotFound (Reader: TReader; Instance: TPersistent; var PropName: String; IsPath: Boolean;
                                  var Handled, Skip: Boolean);
    procedure   Error (Reader: TReader; const Message: String; var Handled: Boolean);
    procedure   FindMethod (Reader: TReader; const MethodName: String; var Address: CodePointer; var Error: Boolean);
  end;


procedure   TChecker.PropertyNotFound (Reader: TReader; Instance: TPersistent; var PropName: String; IsPath: Boolean;
                                       var Handled, Skip: Boolean);
begin
  WriteLn ('PROP ', Instance.ClassName, ' ', PropName, '   (', FormName, ')');
  Handled := true;
  Skip := true;
end;


procedure   TChecker.Error (Reader: TReader; const Message: String; var Handled: Boolean);
begin
  WriteLn ('ERROR ', FormName, ': ', Message);
  Handled := true;
end;


procedure   TChecker.FindMethod (Reader: TReader; const MethodName: String; var Address: CodePointer; var Error: Boolean);
begin
  if (Address = nil) then WriteLn ('METHOD ', FormName, ': ', MethodName);
  Error := false;
end;


procedure   CheckForm (C: TComponentClass);
var
  Checker: TChecker;
  Stream: TResourceStream;
  Reader: TReader;
  Instance: TComponent;
begin
  Checker := TChecker.Create;
  Checker.FormName := C.ClassName;
  try
    try
      Stream := TResourceStream.Create (HInstance, C.ClassName, RT_RCDATA);
      try
        if (C.InheritsFrom (TCustomForm)) then begin
          Instance := TCustomFormClass (C).CreateNew (nil);
        end else begin
          Instance := C.Create (nil);
        end;
        Reader := TReader.Create (Stream, 4096);
        try
          Reader.OnPropertyNotFound := Checker.PropertyNotFound;
          Reader.OnError := Checker.Error;
          Reader.OnFindMethod := Checker.FindMethod;
          Reader.ReadRootComponent (Instance);
        finally
          Reader.Free;
        end;
        // the instance is not freed: destructors of half-loaded forms may fail
      finally
        Stream.Free;
      end;
    except
      on E: Exception do WriteLn ('EXCEPTION ', C.ClassName, ': ', E.ClassName, ': ', E.Message);
    end;
  finally
    Checker.Free;
  end;
end;

end.
