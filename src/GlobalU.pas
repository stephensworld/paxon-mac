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


unit GlobalU;

{$mode delphi}{$H+}


interface


uses
  LCLIntf, LCLType, Types, PaxWin, Classes, SysUtils, LMessages, Messages, SyncObjs, PaxSync, Forms;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


const
  ApplicationName = 'Paxon';
  WindowCaptionName = 'Paxon Terminal';

  ConsoleFontName = 'Paxon';
  // The Windows version has its own raster fonts "Paxon <width>x<height>". On macOS
  // the name stands for the monospaced system font with that cell height in pixels.
  ConsoleFontSizes: array [0..7] of String = ('06x10', '07x12', '08x13', '09x15', '10x16', '11x18', '12x20', '14x24');
  ConsoleFontDefaultSize = '09x15';

  RootRegKey = '\Software\Ulf Haueisen\' + ApplicationName;

  RemotePrompt: String = '<' + ApplicationName + '>: ';

  crAppstarting = -19;   // LCL crAppStart

  PaxonVersion = '3.1.3012 (macOS)';

  PackLen = 256;

  IncompleteFiles = 'Incomplete Files/';

  faReadOnly  = $00000001;
  faHidden    = $00000002;
  faSysFile   = $00000004;
  faVolumeID  = $00000008;
  faDirectory = $00000010;
  faArchive   = $00000020;
  faAnyFile   = $0000003F;


var
  Version: String;
  VersionIsPrivate: Boolean;
  DesktopWindow: HWnd;
  ApplicationDataPath: String;
  IncompleteFilesPath: string;
  HighColor: Boolean;   // at least 16-bit color depth
  QuitEvent: TSimpleEvent;


type
  TStationType = (
    st_first,
    st_unknown,
    st_digi,
    st_box,
    st_convers,
    st_terminal,
    st_cluster,
    st_last
  );


type
  TCTextRec = record
    Key: String;
    StationType: TStationType;
  end;


const
  CTextKey: Array[0..38] of TCTextRec = (
    (Key: 'DieBox'; StationType: st_box),
    (Key: 'BayBox'; StationType: st_box),
    (Key: 'OpenBCM'; StationType: st_box),
    (Key: 'BayCom-Mailbox'; StationType: st_box),
    (Key: 'TheBox'; StationType: st_box),
    (Key: 'BBS'; StationType: st_box),
    (Key: 'DVMS '; StationType: st_box),
    (Key: '[FBB'; StationType: st_box),
    (Key: '[DP-'; StationType: st_box),
    (Key: '3NET '; StationType: st_digi),
    (Key: '(3)NET '; StationType: st_digi),
    (Key: 'XNet'; StationType: st_digi),
    (Key: '(X)Net'; StationType: st_digi),
    (Key: 'X-Net'; StationType: st_digi),
    (Key: 'DAMA'; StationType: st_digi),
    (Key: 'DosNET'; StationType: st_digi),
    (Key: 'LinuxNet'; StationType: st_digi),
    (Key: 'PCNet'; StationType: st_digi),
    (Key: '(PC)Net'; StationType: st_digi),
    (Key: 'Digi '; StationType: st_digi),
    (Key: 'TNN '; StationType: st_digi),
    (Key: 'RMNC/FlexNet'; StationType: st_digi),
    (Key: 'PC/FlexNet'; StationType: st_digi),
    (Key: 'TheNetNode'; StationType: st_digi),
    (Key: 'SNET'; StationType: st_digi),
    (Key: 'Digiware'; StationType: st_digi),
    (Key: 'NetCHL'; StationType: st_digi),
    (Key: 'BPQ'; StationType: st_digi),
    (Key: 'TheNet'; StationType: st_digi),
    (Key: 'SuperVozelj'; StationType: st_digi),
    (Key: 'ItaNet'; StationType: st_digi),
    (Key: '[TNOS'; StationType: st_digi),
    (Key: 'Node'; StationType: st_digi),
    (Key: 'network'; StationType: st_digi),
    (Key: 'Interlink'; StationType: st_digi),
    (Key: 'FALCon/DigiWare'; StationType: st_digi),
    (Key: 'Logins:'; StationType: st_box),
    (Key: 'Convers'; StationType: st_convers),
    (Key: 'Mailbox'; StationType: st_box)
  );


type
  PaxonException = class (Exception)
    constructor Create (Obj: TObject; const Method: string; const Text: string); overload;
    constructor Create (Obj: TObject; Method: string; Text: string; const Args: array of const); overload;
  end;


function    Recycle (FileName: String): Boolean;
function    UniqueFilename (Filename: String): String;
procedure   ProcessPaintMessages;
function    GetLastErrorText: String; overload;
function    GetLastErrorText (F: DWord): String; overload;
function    DateTimeToUnixTime (DT: TDateTime): Integer;
function    UnixTimeToDateTime (UT: Integer): TDateTime;
function    SetScrollLock (aValue: Boolean): boolean;
function    ExtractSSID (Call: string): Integer;
function    StripSSID (Call: string): string;
function    MoveFileUlf (ExistingFileName: string; var NewFileName: string; RenameUnique: Boolean): Boolean;
function    WrapTextUlf (const Line, BreakStr: string; BreakChars: TSysCharSet; MaxCol: Integer): string;
function    CreateIncompleteFile: String; overload;
function    CreateIncompleteFile (MD5: String): String; overload;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


// The folder of the files supplied with the program (sounds): in an application
// bundle its Resources folder, otherwise the folder of the program
function    ProgramResourcePath: String;

// The date of a file as the AutoBin header carries it: date and time of MS-DOS
// (what FileGetDate returns on Windows). On macOS the file dates are Unix times.
function    DateTimeToDosDate (D: TDateTime): LongWord;
function    DosDateToDateTime (V: LongWord; out D: TDateTime): Boolean;


implementation


uses
  Registry, ComCtrls, DebOutU, MD5U;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


procedure   InitVersion;
begin
  Version := PaxonVersion;
  VersionIsPrivate := false;
end;


function    Recycle (FileName: String): Boolean;
begin
  // macOS: move to the user's trash
  Result := PaxWin.MoveToTrash (FileName);
end;


function    UniqueFilename (Filename: String): String;
var
  I: Integer;
  S, T, U: String;
begin
  if (FileExists (FileName)) then begin
    I := 1;
    while (true) do begin
      T := ExtractFileName (FileName);
      U := ExtractFileExt (FileName);
      T := Copy (T, 1, Length (T) - Length (U));
      S := ExtractFilePath (FileName) + T + ' (' + IntToStr (I) + ')' + U;
      if (not FileExists (S)) then break;
      Inc (I);
    end;
    result := S;
  end else begin
    result := Filename;
  end;
end;


procedure   ProcessPaintMessages;
begin
  // Cocoa paints from its own run loop; nothing to pump here.
end;


function    GetLastErrorText: String; overload;
begin
  result := GetLastErrorText (GetLastError);
end;


function    GetLastErrorText (F: DWord): String; overload;
begin
  result := SysErrorMessage (F);
end;


const
  UnixStartDate: TDateTime = 25569.0;

function    DateTimeToUnixTime (DT: TDateTime): Integer;
begin
  result := Round ((DT - UnixStartDate) * 86400);
end;


function    UnixTimeToDateTime (UT: Integer): TDateTime;
begin
  result := (UT / 86400) + UnixStartDate;
end;


function    SetScrollLock (aValue: Boolean): boolean;
begin
  // No scroll lock key state on macOS.
  Result := false;
end;


function    ExtractSSID (Call: String): Integer;
var
  I: Integer;
begin
  I := Pos ('-', Call);
  if I > 0 then begin
    result := StrToIntDef (copy (Call, i+1, MaxInt), 0)
  end else begin
    result := 0;
  end;
end;


function    StripSSID (Call: string): string;
var
  I: Integer;
begin
  I := Pos ('-', Call);
  if (I > 0) then begin
    result := Copy (Call, 1, I - 1);
  end else begin
    result := Call;
  end;
end;


function    DateTimeToDosDate (D: TDateTime): LongWord;
var
  Y, M, T, H, N, S, MS: Word;
begin
  DecodeDate (D, Y, M, T);
  DecodeTime (D, H, N, S, MS);
  if (Y < 1980) then begin
    Result := (1 shl 21) or (1 shl 16);   // 1980-01-01
  end else begin
    Result := (LongWord (Y - 1980) shl 25) or (LongWord (M) shl 21) or (LongWord (T) shl 16) or
              (LongWord (H) shl 11) or (LongWord (N) shl 5) or (S div 2);
  end;
end;


function    DosDateToDateTime (V: LongWord; out D: TDateTime): Boolean;
var
  Date, Time: TDateTime;
begin
  Result := TryEncodeDate (1980 + (V shr 25), (V shr 21) and 15, (V shr 16) and 31, Date) and
            TryEncodeTime ((V shr 11) and 31, (V shr 5) and 63, ((V and 31) * 2) mod 60, 0, Time);
  if (Result) then D := Date + Time else D := 0;
end;


function    ProgramResourcePath: String;
var
  S: String;
begin
  Result := ExtractFilePath (ParamStr (0));
  S := ExpandFileName (Result + '../Resources/');
  if (ExtractFileName (ExcludeTrailingPathDelimiter (Result)) = 'MacOS') and (DirectoryExists (S)) then Result := S;
end;


procedure   InitApplicationDataPath;
const
  SApplicationDataPathError = 'Fehler beim Erstellen des Ordners Anwendungsdaten.';
begin
  // ~/Library/Application Support/Paxon/
  ApplicationDataPath := IncludeTrailingPathDelimiter (GetUserDir) + 'Library/Application Support/' + ApplicationName + '/';
  if (not (ForceDirectories (ApplicationDataPath))) then begin
    WriteLn (StdErr, SApplicationDataPathError);
    Halt (4);
  end;
end;


function    MoveFileUlf (ExistingFileName: string; var NewFileName: string; RenameUnique: Boolean): Boolean;
// If RenameUnique = false, the function fails if the target file already exists
const
  DebPrefix = 'MoveFileUlf: ';
var
  B: Boolean;
  E: DWord;
  S: string;
begin
  result := false;
  DebOut (DebPrefix + 'begin...');
  DebOut (DebPrefix + 'Quelle: ' + ExistingFileName);
  DebOut (DebPrefix + 'Ziel (ursprünglich): ' + NewFileName);
  if (Length (ExistingFileName) >= 0) and (Length (NewFileName) >= 0) then begin
    while true do begin
      if RenameUnique then begin
        S := UniqueFileName (NewFileName);
      end else begin
        S := NewFileName;
      end;
      B := PaxWin.MoveFileNoReplace (ExistingFileName, S);
      if (B) then begin
        NewFileName := S;
        DebOut (DebPrefix + 'Ziel (endgültig): ' + NewFileName);
        result := true;
        break;
      end else begin
        E := GetLastError;
        DebOut (DebPrefix + 'Fehler: ' + IntToStr(E) + ', ' + GetLastErrorText (E));
        if (E = ERROR_ALREADY_EXISTS) or (E = ERROR_FILE_EXISTS) then begin
          if not RenameUnique then begin
            break;
          end;
        end else begin
          DebOut (DebPrefix + 'Unbekannter Fehler, Exit...');
          break;
        end;
      end;
    end;
  end else begin
    DebOut (DebPrefix + 'Quell- oder Zieldateiname leer...');
  end;
  DebOut (DebPrefix + 'end.');
end;


function    WrapTextUlf (const Line, BreakStr: string; BreakChars: TSysCharSet; MaxCol: Integer): string;
var
  Col, Pos: Integer;
  LinePos, LineLen: Integer;
  BreakPos: Integer;
  QuoteChar, CurChar: Char;
begin
  Col := 1;
  Pos := 1;
  LinePos := 1;
  BreakPos := 0;
  QuoteChar := ' ';
  LineLen := Length (Line);
  if (BreakChars = []) then BreakChars := [#13, #10, ' ', '.', ',', '-'];
  Result := '';
  while (Pos <= LineLen) do begin
    CurChar := Line[Pos];
    if CurChar in LeadBytes then begin
      Inc (Pos);
      Inc (Col);
    end else
      if (CurChar in BreakChars) then begin
        if QuoteChar = ' ' then BreakPos := Pos
      end;
    Inc (Pos);
    Inc (Col);
    if ((Col > MaxCol) and (BreakPos > LinePos)) then begin
      Col := Pos - BreakPos;
      Result := Result + Copy (Line, LinePos, BreakPos - LinePos + 1);
      while (Pos <= LineLen) and (Line[Pos] in BreakChars) do Inc (Pos);
      if (Pos < LineLen) then begin
        Result := Result + BreakStr;
      end;
      Inc (BreakPos);
      LinePos := BreakPos;
    end;
  end;
  Result := Result + Copy (Line, LinePos, MaxInt);
end;


function    CreateIncompleteFile (MD5: String): String;
const
  DebPrefix = 'CreateIncompleteFile: ';

var
  Path, S: String;

begin

  DebOut (DebPrefix + 'begin...');

  Path := ApplicationDataPath + IncompleteFiles;
  ForceDirectories (Path);

  result := '';

  S := Path + MD5 + '.pxf';

  DebOut (DebPrefix + S);

  if (PaxWin.CreateNewFile (S)) then begin
    result := S;
  end;

  DebOut (DebPrefix + 'end.');

end;


function    CreateIncompleteFile: String;
const
  DebPrefix = 'CreateIncompleteFile: ';

var
  GUID: TGUID;
  Path, S: String;
  N: Integer;

begin

  DebOut (DebPrefix + 'begin...');

  Path := ApplicationDataPath + IncompleteFiles;
  ForceDirectories (Path);

  result := '';

  for N := 1 to 10 do begin

    CreateGUID (GUID);
    S := Path + GetMD5 (@GUID, sizeof (GUID)) + '.pxf';

    DebOut (DebPrefix + S);

    if (PaxWin.CreateNewFile (S)) then begin
      result := S;
      break;
    end;

  end;

  DebOut (DebPrefix + 'end.');

end;


procedure   InitHighColor;
begin
  HighColor := true;
end;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


constructor PaxonException.Create (Obj: TObject; const Method, Text: string);
var
  S: String;
begin
  S := Obj.ClassName + '.' + Method;
  if (Text <> '') then S := S + ': ' + Text;
  DebOut ('EXCEPTION: ' + S);
  inherited Create (S);
end;


constructor PaxonException.Create (Obj: TObject; Method, Text: string; const Args: array of const);
begin
  Create (Obj, Method, Format (Text, Args));
end;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


initialization

  DefaultFormatSettings.DecimalSeparator := '.';
  QuitEvent := TSimpleEvent.create;
  InitVersion;
  InitApplicationDataPath;
  InitHighColor;
  DesktopWindow := 0;

finalization

  // QuitEvent stays until the process ends: if Paxon ends via Halt before Sounds has been freed,
  // the sound thread is still waiting for it.

end.

