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


unit FolderU;

{$mode delphi}{$H+}


interface


uses
  Classes, LCLIntf, LCLType, Types, PaxWin, SysUtils, LMessages, Messages, Forms, Registry, StrUtils, InterfacesU, GlobalU, DebOutU;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


type

  TFileEntry = record
    Name: String;
    Time: TDateTime;
    Size: Integer;
    Attr: Integer;
  end;

  TFileEntryArray = array of TFileEntry;


  TFolder = class
  private

    function    ReadValue (const Name: String): String;
    procedure   WriteValue (const Name, Value: String);
    function    GetReception: String;
    procedure   SetReception (aPath: String);
    function    DataText: String;
    function    GetRemote: String;
    procedure   SetRemote (aPath: String);

  public

    constructor Create;
    destructor  Destroy; override;
    property    Reception: string read GetReception write SetReception;
    property    Remote: string read GetRemote write SetRemote;
    function    FindRemoteFiles (const Params: String; const UseAutoWildcards: Boolean; var Files: TFileEntryArray;
                                 var aFolder: String; var Wildcard: String):Boolean;

  end;


var
  Folders: TFolder;


const
  // Not declared in the Windows unit of Delphi 7
  FILE_ATTRIBUTE_REPARSE_POINT = $00000400;


function    ContainsReparsePoint (const BaseFolder, Path: String): Boolean;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


implementation

uses
  BaseUnix;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


function    ContainsReparsePoint (const BaseFolder, Path: String): Boolean;
// True if Path itself or one of its parent folders below BaseFolder is a junction or symbolic link.
// Both are expanded; BaseFolder itself is not checked. Parts that do not exist are ignored.
var
  S, Base, Parent: String;
  Info: BaseUnix.Stat;
begin
  result := false;
  Base := ExcludeTrailingPathDelimiter (BaseFolder);
  S := ExcludeTrailingPathDelimiter (Path);
  while (Length (S) > Length (Base)) do begin
    if (fpLStat (PChar(S), Info) = 0) and (fpS_ISLNK (Info.st_mode)) then begin
      result := true;
      exit;
    end;
    Parent := ExtractFileDir (S);
    if (Parent = S) then break;
    S := Parent;
  end;
end;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


constructor TFolder.Create;
begin
  inherited;
end;


destructor  TFolder.Destroy;
begin
  inherited;
end;


// The key is opened for every access and not kept open: the registry of the macOS
// port is a file shared by all registry objects of the program, and a key held
// open for long loses its place in it as soon as another object changes the file.
function    TFolder.ReadValue (const Name: String): String;
var
  Registry: TRegistry;
begin
  Result := '';
  Registry := TRegistry.Create (KEY_READ or KEY_WRITE);
  try
    Registry.RootKey := HKEY_CURRENT_USER;
    if (Registry.OpenKey (RootRegKey + '\Folders', true)) then begin
      try
        if (Registry.ValueExists (Name)) then Result := Registry.ReadString (Name);
      except
        Result := '';
      end;
      Registry.CloseKey;
    end;
  finally
    Registry.Free;
  end;
end;


procedure   TFolder.WriteValue (const Name, Value: String);
var
  Registry: TRegistry;
begin
  Registry := TRegistry.Create (KEY_READ or KEY_WRITE);
  try
    Registry.RootKey := HKEY_CURRENT_USER;
    if (Registry.OpenKey (RootRegKey + '\Folders', true)) then begin
      try
        Registry.WriteString (Name, Value);
      finally
        Registry.CloseKey;
      end;
    end;
  finally
    Registry.Free;
  end;
end;


function    TFolder.GetReception: String;
begin
  result := ReadValue ('Receive');
  if (result = '') then result := DataText;
  result := IncludeTrailingPathDelimiter (result);
end;


procedure   TFolder.SetRemote (aPath: String);
begin
  WriteValue ('Remote', aPath);
end;


function    TFolder.GetRemote: String;
begin
  result := ReadValue ('Remote');
  if (result = '') then result := DataText + 'Paxon';
  result := IncludeTrailingPathDelimiter (result);
end;


procedure   TFolder.SetReception (aPath: String);
begin
  WriteValue ('Receive', aPath);
end;


function    TFolder.DataText: String;
// The user's documents folder
begin
  result := IncludeTrailingPathDelimiter (GetUserDir) + 'Documents' + PathDelim;
end;


function    TFolder.FindRemoteFiles (const Params: String; const UseAutoWildcards: Boolean; var Files: TFileEntryArray;
                                     var aFolder: String; var Wildcard: String): Boolean;
const
  MethodName = 'DirRemote';
  MaxFileCount = 1000;

var
  ParamFolder, Folder: String;
  SR: TSearchRec;
  I, N: Integer;
  S: String;
  RemoteFolder: String;

begin

  SetLength (Files, MaxFileCount);

  RemoteFolder := IncludeTrailingPathDelimiter (ExpandFileName (Folders.Remote));

  if (UseAutoWildcards) then begin
    if (DirectoryExists (RemoteFolder + Params)) then begin
      ParamFolder := IncludeTrailingPathDelimiter (Params);
      Wildcard := '*';
    end else begin
      ParamFolder := IncludeTrailingPathDelimiter (ExtractFilePath (Params));
      Wildcard := ExtractFileName (Params);
      if (Wildcard = '') then Wildcard := '*';
    end;
  end else begin
    ParamFolder := ExcludeTrailingPathDelimiter (Params);
    Wildcard := '';
  end;

  DebOut (self, MethodName, 'Wildcard: %s', [Wildcard]);
  DebOut (self, MethodName, 'Folder (Parameter): %s', [ParamFolder]);

  S := ExpandFileName (RemoteFolder + ParamFolder);

  if (UseAutoWildcards) then begin
    if (DirectoryExists (S)) then begin
      Folder := IncludeTrailingPathDelimiter (S);
    end else begin
      Folder := IncludeTrailingPathDelimiter (ExtractFilePath (S));
    end;
  end else begin
    Folder := ExcludeTrailingPathDelimiter (S);
  end;

  DebOut (self, MethodName, 'Folder (wirklich): %s', [Folder]);

  aFolder := ExcludeTrailingPathDelimiter (ExtractRelativePath (RemoteFolder, IncludeTrailingPathDelimiter (Folder)));

  // Junctions and symbolic links inside the remote folder are not followed.
  if (AnsiStartsText (RemoteFolder, IncludeTrailingPathDelimiter (Folder))) and
     (not ContainsReparsePoint (RemoteFolder, Folder)) then begin

    N := 0;
    I := FindFirst (Folder + Wildcard, faAnyFile, SR);
    try

      while (I = 0) do begin

        // FindFirst returns device names such as NUL or CON with date 0: not a valid
        // timestamp, not a file - do not include (otherwise EConvertError).
        if ((not UseAutoWildcards) or ((SR.Name <> '.') and (SR.Name <> '..'))) and (SR.Time <> 0) and
           (SR.Attr and FILE_ATTRIBUTE_REPARSE_POINT = 0) then begin

          with Files[N] do begin
            Name := SR.Name;
            try
              Time := FileDateToDateTime (SR.Time);
            except
              on EConvertError do Time := 0;
            end;
            Size := SR.Size;
            Attr := SR.Attr;
          end;

          inc (N);

          if (N >= MaxFileCount) then break;

        end;

        I := FindNext (SR);

      end;

    finally
      FindClose (SR);
    end;

    SetLength (Files, N);

    result := true;

  end else begin

    SetLength (Files, 0);

    // Report the requested path, not the resolved one: otherwise the message
    // would tell whether a folder outside the remote folder exists.
    aFolder := ExcludeTrailingPathDelimiter (Params);
    while (Length (aFolder) > 0) and (aFolder[1] = PathDelim) do Delete (aFolder, 1, 1);

    result := false;

  end;

end;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


end.

