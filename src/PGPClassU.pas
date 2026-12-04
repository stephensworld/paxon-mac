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


unit PGPClassU;

{$mode delphi}{$H+}

interface


uses
  Classes, SysUtils, InterfacesU;


//
//  macOS port: the Windows version signs and checks messages through the DLLs of
//  the PGP 6.5.8 SDK. They do not exist on macOS, so PGP is not available here:
//  creating TPGP raises an exception, which the callers treat as "PGP not installed".
//

type
  pPGPKey = Pointer;

  EPGPNotAvailable = class (Exception);

  TPGP = class
  private
    FVersion: string;
  public
    constructor create;
    property    Version: string read FVersion write FVersion;
    function    GetPrivateKeys (SL: TStrings): Integer;
    function    Sign (aKey: pPGPKey; aPassPhrase: string; aComment: string; Source: PChar; SourceSize: Cardinal; Dest: PChar;
                      DestSize: Cardinal): Integer;
    function    CheckPassword (aKey: pPGPKey; aPassPhrase: string): Boolean;
    function    CheckSignature (Data: PChar; Len: Integer): string;
  end;


implementation


constructor TPGP.create;
begin
  inherited create;
  raise EPGPNotAvailable.Create ('PGP is not available in the macOS version of Paxon.');
end;


function    TPGP.GetPrivateKeys (SL: TStrings): Integer;
begin
  SL.Clear;
  Result := -1;
end;


function    TPGP.Sign (aKey: pPGPKey; aPassPhrase: string; aComment: string; Source: PChar; SourceSize: Cardinal; Dest: PChar;
                       DestSize: Cardinal): Integer;
begin
  Result := 0;
end;


function    TPGP.CheckPassword (aKey: pPGPKey; aPassPhrase: string): Boolean;
begin
  Result := false;
end;


function    TPGP.CheckSignature (Data: PChar; Len: Integer): string;
begin
  Result := '';
end;


end.
