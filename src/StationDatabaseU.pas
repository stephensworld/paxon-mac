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


unit StationDatabaseU;

{$mode delphi}{$H+}


interface


uses
  LCLIntf, LCLType, Types, PaxStorage, PaxWin, SysUtils, Classes, InterfacesU, GlobalU, SyncObjs, PaxSync, Forms;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

{$I+}

////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


type

  TStationDatabase = class
  private
    FRootStorage: IStorage;
    FCache: TStringList;
    FCriticalSection: TCriticalSection;
    CheckDB: Boolean;
    procedure   DoCheck (FileName: String);
    function    BackupFile (const FileName: String): String;
  public
    procedure   AfterConstruction; override;
    function    EnumCalls (List: TStringList): Boolean;
    function    EnumPwds (StationDatabaseEntry: IStationDatabaseEntry; List: TStringList): Boolean;
    function    Delete (Call: WideString): Boolean;
    function    Rename (Old, New: WideString): Boolean;
    constructor create (aCheckDB: Boolean);
    procedure   BeforeDestruction; override;
    function    Open (const Call: String): IStationDatabaseEntry; overload;
    function    Open (const Call: String; TryWithoutSSID: Boolean): IStationDatabaseEntry; overload;
    function    Add  (Call: String): IStationDatabaseEntry;
    function    Commit: Boolean;
    procedure   RemoveFromCache (P: TObject);
    procedure   LockCache;
    procedure   UnlockCache;
  end;


var
  StationDatabase: TStationDatabase = nil;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


implementation


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


uses
  DebOutU, StationDatabaseEntryU, StationDatabaseProgressU, MainU, MessageboxU, Dialogs;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


const
  StorageMode = STGM_READWRITE or STGM_SHARE_EXCLUSIVE or STGM_DIRECT;
              // STGM_DELETEONRELEASE not supported

  StreamMode = STGM_READWRITE or STGM_SHARE_EXCLUSIVE or STGM_DIRECT;
             // Transacted mode not supported
             // STGM_SHARE_EXCLUSIVE is mandatory
             // STGM_DELETEONRELEASE not supported


const
  SErrorCannotSaveDatabase = 'Die Stationsdatenbank "%s" kann nicht geöffnet und nicht gesichert werden.';
  SDatabaseSaved = 'Die Stationsdatenbank "%s" kann nicht gelesen werden und ist vermutlich beschädigt.'#13#13 +
                   'Die Datei wurde unverändert als "%s" gesichert. Es wird eine neue, leere Stationsdatenbank angelegt.';
  SErrorCannotOpenDatabase = 'Die Stationsdatenbank "%s" kann zurzeit nicht geöffnet werden (Fehler %.8x), ' +
                             'z. B. weil ein anderes Programm sie gesperrt hat. Die Datei wurde nicht verändert.';


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


// True if the result of StgIsStorageFile/StgOpenStorage indicates a damaged
// or foreign file. Other errors (lock, access denied, out of
// memory) are temporary: in that case never set the file aside.
function    FileDamaged (const R: HResult): Boolean;
begin
  Result := (R = S_FALSE) or (R = STG_E_INVALIDHEADER) or (R = STG_E_DOCFILECORRUPT) or (R = STG_E_OLDFORMAT);
end;
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


procedure   ReportMessage (const S: String);
begin
  with TDlgMessage.create (MainWindow) do begin
    Run (ApplicationName, S, [mbOk]);
    Release;
  end;
end;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


constructor TStationDatabase.create (aCheckDB: Boolean);
const
  MethodName = 'Create';
begin
  inherited create;
  CheckDB := aCheckDB;
end;


procedure   TStationDatabase.AfterConstruction;
const
  MethodName = 'AfterConstruction';

var
  R: HResult;
  FileNameStr: WideString;
  S, T: String;

begin

  DebOut (self, MethodName, 'begin...');

  inherited;

  assert (not assigned (StationDatabase));
  StationDatabase := self;

  FCriticalSection := TCriticalSection.create;

  FCache := TStringList.create;

  FileNameStr := ApplicationDataPath + 'Database' + PathDelim;
  ForceDirectories (FileNameStr);
  FileNameStr := FileNameStr + 'Stations.pxd';

  // Perform check

  if (CheckDB) then DoCheck (FileNameStr);

  // Open storage file

  R := StgIsStorageFile (PWideChar(FileNameStr));
  if (R = S_OK) then begin
    R := StgOpenStorage (PWideChar(FileNameStr), nil, StorageMode, nil, 0, FRootStorage);
  end else begin
    // Do not overwrite an existing unreadable file; rename it as a backup instead
    if (FileExists (FileNameStr)) then begin
      if (not FileDamaged (R)) then begin
        raise Exception.CreateFmt (SErrorCannotOpenDatabase, [String (FileNameStr), R]);
      end;
      S := BackupFile (FileNameStr);
      ReportMessage (Format (SDatabaseSaved, [String (FileNameStr), S]));
    end;
    R := StgCreateDocfile (PWideChar(FileNameStr), StorageMode or STGM_CREATE, 0, FRootStorage);
  end;

  if (R <> S_OK) then begin

    case R of
      STG_E_FILENOTFOUND: S := 'STG_E_FILENOTFOUND';
      STG_E_ACCESSDENIED: S := 'STG_E_ACCESSDENIED';
      STG_E_FILEALREADYEXISTS: S := 'STG_E_FILEALREADYEXISTS';
      STG_E_TOOMANYOPENFILES: S := 'STG_E_TOOMANYOPENFILES';
      STG_E_INSUFFICIENTMEMORY: S := 'STG_E_INSUFFICIENTMEMORY';
      STG_E_INVALIDNAME: S := 'STG_E_INVALIDNAME';
      STG_E_INVALIDPOINTER: S := 'STG_E_INVALIDPOINTER';
      STG_E_INVALIDFLAG: S := 'STG_E_INVALIDFLAG';
      STG_E_INVALIDFUNCTION: S := 'STG_E_INVALIDFUNCTION';
      STG_E_OLDDLL: S := 'STG_E_OLDDLL';
      STG_E_OLDFORMAT: S := 'STG_E_OLDFORMAT';
      else S := 'unknown error';
    end;

    S := 'OpenStorage/CreateDocfile: ' + S;
    DebOut (self, MethodName, S + #13);

    raise Exception.create (S);

  end;

  // Delete obsolete entry

  try
    FRootStorage.DestroyElement ('[ alle ]');
  except
  end;

  DebOut (self, MethodName, 'end.');

end;


procedure   TStationDatabase.BeforeDestruction;
// Noch lebende Entries schreiben ihre offenen Werte, bevor der Root freigegeben
// wird; danach wird der Root ein letztes Mal committet.
var
  I: Integer;
begin
  if (assigned (FCriticalSection)) and (assigned (FCache)) then begin
    FCriticalSection.Enter;
    try
      for I := 0 to FCache.Count - 1 do begin
        try
          TStationDatabaseEntry (FCache.Objects[I]).Save (false);
        except
        end;
      end;
      Commit;
    finally
      FCriticalSection.Leave;
    end;
  end;
  if (StationDatabase = self) then StationDatabase := nil;
  FRootStorage := nil;
  FCache.free;
  FCriticalSection.free;
  inherited;
end;


function    TStationDatabase.Commit: Boolean;
// Der Root ist im Direktmodus geöffnet: Jede Änderung geht sofort in die Datei,
// Teil-Storages brauchen kein Commit. Commit auf dem Root schreibt die internen
// Puffer (FAT, Verzeichnis) auf die Platte und meldet, anders als Release, Fehler.
// Keine Cache-Sperre: Wird aus Entries unter deren Sperre aufgerufen.
const
  MethodName = 'Commit';
var
  HR: HResult;
begin
  if (assigned (FRootStorage)) then begin
    HR := FRootStorage.Commit (STGC_DEFAULT);
    Result := (HR = S_OK);
    if (not Result) then begin
      DebOut (self, MethodName, 'Fehler %.8x', [HR]);
    end;
  end else begin
    Result := false;
  end;
end;


function    TStationDatabase.Delete (Call: WideString): Boolean;
var
  HR: HResult;
  I: Integer;
  W: WideString;
begin
  FCriticalSection.Enter;
  try
    W := AnsiUpperCase (Call);
    I := FCache.IndexOf (W);
    if (I >= 0) then begin
      result := false;
    end else begin
      HR := FRootStorage.DestroyElement (PWideChar(W));
      Result := (HR = S_OK) and (Commit);
    end;
  finally
    FCriticalSection.Leave;
  end;
end;


function    TStationDatabase.EnumCalls (List: TStringList): Boolean;
const
  MethodName = 'EnumCalls';
type
  TStatArray = Array[0..8191] of TSTATSTG;
var
  RootEnum: IEnumSTATSTG;
  Stats: TStatArray;
  I, N, L: LongInt;
  Malloc: IMalloc;
  HR: HResult;
begin
  CoGetMalloc (1, Malloc);
  List.Sorted := false;
  List.Clear;
  HR := FRootStorage.EnumElements (0, nil, 0, RootEnum);
  if (HR = S_OK) and (assigned (RootEnum)) then begin
    RootEnum.Reset;
    N := High (TStatArray) - Low(TStatArray) + 1;
    repeat
      RootEnum.Next (N, Stats, @L);
      for I := 0 to L - 1 do begin
        List.Add (String (Stats[I].pwcsName));
        Malloc.Free (Stats[I].pwcsName);
      end;
    until (L <> N);
  end;
  List.Sorted := true;
  result := true;
end;


function    TStationDatabase.Rename (Old, New: WideString): Boolean;
var
  HR: HRESULT;
begin
  try
    HR := FRootStorage.MoveElementTo (PWideChar(Old), FRootStorage, PWideChar(New), STGMOVE_MOVE);
    Result := (HR = S_OK) and (Commit);
  except
    Result := false;
  end;
end;


function    TStationDatabase.Open (const Call: String): IStationDatabaseEntry;
const
  MethodName = 'Open';
var
  E: TStationDatabaseEntry;
  HR: HResult;
  Storage: IStorage;
  W: WideString;
  I: Integer;
begin
  FCriticalSection.Enter;
  try
    try
      W := AnsiUpperCase (Call);
      I := FCache.IndexOf (W);
      if (I >= 0) then begin
        result := TStationDatabaseEntry (FCache.Objects[I]);
      end else begin
        HR := FRootStorage.OpenStorage (PWideChar(W), nil, StorageMode, nil, 0, Storage);
        if (HR <> S_OK) then begin
          result := nil;
        end else begin
          E := TStationDatabaseEntry.Create (W);
          E.Storage := Storage;
          FCache.AddObject (W, E);
          result := E;
        end;
      end;
    except
      result := nil;
    end;
  finally
    FCriticalSection.Leave;
  end;
end;


function    TStationDatabase.Open (const Call: String; TryWithoutSSID: Boolean): IStationDatabaseEntry;
var
  S: String;
  I: Integer;
begin
  I := Pos ('-', Call);
  if (I < 1) then S := Call + '-0' else S := Call;
  result := Open (S);
  if (not assigned (result)) and ((TryWithoutSSID) or (I < 1)) then begin
    result := Open (StripSSID (S));
  end;
end;


function    TStationDatabase.Add (Call: String): IStationDatabaseEntry;
// Creates a new station. If the station already exists, it is not
// overwritten (STGM_FAILIFTHERE); the result is then nil.
const
  MethodName = 'Add';
var
  E: TStationDatabaseEntry;
  HR: HResult;
  Storage: IStorage;
  W: WideString;
begin
  FCriticalSection.Enter;
  try
    W := AnsiUpperCase (Call);
    if (FCache.IndexOf (W) >= 0) then begin
      result := nil;
      exit;
    end;
    E := TStationDatabaseEntry.Create (W);
    HR := FRootStorage.CreateStorage (PWideChar(W), StorageMode or STGM_FAILIFTHERE, 0, 0, Storage);
    if (HR = S_OK) and (assigned (Storage)) then begin
      Commit;
      E.Storage := Storage;
      FCache.AddObject (W, E);
      result := E;
    end else begin
      E.free;
      result := nil;
    end;
  finally
    FCriticalSection.Leave;
  end;
end;


function    TStationDatabase.BackupFile (const FileName: String): String;
// Renames an unreadable database file unchanged instead of deleting or
// overwriting it. The result is the new file name. If that fails, an exception
// is raised so that the file is never replaced.
const
  MethodName = 'BackupFile';
begin
  result := ChangeFileExt (FileName, '.pxdbak');
  if (not MoveFileUlf (FileName, result, true)) then begin
    raise Exception.CreateFmt (SErrorCannotSaveDatabase, [FileName]);
  end;
  DebOut (self, MethodName, FileName + ' -> ' + result);
end;


procedure   TStationDatabase.RemoveFromCache (P: TObject);
const
  MethodName = 'RemoveFromCache';
var
  I: Integer;
begin
  FCriticalSection.Enter;
  try
    I := FCache.IndexOfObject (P);
    if (I >= 0) then begin
      FCache.Delete (I);
    end else begin
    end;
  finally
    FCriticalSection.Leave;
  end;
end;


procedure   TStationDatabase.LockCache;
// Dieselbe Sperre wie Open, Add und RemoveFromCache (wiedereintrittsfähig).
begin
  FCriticalSection.Enter;
end;


procedure   TStationDatabase.UnlockCache;
begin
  FCriticalSection.Leave;
end;


function    TStationDatabase.EnumPwds (StationDatabaseEntry: IStationDatabaseEntry; List: TStringList): Boolean;
const
  MethodName = 'EnumPwds';

type
  TStatArray = Array[0..8191] of TSTATSTG;

var
  Enum: IEnumSTATSTG;
  Stats: TStatArray;
  I, N, L: LongInt;
  Malloc: IMalloc;
  Storage: IStorage;
  S: WideString;
  P: PWideChar;
  R: HResult;

begin


  if (assigned (StationDatabaseEntry)) then begin
    Storage := StationDatabaseEntry.Storage;
  end else begin
    Storage := nil;
  end;

  List.Sorted := false;
  List.Clear;

  if (assigned (Storage)) then begin
    CoGetMalloc (1, Malloc);
    R := Storage.EnumElements (0, nil, 0, Enum);
    if (R = S_OK) and (assigned (Enum)) then begin
      Enum.Reset;
      N := High (TStatArray) - Low(TStatArray) + 1;
      repeat
        Enum.Next (N, Stats, @L);
        for I := Low(TStatArray) to Low(TStatArray) + L - 1 do begin
          P := Stats[I].pwcsName;
          if (assigned (P)) and (P[0] <> #0) then begin
            S := string (WideString (P));
            if (Length (S) >= 1) then begin
              if (S[1] = 'P') then begin
                List.Add (S);
              end;
            end;
          end;
          Malloc.Free (Stats[I].pwcsName);
        end;
      until (L <> N);
    end;
    result := true;
  end else begin
    result := false;
  end;


end;


procedure   TStationDatabase.DoCheck (FileName: String);
// The Windows version copies the compound file station by station here, to repair
// and compact it. On macOS the database is a folder with one file per value: a
// damaged value does not affect the others, and there is nothing to compact.
begin
end;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


end.

