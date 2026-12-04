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


unit ComboBoxUlfU;

{$mode delphi}{$H+}

interface


uses
  LCLIntf, LCLType, SysUtils, Classes, Graphics, Controls, Forms, Dialogs, StdCtrls;


type
  TOnComplete = procedure (Sender: TObject; var Text: String; var CompleteWith: string; var Finish: Boolean) of object;

  TComboBoxUlf = class (TComboBox)
  private
    FComplete: Boolean;
    FKey: Word;
    FOnComplete: TOnComplete;
    FExtendedUI: Boolean;
    FCompleting: Boolean;
  public
    OldHintHidePause: Integer;
    constructor Create (aOwner: TComponent); override;
  protected
    procedure   KeyDown (var Key: Word; Shift: TShiftState); override;
    procedure   Change; override;
  published
    property    Complete: Boolean read FComplete write FComplete;
    property    OnComplete: TOnComplete read FOnComplete write FOnComplete;
    property    CharCase;
    property    ExtendedUI: Boolean read FExtendedUI write FExtendedUI default false;
  end;


implementation


constructor TComboBoxUlf.Create (aOwner: TComponent);
begin
  inherited Create (aOwner);
  FComplete := true;
  FKey := 0;
  FExtendedUI := false;
  // completion is done here (OnComplete), not by the LCL
  AutoComplete := false;
end;


procedure   TComboBoxUlf.KeyDown (var Key: Word; Shift: TShiftState);
begin
  FKey := Key;
  inherited KeyDown (Key, Shift);
end;


procedure   TComboBoxUlf.Change;
var
  S, T, W: string;
  I, N: Integer;
  Finish: Boolean;
begin
  if (FComplete) and (not FCompleting) and (Style in [csDropDown, csSimple]) and (FKey <> 0)
  and (FKey <> VK_DELETE) and (FKey <> VK_BACK) then begin
    Finish := false;
    T := Text;
    N := Length (T);
    S := '';
    if (SelStart >= N) then begin
      if (assigned (FOnComplete)) then begin
        FOnComplete (self, T, S, Finish);
      end;
      if (not Finish) then begin
        for I := 0 to Items.Count - 1 do begin
          W := Items.Strings[I];
          if (AnsiCompareText (T, Copy (W, 1, N)) = 0) then begin
            S := Copy (W, N + 1, MaxInt);
            Finish := true;
            break;
          end;
        end;
      end;
      if (Finish) and (S <> '') then begin
        FCompleting := true;
        try
          Text := T + S;
          SelStart := N;
          SelLength := Length (S);
        finally
          FCompleting := false;
        end;
      end;
    end;
  end;
  inherited Change;
end;


end.
