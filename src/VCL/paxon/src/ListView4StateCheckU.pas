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


unit ListView4StateCheckU;

{$mode delphi}{$H+}

interface


uses
  LCLIntf, LCLType, SysUtils, Classes, Graphics, Controls, Forms, Dialogs, ComCtrls;


type
  // List view with check boxes. The Windows version shows four states with state
  // images; the macOS port uses the native check boxes (states 0 and 1).
  TListView4State = class (TListView)
  private
    FAllowGrayed: Boolean;
  public
    constructor Create (AOwner: TComponent); override;
  published
    property    AllowGrayed: Boolean read FAllowGrayed write FAllowGrayed;
  end;

function    ItemState (LI: TListItem): Integer;
procedure   SetItemState (LI: TListItem; State: Integer);


implementation


constructor TListView4State.Create (AOwner: TComponent);
begin
  inherited;
  Checkboxes := true;
end;


function    ItemState (LI: TListItem): Integer;
begin
  if (LI.Checked) then Result := 1 else Result := 0;
end;


procedure   SetItemState (LI: TListItem; State: Integer);
begin
  LI.Checked := (State <> 0);
end;


end.
