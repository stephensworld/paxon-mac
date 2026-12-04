//
//  PAXON Packet Radio Terminal - macOS port
//
//  SPDX-License-Identifier: MIT
//  PAXON is licensed under the MIT License; see LICENSE.md in the project root.
//
//  Development aid: a test of connection and file transfer without a user, meant
//  for the TNC simulator (mac/tools/tncsim.py), which loops a connection back to
//  another channel of the same program.
//
//  PAXON_LINKTEST=<folder>: connects, sends every file <folder>/send/* once per
//  protocol (the received files go to <folder>/received/<protocol>/), disconnects
//  and ends the program. The course is written to <folder>/linktest.log.
//
//  PAXON_LINKTEST_CALL=<call> (and PAXON_LINKTEST_MYCALL): the other station is not
//  this program; all files are sent to it and where they arrive is its business.
//

unit PaxLinkTest;

{$mode delphi}{$H+}


interface


procedure   InstallLinkTest;


implementation

uses
  SysUtils, Classes, Forms, ExtCtrls, LCLIntf, InterfacesU, ChannelsU, DevicesU, DeviceU, FolderU, SendFilePreprocessorU,
  ConnectionsListU;

type
  TStep = (st_device, st_connect, st_link, st_next, st_transfer, st_disconnect, st_quit, st_done);

  TLinkTest = class
    Timer: TTimer;
    Dir: String;
    Step: TStep;
    Since: QWord;
    Idle: Integer;
    Files: TStringList;
    FileNo, ProtNo: Integer;
    OldReception: String;
    Remote: Boolean;          // the other station is another program (PAXON_LINKTEST_CALL)
    ChanA: IChannel;
    ConnA, ConnB: IConnection;
    procedure   Log (const S: String);
    procedure   Fail (const S: String);
    procedure   Enter (aStep: TStep);
    procedure   Tick (Sender: TObject);
    function    Elapsed: Integer;
    function    FindOther: IConnection;
    procedure   StartTransfer;
  end;

const
  Prots: array [0..2] of TSendFileProtocol = (prot_autobin, prot_didadit, prot_text);
  ProtNames: array [0..2] of String = ('autobin', 'didadit', 'text');

var
  Test: TLinkTest = nil;


procedure   TLinkTest.Log (const S: String);
var
  F: TextFile;
begin
  AssignFile (F, Dir + 'linktest.log');
  if (FileExists (Dir + 'linktest.log')) then Append (F) else Rewrite (F);
  WriteLn (F, FormatDateTime ('hh:nn:ss.zzz', Now), ' ', S);
  CloseFile (F);
end;


procedure   TLinkTest.Enter (aStep: TStep);
begin
  Step := aStep;
  Since := GetTickCount64;
  Idle := 0;
end;


function    TLinkTest.Elapsed: Integer;
begin
  Result := GetTickCount64 - Since;
end;


procedure   TLinkTest.Fail (const S: String);
begin
  Log ('FAIL ' + S);
  Enter (st_quit);
end;


function    TLinkTest.FindOther: IConnection;
var
  I: Integer;
  C: IConnection;
begin
  Result := nil;
  for I := 0 to ChannelList.Quantity - 1 do begin
    if (not assigned (ChannelList[I])) then continue;
    C := ChannelList[I].PacketConnection;
    if (assigned (C)) and (C <> ConnA) and (C.ConnectionStatus = vs_connected) then begin
      Result := C;
      exit;
    end;
  end;
end;


procedure   TLinkTest.StartTransfer;
var
  P: TSendFilePreprocessor;
  Sender: IConnection;
begin
  // the second file of every protocol goes the other way
  if (Odd (FileNo)) then Sender := ConnB else Sender := ConnA;
  if (not Remote) then begin
    Folders.Reception := Dir + 'received' + PathDelim + ProtNames[ProtNo] + PathDelim;
    ForceDirectories (Folders.Reception);
  end;
  Log (Format ('send %s with %s on channel of %s', [ExtractFileName (Files[FileNo]), ProtNames[ProtNo], Sender.MyCall]));
  P := TSendFilePreprocessor.Create;
  try
    P.Stream := TFileStream.Create (Files[FileNo], fmOpenRead or fmShareDenyWrite);
    P.PacketConnection := Sender;
    P.FileNameStr := Files[FileNo];
    P.TransferProtocol := Prots[ProtNo];
    P.TextBefore := '';
    P.TextAfter := '';
    P.SizePerPart := 0;
    P.PartsCount := 0;
    P.PGP := nil;
    P.PGPEnabled := false;
    P.Execute;
  finally
    P.Free;
  end;
end;


procedure   TLinkTest.Tick (Sender: TObject);
var
  R: array [0..31] of IRadioChannel;
  N: Integer;
  Call, MyCall: String;
  E: TConnectError;
  SR: TSearchRec;
  Busy: Boolean;
begin
  try
    case Step of

      st_device: begin
        if (assigned (DeviceList)) and (DeviceList.Quantity > 0) and (DeviceList.DeviceItem[0].Status = gs_ready) then begin
          Log ('device ready: ' + DeviceList.DeviceItem[0].ParameterText + ' / ' + DeviceList.DeviceItem[0].StatusText);
          Enter (st_connect);
        end else if (Elapsed > 40000) then begin
          if (assigned (DeviceList)) and (DeviceList.Quantity > 0) then Fail ('device not ready: ' + DeviceList.DeviceItem[0].StatusText)
          else Fail ('no device configured');
        end;
      end;

      st_connect: begin
        if (Elapsed < 2000) then exit;
        Files := TStringList.Create;
        if (FindFirst (Dir + 'send' + PathDelim + '*', faAnyFile, SR) = 0) then begin
          repeat
            if ((SR.Attr and faDirectory) = 0) and (SR.Name[1] <> '.') then Files.Add (Dir + 'send' + PathDelim + SR.Name);
          until (FindNext (SR) <> 0);
          FindClose (SR);
        end;
        Files.Sort;
        OldReception := Folders.Reception;
        N := DeviceList.RadioChannels (R);
        Log (Format ('%d radio channel(s), %d file(s)', [N, Files.Count]));
        if (N < 1) then begin
          Fail ('no radio channel');
          exit;
        end;
        Call := GetEnvironmentVariable ('PAXON_LINKTEST_CALL');
        Remote := (Call <> '');
        if (not Remote) then Call := 'DL0ABC-7';
        MyCall := GetEnvironmentVariable ('PAXON_LINKTEST_MYCALL');
        if (MyCall = '') then MyCall := 'DL0TST';
        ChanA := ChannelList[0];
        E := R[0].EstablishConnection (Call, MyCall, ChanA);
        Log (Format ('connect: result %d, call %s, mycall %s', [Ord (E), Call, MyCall]));
        if (E <> vf_ok) then begin
          Fail ('connect');
          exit;
        end;
        ConnA := ChanA.PacketConnection;
        Enter (st_link);
      end;

      st_link: begin
        if (not assigned (ConnA)) then ConnA := ChanA.PacketConnection;
        if (assigned (ConnA)) and (ConnA.ConnectionStatus = vs_connected) then begin
          if (Remote) then ConnB := ConnA else ConnB := FindOther;
        end;
        if (assigned (ConnB)) then begin
          Log (Format ('linked: %s > %s and incoming %s > %s', [ConnA.MyCall, ConnA.Call, ConnB.Call, ConnB.MyCall]));
          FileNo := -1;
          ProtNo := 0;
          // remote commands, answered by the other side
          if (not Remote) then begin
            ConnA.SendTextData ('//VERSION' + #13, true);
            ConnA.SendTextData ('//ECHO Hallo Echo' + #13, true);
            ConnA.SendTextData ('//HELP' + #13, true);
          end;
          Enter (st_next);
        end else if (Elapsed > 60000) then begin
          Fail ('no link');
        end;
      end;

      st_next: begin
        // a station that is not this program gets time for its greeting
        if (Elapsed < 3000) or ((Remote) and (Elapsed < 8000)) then exit;
        // only now: a ring is dropped while the connect sounds still play
        if (FileNo = -1) and (ProtNo = 0) and (not Remote) then ConnA.SendTextData ('//RING' + #13, true);
        Inc (FileNo);
        if (FileNo >= Files.Count) then begin
          FileNo := 0;
          Inc (ProtNo);
        end;
        if (ProtNo > High (Prots)) or (Files.Count = 0) then begin
          Log ('transfers done');
          Enter (st_disconnect);
          ConnA.Disconnect;
          exit;
        end;
        StartTransfer;
        Enter (st_transfer);
      end;

      st_transfer: begin
        Busy := (ConnA.SendFileQueue.Count > 0) or (ConnB.SendFileQueue.Count > 0) or (assigned (ConnA.FileSender)) or
                (assigned (ConnB.FileSender)) or (not ConnA.DeviceQueue.IsEmpty) or (not ConnB.DeviceQueue.IsEmpty);
        if (Busy) then Idle := 0 else Inc (Idle);
        if (ConnA.ConnectionStatus <> vs_connected) or (ConnB.ConnectionStatus <> vs_connected) then begin
          Fail ('connection lost during transfer');
        end else if (Idle >= 6) then begin
          Log (Format ('finished after %d ms', [Elapsed]));
          Enter (st_next);
        end else if (Elapsed > 180000) then begin
          Fail ('transfer timeout');
        end;
      end;

      st_disconnect: begin
        if ((ConnA.ConnectionStatus = vs_disconnected) and (ConnB.ConnectionStatus = vs_disconnected)) then begin
          Log ('disconnected');
          Enter (st_quit);
        end else if (Elapsed > 120000) then begin
          Fail ('disconnect');
        end;
      end;

      st_quit: begin
        if (Elapsed < 1500) then exit;
        ConnA := nil;
        ConnB := nil;
        ChanA := nil;
        Log ('quit');
        Enter (st_done);
        Timer.Enabled := false;
        if (OldReception <> '') and (not Remote) then Folders.Reception := '';
        Application.MainForm.Close;
      end;

    end;
  except
    on E: Exception do begin
      Log ('EXCEPTION ' + E.ClassName + ': ' + E.Message);
      if (Step >= st_quit) then begin
        Timer.Enabled := false;
        Application.MainForm.Close;
      end else begin
        Enter (st_quit);
      end;
    end;
  end;
end;


procedure   InstallLinkTest;
begin
  if (GetEnvironmentVariable ('PAXON_LINKTEST') = '') or (Test <> nil) then exit;
  Test := TLinkTest.Create;
  Test.Dir := IncludeTrailingPathDelimiter (GetEnvironmentVariable ('PAXON_LINKTEST'));
  Test.Enter (st_device);
  Test.Log ('start');
  Test.Timer := TTimer.Create (nil);
  Test.Timer.Interval := 500;
  Test.Timer.OnTimer := Test.Tick;
  Test.Timer.Enabled := true;
end;


end.
