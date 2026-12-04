//
//  PAXON Packet Radio Terminal - macOS port
//
//  Stand-in for OLE structured storage (IStorage/IStream), which the station
//  database uses on Windows. A storage is a directory, a stream is a file in it.
//  Only the part of the interfaces that Paxon calls is implemented.
//
//  SPDX-License-Identifier: MIT
//  PAXON is licensed under the MIT License; see LICENSE.md in the project root.
//

unit PaxStorage;

{$mode delphi}{$H+}

interface

uses
  Classes, SysUtils;

const
  S_OK    = HResult (0);
  S_FALSE = HResult (1);
  E_FAIL  = HResult ($80004005);

  STG_E_INVALIDFUNCTION    = HResult ($80030001);
  STG_E_FILENOTFOUND       = HResult ($80030002);
  STG_E_PATHNOTFOUND       = HResult ($80030003);
  STG_E_TOOMANYOPENFILES   = HResult ($80030004);
  STG_E_ACCESSDENIED       = HResult ($80030005);
  STG_E_INSUFFICIENTMEMORY = HResult ($80030008);
  STG_E_INVALIDPOINTER     = HResult ($80030009);
  STG_E_FILEALREADYEXISTS  = HResult ($80030050);
  STG_E_INVALIDNAME        = HResult ($800300FC);
  STG_E_INVALIDFLAG        = HResult ($800300FF);
  STG_E_INVALIDHEADER      = HResult ($800300FB);
  STG_E_OLDFORMAT          = HResult ($80030104);
  STG_E_OLDDLL             = HResult ($80030105);
  STG_E_DOCFILECORRUPT     = HResult ($80030109);

  STGM_DIRECT           = $00000000;
  STGM_READ             = $00000000;
  STGM_WRITE            = $00000001;
  STGM_READWRITE        = $00000002;
  STGM_SHARE_EXCLUSIVE  = $00000010;
  STGM_CREATE           = $00001000;
  STGM_FAILIFTHERE      = $00000000;

  STGC_DEFAULT = 0;
  STGMOVE_MOVE = 0;
  STATFLAG_DEFAULT = 0;
  STATFLAG_NONAME = 1;

  STGTY_STORAGE = 1;
  STGTY_STREAM = 2;

type
  PLongInt = ^LongInt;

  TStatStg = record
    pwcsName: PWideChar;      // allocated with GetMem; free via IMalloc.Free
    dwType: LongInt;
    cbSize: Int64;
  end;
  PStatStg = ^TStatStg;

  IMalloc = interface
    ['{3F6E1A20-5B7C-4E0B-9B10-50A1C0000001}']
    procedure Free (P: Pointer);
  end;

  IStream = interface
    ['{3F6E1A20-5B7C-4E0B-9B10-50A1C0000002}']
    function Read (pv: Pointer; cb: LongInt; pcbRead: PLongInt): HResult;
    function Write (pv: Pointer; cb: LongInt; pcbWritten: PLongInt): HResult;
    function Stat (out statstg: TStatStg; grfStatFlag: LongInt): HResult;
    function SetSize (NewSize: Int64): HResult;
    function Commit (grfCommitFlags: LongInt): HResult;
  end;

  IEnumSTATSTG = interface
    ['{3F6E1A20-5B7C-4E0B-9B10-50A1C0000003}']
    function Next (celt: LongInt; out elt; pceltFetched: PLongInt): HResult;
    function Reset: HResult;
  end;

  IStorage = interface
    ['{3F6E1A20-5B7C-4E0B-9B10-50A1C0000004}']
    function CreateStream (pwcsName: PWideChar; grfMode: LongInt; reserved1, reserved2: LongInt; out stm: IStream): HResult;
    function OpenStream (pwcsName: PWideChar; reserved1: Pointer; grfMode: LongInt; reserved2: LongInt; out stm: IStream): HResult;
    function CreateStorage (pwcsName: PWideChar; grfMode: LongInt; reserved1, reserved2: LongInt; out stg: IStorage): HResult;
    function OpenStorage (pwcsName: PWideChar; const stgPriority: IStorage; grfMode: LongInt; snbExclude: Pointer;
                          reserved: LongInt; out stg: IStorage): HResult;
    function DestroyElement (pwcsName: PWideChar): HResult;
    function MoveElementTo (pwcsName: PWideChar; const stgDest: IStorage; pwcsNewName: PWideChar; grfFlags: LongInt): HResult;
    function EnumElements (reserved1: LongInt; reserved2: Pointer; reserved3: LongInt; out enm: IEnumSTATSTG): HResult;
    function Commit (grfCommitFlags: LongInt): HResult;
    function Path: String;
  end;

function    StgIsStorageFile (pwcsName: PWideChar): HResult;
function    StgOpenStorage (pwcsName: PWideChar; const stgPriority: IStorage; grfMode: LongInt; snbExclude: Pointer;
                            reserved: LongInt; out stgOpen: IStorage): HResult;
function    StgCreateDocfile (pwcsName: PWideChar; grfMode: LongInt; reserved: LongInt; out stgOpen: IStorage): HResult;
function    CoGetMalloc (dwMemContext: LongInt; out Malloc: IMalloc): HResult;
function    Succeeded (R: HResult): Boolean;
function    Failed (R: HResult): Boolean;

implementation

uses
  FileUtil, LazFileUtils;

type
  TMallocImpl = class (TInterfacedObject, IMalloc)
    procedure Free (P: Pointer);
  end;

  TStreamImpl = class (TInterfacedObject, IStream)
  private
    FStream: TFileStream;
  public
    constructor Create (aStream: TFileStream);
    destructor  Destroy; override;
    function Read (pv: Pointer; cb: LongInt; pcbRead: PLongInt): HResult;
    function Write (pv: Pointer; cb: LongInt; pcbWritten: PLongInt): HResult;
    function Stat (out statstg: TStatStg; grfStatFlag: LongInt): HResult;
    function SetSize (NewSize: Int64): HResult;
    function Commit (grfCommitFlags: LongInt): HResult;
  end;

  TEnumImpl = class (TInterfacedObject, IEnumSTATSTG)
  private
    FNames: TStringList;     // Objects[]: STGTY_...
    FPos: Integer;
  public
    constructor Create (const aDir: String);
    destructor  Destroy; override;
    function Next (celt: LongInt; out elt; pceltFetched: PLongInt): HResult;
    function Reset: HResult;
  end;

  TStorageImpl = class (TInterfacedObject, IStorage)
  private
    FDir: String;    // with trailing delimiter
  public
    constructor Create (const aDir: String);
    function CreateStream (pwcsName: PWideChar; grfMode: LongInt; reserved1, reserved2: LongInt; out stm: IStream): HResult;
    function OpenStream (pwcsName: PWideChar; reserved1: Pointer; grfMode: LongInt; reserved2: LongInt; out stm: IStream): HResult;
    function CreateStorage (pwcsName: PWideChar; grfMode: LongInt; reserved1, reserved2: LongInt; out stg: IStorage): HResult;
    function OpenStorage (pwcsName: PWideChar; const stgPriority: IStorage; grfMode: LongInt; snbExclude: Pointer;
                          reserved: LongInt; out stg: IStorage): HResult;
    function DestroyElement (pwcsName: PWideChar): HResult;
    function MoveElementTo (pwcsName: PWideChar; const stgDest: IStorage; pwcsNewName: PWideChar; grfFlags: LongInt): HResult;
    function EnumElements (reserved1: LongInt; reserved2: Pointer; reserved3: LongInt; out enm: IEnumSTATSTG): HResult;
    function Commit (grfCommitFlags: LongInt): HResult;
    function Path: String;
  end;


// Element names may contain any character; file names may not.
function    EncodeName (const W: WideString): String;
var
  S: String;
  I: Integer;
begin
  S := UTF8Encode (W);
  Result := '';
  for I := 1 to Length (S) do begin
    if (S[I] in ['/', ':', '%', #0..#31]) or ((I = 1) and (S[I] = '.')) then begin
      Result := Result + '%' + IntToHex (Ord (S[I]), 2);
    end else begin
      Result := Result + S[I];
    end;
  end;
end;


function    DecodeName (const S: String): WideString;
var
  T: String;
  I: Integer;
begin
  T := '';
  I := 1;
  while (I <= Length (S)) do begin
    if (S[I] = '%') and (I + 2 <= Length (S)) then begin
      T := T + Chr (StrToIntDef ('$' + Copy (S, I + 1, 2), Ord ('?')));
      Inc (I, 3);
    end else begin
      T := T + S[I];
      Inc (I);
    end;
  end;
  Result := UTF8Decode (T);
end;


function    Succeeded (R: HResult): Boolean;
begin
  Result := (R >= 0);
end;


function    Failed (R: HResult): Boolean;
begin
  Result := (R < 0);
end;


procedure   TMallocImpl.Free (P: Pointer);
begin
  if (P <> nil) then FreeMem (P);
end;


function    CoGetMalloc (dwMemContext: LongInt; out Malloc: IMalloc): HResult;
begin
  Malloc := TMallocImpl.Create;
  Result := S_OK;
end;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


constructor TStreamImpl.Create (aStream: TFileStream);
begin
  inherited Create;
  FStream := aStream;
end;


destructor  TStreamImpl.Destroy;
begin
  FStream.Free;
  inherited;
end;


function    TStreamImpl.Read (pv: Pointer; cb: LongInt; pcbRead: PLongInt): HResult;
var
  N: LongInt;
begin
  try
    N := FStream.Read (pv^, cb);
    if (pcbRead <> nil) then pcbRead^ := N;
    if (N = cb) then Result := S_OK else Result := S_FALSE;
  except
    if (pcbRead <> nil) then pcbRead^ := 0;
    Result := E_FAIL;
  end;
end;


function    TStreamImpl.Write (pv: Pointer; cb: LongInt; pcbWritten: PLongInt): HResult;
var
  N: LongInt;
begin
  try
    N := FStream.Write (pv^, cb);
    if (pcbWritten <> nil) then pcbWritten^ := N;
    if (N = cb) then Result := S_OK else Result := E_FAIL;
  except
    if (pcbWritten <> nil) then pcbWritten^ := 0;
    Result := E_FAIL;
  end;
end;


function    TStreamImpl.Stat (out statstg: TStatStg; grfStatFlag: LongInt): HResult;
begin
  statstg.pwcsName := nil;
  statstg.dwType := STGTY_STREAM;
  try
    statstg.cbSize := FStream.Size;
    Result := S_OK;
  except
    statstg.cbSize := 0;
    Result := E_FAIL;
  end;
end;


function    TStreamImpl.SetSize (NewSize: Int64): HResult;
begin
  try
    FStream.Size := NewSize;
    Result := S_OK;
  except
    Result := E_FAIL;
  end;
end;


function    TStreamImpl.Commit (grfCommitFlags: LongInt): HResult;
begin
  Result := S_OK;
end;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


constructor TEnumImpl.Create (const aDir: String);
var
  SR: TSearchRec;
begin
  inherited Create;
  FNames := TStringList.Create;
  if (FindFirst (aDir + '*', faAnyFile, SR) = 0) then begin
    try
      repeat
        if (SR.Name <> '') and (SR.Name[1] <> '.') then begin
          if ((SR.Attr and faDirectory) <> 0) then begin
            FNames.AddObject (SR.Name, TObject (PtrInt (STGTY_STORAGE)));
          end else begin
            FNames.AddObject (SR.Name, TObject (PtrInt (STGTY_STREAM)));
          end;
        end;
      until (FindNext (SR) <> 0);
    finally
      FindClose (SR);
    end;
  end;
  FPos := 0;
end;


destructor  TEnumImpl.Destroy;
begin
  FNames.Free;
  inherited;
end;


function    TEnumImpl.Next (celt: LongInt; out elt; pceltFetched: PLongInt): HResult;
var
  P: PStatStg;
  N, L: LongInt;
  W: WideString;
begin
  P := @elt;
  N := 0;
  while (N < celt) and (FPos < FNames.Count) do begin
    W := DecodeName (FNames[FPos]);
    L := (Length (W) + 1) * SizeOf (WideChar);
    GetMem (P^.pwcsName, L);
    FillChar (P^.pwcsName^, L, 0);
    if (Length (W) > 0) then Move (W[1], P^.pwcsName^, Length (W) * SizeOf (WideChar));
    P^.dwType := PtrInt (FNames.Objects[FPos]);
    P^.cbSize := 0;
    Inc (P);
    Inc (N);
    Inc (FPos);
  end;
  if (pceltFetched <> nil) then pceltFetched^ := N;
  if (N = celt) then Result := S_OK else Result := S_FALSE;
end;


function    TEnumImpl.Reset: HResult;
begin
  FPos := 0;
  Result := S_OK;
end;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


constructor TStorageImpl.Create (const aDir: String);
begin
  inherited Create;
  FDir := IncludeTrailingPathDelimiter (aDir);
end;


function    TStorageImpl.Path: String;
begin
  Result := FDir;
end;


function    TStorageImpl.CreateStream (pwcsName: PWideChar; grfMode: LongInt; reserved1, reserved2: LongInt; out stm: IStream): HResult;
var
  F: String;
begin
  stm := nil;
  F := FDir + EncodeName (pwcsName);
  if ((grfMode and STGM_CREATE) = 0) and (FileExists (F)) then begin
    Result := STG_E_FILEALREADYEXISTS;
    exit;
  end;
  try
    stm := TStreamImpl.Create (TFileStream.Create (F, fmCreate));
    Result := S_OK;
  except
    Result := STG_E_ACCESSDENIED;
  end;
end;


function    TStorageImpl.OpenStream (pwcsName: PWideChar; reserved1: Pointer; grfMode: LongInt; reserved2: LongInt; out stm: IStream): HResult;
var
  F: String;
begin
  stm := nil;
  F := FDir + EncodeName (pwcsName);
  if (not FileExists (F)) then begin
    Result := STG_E_FILENOTFOUND;
    exit;
  end;
  try
    stm := TStreamImpl.Create (TFileStream.Create (F, fmOpenReadWrite or fmShareDenyNone));
    Result := S_OK;
  except
    Result := STG_E_ACCESSDENIED;
  end;
end;


function    TStorageImpl.CreateStorage (pwcsName: PWideChar; grfMode: LongInt; reserved1, reserved2: LongInt; out stg: IStorage): HResult;
var
  D: String;
begin
  stg := nil;
  D := FDir + EncodeName (pwcsName);
  if (DirectoryExists (D)) then begin
    if ((grfMode and STGM_CREATE) = 0) then begin
      Result := STG_E_FILEALREADYEXISTS;
      exit;
    end;
    DeleteDirectory (D, true);     // keep the directory, drop its contents
  end;
  if (ForceDirectories (D)) then begin
    stg := TStorageImpl.Create (D);
    Result := S_OK;
  end else begin
    Result := STG_E_ACCESSDENIED;
  end;
end;


function    TStorageImpl.OpenStorage (pwcsName: PWideChar; const stgPriority: IStorage; grfMode: LongInt; snbExclude: Pointer;
                                      reserved: LongInt; out stg: IStorage): HResult;
var
  D: String;
begin
  stg := nil;
  D := FDir + EncodeName (pwcsName);
  if (DirectoryExists (D)) then begin
    stg := TStorageImpl.Create (D);
    Result := S_OK;
  end else begin
    Result := STG_E_FILENOTFOUND;
  end;
end;


function    TStorageImpl.DestroyElement (pwcsName: PWideChar): HResult;
var
  F: String;
begin
  F := FDir + EncodeName (pwcsName);
  if (DirectoryExists (F)) then begin
    if (DeleteDirectory (F, false)) then Result := S_OK else Result := STG_E_ACCESSDENIED;
  end else if (FileExists (F)) then begin
    if (SysUtils.DeleteFile (F)) then Result := S_OK else Result := STG_E_ACCESSDENIED;
  end else begin
    Result := STG_E_FILENOTFOUND;
  end;
end;


function    TStorageImpl.MoveElementTo (pwcsName: PWideChar; const stgDest: IStorage; pwcsNewName: PWideChar; grfFlags: LongInt): HResult;
var
  F, T: String;
begin
  F := FDir + EncodeName (pwcsName);
  T := stgDest.Path + EncodeName (pwcsNewName);
  if (not (FileExists (F) or DirectoryExists (F))) then begin
    Result := STG_E_FILENOTFOUND;
  end else if (FileExists (T) or DirectoryExists (T)) and (not SameFileName (F, T)) then begin
    Result := STG_E_FILEALREADYEXISTS;
  end else if (RenameFile (F, T)) then begin
    Result := S_OK;
  end else begin
    Result := STG_E_ACCESSDENIED;
  end;
end;


function    TStorageImpl.EnumElements (reserved1: LongInt; reserved2: Pointer; reserved3: LongInt; out enm: IEnumSTATSTG): HResult;
begin
  enm := TEnumImpl.Create (FDir);
  Result := S_OK;
end;


function    TStorageImpl.Commit (grfCommitFlags: LongInt): HResult;
begin
  // Every change goes to the file system at once.
  Result := S_OK;
end;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


function    StgIsStorageFile (pwcsName: PWideChar): HResult;
var
  F: String;
begin
  F := UTF8Encode (WideString (pwcsName));
  if (DirectoryExists (F)) then begin
    Result := S_OK;
  end else if (FileExists (F)) then begin
    Result := S_FALSE;                // a file, e.g. a database of the Windows version
  end else begin
    Result := STG_E_FILENOTFOUND;
  end;
end;


function    StgOpenStorage (pwcsName: PWideChar; const stgPriority: IStorage; grfMode: LongInt; snbExclude: Pointer;
                            reserved: LongInt; out stgOpen: IStorage): HResult;
var
  F: String;
begin
  stgOpen := nil;
  F := UTF8Encode (WideString (pwcsName));
  if (DirectoryExists (F)) then begin
    stgOpen := TStorageImpl.Create (F);
    Result := S_OK;
  end else begin
    Result := STG_E_FILENOTFOUND;
  end;
end;


function    StgCreateDocfile (pwcsName: PWideChar; grfMode: LongInt; reserved: LongInt; out stgOpen: IStorage): HResult;
var
  F: String;
begin
  stgOpen := nil;
  F := UTF8Encode (WideString (pwcsName));
  if (DirectoryExists (F)) then begin
    if ((grfMode and STGM_CREATE) = 0) then begin
      Result := STG_E_FILEALREADYEXISTS;
      exit;
    end;
    DeleteDirectory (F, true);
  end;
  if (ForceDirectories (F)) then begin
    stgOpen := TStorageImpl.Create (F);
    Result := S_OK;
  end else begin
    Result := STG_E_ACCESSDENIED;
  end;
end;


end.
