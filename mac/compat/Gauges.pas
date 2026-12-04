//
//  PAXON Packet Radio Terminal - macOS port
//
//  SPDX-License-Identifier: MIT
//  PAXON is licensed under the MIT License; see LICENSE.md in the project root.
//
//  Stand-ins for two controls of the main window: the progress bar (TGauge of the
//  Delphi samples) and the status bar with panels (TTBXStatusBar of the TBX library).
//

unit Gauges;

{$mode delphi}{$H+}


interface

uses
  Classes, SysUtils, Types, LCLType, LCLIntf, LMessages, Controls, Graphics, Forms, ExtCtrls;

type

  TGauge = class (TGraphicControl)
  private
    FProgress, FMinValue, FMaxValue: Integer;
    FBackColor, FForeColor: TColor;
    FShowText: Boolean;
    FBorderStyle: TBorderStyle;
    procedure   SetProgress (Value: Integer);
    procedure   SetBackColor (Value: TColor);
    procedure   SetForeColor (Value: TColor);
  protected
    procedure   Paint; override;
  public
    constructor Create (aOwner: TComponent); override;
  published
    property    Align;
    property    Anchors;
    property    BackColor: TColor read FBackColor write SetBackColor default clBtnFace;
    property    BorderStyle: TBorderStyle read FBorderStyle write FBorderStyle default bsSingle;
    property    Color;
    property    ForeColor: TColor read FForeColor write SetForeColor default clHighlight;
    property    MinValue: Integer read FMinValue write FMinValue default 0;
    property    MaxValue: Integer read FMaxValue write FMaxValue default 100;
    property    ParentColor;
    property    Progress: Integer read FProgress write SetProgress default 0;
    property    ShowText: Boolean read FShowText write FShowText default true;
    property    Visible;
  end;

  TTextTruncation = (twNone, twEndEllipsis, twPathEllipsis);

  TTBXStatusBar = class;

  TTBXStatusPanel = class (TCollectionItem)
  private
    FSize, FMaxSize, FStretchPriority, FTag: Integer;
    FAlignment: TAlignment;
    FCaption, FHint: String;
    FControl: TControl;
    FFramed: Boolean;
    FTextTruncation: TTextTruncation;
    procedure   SetCaption (const Value: String);
    procedure   SetSize (Value: Integer);
  public
    Bounds: TRect;      // set by the layout of the status bar
    constructor Create (aCollection: TCollection); override;
  published
    property    Alignment: TAlignment read FAlignment write FAlignment default taLeftJustify;
    property    Caption: String read FCaption write SetCaption;
    property    Control: TControl read FControl write FControl;
    property    Framed: Boolean read FFramed write FFramed default true;
    property    Hint: String read FHint write FHint;
    property    MaxSize: Integer read FMaxSize write FMaxSize default 0;
    property    Size: Integer read FSize write SetSize default 50;
    property    StretchPriority: Integer read FStretchPriority write FStretchPriority default 0;
    property    Tag: Integer read FTag write FTag default 0;
    property    TextTruncation: TTextTruncation read FTextTruncation write FTextTruncation default twNone;
  end;

  TTBXStatusPanels = class (TOwnedCollection)
  private
    function    GetItem (Index: Integer): TTBXStatusPanel;
  protected
    procedure   Update (Item: TCollectionItem); override;
  public
    property    Items [Index: Integer]: TTBXStatusPanel read GetItem; default;
  end;

  TTBXStatusBar = class (TCustomControl)
  private
    FPanels: TTBXStatusPanels;
    FUseSystemFont: Boolean;
    procedure   SetPanels (Value: TTBXStatusPanels);
    procedure   CMHintShow (var Message: TCMHintShow); message CM_HINTSHOW;
  protected
    procedure   Paint; override;
    procedure   Resize; override;
    procedure   Loaded; override;
  public
    constructor Create (aOwner: TComponent); override;
    destructor  Destroy; override;
    procedure   Layout;
    function    PanelAt (X: Integer): TTBXStatusPanel;
  published
    property    Align default alBottom;
    property    Font;
    property    Panels: TTBXStatusPanels read FPanels write SetPanels;
    property    ParentFont;
    property    ParentShowHint;
    property    ShowHint;
    property    UseSystemFont: Boolean read FUseSystemFont write FUseSystemFont default true;
    property    Visible;
  end;


implementation


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


constructor TGauge.Create (aOwner: TComponent);
begin
  inherited;
  FMaxValue := 100;
  FBackColor := clBtnFace;
  FForeColor := clHighlight;
  FShowText := true;
  FBorderStyle := bsSingle;
  SetInitialBounds (0, 0, 100, 16);
end;


procedure   TGauge.SetProgress (Value: Integer);
begin
  if (Value < FMinValue) then Value := FMinValue;
  if (Value > FMaxValue) then Value := FMaxValue;
  if (Value <> FProgress) then begin
    FProgress := Value;
    Invalidate;
  end;
end;


procedure   TGauge.SetBackColor (Value: TColor);
begin
  FBackColor := Value;
  Invalidate;
end;


procedure   TGauge.SetForeColor (Value: TColor);
begin
  FForeColor := Value;
  Invalidate;
end;


procedure   TGauge.Paint;
var
  R: TRect;
  W: Integer;
  S: String;
begin
  R := ClientRect;
  Canvas.Pen.Style := psClear;
  Canvas.Brush.Style := bsSolid;
  if (FBackColor <> clBtnFace) then begin
    Canvas.Brush.Color := FBackColor;
    Canvas.FillRect (R);
  end else begin
    Canvas.Brush.Color := clBtnShadow;
    Canvas.FrameRect (R);
  end;
  if (FBorderStyle = bsSingle) then begin
    Canvas.Brush.Color := clBtnShadow;
    Canvas.FrameRect (R);
    InflateRect (R, -1, -1);
  end;
  if (FMaxValue > FMinValue) then begin
    W := Int64 (R.Right - R.Left) * (FProgress - FMinValue) div (FMaxValue - FMinValue);
    Canvas.Brush.Color := FForeColor;
    Canvas.FillRect (Rect (R.Left, R.Top, R.Left + W, R.Bottom));
  end;
  if (FShowText) then begin
    S := IntToStr (FProgress) + '%';
    Canvas.Brush.Style := bsClear;
    Canvas.Font := Font;
    Canvas.TextOut ((Width - Canvas.TextWidth (S)) div 2, (Height - Canvas.TextHeight (S)) div 2, S);
  end;
end;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


constructor TTBXStatusPanel.Create (aCollection: TCollection);
begin
  FSize := 50;
  FFramed := true;
  inherited;
end;


procedure   TTBXStatusPanel.SetCaption (const Value: String);
begin
  if (Value <> FCaption) then begin
    FCaption := Value;
    Changed (false);
  end;
end;


procedure   TTBXStatusPanel.SetSize (Value: Integer);
begin
  if (Value <> FSize) then begin
    FSize := Value;
    Changed (true);
  end;
end;


function    TTBXStatusPanels.GetItem (Index: Integer): TTBXStatusPanel;
begin
  Result := TTBXStatusPanel (inherited Items[Index]);
end;


procedure   TTBXStatusPanels.Update (Item: TCollectionItem);
var
  Bar: TTBXStatusBar;
begin
  Bar := TTBXStatusBar (GetOwner);
  if (Bar = nil) or (csDestroying in Bar.ComponentState) or (csLoading in Bar.ComponentState) then exit;
  if (Item = nil) then Bar.Layout;
  Bar.Invalidate;
end;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


constructor TTBXStatusBar.Create (aOwner: TComponent);
begin
  inherited;
  ControlStyle := ControlStyle + [csAcceptsControls, csOpaque];
  FPanels := TTBXStatusPanels.Create (self, TTBXStatusPanel);
  FUseSystemFont := true;
  Align := alBottom;
  Height := 22;
end;


destructor  TTBXStatusBar.Destroy;
begin
  FreeAndNil (FPanels);
  inherited;
end;


procedure   TTBXStatusBar.SetPanels (Value: TTBXStatusPanels);
begin
  FPanels.Assign (Value);
end;


procedure   TTBXStatusBar.Loaded;
begin
  inherited;
  if (Height < 22) then Height := 22;
  Layout;
end;


procedure   TTBXStatusBar.Resize;
begin
  inherited;
  if (FPanels <> nil) and (not (csLoading in ComponentState)) then Layout;
  Invalidate;
end;


procedure   TTBXStatusBar.Layout;
// Panels from left to right in their sizes; the panel with the highest stretch
// priority gets what is left of the width.

  // the sizes are meant for Tahoma 8; the system font of macOS needs more room
  function    PanelWidth (P: TTBXStatusPanel): Integer;
  begin
    if (P.Control <> nil) then Result := P.Size else Result := (P.Size * 14) div 10;
  end;

var
  I, X, Fixed, Stretch, W: Integer;
  P: TTBXStatusPanel;
begin
  Fixed := 0;
  Stretch := -1;
  for I := 0 to FPanels.Count - 1 do begin
    P := FPanels[I];
    if (P.StretchPriority > 0) and ((Stretch < 0) or (P.StretchPriority > FPanels[Stretch].StretchPriority)) then Stretch := I;
  end;
  for I := 0 to FPanels.Count - 1 do begin
    if (I <> Stretch) then Inc (Fixed, PanelWidth (FPanels[I]));
  end;
  X := 0;
  for I := 0 to FPanels.Count - 1 do begin
    P := FPanels[I];
    W := PanelWidth (P);
    if (I = Stretch) then begin
      W := ClientWidth - Fixed;
      if (W < 40) then W := 40;
    end;
    P.Bounds := Rect (X, 0, X + W, ClientHeight);
    if (P.Control <> nil) then begin
      P.Control.SetBounds (X + (W - P.Control.Width) div 2, (ClientHeight - P.Control.Height) div 2, P.Control.Width,
                           P.Control.Height);
    end;
    Inc (X, W);
  end;
end;


function    TTBXStatusBar.PanelAt (X: Integer): TTBXStatusPanel;
var
  I: Integer;
begin
  for I := 0 to FPanels.Count - 1 do begin
    Result := FPanels[I];
    if (X >= Result.Bounds.Left) and (X < Result.Bounds.Right) then exit;
  end;
  Result := nil;
end;


procedure   TTBXStatusBar.CMHintShow (var Message: TCMHintShow);
var
  P: TTBXStatusPanel;
begin
  P := PanelAt (Message.HintInfo^.CursorPos.X);
  if (P <> nil) and (P.Hint <> '') then begin
    Message.HintInfo^.HintStr := P.Hint;
    Message.HintInfo^.CursorRect := P.Bounds;
    Message.Result := 0;
  end else begin
    Message.Result := 1;
  end;
end;


procedure   TTBXStatusBar.Paint;
var
  I, X, W: Integer;
  P: TTBXStatusPanel;
  R: TRect;
  S: String;
begin
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := clBtnFace;
  Canvas.FillRect (ClientRect);
  Canvas.Pen.Style := psSolid;
  Canvas.Pen.Color := clBtnShadow;
  Canvas.Line (0, 0, ClientWidth, 0);
  Canvas.Font := Font;
  Canvas.Font.Color := clBtnText;
  Canvas.Brush.Style := bsClear;
  for I := 0 to FPanels.Count - 1 do begin
    P := FPanels[I];
    R := P.Bounds;
    if (P.Framed) and (I > 0) then Canvas.Line (R.Left, 4, R.Left, ClientHeight - 3);
    if (P.Control <> nil) or (P.Caption = '') then continue;
    InflateRect (R, -5, 0);
    S := P.Caption;
    W := Canvas.TextWidth (S);
    if (W > R.Right - R.Left) then begin
      // shorten: at the end, or in the middle for paths
      while (Length (S) > 1) and (Canvas.TextWidth (S + '…') > R.Right - R.Left) do begin
        if (P.TextTruncation = twPathEllipsis) then Delete (S, 1, 1) else SetLength (S, Length (S) - 1);
        // do not cut a UTF-8 sequence
        if (P.TextTruncation = twPathEllipsis) then begin
          while (S <> '') and ((Ord (S[1]) and $C0) = $80) do Delete (S, 1, 1);
        end else begin
          while (S <> '') and ((Ord (S[Length (S)]) and $C0) = $80) do SetLength (S, Length (S) - 1);
          if (S <> '') and (Ord (S[Length (S)]) >= $C0) then SetLength (S, Length (S) - 1);
        end;
      end;
      if (P.TextTruncation = twPathEllipsis) then S := '…' + S else S := S + '…';
      W := Canvas.TextWidth (S);
    end;
    case P.Alignment of
      taCenter: X := R.Left + (R.Right - R.Left - W) div 2;
      taRightJustify: X := R.Right - W;
      else X := R.Left;
    end;
    if (X < R.Left) then X := R.Left;
    Canvas.TextRect (R, X, (ClientHeight - Canvas.TextHeight (S)) div 2 + 1, S);
  end;
end;


initialization

  RegisterClasses ([TGauge, TTBXStatusBar]);

end.
