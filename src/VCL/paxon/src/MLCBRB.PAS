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


unit MLCBRB;

{$mode delphi}{$H+}

interface


uses
  SysUtils, Classes, Controls, StdCtrls;


type
  // Check box and radio button with a caption of several lines. macOS port:
  // the native controls do that themselves; MultiLine only exists for the form files.
  TMultiCheckBox = class (TCheckBox)
  private
    fMultiLine: Boolean;
  public
    constructor Create (AOwner: TComponent); override;
  published
    property MultiLine: Boolean read fMultiLine write fMultiLine default True;
  end;

  TMultiRadioButton = class (TRadioButton)
  private
    fMultiLine: Boolean;
  public
    constructor Create (AOwner: TComponent); override;
  published
    property MultiLine: Boolean read fMultiLine write fMultiLine default True;
  end;


implementation


constructor TMultiCheckBox.Create (AOwner: TComponent);
begin
  inherited Create (AOwner);
  fMultiLine := True;
  AutoSize := false;
end;


constructor TMultiRadioButton.Create (AOwner: TComponent);
begin
  inherited Create (AOwner);
  fMultiLine := True;
  AutoSize := false;
end;


end.
