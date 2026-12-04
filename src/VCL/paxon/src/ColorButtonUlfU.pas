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


unit ColorButtonUlfU;

{$mode delphi}{$H+}

interface


uses
  LCLIntf, LCLType, Classes, Controls, Forms, Graphics, StdCtrls, ExtCtrls;


type
  // A button that shows a colour. macOS port: drawn by the control itself,
  // native buttons cannot be owner-drawn.
  TColorButtonUlf = class (TCustomControl)
  private
    FColor: TColor;
    FDown: Boolean;
    procedure   SetColor (Value: TColor);
  protected
    procedure   Paint; override;
    procedure   MouseDown (Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure   MouseUp (Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure   KeyDown (var Key: Word; Shift: TShiftState); override;
    procedure   DoEnter; override;
    procedure   DoExit; override;
  public
    constructor Create (AOwner: TComponent); override;
  published
    property    Color: TColor read FColor write SetColor;
    property    Caption;
    property    Enabled;
    property    TabOrder;
    property    TabStop default true;
    property    Visible;
    property    ShowHint;
    property    ParentShowHint;
    property    OnClick;
  end;


implementation


constructor TColorButtonUlf.Create (AOwner: TComponent);
begin
  inherited Create (AOwner);
  ControlStyle := ControlStyle + [csClickEvents];
  TabStop := true;
  Width := 31;
  Height := 23;
  FColor := clWhite;
end;


procedure   TColorButtonUlf.SetColor (Value: TColor);
begin
  if (FColor <> Value) then begin
    FColor := Value;
    Invalidate;
  end;
end;


procedure   TColorButtonUlf.Paint;
var
  R: TRect;
begin
  R := ClientRect;
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := FColor;
  if (Focused) then Canvas.Pen.Color := clHighlight else Canvas.Pen.Color := clGrayText;
  if (FDown) or (Focused) then Canvas.Pen.Width := 2 else Canvas.Pen.Width := 1;
  InflateRect (R, -2, -2);
  Canvas.RoundRect (R.Left, R.Top, R.Right, R.Bottom, 6, 6);
  Canvas.Pen.Width := 1;
end;


procedure   TColorButtonUlf.MouseDown (Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited;
  if (Button = mbLeft) then begin
    if (CanFocus) then SetFocus;
    FDown := true;
    Invalidate;
  end;
end;


procedure   TColorButtonUlf.MouseUp (Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  FDown := false;
  Invalidate;
  inherited;
end;


procedure   TColorButtonUlf.KeyDown (var Key: Word; Shift: TShiftState);
begin
  inherited;
  if (Key = VK_SPACE) or (Key = VK_RETURN) then begin
    Key := 0;
    Click;
  end;
end;


procedure   TColorButtonUlf.DoEnter;
begin
  inherited;
  Invalidate;
end;


procedure   TColorButtonUlf.DoExit;
begin
  inherited;
  Invalidate;
end;


end.
