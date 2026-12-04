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


unit MemoUlfU;

{$mode delphi}{$H+}

interface


uses
  LCLIntf, LCLType, Classes, SysUtils, Controls, StdCtrls;


type
  TMemoUlf = class (TMemo)
  private
    FDigitsOnly: Boolean;
    FAutoSelect: Boolean;
    procedure   SetDigitsOnly (const Value: Boolean);
  protected
    procedure   KeyDown (var Key: Word; Shift: TShiftState); override;
    procedure   KeyPress (var Key: Char); override;
    procedure   UTF8KeyPress (var UTF8Key: TUTF8Char); override;
    procedure   DoEnter; override;
  published
    property    DigitsOnly: Boolean read FDigitsOnly write SetDigitsOnly;
    property    AutoSelect: Boolean read FAutoSelect write FAutoSelect default false;
  end;


implementation


procedure   TMemoUlf.SetDigitsOnly (const Value: Boolean);
var
  S, T: string;
  N: Integer;
begin
  FDigitsOnly := Value;
  if (not (csLoading in ComponentState)) and
     (not (csDesigning in ComponentState)) and
     (not (csReading in ComponentState)) then begin
    if FDigitsOnly then begin
      S := Text;
      T := '';
      for N := 1 to Length (S) do begin
        if (S[N] in ['0'..'9']) then T := T + S[N];
      end;
      Text := T;
    end;
  end;
end;


procedure   TMemoUlf.DoEnter;
begin
  inherited;
  if (FAutoSelect) then SelectAll;
end;


procedure   TMemoUlf.KeyPress (var Key: Char);
begin
  if (FDigitsOnly) then begin
    if not (Key in ['0'..'9', #8]) then Key := #0;
  end;
  inherited KeyPress (Key); // OnKeyPress
end;


procedure   TMemoUlf.UTF8KeyPress (var UTF8Key: TUTF8Char);
begin
  if (FDigitsOnly) and (Length (UTF8Key) > 1) then UTF8Key := '';
  inherited UTF8KeyPress (UTF8Key);
end;


procedure   TMemoUlf.KeyDown (var Key: Word; Shift: TShiftState);
begin
  // Ctrl+Shift+letter enters a control character in the notation ^X
  if (Key >= Ord ('A')) and (Key <= Ord ('Z')) and (ssCtrl in Shift) and (ssShift in Shift) and (not (ssAlt in Shift)) then begin
    SelText := '^' + Chr (Key);
    Key := 0;
  end else begin
    inherited KeyDown (Key, Shift);
  end;
end;


end.
