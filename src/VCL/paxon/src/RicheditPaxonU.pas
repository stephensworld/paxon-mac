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


unit RicheditPaxonU;

{$mode delphi}{$H+}

interface


uses
  LCLIntf, LCLType, SysUtils, Classes, Graphics, Controls, Forms, Dialogs, StdCtrls;


type
  TSendTextEvent = procedure (Sender: TObject; Text: String) of object;

  // The input editor. Return sends the paragraph the caret is in.
  // macOS port: based on the native text view (TMemo) instead of the Windows
  // rich edit control; sent text is therefore not shown in another colour.
  TRichEditPaxon = class (TMemo)
  private
    FOnSendText: TSendTextEvent;
    FColorNewText: TColor;
    FColorSentText: TColor;
    FPlainText: Boolean;
    FHideScrollBars: Boolean;
    procedure   SetColorNewText (const Value: TColor);
    // Paragraph around the caret: B..E are positions in W (0-based, E exclusive)
    procedure   Paragraph (out W: UnicodeString; out B, E: Integer);
  protected
    procedure   KeyDown (var Key: Word; Shift: TShiftState); override;
    procedure   KeyPress (var Key: Char); override;
  public
    constructor Create (AOwner: TComponent); override;
    function    TextRange (FromPos, ToPos: Integer): String;
    procedure   ShowSelection (TheValue: Boolean);
  published
    property    OnSendText: TSendTextEvent read FOnSendText write FOnSendText;
    property    ColorNewText: TColor read FColorNewText write SetColorNewText;
    property    ColorSentText: TColor read FColorSentText write FColorSentText;
    property    PlainText: Boolean read FPlainText write FPlainText default true;
    property    HideScrollBars: Boolean read FHideScrollBars write FHideScrollBars default true;
  end;


implementation


constructor TRichEditPaxon.Create (AOwner: TComponent);
begin
  inherited Create (AOwner);
  FPlainText := true;
  FHideScrollBars := true;
  WantReturns := true;
  WantTabs := true;
  ScrollBars := ssAutoVertical;
end;


procedure   TRichEditPaxon.SetColorNewText (const Value: TColor);
begin
  FColorNewText := Value;
  Font.Color := Value;
end;


procedure   TRichEditPaxon.Paragraph (out W: UnicodeString; out B, E: Integer);
var
  P: Integer;
begin
  W := UTF8Decode (Text);
  P := SelStart;
  if (P > Length (W)) then P := Length (W);
  B := P;
  while (B > 0) and (W[B] <> #10) and (W[B] <> #13) do Dec (B);
  E := P;
  while (E < Length (W)) and (W[E + 1] <> #10) and (W[E + 1] <> #13) do Inc (E);
end;


function    TRichEditPaxon.TextRange (FromPos, ToPos: Integer): String;
var
  W: UnicodeString;
begin
  W := UTF8Decode (Text);
  Result := UTF8Encode (Copy (W, FromPos + 1, ToPos - FromPos));
end;


procedure   TRichEditPaxon.ShowSelection (TheValue: Boolean);
begin
end;


procedure   TRichEditPaxon.KeyDown (var Key: Word; Shift: TShiftState);
var
  W: UnicodeString;
  B, E: Integer;
  S: String;
  Ctrl, ShiftKey: Boolean;
begin
  Ctrl := (ssCtrl in Shift);
  ShiftKey := (ssShift in Shift);

  case Key of

    VK_RETURN: begin
      if (not Ctrl) or (Ctrl and ShiftKey) then begin
        Paragraph (W, B, E);
        S := UTF8Encode (Copy (W, B + 1, E - B));
        if (E >= Length (W)) then begin
          // last paragraph: start a new one
          SelStart := Length (W);
          SelLength := 0;
          SelText := LineEnding;
        end else begin
          // go to the start of the next paragraph
          Inc (E);
          if (W[E] = #13) and (E < Length (W)) and (W[E + 1] = #10) then Inc (E);
          SelStart := E;
          SelLength := 0;
        end;
        Key := 0;
        if (assigned (FOnSendText)) then begin
          if (ShiftKey and Ctrl) then FOnSendText (self, S) else FOnSendText (self, S + #13);
        end;
      end else begin
        // Ctrl+Return: new line without sending
        SelText := LineEnding;
        Key := 0;
      end;
    end;

    VK_TAB: begin
      Key := 0;
      if (ShiftKey) and (Owner is TCustomForm) then TCustomForm (Owner).SelectNext (self, false, true);
    end;

    Ord ('A') .. Ord ('Z'): begin
      if (Ctrl) and (not (ssAlt in Shift)) and (not (ssMeta in Shift)) then begin
        // Ctrl+Shift+letter enters a control character in the notation ^X
        if (ShiftKey) then SelText := '^' + Chr (Key);
        Key := 0;
      end else begin
        inherited KeyDown (Key, Shift);
      end;
    end;

    else begin
      inherited KeyDown (Key, Shift);
    end;

  end;
end;


procedure   TRichEditPaxon.KeyPress (var Key: Char);
begin
  if (Key in [#13, #26, #9]) then Key := #0;
  inherited KeyPress (Key);
end;


end.
