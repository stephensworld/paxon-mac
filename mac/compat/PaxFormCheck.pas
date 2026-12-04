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

interface

uses
  Classes, SysUtils, Forms, LResources;

procedure   CheckForm (C: TComponentClass);

// Development aid: with the environment variable PAXON_SNAPSHOT=<path> the visible
// forms are saved as <path><n>.png every few seconds.
procedure   InstallSnapshot;


implementation

uses
  ExtCtrls, Graphics, Controls;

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
  C := Application.MainForm.FindComponent (GetEnvironmentVariable ('PAXON_ACTION'));
  if (C is TBasicAction) then TBasicAction (C).Execute else WriteLn (StdErr, 'ACTION not found');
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
  for I := 0 to Screen.FormCount - 1 do begin
    F := Screen.Forms[I];
    if (not F.Visible) then continue;
    try
      Bmp := F.GetFormImage;
      try
        Png := TPortableNetworkGraphic.Create;
        try
          Png.Assign (Bmp);
          Png.SaveToFile (Path + F.Name + '.png');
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
