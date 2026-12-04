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


unit PanelUlfU;

{$mode delphi}{$H+}

interface


uses
  LCLIntf, LCLType, SysUtils, Classes, Controls, ExtCtrls;


type
  TThemeMode = (tmDefault, tmNoPaint);

  // macOS port: a plain panel. ThemeMode only exists for the form files.
  TPanelUlf = class (TPanel)
  private
    FThemeMode: TThemeMode;
    FLocked: Boolean;
  public
    constructor Create (AOwner: TComponent); override;
  published
    property    ThemeMode: TThemeMode read FThemeMode write FThemeMode default tmDefault;
    property    Locked: Boolean read FLocked write FLocked default false;
  end;


implementation


constructor TPanelUlf.Create (AOwner: TComponent);
begin
  inherited;
  Caption := '';
end;


end.
