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


unit ConsoleU;

{$mode delphi}{$H+}


interface


uses
  LCLIntf, LCLType, Types, PaxWin, LMessages, Messages, Classes, Controls, Forms, Graphics, SysUtils, ClipBrd, ExtCtrls, StdCtrls, ImgList;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


const
  ExtraBytesPerLine = 20;
  MaxCols = 255; // TLineHeader.Length is a Byte


type

  EConsole = Exception;


  TConsole = class;


  TConsoleLineBreak = (CRLF, CR, LF);


  THintType = (htText, htGutter, htOther);
  TScrollState = (ssTop, ssMiddle, ssBottom);


  TOnHint = function (Sender: TConsole; HintType: THintType; XT, YT: Integer): AnsiString of object;
  TOnGutterClick = procedure (Sender: TConsole; Line: Integer) of object;


  PFileHeader = ^TFileHeader;
  TFileHeader = packed record
    Signature: array[0..63] of AnsiChar;
    FormatVersion: Cardinal;
    Cols: Integer;
    Rows: Integer;
    FirstLine: Integer;   // First visible line in circular buffer
    Cursor: TPoint;       // Cursor location
    LastAbsNo: Cardinal;
  end;


  PLineHeader = ^TLineHeader;
  TLineHeader = packed record
    AbsNo: Cardinal;
    Time: Cardinal;
    Length: Byte;
    LineType: Byte;
    ImageIndex: Byte;
    EOLColor: Byte;
  end;


  TConsole = class (TCustomControl)
  private

    FScrollState: TScrollState;
    FFocused: Boolean;
    FFont: TFont;
    FDrawFont: TFont;                 // FFont with a font that exists on this system
    FScrollBar: TScrollBar;
    FScrolling: Boolean;
    FCaretShown: Boolean;
    FDirty: Boolean;                  // buffer changed since it was last written to the file
    FSelectTimer, FHintTimer, FHintHideTimer, FSaveTimer: TTimer;
    FCols: Integer;
    FRows: Integer;
    FLineBreak: TConsoleLineBreak;
    FTextColor: Cardinal;
    FVPalette: Array[0..15] of Cardinal;
    FHPalette: Array[0..15] of Cardinal;
    FRange: TPoint;                   // Scroll bar ranges
    FOrigin: TPoint;                  // Client/scroll origin
    FClientSize: TPoint;              // Number of visible whole cells
    FCharSize: TPoint;                // Character cell size
    FCharAscent: Integer;             // Baseline location (for caret)
    FOverhang: Integer;               // Extra space needed for chars
    FCaret: TPoint;

    FActive: Boolean;
    FTextBuffer: PAnsiChar;
    FBuffer: PAnsiChar;
    FFileHeader: PFileHeader;
    FFileName: AnsiString;
    FVirtualMemory: Boolean;
    FSelection: TRect;
    FSelectionAnchor: TPoint;
    FMousePos: TPoint;
    FWheelRemainder: Integer;              // not yet scrolled remainder of small mouse wheel steps (pixels)
    FShowDOS: Boolean;

    FDragsText: Boolean;
    DragStartingPoint: TPoint;

    FHintPos: TPoint;
    FHintWindow: THintWindow;

    FOnHint: TOnHint;
    FOnGutterClick: TOnGutterClick;

    FGutterWidth: Integer;
    FGutterColor: TColor;
    FGutterLineColor: TColor;
    FListbackgroundColor: TColor;

    FGutterImages: TCustomImageList;

    procedure   DoFontChanged (Sender: TObject);
    procedure   ResizeBuffer;
    procedure   RecalibrateFont;
    procedure   RecalcSizeAndRange;
    procedure   ShowText (L, R: Integer);
    procedure   WriteBuf (aText: PAnsiChar; aTextLen: Cardinal);
    procedure   SetScrollbars;
    procedure   SetCols (N: Integer);
    procedure   SetRows (N: Integer);
    procedure   SetFont (F: TFont);
    function    GetVPalette (Ind: Integer): Cardinal;
    procedure   SetVPalette (Ind: Integer; const TheValue: Cardinal);
    function    GetHPalette (Ind: Integer): Cardinal;
    procedure   SetHPalette (Ind: Integer; const TheValue: Cardinal);
    function    GetTextColorIndex: Integer;
    procedure   SetTextColorIndex (const TheValue: Integer);
    procedure   DoScroll (Which, Action, Thumb: Integer);
    procedure   SetVertScrollPos;
    function    GetActive: Boolean;
    procedure   SetActive (const Value: Boolean);
    function    GetFileName: AnsiString;
    procedure   SetFileName (const Value: AnsiString);
    function    GetVirtualMemory: Boolean;
    procedure   SetVirtualMemory (const Value: Boolean);
    procedure   ModifySelection (X, Y: Integer);
    function    IsPosInSelection (X, Y: Integer): Boolean;
    procedure   SetShowDOS (const Value: Boolean);
    procedure   HandleHint;
    procedure   DestroyHint;
    procedure   InitColors;
    function    GetCursorX: Integer;
    function    GetCursorY: Integer;
    procedure   UpdateCaretPos;
    procedure   ApplicationDeactivate (Sender: TObject);
    procedure   InvalidateLine (Y: Integer);
    function    GetCaretX: Integer;
    procedure   SetCaretX (const Value: Integer);
    function    GetCaretY: Integer;
    procedure   SetCaretY (const Value: Integer);
    procedure   SetGutterImages (Value: TCustomImageList);

    procedure   ScrollBarScroll (Sender: TObject; ScrollCode: TScrollCode; var ScrollPos: Integer);
    procedure   SelectTimerTimer (Sender: TObject);
    procedure   HintTimerTimer (Sender: TObject);
    procedure   HintHideTimerTimer (Sender: TObject);
    procedure   SaveTimerTimer (Sender: TObject);
    procedure   SaveBuffer;
    function    TextWidthPx: Integer;
    procedure   DrawCells (P: PAnsiChar; Count, X, Y: Integer);
    procedure   InvalidateArea (R: PRect);

  protected

    procedure   SetParent (AParent: TWinControl); override;
    procedure   CreateWnd; override;
    procedure   DestroyWnd; override;
    procedure   Resize; override;
    procedure   DoEnter; override;
    procedure   DoExit; override;
    procedure   SetName (const NewName: TComponentName); override;
    procedure   Paint; override;
    procedure   KeyPress (var Key: AnsiChar); override;
    procedure   MouseDown (Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure   MouseUp   (Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure   MouseMove (Shift: TShiftState; X, Y: Integer); override;
    function    DoMouseWheel (Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean; override;
    procedure   Loaded; override;
    procedure   VisibleChanging; override;
    procedure   Notification (AComponent: TComponent; Operation: TOperation); override;

  public

    constructor Create (AOwner: TComponent); override;
    destructor  Destroy; override;
    procedure   WriteChar (Ch: AnsiChar);
    procedure   WriteFill (X, Y: Integer; Ch: AnsiChar; Count: Cardinal);
    procedure   WriteString (const S: AnsiString);
    procedure   ClrEol;
    procedure   CursorTo (X, Y: Integer);
    procedure   ScrollTo (X, Y: Integer);
    procedure   TrackCursor;
    procedure   ShowCaret;
    procedure   HideCaret;
    procedure   ClrScr;
    function    SelectedText: AnsiString;
    function    IsSelectionContinued: Boolean;
    procedure   Unselect;
    function    ScreenPtrT (X, Y: Integer): PAnsiChar;
    function    ScreenPtrC (X, Y: Integer): PAnsiChar;
    function    ScreenPtrH (Y: Integer): PLineHeader;
    property    TextColor: Integer read GetTextColorIndex write SetTextColorIndex;
    property    VPalette [I: Integer]: Cardinal read GetVPalette write SetVPalette;
    property    HPalette [I: Integer]: Cardinal read GetHPalette write SetHPalette;
    property    CursorX: Integer read GetCursorX;
    property    CursorY: Integer read GetCursorY;
    property    CaretX: Integer read GetCaretX write SetCaretX;
    property    CaretY: Integer read GetCaretY write SetCaretY;
    property    ClientSize: TPoint read FClientSize;
    property    Selection: TRect read FSelection;
    procedure   SetGutterImageIndex (aIndex: Integer; aLine: Integer = -1);
    procedure   KeyDown (var Key: Word; Shift: TShiftState); override;

    procedure   ScrollPageUp;
    procedure   ScrollPageDown;
    procedure   ScrollLineUp;
    procedure   ScrollLineDown;
    procedure   ScrollTop;
    procedure   ScrollBottom;

    function    LastAbsNo: Cardinal;

    procedure   CopyToClipboard;
    // Text of the console (one byte per character) as UTF-8
    function    ToUTF8 (const S: AnsiString): String;

  published

    property    OnHint: TOnHint read FOnHint write FOnHint;
    property    OnGutterClick: TOnGutterClick read FOnGutterClick write FOnGutterClick;

    property    Align;
    property    ParentColor;
    property    Color;
    property    Font: TFont read FFont write SetFont;
    property    Cols: Integer read FCols write SetCols default 80;
    property    Rows: Integer read FRows write SetRows default 25;
    property    LineBreak: TConsoleLineBreak read FLineBreak write FLineBreak;
    property    Active: Boolean read GetActive write SetActive;
    property    FileName: AnsiString read GetFileName write SetFileName;
    property    VirtualMemory: Boolean read GetVirtualMemory write SetVirtualMemory;
    property    PopupMenu;
    property    ShowDOS: Boolean read FShowDOS write SetShowDOS;
    property    ShowHint;
    property    GutterWidth: Integer read FGutterWidth;
    property    GutterColor: TColor read FGutterColor;
    property    GutterLineColor: TColor read FGutterLineColor;
    property    GutterImages: TCustomImageList read FGutterImages write SetGutterImages;
    property    TabStop;
    property    TabOrder;
    property    OnEnter;
    property    OnContextPopup;

  end;




////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


implementation


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


const
  FormatVersion = $00000005;
  FileHeaderSignature = 'PaxonConsole. Copyright 2016 by Ulf Haueisen (ulf@paxon.app)'#13#10#26;


//
//  macOS port: the console keeps one byte per character, as it comes from the
//  radio channel. For display the bytes are taken as Windows-1252; with ShowDOS
//  the German umlauts of code page 437 are shown as umlauts as well.
//

const
  // Windows-1252, 0x80..0x9F (the rest equals Latin-1)
  CP1252High: array[$80..$9F] of Word = (
    $20AC, $00B7, $201A, $0192, $201E, $2026, $2020, $2021, $02C6, $2030, $0160, $2039, $0152, $00B7, $017D, $00B7,
    $00B7, $2018, $2019, $201C, $201D, $2022, $2013, $2014, $02DC, $2122, $0161, $203A, $0153, $00B7, $017E, $0178);

var
  // UTF-8 text for each byte, without and with ShowDOS
  CellText: array[Boolean, Byte] of String[4];


function    CodepointToUTF8 (U: Cardinal): String;
begin
  if (U < $80) then begin
    Result := Chr (U);
  end else if (U < $800) then begin
    Result := Chr ($C0 or (U shr 6)) + Chr ($80 or (U and $3F));
  end else begin
    Result := Chr ($E0 or (U shr 12)) + Chr ($80 or ((U shr 6) and $3F)) + Chr ($80 or (U and $3F));
  end;
end;


procedure   InitConvertTable;
const
  // code page 437: Ä Ö Ü ä ö ü ß
  DosCodes: array[0..6] of Byte = ($8E, $99, $9A, $84, $94, $81, $E1);
  DosChars: array[0..6] of Word = ($C4, $D6, $DC, $E4, $F6, $FC, $DF);
var
  B: Integer;
  U: Cardinal;
begin
  for B := 0 to 255 do begin
    if (B < 32) or (B = 127) then begin
      U := $20;
    end else if (B >= $80) and (B <= $9F) then begin
      U := CP1252High[B];
    end else begin
      U := B;
    end;
    CellText[false, B] := CodepointToUTF8 (U);
    CellText[true, B] := CellText[false, B];
  end;
  for B := 0 to 6 do CellText[true, DosCodes[B]] := CodepointToUTF8 (DosChars[B]);
end;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


// Scroll key definition record
type
  TScrollKey = packed record
    sKey: Byte;
    Ctrl: Boolean;
    SBar: Byte;
    Action: Byte;
  end;


function    Min (X, Y: Integer): Integer;
begin
  if X < Y then result := X else result := Y;
end;


function    Max (X, Y: Integer): Integer;
begin
  if X > Y then result := X else result := Y;
end;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


constructor TConsole.Create (AOwner: TComponent);
begin

  inherited Create (AOwner);

  Width := 209;
  Height := 129;
  ControlStyle := ControlStyle + [csClickEvents, csDoubleClicks, csOpaque] - [csCaptureMouse];
  FRows := 25;
  FCols := 80;

  FSelection := Rect (-1, -1, -1, -1);

  ParentColor := false;
  Color := clWindow;

  FFileName := '';
  FActive := false;

  FCharSize := Point (8, 16);

  FDrawFont := TFont.Create;
  FFont := TFont.Create;
  FFont.Name := 'Menlo';
  FFont.OnChange := DoFontChanged;

  FBuffer := nil;
  FTextBuffer := nil;
  FFileHeader := nil;

  FOrigin := Point (-1, -1);

  FScrollState := ssBottom;

  FHintWindow := nil;
  Hint := '';

  FGutterWidth := 14;

  FScrollBar := TScrollBar.Create (self);
  FScrollBar.Kind := sbVertical;
  FScrollBar.Align := alRight;
  FScrollBar.TabStop := false;
  FScrollBar.OnScroll := ScrollBarScroll;
  FScrollBar.Parent := self;

  FSelectTimer := TTimer.Create (self);
  FSelectTimer.Enabled := false;
  FSelectTimer.Interval := 20;
  FSelectTimer.OnTimer := SelectTimerTimer;
  FHintTimer := TTimer.Create (self);
  FHintTimer.Enabled := false;
  FHintTimer.OnTimer := HintTimerTimer;
  FHintHideTimer := TTimer.Create (self);
  FHintHideTimer.Enabled := false;
  FHintHideTimer.OnTimer := HintHideTimerTimer;
  FSaveTimer := TTimer.Create (self);
  FSaveTimer.Interval := 30000;
  FSaveTimer.OnTimer := SaveTimerTimer;

  Application.AddOnDeactivateHandler (ApplicationDeactivate);

  InitColors;

  Enabled := True;

end;


destructor  TConsole.Destroy;
begin

  Application.RemoveOnDeactivateHandler (ApplicationDeactivate);

  FCols := 0;
  FRows := 0;
  FActive := false;

  ResizeBuffer; // write the file, free memory

  DestroyHint;

  FFont.Free;
  FDrawFont.Free;

  inherited;

end;


procedure   TConsole.InitColors;

  function Mix (C1, C2: TColor; Part1: Double): TColor;
  begin
    C1 := ColorToRGB (C1);
    C2 := ColorToRGB (C2);
    Result := RGBToColor (Trunc (Red (C1) * Part1 + Red (C2) * (1 - Part1)),
                          Trunc (Green (C1) * Part1 + Green (C2) * (1 - Part1)),
                          Trunc (Blue (C1) * Part1 + Blue (C2) * (1 - Part1)));
  end;

begin
  VPalette[00] := RGBToColor ($7F, $00, $00);
  VPalette[01] := RGBToColor ($9F, $00, $00);
  VPalette[02] := RGBToColor ($BF, $00, $00);
  VPalette[03] := RGBToColor ($DF, $00, $00);
  VPalette[04] := RGBToColor ($FF, $00, $00);
  VPalette[05] := RGBToColor ($00, $7F, $00);
  VPalette[06] := RGBToColor ($00, $9F, $00);
  VPalette[07] := RGBToColor ($00, $BF, $00);
  VPalette[08] := RGBToColor ($00, $6F, $6F);
  VPalette[09] := RGBToColor ($5F, $5F, $5F);
  VPalette[10] := RGBToColor ($00, $00, $7F);
  VPalette[11] := RGBToColor ($00, $00, $9F);
  VPalette[12] := RGBToColor ($00, $00, $BF);
  VPalette[13] := RGBToColor ($00, $00, $DF);
  VPalette[14] := RGBToColor ($00, $00, $FF);
  VPalette[15] := RGBToColor ($00, $00, $00);
  FGutterLineColor := Mix (clBtnShadow, clBtnFace, 0.6);
  FGutterColor := Mix (clBtnHighlight, clBtnFace, 0.8);
  FListbackgroundColor := Mix (clBtnHighlight, clBtnFace, 0.4);
end;


procedure   TConsole.CreateWnd;
begin
  inherited;
  RecalibrateFont;
end;


procedure   TConsole.DestroyWnd;
begin
  FSelectTimer.Enabled := false;
  FHintTimer.Enabled := false;
  FHintHideTimer.Enabled := false;
  inherited;
end;


procedure   TConsole.InvalidateArea (R: PRect);
begin
  if (HandleAllocated) then InvalidateRect (Handle, R, false);
end;


// Writes the buffer to its file (history of the channel across restarts).
procedure   TConsole.SaveBuffer;
var
  S: TFileStream;
  Size: Cardinal;
begin
  FDirty := false;
  if (not assigned (FBuffer)) or (not FVirtualMemory) or (Length (FFileName) = 0) then exit;
  Size := Sizeof (TFileHeader) + Cardinal ((FFileHeader.Cols * 2 + ExtraBytesPerLine) * FFileHeader.Rows);
  try
    S := TFileStream.Create (FFileName, fmCreate);
    try
      S.WriteBuffer (FBuffer^, Size);
    finally
      S.Free;
    end;
  except
    // the history is a convenience; failing to write it must not stop the program
  end;
end;


procedure   TConsole.SaveTimerTimer (Sender: TObject);
begin
  if (FDirty) then SaveBuffer;
end;


procedure   TConsole.ResizeBuffer;
const
  MethodName = 'ResizeBuffer';

var
  BufferSize: Cardinal;
  FileHeaderSize: Cardinal;
  ClearMemory: Boolean;
  S: TFileStream;
  Header: TFileHeader;

begin

  FileHeaderSize := Sizeof (TFileHeader);

  if (assigned (FBuffer)) then begin
    SaveBuffer;
    FreeMem (FBuffer);
    FBuffer := nil;
  end;

  FTextBuffer := nil;
  FFileHeader := nil;

  ClearMemory := true;
  BufferSize := (FCols * 2 + ExtraBytesPerLine) * FRows;

  if (FCols > 0) and (FRows > 0) and (FActive) then begin

    GetMem (FBuffer, FileHeaderSize + BufferSize);

    if (FVirtualMemory) and (Length (FFileName) > 0) and (FileExists (FFileName)) then begin
      try
        S := TFileStream.Create (FFileName, fmOpenRead or fmShareDenyNone);
        try
          // A damaged or foreign file must not lead outside the buffer: the size
          // must match the layout, FirstLine must be a buffer line, Cols must match.
          if (S.Size = FileHeaderSize + BufferSize) and (S.Read (Header, FileHeaderSize) = Integer (FileHeaderSize))
          and (Header.FormatVersion = FormatVersion) and (Header.Rows = FRows) and (Header.Cols = FCols)
          and (Header.FirstLine >= 0) and (Header.FirstLine < FRows) then begin
            S.Position := 0;
            S.ReadBuffer (FBuffer^, FileHeaderSize + BufferSize);
            ClearMemory := false;
          end;
        finally
          S.Free;
        end;
      except
        ClearMemory := true;
      end;
    end;

    FFileHeader := Pointer(FBuffer);
    FTextBuffer := Pointer(FBuffer);
    Inc (FTextBuffer, FileHeaderSize);

    if (ClearMemory) then begin
      ClrScr;
    end;

    FFileHeader.FormatVersion := FormatVersion;
    FFileHeader.Cols := FCols;

    CursorTo (FFileHeader.Cursor.X, FFileHeader.Cursor.Y);

  end;

  if (HandleAllocated) then Invalidate;

end;


procedure   TConsole.SetCols (N: Integer);
begin
  assert ((csLoading in ComponentState) or (not FActive));
  if (N > MaxCols) then N := MaxCols;
  if (FCols <> N) then begin
    FCols := N;
  end;
end;


procedure   TConsole.SetRows (N: Integer);
var
  B: Boolean;
begin
  if (FRows <> N) then begin
    B := Active;
    Active := false;
    FRows := N;
    Active := B;
  end;
end;


procedure   TConsole.SetFont (F: TFont);
begin
  FFont.Assign (F);
end;


procedure   TConsole.DoFontChanged (Sender: TObject);
var
  Bmp: TBitmap;
  N: Integer;
begin
  // The Windows bitmap fonts (Paxon, Fixedsys, Terminal) do not exist here.
  // "Paxon <width>x<height>" stands for the system's monospaced font with that
  // cell height in pixels.
  FDrawFont.Assign (FFont);
  N := Pos ('x', FFont.Name);
  if (Copy (FFont.Name, 1, 6) = 'Paxon ') and (N > 0) then begin
    FDrawFont.Name := 'Menlo';
    FDrawFont.Height := StrToIntDef (Copy (FFont.Name, N + 1, 2), 15);
  end else if (Screen.Fonts.IndexOf (FDrawFont.Name) < 0) or (not FDrawFont.IsMonoSpace) then begin
    FDrawFont.Name := 'Menlo';
  end;
  FDrawFont.Quality := fqDefault;
  Bmp := TBitmap.Create;
  try
    Bmp.SetSize (8, 8);
    Bmp.Canvas.Font.Assign (FDrawFont);
    FCharSize.X := Bmp.Canvas.TextWidth ('MMMMMMMMMM') div 10;
    FCharSize.Y := Bmp.Canvas.TextHeight ('Mg');
  finally
    Bmp.Free;
  end;
  if (FCharSize.X < 1) then FCharSize.X := 1;
  if (FCharSize.Y < 1) then FCharSize.Y := 1;
  FCharAscent := FCharSize.Y;
  FOverhang := 0;
  if (HandleAllocated) then Invalidate;
  RecalcSizeAndRange;
end;


procedure   TConsole.SetParent (AParent: TWinControl);
begin
  inherited;
  RecalcSizeAndRange;
end;


procedure   TConsole.RecalcSizeAndRange;
var
  Y: Integer;
begin

  if (assigned (Parent)) then begin

    HandleNeeded;

    FClientSize.X := TextWidthPx div FCharSize.X;
    FClientSize.Y := ClientHeight div FCharSize.Y;

    FRange.X := FCols - FClientSize.X;
    if (FRange.X < 0) then FRange.X := 0;

    FRange.Y := FRows - FClientSize.Y;
    if (FRange.Y < 0) then FRange.Y := 0;

    if (FOrigin.Y < FRange.Y) then Y := FOrigin.Y else Y := FRange.Y;
    ScrollTo (0, Y);

    SetScrollBars;

  end;

  TrackCursor;

end;


procedure   TConsole.SetName (const NewName: TComponentName);
begin
  inherited;
end;


function    TConsole.ScreenPtrT (X, Y: Integer): PAnsiChar;
begin
  assert (FActive);
  Inc (Y, FFileHeader.FirstLine);
  if (Y >= FRows) then Dec (Y, FRows);
  Result := @FTextBuffer[Y * (FCols * 2 + ExtraBytesPerLine) + ExtraBytesPerLine + X];
end;


function    TConsole.ScreenPtrC (X, Y: Integer): PAnsiChar;
begin
  assert (FActive);
  Inc (Y, FFileHeader.FirstLine);
  if (Y >= FRows) then Dec (Y, FRows);
  Result := @FTextBuffer[Y * (FCols * 2 + ExtraBytesPerLine) + ExtraBytesPerLine + X + FCols];
end;


function    TConsole.ScreenPtrH (Y: Integer): PLineHeader;
begin
  assert (FActive);
  Inc (Y, FFileHeader.FirstLine);
  if (Y >= FRows) then Dec (Y, FRows);
  if (Y < 0) then begin
    Result := nil;
  end else begin
    Result := @FTextBuffer[Y * (FCols * 2 + ExtraBytesPerLine)];
  end;
end;


// Update text on cursor line
procedure   TConsole.ShowText (L, R: Integer);
const
  MethodName = 'ShowText';
var
  B: TRect;
begin
  if (HandleAllocated) and (L < R) then begin
    B.Left := (FGutterWidth) + ((L - FOrigin.X) * FCharSize.X);
    B.Top  := (FFileHeader.Cursor.Y - FOrigin.Y) * FCharSize.Y;
    B.Right := (FGutterWidth) + ((R - FOrigin.X + 1) * FCharSize.X) + FOverhang + FCharSize.X;
    B.Bottom := B.Top + FCharSize.Y;
    InvalidateArea (@B);
  end
end;


procedure   TConsole.InvalidateLine (Y: Integer);
var
  B: TRect;
begin
  if (Y >= 0) and (HandleAllocated) then begin
    B.Left := (FGutterWidth);
    B.Top  := (Y - FOrigin.Y) * FCharSize.Y;
    B.Right := Width;
    B.Bottom := B.Top + FCharSize.Y;
    InvalidateArea (@B);
  end
end;


// Width of the text area: client area without gutter and scroll bar
function    TConsole.TextWidthPx: Integer;
begin
  Result := ClientWidth - FScrollBar.Width - FGutterWidth;
  if (Result < 0) then Result := 0;
end;


procedure   TConsole.ShowCaret;
begin
  if (HandleAllocated) and (FFocused) then begin
    FCaretShown := true;
    UpdateCaretPos;
  end;
end;


procedure   TConsole.HideCaret;
begin
  FCaretShown := false;
  if (HandleAllocated) then InvalidateLine (FCaret.Y);
end;


procedure   TConsole.UpdateCaretPos;
begin
  // The caret is drawn in Paint.
  if (FFocused) and (HandleAllocated) then Invalidate;
end;


procedure   TConsole.CursorTo (X, Y: Integer);
const
  MethodName = 'CursorTo';
var
  R: TRect;

begin

  if (HandleAllocated) then begin

    R.Left := (FGutterWidth) + (FFileHeader.Cursor.X - FOrigin.X) * FCharSize.X;
    R.Top  := (FFileHeader.Cursor.Y - FOrigin.Y) * FCharSize.Y;
    R.Right := R.Left + FCharSize.X;
    R.Bottom := R.Top + FCharSize.Y;

    if (X < 0) then X := 0 else if (X > FCols - 1) then X := FCols - 1;
    if (Y < 0) then Y := 0 else if (Y > FRows - 1) then Y := FRows - 1;
    FFileHeader.Cursor.X := X;
    FFileHeader.Cursor.Y := Y;

    InvalidateArea (@R);

  end;

end;


// Scroll window to given origin
// If font has overlapping cells (ie, italic), additional work is done to
// remove the residual overlapped pixels from the leftmost column.
// Using the clip rect with ScrollWindowEx helps eliminate pixel flicker in
// the left column.
// Scroll window to given origin
procedure   TConsole.ScrollTo (X, Y: Integer);
begin
  X := Max (0, Min (X, FRange.X));
  Y := Max (0, Min (Y, FRange.Y));
  if (X <> FOrigin.X) or (Y <> FOrigin.Y) then begin
    FOrigin.X := X;
    FOrigin.Y := Y;
    if (HandleAllocated) then begin
      SetVertScrollPos;
      Invalidate;
    end;
  end;
end;


procedure   TConsole.SetVertScrollPos;
var
  B: TScrollState;
begin
  if (not FScrolling) and (FScrollBar.Position <> FOrigin.Y) then begin
    FScrolling := true;
    try
      FScrollBar.Position := FOrigin.Y;
    finally
      FScrolling := false;
    end;
  end;
  if (not FActive) then exit;
  if (FOrigin.Y <= 0) then begin
    B := ssTop;
  end else if (FFileHeader.Cursor.Y <= (FClientSize.Y + FOrigin.Y - 1)) then begin
    B := ssBottom;
  end else begin
    B := ssMiddle;
  end;
  if (B <> FScrollState) then begin
    FScrollState := B;
  end;
end;


procedure   TConsole.TrackCursor;
begin
  if (FActive) and (FScrollState = ssBottom) then begin
    ScrollTo ({Max (FFileHeader.Cursor.X - FClientSize.X + 1, Min (FOrigin.X, FFileHeader.Cursor.X))} 0,
              Max (FFileHeader.Cursor.Y - FClientSize.Y + 1, Min (FOrigin.Y, FFileHeader.Cursor.Y)));
  end;
end;


// Update scroll bars
// Update scroll bar
procedure   TConsole.SetScrollBars;
var
  Page, Pos: Integer;
begin
  FScrolling := true;
  try
    Page := FClientSize.Y;
    if (Page < 1) then Page := 1;
    if (Page > FRows) then Page := FRows;
    Pos := FOrigin.Y;
    if (Pos < 0) then Pos := 0;
    FScrollBar.Enabled := (FRange.Y > 0);
    FScrollBar.SetParams (Pos, 0, Max (FRows - 1, 0), Page);
    FScrollBar.LargeChange := Max (Page - 1, 1);
  finally
    FScrolling := false;
  end;
end;


procedure   TConsole.ScrollBarScroll (Sender: TObject; ScrollCode: TScrollCode; var ScrollPos: Integer);
begin
  if (FScrolling) then exit;
  FScrolling := true;
  try
    DestroyHint;
    if (ScrollPos > FRange.Y) then ScrollPos := FRange.Y;
    if (ScrollPos < 0) then ScrollPos := 0;
    ScrollTo (FOrigin.X, ScrollPos);
  finally
    FScrolling := false;
  end;
  SetVertScrollPos;
end;


procedure   TConsole.ClrScr;
const
  MethodName = 'ClrScr';

var
  I: Integer;
  P: PAnsiChar;

begin

  if (FActive) then begin

    P := FBuffer;
    FillChar (P^, Sizeof (TFileHeader), $00);
    inc (P, Sizeof (TFileHeader));

    for I := 0 to FRows - 1 do begin
      FillChar (P^, ExtraBytesPerLine, $00);
      inc (P, ExtraBytesPerLine);
      FillChar (P^, FCols, $20);
      inc (P, FCols);
      FillChar (P^, FCols, $FF);
      inc (P, FCols);
    end;

    StrCopy (FFileHeader.Signature, FileHeaderSignature);
    FFileHeader.FormatVersion := FormatVersion;
    FFileHeader.Cursor.Y := FRows - 1;
    FFileHeader.Rows := FRows;

    CursorTo (FFileHeader.Cursor.X, FFileHeader.Cursor.Y);

    FCaret.X := 0;
    FCaret.Y := -1;

    InvalidateArea (nil);

  end;

end;


procedure   TConsole.RecalibrateFont;
begin
  FCharSize.X := 0;
  FCharSize.Y := 0;
  FCharAscent := 0;
  FOverhang := 0;
  DoFontChanged (FFont);
end;


function    TConsole.IsSelectionContinued: Boolean;
begin
  result := (FSelection.Bottom >= FRows);
end;


procedure   TConsole.ClrEol;
begin
  WriteFill (FFileHeader.Cursor.X, FFileHeader.Cursor.Y, ' ', FCols - FFileHeader.Cursor.X);
  ShowText (FFileHeader.Cursor.X, FCols);
end;


procedure   TConsole.WriteBuf (aText: PAnsiChar; aTextLen: Cardinal);
var
  L, R: Integer;
  CY: Integer;
  ScrollY: Integer;

  procedure Return;
  begin
    L := 0;
    R := 0;
    CursorTo (0, FFileHeader.Cursor.Y);
  end;

  procedure LineFeed;
  var
    LineHeader: PLineHeader;

  begin

    LineHeader := ScreenPtrH (FFileHeader.Cursor.Y);
    LineHeader.EOLColor := FTextColor;

    CursorTo (FFileHeader.Cursor.X, FFileHeader.Cursor.Y);

    Inc (FFileHeader.Cursor.Y);

    if (FFileHeader.Cursor.Y >= FRows) then begin

      Dec (FFileHeader.Cursor.Y);

      Dec (FCaret.Y);
      if (FCaret.Y < 0) then FCaret.Y := 0;

      Dec (CY);

      if (FSelection.Top <> -1) then begin
        Dec (FSelection.Top);
        if (FSelection.Top < 0) then begin
          FSelection.Top := 0;
          FSelection.Left := 0;
        end;
        if (FSelection.Bottom < FRows) then begin
          Dec (FSelection.Bottom);
          if (FSelection.Bottom < 0) then begin
            FSelection.Top := -1;
            FSelection.Bottom := -1;
            FSelection.Left := -1;
            FSelection.Right := -1;
          end;
        end;
      end;

      with FSelectionAnchor do begin
        if (Y <> -1) then begin
          Dec (Y);
          if (Y < 0) then begin
            Y := 0;
            X := 0;
          end;
        end;
      end;

      Inc (FFileHeader.FirstLine);
      if (FFileHeader.FirstLine >= FRows) then FFileHeader.FirstLine := 0;
      WriteFill (0, FFileHeader.Cursor.Y, ' ', FCols);

      LineHeader := ScreenPtrH (FFileHeader.Cursor.Y);

      FillChar (LineHeader^, ExtraBytesPerLine, 0);

      Inc (FFileHeader.LastAbsNo);
      LineHeader.AbsNo := FFileHeader.LastAbsNo;

      Inc (ScrollY);

    end;

  end;

var
  I, BlockEnd, BlockLen, BlockStart: Integer;
  P: PAnsiChar;
  TS: TTimeStamp;
  UT: Cardinal;
  LineHeader: PLineHeader;


begin

  assert (FActive);
  assert (MainThreadID = GetCurrentThreadID);

  if (not assigned (aText)) then exit;

  FDirty := true;

  ScrollY := 0;

  CY := FFileHeader.Cursor.Y;

  L := FFileHeader.Cursor.X;
  R := FFileHeader.Cursor.X;

  while (aTextLen > 0) do begin

    BlockEnd := Min (FCols - FFileHeader.Cursor.X, aTextLen);
    P := aText;
    BlockStart := BlockEnd;
    while (BlockEnd > 0) and (not (aText^ in [#10, #13])) do begin
      Inc (aText);
      Dec (BlockEnd);
    end;
    BlockLen := BlockStart - BlockEnd;

    if (BlockLen > 0) then begin

      // Only text extends the line; a CR or LF alone (BlockLen 0, cursor possibly
      // back at column 0 after a CR) must not cut off text written before.
      LineHeader := ScreenPtrH (FFileHeader.Cursor.Y);
      if (FFileHeader.Cursor.X + BlockLen > LineHeader.Length) then begin
        LineHeader.Length := FFileHeader.Cursor.X + BlockLen;
      end;

      Dec (aTextLen, BlockLen);

      Move (P^, ScreenPtrT (FFileHeader.Cursor.X, FFileHeader.Cursor.Y)^, BlockLen);
      FillChar (ScreenPtrC (FFileHeader.Cursor.X, FFileHeader.Cursor.Y)^, BlockLen, FTextColor);

      Inc (FFileHeader.Cursor.X, BlockLen);
      if (FFileHeader.Cursor.X > R) then R := FFileHeader.Cursor.X;

      if (BlockEnd = 0) and (FFileHeader.Cursor.X >= FCols) then begin
        ShowText (L, R);
        Return;
        LineFeed;
        Continue;
      end;

    end;

    if (aTextLen > 0) then begin

      case aText^ of
        #13: begin
          if (FLineBreak <> LF) then begin
            ShowText (L, R);
            Return;
            if (FLineBreak = CR) then LineFeed;
          end;
        end;
        #10: begin
          if (FLineBreak <> CR) then begin
            ShowText (L, R);
            if (FLineBreak = LF) then Return;
            LineFeed;
          end;
        end;
      end;
      Inc (aText);
      Dec (aTextLen);
    end;

  end;

  if (ScrollY > 0) then begin

    Dec (FOrigin.Y, ScrollY);

    if (FScrollState = ssMiddle) then begin
      if (FOrigin.Y < 0) then begin
        // the displayed text has scrolled out of the circular buffer
        FOrigin.Y := 0;
        if (HandleAllocated) then InvalidateArea (nil);
      end;
      SetVertScrollPos;
    end else begin
      ScrollTo (0, FOrigin.Y + ScrollY);
    end;

  end;

  TS := DateTimeToTimeStamp (Now);
  UT := ((TS.Date - 719163) * (24 * 60 * 60)) + (TS.Time div 1000);

  // If there are more new lines than fit into the circular buffer, CY is negative;
  // these lines have already scrolled out of the buffer again.
  if (CY < 0) then CY := 0;

  for I := CY to FFileHeader.Cursor.Y do begin
    ScreenPtrH (I).Time := UT;
  end;

  ShowText (L, R);

  TrackCursor;

  if (FFocused) then ShowCaret;

end;


procedure   TConsole.WriteChar (Ch: AnsiChar);
begin
  WriteBuf (@Ch, 1);
end;


procedure   TConsole.WriteString (const S: AnsiString);
begin
  WriteBuf (PAnsiChar(S), Length (S));
end;


procedure   TConsole.WriteFill (X, Y: Integer; Ch: AnsiChar; Count: Cardinal);
var
  I: Integer;

begin

  assert (FActive);

  if (Count > 0) then begin
    if (X + Integer(Count)) > Integer(FCols) then begin
      FillChar (ScreenPtrT (X, Y)^, FCols - X, Ch);
      FillChar (ScreenPtrC (X, Y)^, FCols - X, 0);
      Dec (Count, FCols - X);
      // the rest continues at column 0 of the following lines, up to the last line
      while (Count > 0) and (Y < FRows - 1) do begin
        Inc (Y);
        I := Min (Integer(Count), FCols);
        FillChar (ScreenPtrT (0, Y)^, I, Ch);
        FillChar (ScreenPtrC (0, Y)^, I, 0);
        Dec (Count, I);
      end;
    end else begin
      FillChar (ScreenPtrT (X, Y)^, Count, Ch);
      FillChar (ScreenPtrC (X, Y)^, Count, 0);
    end;
  end;

end;


// Draws Count cells starting at P at the pixel position X, Y. Runs of ASCII
// characters are drawn in one piece, other characters one by one, so that a
// glyph taken from a substitute font cannot shift the columns.
procedure   TConsole.DrawCells (P: PAnsiChar; Count, X, Y: Integer);
var
  I, RunStart: Integer;
  S: String;
begin
  I := 0;
  while (I < Count) do begin
    if (Byte (P[I]) >= 32) and (Byte (P[I]) < 127) then begin
      RunStart := I;
      while (I < Count) and (Byte (P[I]) >= 32) and (Byte (P[I]) < 127) do Inc (I);
      SetString (S, P + RunStart, I - RunStart);
      if (Trim (S) <> '') then Canvas.TextOut (X + RunStart * FCharSize.X, Y, S);
    end else begin
      S := CellText[FShowDOS, Byte (P[I])];
      if (S <> ' ') then Canvas.TextOut (X + I * FCharSize.X, Y, S);
      Inc (I);
    end;
  end;
end;


procedure   TConsole.Paint;
var
  X, Y, Y1, Y2, PY, M, N, I, Z, XEnd, TextLeft, TextRight: Integer;
  InSel, RunSel, InList: Boolean;
  ColorLineB, ColorDefB, ColorSelB, ColorSelF: TColor;
  LineHeader: PLineHeader;
  PtrC, PtrT: PAnsiChar;
  R: TRect;

  function CellSelected (CX, CY: Integer): Boolean;
  begin
    Result := (FSelection.Top <> -1) and IsPosInSelection (CX, CY);
  end;

begin

  TextLeft := FGutterWidth;
  TextRight := ClientWidth - FScrollBar.Width;

  if (not FActive) or (not assigned (FTextBuffer)) then begin
    Canvas.Brush.Color := clAppWorkSpace;
    Canvas.FillRect (Rect (0, 0, ClientWidth, ClientHeight));
    exit;
  end;

  ColorDefB := ColorToRGB (Color);
  ColorSelB := ColorToRGB (clHighlight);
  ColorSelF := ColorToRGB (clHighlightText);

  Canvas.Font.Assign (FDrawFont);

  R := Canvas.ClipRect;
  if (R.Bottom <= R.Top) then R := ClientRect;
  Y1 := Max (0, R.Top div FCharSize.Y + FOrigin.Y);
  Y2 := Min (FRows, (R.Bottom + FCharSize.Y - 1) div FCharSize.Y + FOrigin.Y);

  // below the last line
  PY := (FRows - FOrigin.Y) * FCharSize.Y;
  if (PY < ClientHeight) then begin
    Canvas.Brush.Color := FGutterColor;
    Canvas.FillRect (Rect (0, PY, FGutterWidth - 2, ClientHeight));
    Canvas.Brush.Color := FGutterLineColor;
    Canvas.FillRect (Rect (FGutterWidth - 2, PY, FGutterWidth - 1, ClientHeight));
    Canvas.Brush.Color := ColorDefB;
    Canvas.FillRect (Rect (FGutterWidth - 1, PY, TextRight, ClientHeight));
  end;

  for Y := Y1 to Y2 - 1 do begin

    PY := (Y - FOrigin.Y) * FCharSize.Y;

    Z := Y + FFileHeader.FirstLine;
    if (Z >= FRows) then Dec (Z, FRows);
    LineHeader := @FTextBuffer[Z * (FCols * 2 + ExtraBytesPerLine)];
    PtrT := PAnsiChar (LineHeader) + ExtraBytesPerLine;
    PtrC := PtrT + FCols;

    // gutter
    Canvas.Brush.Style := bsSolid;
    Canvas.Brush.Color := FGutterColor;
    Canvas.FillRect (Rect (0, PY, FGutterWidth - 2, PY + FCharSize.Y));
    Canvas.Brush.Color := FGutterLineColor;
    Canvas.FillRect (Rect (FGutterWidth - 2, PY, FGutterWidth - 1, PY + FCharSize.Y));
    if (assigned (FGutterImages)) and (LineHeader.ImageIndex > 0) then begin
      FGutterImages.Draw (Canvas, ((FGutterWidth - FGutterImages.Width) div 2 - 1),
                          ((FCharSize.Y - FGutterImages.Height) div 2) + PY, LineHeader.ImageIndex);
    end;

    InList := (LineHeader.LineType = 1) and (FFocused) and
              (((FSelection.Top = -1) and (Y = FCaret.Y)) or ((Y >= FSelection.Top) and (Y <= FSelection.Bottom)));
    if (InList) then ColorLineB := FListbackgroundColor else ColorLineB := ColorDefB;

    // background of the line
    Canvas.Brush.Color := ColorLineB;
    Canvas.FillRect (Rect (FGutterWidth - 1, PY, TextRight, PY + FCharSize.Y));

    // selection
    if (FSelection.Top <> -1) and (Y >= FSelection.Top) and (Y <= FSelection.Bottom) then begin
      M := -1;
      for X := FOrigin.X to FCols do begin
        InSel := (X < FCols) and CellSelected (X, Y);
        if (InSel) and (M < 0) then M := X;
        if (not InSel) and (M >= 0) then begin
          Canvas.Brush.Color := ColorSelB;
          Canvas.FillRect (Rect (TextLeft + (M - FOrigin.X) * FCharSize.X, PY,
                                 Min (TextRight, TextLeft + (X - FOrigin.X) * FCharSize.X), PY + FCharSize.Y));
          M := -1;
        end;
      end;
    end;

    // text: runs of equal colour
    Canvas.Brush.Style := bsClear;
    XEnd := Min (LineHeader.Length, FCols);
    XEnd := Min (XEnd, FOrigin.X + (TextRight - TextLeft) div FCharSize.X + 1);
    M := FOrigin.X;
    while (M < XEnd) do begin
      N := Byte (PtrC[M]);
      RunSel := CellSelected (M, Y);
      I := M + 1;
      while (I < XEnd) and (Byte (PtrC[I]) = N) and (CellSelected (I, Y) = RunSel) do Inc (I);
      if (RunSel) then Canvas.Font.Color := ColorSelF else Canvas.Font.Color := TColor (FVPalette[N and $0F]);
      DrawCells (PtrT + M, I - M, TextLeft + (M - FOrigin.X) * FCharSize.X, PY);
      M := I;
    end;
    Canvas.Brush.Style := bsSolid;

  end;

  // write position of the channel
  if (Y1 <= FFileHeader.Cursor.Y) and (FFileHeader.Cursor.Y < Y2) then begin
    Canvas.Brush.Color := clGray;
    Canvas.FillRect (Rect (TextLeft + (FFileHeader.Cursor.X - FOrigin.X) * FCharSize.X + 1,
                           (FFileHeader.Cursor.Y - FOrigin.Y + 1) * FCharSize.Y - 4,
                           TextLeft + (FFileHeader.Cursor.X - FOrigin.X + 1) * FCharSize.X,
                           (FFileHeader.Cursor.Y - FOrigin.Y + 1) * FCharSize.Y - 2));
  end;

  // caret
  if (FFocused) and (FCaretShown) and (FCaret.Y >= Y1) and (FCaret.Y < Y2) then begin
    Canvas.Brush.Color := clWindowText;
    X := TextLeft + (FCaret.X - FOrigin.X) * FCharSize.X;
    Canvas.FillRect (Rect (X, (FCaret.Y - FOrigin.Y) * FCharSize.Y, X + 2, (FCaret.Y - FOrigin.Y + 1) * FCharSize.Y));
  end;

end;


procedure   TConsole.Resize;
begin
  inherited;
  RecalcSizeAndRange;
end;


procedure   TConsole.DoScroll (Which, Action, Thumb: Integer);
var
  X, Y: Integer;

  function GetNewPos (Pos, Page, Range: Integer): Integer;
  begin
    case Action of
      sb_LineUp: GetNewPos := Pos - 1;
      sb_LineDown: GetNewPos := Pos + 1;
      sb_PageUp: GetNewPos := Pos - Page;
      sb_PageDown: GetNewPos := Pos + Page;
      sb_Top: GetNewPos := 0;
      sb_Bottom: GetNewPos := Range;
      sb_ThumbPosition, sb_ThumbTrack: GetNewPos := Thumb;
    else
      GetNewPos := Pos;
    end;
  end;

begin
  DestroyHint;
  X := FOrigin.X;
  Y := FOrigin.Y;
  case Which of
    sb_Horz: X := GetNewPos (X, FClientSize.X div 2, FRange.X);
    sb_Vert: Y := GetNewPos (Y, FClientSize.Y - 1, FRange.Y);
  end;
  ScrollTo (X, Y);
end;


procedure   TConsole.KeyPress (var Key: AnsiChar);
begin
  inherited KeyPress (Key);
end;


procedure   TConsole.KeyDown (var Key: Word; Shift: TShiftState);
const
  MethodName = 'KeyDown';

var
  CursorKey: Boolean;
  LineHeader: PLineHeader;
  I: Integer;
  R: TRect;

begin

  CursorKey := false;

  case Key of

    vk_left: begin
      if (FCaret.X > 0) then dec (FCaret.X);
      UpdateCaretPos;
      CursorKey := true;
    end;

    vk_right: begin
      if (FCaret.X < FCols) then inc (FCaret.X);
      UpdateCaretPos;
      CursorKey := true;
    end;

    vk_up: begin
      InvalidateLine (FCaret.Y);
      if (FCaret.Y > 0) then dec (FCaret.Y);
      if (FCaret.Y < FOrigin.Y) then begin
        ScrollTo (FOrigin.X, FCaret.Y);
      end;
      LineHeader := ScreenPtrH (FCaret.Y);
      if (assigned (LineHeader)) and (FCaret.X > LineHeader.Length) then FCaret.X := LineHeader.Length;
      InvalidateLine (FCaret.Y);
      UpdateCaretPos;
      CursorKey := true;
    end;

    vk_down: begin
      InvalidateLine (FCaret.Y);
      if (FCaret.Y < FRows - 1) then inc (FCaret.Y);
      if (FCaret.Y >= FOrigin.Y + FClientSize.Y) then begin
        ScrollTo (FOrigin.X, FCaret.Y - FClientSize.Y + 1);
      end;
      LineHeader := ScreenPtrH (FCaret.Y);
      if (assigned (LineHeader)) and (FCaret.X > LineHeader.Length) then FCaret.X := LineHeader.Length;
      InvalidateLine (FCaret.Y);
      UpdateCaretPos;
      CursorKey := true;
    end;

    vk_prior: begin
      if (ssCtrl in Shift) then begin
        ScrollTo (FOrigin.X, FOrigin.Y - 1);
        InvalidateLine (FCaret.Y);
        if (FCaret.Y > FOrigin.Y + FClientSize.Y - 1) then FCaret.Y := FOrigin.Y + FClientSize.Y - 1;
      end else begin
        InvalidateLine (FCaret.Y);
        if (FCaret.Y > 0) then dec (FCaret.Y, FClientSize.Y);
        if (FCaret.Y < 0) then FCaret.Y := 0;
        if (FCaret.Y < FOrigin.Y) then begin
          ScrollTo (FOrigin.X, FOrigin.Y - FClientSize.Y);
        end;
      end;
      // after "clear output" FCaret.Y is -1: no line header
      LineHeader := ScreenPtrH (FCaret.Y);
      if (assigned (LineHeader)) and (FCaret.X > LineHeader.Length) then FCaret.X := LineHeader.Length;
      InvalidateLine (FCaret.Y);
      UpdateCaretPos;
      Key := 0;
      CursorKey := true;
    end;

    vk_next: begin
      if (ssCtrl in Shift) then begin
        ScrollTo (FOrigin.X, FOrigin.Y + 1);
        InvalidateLine (FCaret.Y);
        if (FCaret.Y < FOrigin.Y) then FCaret.Y := FOrigin.Y;
      end else begin
        InvalidateLine (FCaret.Y);
        if (ssCtrl in Shift) then I := 1 else I := FClientSize.Y;
        if (FCaret.Y < FRows - 1) then inc (FCaret.Y, I);
        if (FCaret.Y > FRows - 1) then FCaret.Y := FRows - 1;
        if (FCaret.Y >= FOrigin.Y + FClientSize.Y) then begin
          ScrollTo (FOrigin.X, FOrigin.Y + FClientSize.Y);
        end;
      end;
      LineHeader := ScreenPtrH (FCaret.Y);
      if (assigned (LineHeader)) and (FCaret.X > LineHeader.Length) then FCaret.X := LineHeader.Length;
      InvalidateLine (FCaret.Y);
      UpdateCaretPos;
      Key := 0;
      CursorKey := true;
    end;

    vk_home: begin
      if (ssCtrl in Shift) then begin
        InvalidateLine (FCaret.Y);
        FCaret.X := 0;
        FCaret.Y := 0;
        InvalidateLine (FCaret.Y);
        ScrollTop;
        UpdateCaretPos;
        Key := 0;
        CursorKey := true;
      end else begin
        FCaret.X := 0;
        UpdateCaretPos;
        Key := 0;
        CursorKey := true;
      end;
    end;

    vk_end: begin
      if (ssCtrl in Shift) then begin
        InvalidateLine (FCaret.Y);
        FCaret.X := FFileHeader.Cursor.X;
        FCaret.Y := FFileHeader.Cursor.Y;
        InvalidateLine (FCaret.Y);
        ScrollBottom;
        UpdateCaretPos;
        Key := 0;
        CursorKey := true;
      end else begin
        LineHeader := ScreenPtrH (FCaret.Y);
        if (assigned (LineHeader)) then FCaret.X := LineHeader.Length;
        UpdateCaretPos;
        Key := 0;
        CursorKey := true;
      end;
    end;

    vk_tab: begin
      if (Shift = []) and (GetParentForm (self) <> nil) then GetParentForm (self).SelectNext (self, false, true);
      Key := 0;
    end;

    vk_insert, ord ('C'): begin
      if (Shift = [ssCtrl]) or (Shift = [ssMeta]) then begin
        CopyToClipboard;
        Key := 0;
      end;
    end;

  end;

  if (CursorKey) then begin

    if not (ssShift in Shift) then begin

      FSelectionAnchor.X := FCaret.X;
      FSelectionAnchor.Y := FCaret.Y;

      if (FSelection.Left <> -1) then begin

        R.Left   := (FGutterWidth);
        R.Top    := (FSelection.Top - FOrigin.Y) * FCharSize.Y;
        R.Right  := Width;
        R.Bottom := (FSelection.Bottom - FOrigin.Y + 1) * FCharSize.Y;

        FSelection := Rect (-1, -1, -1, -1);

        InvalidateArea (@R);

      end;

    end else begin

      ModifySelection (FCaret.X, FCaret.Y);

    end;

  end;

end;


procedure   TConsole.ScrollPageDown;
begin
  DoScroll (sb_vert, sb_PageDown, 0);
end;


procedure   TConsole.ScrollPageUp;
begin
  DoScroll (sb_vert, sb_PageUp, 0);
end;


procedure   TConsole.ScrollLineDown;
begin
  DoScroll (sb_vert, sb_LineDown, 0);
end;


procedure   TConsole.ScrollLineUp;
begin
  DoScroll (sb_vert, sb_LineUp, 0);
end;


procedure   TConsole.ScrollTop;
begin
  ScrollTo (0, 0);
end;


procedure   TConsole.ScrollBottom;
begin
  ScrollTo (0, FRows - 1);
end;


procedure   TConsole.DoEnter;
begin
  if (not Application.Terminated) and (TabStop) and (FActive) then begin
    FFocused := True;
    if (FCaret.Y < 0) or (FCaret.Y >= FOrigin.Y + FClientSize.Y) then begin
      FCaret.Y := FOrigin.Y + FClientSize.Y - 1;
    end else if (FCaret.Y < FOrigin.Y) then begin
      FCaret.Y := FOrigin.Y;
    end;
    ShowCaret;
    if (FSelectionAnchor.X = -1) then begin
      FSelectionAnchor.X := FCaret.X;
      FSelectionAnchor.Y := FCaret.Y;
    end;
  end;
  if (HandleAllocated) then Invalidate;
  inherited;
end;


procedure   TConsole.DoExit;
begin
  inherited;
  FFocused := false;
  FCaretShown := false;
  if (HandleAllocated) and (not Application.Terminated) then Invalidate;
end;


procedure   TConsole.MouseDown (Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
const
  MethodName = 'MouseDown';

var
  XT, YT: Integer;

begin

  if (TabStop) and (CanFocus) then SetFocus;

  XT := Max (FOrigin.X, (X - FGutterWidth + FOrigin.X * FCharSize.X - FOverhang + FCharSize.X div 2 - 1) div FCharSize.X);
  // below the last line there is no line FRows (that would be the oldest one in the circular buffer)
  YT := Min (FRows - 1, Max (0, (Y + FOrigin.Y * FCharSize.Y) div FCharSize.Y));

  if (Button = mbLeft) then begin

    if (X > FGutterWidth) then begin

      MouseCapture := True;
      DragStartingPoint := Point (-1, -1);

      if (IsPosInSelection (XT, YT)) then begin

        Screen.Cursor := crArrow;
        DragStartingPoint := Point (X, Y);

      end else begin

        FSelectionAnchor.X := XT;
        FSelectionAnchor.Y := YT;
        if (FSelection.Left <> -1) then begin
          FSelection := Rect (-1, -1, -1, -1);
          InvalidateArea (nil);
        end;

        if (XT <> FCaret.X) or (YT <> FCaret.Y) then begin
          InvalidateLine (FCaret.Y);
          FCaret.X := XT;
          FCaret.Y := YT;
          InvalidateLine (FCaret.Y);
          UpdateCaretPos;
        end;

      end;

    end else begin

      if not ((YT >= FSelection.Top) and (YT <= FSelection.Bottom)) then begin

        FSelection := Rect (-1, -1, -1, -1);

        if (YT <> FCaret.Y) then begin
          FCaret.X := 0;
          FCaret.Y := YT;
          UpdateCaretPos;
        end;

        InvalidateArea (nil);

      end;

    end;

  end else if (Button = mbRight) then begin

    if (X > FGutterWidth) then begin

      if (IsPosInSelection (XT, YT)) then begin

        Screen.Cursor := crArrow;

      end else begin

        FSelection := Rect (-1, -1, -1, -1);

        if (XT <> FCaret.X) or (YT <> FCaret.Y) then begin
          FCaret.X := XT;
          FCaret.Y := YT;
          UpdateCaretPos;
        end;

        InvalidateArea (nil);

      end;

    end else begin

      if not ((YT >= FSelection.Top) and (YT <= FSelection.Bottom)) then begin

        FSelection := Rect (-1, -1, -1, -1);

        if (YT <> FCaret.Y) then begin
          FCaret.X := 0;
          FCaret.Y := YT;
          UpdateCaretPos;
        end;

        InvalidateArea (nil);

      end;

    end;

  end;

end;


procedure   TConsole.MouseUp   (Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
const
  MethodName = 'MouseUp';
var
  YT: Integer;

begin

  inherited MouseUp (Button, Shift, X, Y);

  if (Button = mbLeft) then begin

    if (DragStartingPoint.X <> -1) then begin
      FSelection := Rect (-1, -1, -1, -1);
      InvalidateArea (nil);
    end;
    DragStartingPoint := Point (-1, -1);
    Screen.Cursor := crDefault;

    if (X <= FGutterWidth) and (not MouseCapture) then begin

      if (assigned (FOnGutterClick)) then begin
        YT := Min (FRows - 1, Max (0, (Y + FOrigin.Y * FCharSize.Y) div FCharSize.Y));
        FOnGutterClick (self, YT);
      end;

    end;

    MouseCapture := false;

  end;

end;


procedure   TConsole.MouseMove (Shift: TShiftState; X, Y: Integer);
const
  MethodName = 'MouseMove';

var
  XT, YT: Integer;

begin

  FSelectTimer.Enabled := false;
  FHintTimer.Enabled := false;

  XT := Max (FOrigin.X, (X - FGutterWidth + FOrigin.X * FCharSize.X - FOverhang + FCharSize.X div 2 - 1) div FCharSize.X);
  // YT = FRows is allowed only for the selection (selects to the end), not for the caret
  YT := Min (FRows, Max (0, (Y + FOrigin.Y * FCharSize.Y) div FCharSize.Y));

  if (MouseCapture) then begin

    if (DragStartingPoint.X = -1) then begin

      if (XT <> FCaret.X) or (Min (YT, FRows - 1) <> FCaret.Y) then begin
        InvalidateLine (FCaret.Y);
        FCaret.X := XT;
        FCaret.Y := Min (YT, FRows - 1);
        InvalidateLine (FCaret.Y);
        UpdateCaretPos;
      end;

      ModifySelection (XT, YT);

      if (YT < FOrigin.Y) then begin
        ScrollTo (0, FOrigin.Y - 3);
      end else if (YT > FOrigin.Y + FClientSize.Y) then begin
        ScrollTo (0, FOrigin.Y + 3);
      end;

      FSelectTimer.Enabled := true;

      FMousePos := Point (X, Y);

    end else begin

      if (((abs (DragStartingPoint.X - X) >= 8) or (abs (DragStartingPoint.Y - Y) >= 8))) then begin
        // dragging text out of the window is not available in the macOS port
        DragStartingPoint := Point (-1, -1);
      end else begin
        Screen.Cursor := crArrow;
      end;

    end;

  end else begin

    if (X <= FGutterWidth) then begin
      Cursor := crArrow;
    end else begin
      if (isPosInSelection (XT, YT)) then begin
        Cursor := crArrow;
      end else begin
        Cursor := crIBeam;
      end;
    end;

  end;

  if (Abs (FHintPos.X - X) >= 4) or (Abs (FHintPos.Y - Y) >= 4) then begin
    DestroyHint;
    FHintTimer.Interval := Max (Application.HintPause, 1);
    FHintTimer.Enabled := true;
  end;

end;


function    TConsole.DoMouseWheel (Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean;
const
  MethodName = 'DoMouseWheel';
  Steps = 3;
var
  N, I: Integer;
begin
  result := inherited DoMouseWheel (Shift, WheelDelta, MousePos);
  if (not result) then begin
    if (FCharSize.Y > 0) then begin
      // sum up small steps (touchpad) instead of rounding them to 0
      if ((FWheelRemainder < 0) and (WheelDelta > 0)) or ((FWheelRemainder > 0) and (WheelDelta < 0)) then FWheelRemainder := 0;
      Inc (FWheelRemainder, WheelDelta);
      N := FWheelRemainder div FCharSize.Y;
      Dec (FWheelRemainder, N * FCharSize.Y);
      for I := 1 to Steps do begin
        ScrollTo (0, FOrigin.Y - (N * I div Steps - N * (I - 1) div Steps));
      end;
    end;
    result := true;
  end;
end;


function    TConsole.IsPosInSelection (X, Y: Integer): Boolean;
begin
  result := ((Y > FSelection.Top)    or ((Y = FSelection.Top)    and (X >= FSelection.Left)))
        and ((Y < FSelection.Bottom) or ((Y = FSelection.Bottom) and (X <= FSelection.Right)));
end;


procedure   TConsole.SelectTimerTimer (Sender: TObject);
begin
  // keeps scrolling while the mouse is held outside the window during selection
  FSelectTimer.Enabled := false;
  if (MouseCapture) then MouseMove ([ssLeft], FMousePos.X, FMousePos.Y);
end;


procedure   TConsole.HintTimerTimer (Sender: TObject);
begin
  FHintTimer.Enabled := false;
  HandleHint;
end;


procedure   TConsole.HintHideTimerTimer (Sender: TObject);
begin
  FHintHideTimer.Enabled := false;
  DestroyHint;
end;


procedure   TConsole.ModifySelection (X, Y: Integer);
const
  MethodName = 'ModifySelection';

var
  NewSel: TRect;
  Y1, Y2: Integer;
  R: TRect;

begin

  if (FSelectionAnchor.X <> -1) then begin

    if (FSelectionAnchor.Y > Y) or ((FSelectionAnchor.Y = Y) and (FSelectionAnchor.X > X)) then begin

      with NewSel do begin
        Top := Y;
        Left := X;
        Bottom := FSelectionAnchor.Y;
        Right := FSelectionAnchor.X - 1;
      end;

    end else begin

      with NewSel do begin
        Top := FSelectionAnchor.Y;
        Left := FSelectionAnchor.X;
        Bottom := Y;
        Right := X - 1;
      end;

    end;

    with NewSel do begin

      if (Left < 0) then begin
        Left := 0;
      end else if (Left >= FCols) then begin
        Left := 0;
        inc (Top);
      end;

      if (Top < 0) then begin
        Top := 0;
      end else if (Top >= FRows) then begin
        Top := FRows - 1;
      end;

      if (Right < 0) then begin
        Right := FCols - 1;
        Dec (Bottom);
      end else if (Right >= FCols) then begin
        Right := FCols - 1;
      end;

      if (Bottom > FRows) then begin
        Bottom := FRows;
        Right := 0;
      end;

      if (Top > Bottom) then NewSel := Rect (-1, -1, -1, -1);

    end;

    if (not EqualRect (NewSel, FSelection)) then begin

      if (FSelection.Top <> NewSel.Top) or (FSelection.Left <> NewSel.Left) then begin
        Y1 := Min (FSelection.Top, NewSel.Top);
        Y2 := Max (FSelection.Top, NewSel.Top);
        R.Left   := (FGutterWidth);
        R.Top    := (Y1 - FOrigin.Y) * FCharSize.Y;
        R.Right  := Width;
        R.Bottom := (Y2 - FOrigin.Y + 1) * FCharSize.Y;
        InvalidateArea (@R);
      end;

      if (FSelection.Bottom <> NewSel.Bottom) or (FSelection.Right <> NewSel.Right) then begin
        Y1 := Min (FSelection.Bottom, NewSel.Bottom);
        Y2 := Max (FSelection.Bottom, NewSel.Bottom);
        R.Left   := (FGutterWidth);
        R.Top    := (Y1 - FOrigin.Y) * FCharSize.Y;
        R.Right  := Width;
        R.Bottom := (Y2 - FOrigin.Y + 1) * FCharSize.Y;
        InvalidateArea (@R);
      end;

      FSelection := NewSel;

    end;

  end;

end;


function    TConsole.GetVPalette (Ind: Integer): Cardinal;
begin
  Result := FVPalette [Ind];
end;


procedure   TConsole.SetVPalette (Ind: Integer; const TheValue: Cardinal);
begin
  FVPalette [Ind] := TheValue;
end;


function    TConsole.GetHPalette (Ind: Integer): Cardinal;
begin
  Result := FHPalette [Ind];
end;


procedure   TConsole.SetHPalette (Ind: Integer; const TheValue: Cardinal);
begin
  FHPalette [Ind] := TheValue;
end;


function    TConsole.GetTextColorIndex: Integer;
begin
  Result := FTextColor;
end;


procedure   TConsole.SetTextColorIndex (const TheValue: Integer);
begin
  FTextColor := TheValue;
end;


function    TConsole.GetActive: Boolean;
begin
  result := FActive;
end;


procedure   TConsole.SetActive (const Value: Boolean);
const
  MethodName = 'SetActive';

begin

  if (FActive <> Value) then begin

    FActive := Value;

    if not (csLoading in ComponentState) then begin

      ResizeBuffer;

      if (FActive) then begin
        FOrigin.X := 0;
        FOrigin.Y := FRows - 1;
        FCaret.X := 0;
        FCaret.Y := FRows - 1;
        FSelectionAnchor := FCaret;
      end;

      RecalcSizeAndRange;

      InvalidateArea (nil);

    end;

  end;

end;


procedure   TConsole.Loaded;
begin
  inherited Loaded;
  if (FActive) then begin
    FActive := false;
    Active := true;
  end;
end;


function    TConsole.GetFileName: AnsiString;
begin
  result := FFileName;
end;


procedure   TConsole.SetFileName (const Value: AnsiString);
begin
  assert ((csLoading in ComponentState) or (not FActive));
  FFileName := Value;
end;


function    TConsole.GetVirtualMemory: Boolean;
begin
  result := FVirtualMemory;
end;


procedure   TConsole.SetVirtualMemory (const Value: Boolean);
begin
  assert ((csLoading in ComponentState) or (not FActive));
  FVirtualMemory := Value;
end;


function    TConsole.SelectedText: AnsiString;
const
  MethodName = 'SelectedText';
var
  Z: AnsiString;
  I: Integer;
  P: PAnsiChar;
  X, L: Integer;
  Y2: Integer;
begin
  result := '';
  if (FSelection.Top <> -1) then begin
    X := FSelection.Left;
    Y2 := FSelection.Bottom;
    if (Y2 >= FRows) then Y2 := FRows - 1;
    for I := FSelection.Top to Y2 do begin
      if (I < FSelection.Bottom) then begin
        L := FCols - X;
      end else begin
        L := FSelection.Right + 1 - X;
      end;
      P := ScreenPtrT (X, I);
      SetLength (Z, L);
      StrMove (PAnsiChar(Z), P, L);
      result := result + TrimRight (Z);
      if (I < Y2) then result := result + #13#10;
      X := 0;
    end;
  end;
end;


function    TConsole.ToUTF8 (const S: AnsiString): String;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to Length (S) do begin
    if (S[I] in [#9, #10, #13]) then Result := Result + S[I] else Result := Result + CellText[FShowDOS, Byte (S[I])];
  end;
end;


procedure   TConsole.CopyToClipboard;
var
  S: AnsiString;
begin
  S := SelectedText;
  if (Length (S) > 0) then begin
    Clipboard.AsText := StringReplace (ToUTF8 (S), #13#10, LineEnding, [rfReplaceAll]);
  end;
end;


procedure   TConsole.Unselect;
begin
  FSelection := Rect (-1, -1, -1, -1);
  FSelectionAnchor := Point (-1, -1);
  InvalidateArea (nil);
end;


procedure   TConsole.SetShowDOS (const Value: Boolean);
begin
  FShowDOS := Value;
  if (HandleAllocated) then Invalidate;
end;


procedure   TConsole.VisibleChanging;
begin
  if (Visible) then begin
    DestroyHint;
    if (HandleAllocated) then FHintPos := ScreenToClient (Mouse.CursorPos);
  end;
  inherited;
end;


procedure   TConsole.HandleHint;
var
  SP, CP: TPoint;
  S: AnsiString;
  R: TRect;
  XT, YT: Integer;
  HT: THintType;

begin

  assert (MainThreadID = GetCurrentThreadID);

  DestroyHint;

  if (FActive) then begin

    SP := Mouse.CursorPos;

    CP := ScreenToClient (SP);

    if (CP.X >= 0) and (CP.Y >= 0) and (CP.X < ClientWidth - FScrollBar.Width) and (CP.Y < ClientHeight) then begin

      if (ShowHint) then begin

        if (FindDragTarget (SP, false) = self) then begin

          FHintPos := CP;

          if (CP.X > (FCols - FOrigin.X) * FCharSize.X + FGutterWidth) or
             (CP.Y >= (FRows - FOrigin.Y) * FCharSize.Y) then begin

              HT := htOther;
              XT := -1;
              YT := -1;

          end else begin

            if (CP.X < FGutterWidth - 1) then begin

              HT := htGutter;
              XT := -1;
              YT := Max (0, (CP.Y + FOrigin.Y * FCharSize.Y) div FCharSize.Y);

            end else begin

              HT := htText;
              XT := Max (FOrigin.X,
                         (CP.X - FGutterWidth + FOrigin.X * FCharSize.X - FOverhang + FCharSize.X div 2 - 1) div FCharSize.X);
              YT := Max (0, (CP.Y + FOrigin.Y * FCharSize.Y) div FCharSize.Y);

            end;

          end;

          if (assigned (FOnHint)) then begin
            S := FOnHint (self, HT, XT, YT);
          end else begin
            S := '';
          end;

          if (Length (S) > 0) then begin

            Inc (SP.Y, 20);

            FHintWindow := HintWindowClass.Create (Self);

            R := FHintWindow.CalcHintRect (600, S, nil);
            OffsetRect (R, SP.X, SP.Y);

            FHintWindow.ActivateHint (R, S);

            FHintHideTimer.Interval := Max (Application.HintHidePause, 1);
            FHintHideTimer.Enabled := true;

          end;

        end;

      end;

    end else begin

      FHintPos := Point (-1, -1);

    end;

  end;

end;


procedure   TConsole.DestroyHint;
const
  MethodName = 'DestroyHint';
begin
  assert (MainThreadID = GetCurrentThreadID);
  if (assigned (FHintWindow)) then begin
    FHintWindow.ReleaseHandle;
    FHintWindow.Free;
    FHintWindow := nil;
  end;
end;


procedure   TConsole.ApplicationDeactivate (Sender: TObject);
begin
  assert (MainThreadID = GetCurrentThreadID);
  DestroyHint;
end;


procedure   TConsole.SetGutterImages (Value: TCustomImageList);
begin
  if (FGutterImages <> Value) then begin
    if (assigned (FGutterImages)) then begin
      FGutterImages.RemoveFreeNotification (self);
    end;
    FGutterImages := Value;
    if (assigned (FGutterImages)) then begin
      FGutterImages.FreeNotification (self);
    end;
  end;
end;


procedure   TConsole.Notification (AComponent: TComponent; Operation: TOperation);
begin
  inherited;
  if (Operation = opRemove) then begin
    if (AComponent = FGutterImages) then FGutterImages := nil;
  end;
end;


function    TConsole.GetCursorX: Integer;
begin
  result := FFileHeader.Cursor.X;
end;


function    TConsole.GetCursorY: Integer;
begin
  result := FFileHeader.Cursor.Y;
end;


function    TConsole.GetCaretX: Integer;
begin
  result := FCaret.X;
end;


procedure   TConsole.SetCaretX (const Value: Integer);
begin
  if (FCaret.X <> Value) then begin
    InvalidateLine (FCaret.Y);
    FCaret.X := Value;
    InvalidateLine (FCaret.Y);
    UpdateCaretPos;
  end;
end;


function    TConsole.GetCaretY: Integer;
begin
  result := FCaret.Y;
end;


procedure   TConsole.SetCaretY (const Value: Integer);
begin
  if (FCaret.Y <> Value) then begin
    InvalidateLine (FCaret.Y);
    FCaret.Y := Value;
    InvalidateLine (FCaret.Y);
    if (FCaret.Y < FOrigin.Y) then begin
      ScrollTo (FOrigin.X, FCaret.Y);
    end;
    UpdateCaretPos;
  end;
end;


procedure   TConsole.SetGutterImageIndex (aIndex: Integer; aLine: Integer = -1);
const
  MethodName = 'SetGutterImageIndex';

var
  LineHeader: PLineHeader;
  R: TRect;

begin

  // -1 = caret line; other lines outside the buffer (e.g. those already
  // scrolled out) do not exist
  if (aLine = -1) then aLine := FFileHeader.Cursor.Y;
  if (aLine < 0) or (aLine >= FRows) then exit;

  LineHeader := ScreenPtrH (aLine);
  LineHeader.ImageIndex := aIndex;

  R.Left := 0;
  R.Top  := (aLine - FOrigin.Y) * FCharSize.Y;
  R.Right := FGutterWidth;
  R.Bottom := R.Top + FCharSize.Y;

  InvalidateArea (@R);

end;


function    TConsole.LastAbsNo: Cardinal;
begin
  result := FFileHeader.LastAbsNo;
end;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////




////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


initialization

  assert (Length (FileHeaderSignature) < 64);
  assert (Sizeof (TLineHeader) <= ExtraBytesPerLine);
  InitConvertTable;

finalization


end.

