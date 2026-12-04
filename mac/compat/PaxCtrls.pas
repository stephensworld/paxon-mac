//
//  PAXON Packet Radio Terminal - macOS port
//
//  SPDX-License-Identifier: MIT
//  PAXON is licensed under the MIT License; see LICENSE.md in the project root.
//
//  Group box and page control with the inner measures the forms were laid out for.
//  The native controls of macOS have much wider margins around their contents, so
//  the contents of the dialogs would not fit. List this unit last in a uses clause:
//  its classes replace those of StdCtrls and ComCtrls.
//

unit PaxCtrls;

{$mode delphi}{$H+}


interface

uses
  Classes, SysUtils, Types, LCLType, LCLIntf, LMessages, LResources, Controls, Graphics, Forms, StdCtrls, ComCtrls;

const
  // where the contents of a group box begin (Windows: 2 and 15 pixels, enlarged as the forms are)
  GroupBoxInsetLeft = 3;
  GroupBoxInsetTop = 18;

type

  TGroupBox = class (TCustomControl)
  protected
    procedure   Paint; override;
    procedure   TextChanged; override;
  public
    constructor Create (aOwner: TComponent); override;
  published
    property    Align;
    property    Anchors;
    property    Caption;
    property    Color;
    property    Constraints;
    property    Enabled;
    property    Font;
    property    ParentColor;
    property    ParentFont;
    property    ParentShowHint;
    property    ShowHint;
    property    TabOrder;
    property    TabStop;
    property    Visible;
  end;

  TPageControl = class;

  TTabSheet = class (TCustomControl)
  private
    FTabVisible: Boolean;
    FImageIndex: Integer;
    function    GetPageControl: TPageControl;
    function    GetPageIndex: Integer;
    procedure   SetTabVisible (Value: Boolean);
  protected
    procedure   TextChanged; override;
  public
    constructor Create (aOwner: TComponent); override;
    property    PageControl: TPageControl read GetPageControl;
    property    PageIndex: Integer read GetPageIndex;
  published
    property    Caption;
    property    Enabled;
    property    Font;
    property    ImageIndex: Integer read FImageIndex write FImageIndex default 0;
    property    ParentFont;
    property    TabVisible: Boolean read FTabVisible write SetTabVisible default true;
  end;

  TTabChangingEvent = procedure (Sender: TObject; var AllowChange: Boolean) of object;

  TPageControl = class (TCustomControl)
  private
    FActivePage: TTabSheet;
    FOnChange: TNotifyEvent;
    FOnChanging: TTabChangingEvent;
    FTabRects: array of TRect;
    FTabSheets: array of TTabSheet;       // the sheets of FTabRects
    function    GetPage (Index: Integer): TTabSheet;
    function    GetPageCount: Integer;
    function    GetActivePageIndex: Integer;
    procedure   SetActivePageIndex (Value: Integer);
    procedure   SetActivePage (Value: TTabSheet);
    procedure   LayoutTabs;
    procedure   ShowActive;
    function    SheetRect: TRect;
  protected
    procedure   Paint; override;
    procedure   Resize; override;
    procedure   Loaded; override;
    procedure   MouseDown (Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure   KeyDown (var Key: Word; Shift: TShiftState); override;
    procedure   DoEnter; override;
    procedure   DoExit; override;
    procedure   Notification (aComponent: TComponent; Operation: TOperation); override;
  public
    procedure   Relayout;
    constructor Create (aOwner: TComponent); override;
    procedure   SheetsChanged;
    // user action: asks OnChanging, then switches and calls OnChange
    procedure   SelectPage (Sheet: TTabSheet);
    property    Pages [Index: Integer]: TTabSheet read GetPage;
    property    PageCount: Integer read GetPageCount;
    property    ActivePageIndex: Integer read GetActivePageIndex write SetActivePageIndex;
  published
    property    ActivePage: TTabSheet read FActivePage write SetActivePage;
    property    Align;
    property    Anchors;
    property    Enabled;
    property    Font;
    property    ParentFont;
    property    ParentShowHint;
    property    ShowHint;
    property    TabOrder;
    property    TabStop default true;
    property    Visible;
    property    OnChange: TNotifyEvent read FOnChange write FOnChange;
    property    OnChanging: TTabChangingEvent read FOnChanging write FOnChanging;
  end;


implementation

const
  TabHeight = 26;
  SheetMargin = 5;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


constructor TGroupBox.Create (aOwner: TComponent);
begin
  inherited;
  ControlStyle := ControlStyle + [csAcceptsControls] - [csOpaque];
  SetInitialBounds (0, 0, 185, 105);
  ParentColor := true;
  TabStop := false;
end;


procedure   TGroupBox.TextChanged;
begin
  inherited;
  Invalidate;
end;


procedure   TGroupBox.Paint;
var
  H, W: Integer;
  S: String;
begin
  Canvas.Font := Font;
  S := StringReplace (Caption, '&', '', [rfReplaceAll]);
  H := Canvas.TextHeight ('Mg');
  Canvas.Brush.Style := bsClear;
  Canvas.Pen.Style := psSolid;
  Canvas.Pen.Color := clSilver;
  Canvas.RoundRect (0, H div 2, ClientWidth, ClientHeight, 8, 8);
  if (S <> '') then begin
    W := Canvas.TextWidth (S);
    Canvas.Brush.Style := bsSolid;
    Canvas.Brush.Color := GetRGBColorResolvingParent;
    Canvas.FillRect (Rect (8, 0, 8 + W + 8, H));
    Canvas.Brush.Style := bsClear;
    if (Enabled) then Canvas.Font.Color := clWindowText else Canvas.Font.Color := clGrayText;
    Canvas.TextOut (12, 0, S);
  end;
end;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


constructor TTabSheet.Create (aOwner: TComponent);
begin
  inherited;
  ControlStyle := ControlStyle + [csAcceptsControls] - [csOpaque];
  FTabVisible := true;
  ParentColor := true;
  TabStop := false;
  Visible := false;
end;


function    TTabSheet.GetPageControl: TPageControl;
begin
  if (Parent is TPageControl) then Result := TPageControl (Parent) else Result := nil;
end;


function    TTabSheet.GetPageIndex: Integer;
var
  P: TPageControl;
  I: Integer;
begin
  Result := -1;
  P := GetPageControl;
  if (P = nil) then exit;
  for I := 0 to P.PageCount - 1 do begin
    if (P.Pages[I] = self) then Result := I;
  end;
end;


procedure   TTabSheet.SetTabVisible (Value: Boolean);
begin
  if (Value <> FTabVisible) then begin
    FTabVisible := Value;
    if (GetPageControl <> nil) then GetPageControl.SheetsChanged;
  end;
end;


procedure   TTabSheet.TextChanged;
begin
  inherited;
  if (GetPageControl <> nil) then GetPageControl.SheetsChanged;
end;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


constructor TPageControl.Create (aOwner: TComponent);
begin
  inherited;
  ControlStyle := ControlStyle - [csOpaque, csAcceptsControls];
  SetInitialBounds (0, 0, 289, 193);
  ParentColor := true;
  TabStop := true;
end;


procedure   TPageControl.Notification (aComponent: TComponent; Operation: TOperation);
begin
  inherited;
  if (Operation = opRemove) and (aComponent = FActivePage) then FActivePage := nil;
end;


function    TPageControl.GetPageCount: Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to ControlCount - 1 do begin
    if (Controls[I] is TTabSheet) then Inc (Result);
  end;
end;


function    TPageControl.GetPage (Index: Integer): TTabSheet;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to ControlCount - 1 do begin
    if (Controls[I] is TTabSheet) then begin
      if (Index = 0) then begin
        Result := TTabSheet (Controls[I]);
        exit;
      end;
      Dec (Index);
    end;
  end;
end;


function    TPageControl.GetActivePageIndex: Integer;
begin
  if (FActivePage = nil) then Result := -1 else Result := FActivePage.PageIndex;
end;


procedure   TPageControl.SetActivePageIndex (Value: Integer);
begin
  SetActivePage (GetPage (Value));
end;


procedure   TPageControl.SetActivePage (Value: TTabSheet);
begin
  if (Value <> nil) and (Value.Parent <> self) then exit;
  FActivePage := Value;
  if (not (csLoading in ComponentState)) then ShowActive;
end;


function    TPageControl.SheetRect: TRect;
begin
  Result := Rect (SheetMargin, TabHeight + SheetMargin, ClientWidth - SheetMargin, ClientHeight - SheetMargin);
end;


procedure   TPageControl.ShowActive;
var
  I: Integer;
  R: TRect;
  S: TTabSheet;
begin
  if (FActivePage = nil) and (PageCount > 0) then FActivePage := Pages[0];
  R := SheetRect;
  for I := 0 to PageCount - 1 do begin
    S := Pages[I];
    S.BoundsRect := R;
    S.Visible := (S = FActivePage);
  end;
  LayoutTabs;
  Invalidate;
end;


procedure   TPageControl.Relayout;
begin
  ShowActive;
end;


procedure   TPageControl.SheetsChanged;
begin
  if (csLoading in ComponentState) or (csDestroying in ComponentState) then exit;
  LayoutTabs;
  Invalidate;
end;


procedure   TPageControl.Loaded;
begin
  inherited;
  ShowActive;
end;


procedure   TPageControl.Resize;
begin
  inherited;
  if (not (csLoading in ComponentState)) then ShowActive;
end;


procedure   TPageControl.LayoutTabs;
// The tabs side by side; if they do not fit, they share the width.
var
  I, N, X, W, Total, Pad: Integer;
  S: TTabSheet;
  Bmp: TBitmap;
  Widths: array of Integer;
begin
  N := 0;
  SetLength (FTabSheets, PageCount);
  for I := 0 to PageCount - 1 do begin
    S := Pages[I];
    if (S.TabVisible) then begin
      FTabSheets[N] := S;
      Inc (N);
    end;
  end;
  SetLength (FTabSheets, N);
  SetLength (FTabRects, N);
  SetLength (Widths, N);
  if (N = 0) then exit;
  Bmp := TBitmap.Create;
  try
    Bmp.SetSize (4, 4);
    Bmp.Canvas.Font := Font;
    Pad := 22;
    repeat
      Total := 0;
      for I := 0 to N - 1 do begin
        Widths[I] := Bmp.Canvas.TextWidth (StringReplace (FTabSheets[I].Caption, '&', '', [rfReplaceAll])) + Pad;
        Inc (Total, Widths[I]);
      end;
      Dec (Pad, 4);
    until (Total <= ClientWidth - 2 * SheetMargin) or (Pad < 6);
  finally
    Bmp.Free;
  end;
  X := SheetMargin;
  for I := 0 to N - 1 do begin
    W := Widths[I];
    if (Total > ClientWidth - 2 * SheetMargin) and (Total > 0) then W := Int64 (W) * (ClientWidth - 2 * SheetMargin) div Total;
    FTabRects[I] := Rect (X, 2, X + W, TabHeight);
    Inc (X, W);
  end;
end;


procedure   TPageControl.Paint;
var
  I, W: Integer;
  R: TRect;
  S: String;
begin
  if (Length (FTabRects) <> Length (FTabSheets)) or ((Length (FTabRects) = 0) and (PageCount > 0)) then LayoutTabs;
  Canvas.Font := Font;
  // frame of the sheet
  Canvas.Brush.Style := bsClear;
  Canvas.Pen.Style := psSolid;
  Canvas.Pen.Color := clSilver;
  Canvas.RoundRect (0, TabHeight - 1, ClientWidth, ClientHeight, 8, 8);
  for I := 0 to High (FTabRects) do begin
    R := FTabRects[I];
    if (FTabSheets[I] = FActivePage) then begin
      Canvas.Brush.Style := bsSolid;
      if (Focused) then Canvas.Brush.Color := clHighlight else Canvas.Brush.Color := clSilver;
      Canvas.Pen.Style := psClear;
      Canvas.RoundRect (R.Left + 1, R.Top + 1, R.Right, R.Bottom - 3, 8, 8);
      Canvas.Pen.Style := psSolid;
      if (Focused) then Canvas.Font.Color := clHighlightText else Canvas.Font.Color := clBlack;
    end else begin
      if (Enabled) and (FTabSheets[I].Enabled) then Canvas.Font.Color := clWindowText else Canvas.Font.Color := clGrayText;
    end;
    Canvas.Brush.Style := bsClear;
    S := StringReplace (FTabSheets[I].Caption, '&', '', [rfReplaceAll]);
    W := Canvas.TextWidth (S);
    InflateRect (R, -2, 0);
    Canvas.TextRect (R, R.Left + (R.Right - R.Left - W) div 2, R.Top + (R.Bottom - 3 - R.Top - Canvas.TextHeight (S)) div 2 + 1, S);
  end;
end;


procedure   TPageControl.SelectPage (Sheet: TTabSheet);
var
  Allow: Boolean;
begin
  if (Sheet = nil) or (Sheet = FActivePage) or (not Sheet.Enabled) then exit;
  Allow := true;
  if (assigned (FOnChanging)) then FOnChanging (self, Allow);
  if (not Allow) then exit;
  SetActivePage (Sheet);
  if (assigned (FOnChange)) then FOnChange (self);
end;


procedure   TPageControl.MouseDown (Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  I: Integer;
begin
  inherited;
  if (Button <> mbLeft) then exit;
  for I := 0 to High (FTabRects) do begin
    if (PtInRect (FTabRects[I], Point (X, Y))) then begin
      if (CanFocus) then SetFocus;
      SelectPage (FTabSheets[I]);
      exit;
    end;
  end;
end;


procedure   TPageControl.KeyDown (var Key: Word; Shift: TShiftState);
var
  I, N: Integer;
begin
  inherited;
  if (Key <> VK_LEFT) and (Key <> VK_RIGHT) then exit;
  N := -1;
  for I := 0 to High (FTabSheets) do begin
    if (FTabSheets[I] = FActivePage) then N := I;
  end;
  if (Key = VK_LEFT) then Dec (N) else Inc (N);
  if (N >= 0) and (N <= High (FTabSheets)) then SelectPage (FTabSheets[N]);
  Key := 0;
end;


procedure   TPageControl.DoEnter;
begin
  inherited;
  Invalidate;
end;


procedure   TPageControl.DoExit;
begin
  inherited;
  Invalidate;
end;


initialization

  // properties of the tabs of the VCL page control that have no meaning here
  RegisterPropertyToSkip (TPageControl, 'RaggedRight', 'VCL', '');
  RegisterPropertyToSkip (TPageControl, 'TabHeight', 'VCL', '');
  RegisterPropertyToSkip (TPageControl, 'TabWidth', 'VCL', '');
  RegisterPropertyToSkip (TPageControl, 'TabPosition', 'VCL', '');
  RegisterPropertyToSkip (TPageControl, 'MultiLine', 'VCL', '');
  RegisterPropertyToSkip (TPageControl, 'HotTrack', 'VCL', '');
  RegisterPropertyToSkip (TPageControl, 'Images', 'VCL', '');
  RegisterPropertyToSkip (TPageControl, 'Style', 'VCL', '');
  RegisterPropertyToSkip (TPageControl, 'TabIndex', 'VCL', '');

end.
