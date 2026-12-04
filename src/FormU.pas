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


unit FormU;

{$mode delphi}{$H+}


interface


uses
  LCLIntf, LCLType, Types, PaxWin, LMessages, Messages, SysUtils, Variants, Classes, Graphics, Controls, Forms, Dialogs;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


type

  TFormUlf = class (TForm)
    procedure Loaded; override;
    procedure AfterConstruction; override;
  private
    FHadMinSize: Boolean;
  end;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


// A form whose controls are moved into another window is never shown, and the LCL
// lays out only what is visible: this gives it its size and moves its controls by
// their anchors at once.
procedure   SetFormClientSize (F: TCustomForm; W, H: Integer);

// A length of the Windows layout in the enlarged layout of macOS
function    MacPx (N: Integer): Integer;


implementation

uses
  DebOutU, ComCtrls, PaxCtrls;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


// The forms are laid out in pixels for Windows with an 8 point font. The system font
// of macOS is larger and its controls need more room, so all dialogs are enlarged.
// The main window arranges itself and stays as it is.
const
  MacScale = 125;       // percent


procedure   ScaleControl (C: TControl; IsRoot: Boolean);
var
  I: Integer;
  W: TWinControl;
  P: TPoint;
begin
  if (IsRoot) then begin
    C.SetBounds (C.Left, C.Top, MulDiv (C.Width, MacScale, 100), MulDiv (C.Height, MacScale, 100));
  end else if (C is TTabSheet) then begin
    // placed by its page control
  end else begin
    P := Point (0, 0);
    C.SetBounds (MulDiv (C.Left, MacScale, 100) + P.X, MulDiv (C.Top, MacScale, 100) + P.Y, MulDiv (C.Width, MacScale, 100),
                 MulDiv (C.Height, MacScale, 100));
  end;
  C.Constraints.MinWidth := MulDiv (C.Constraints.MinWidth, MacScale, 100);
  C.Constraints.MinHeight := MulDiv (C.Constraints.MinHeight, MacScale, 100);
  C.Constraints.MaxWidth := MulDiv (C.Constraints.MaxWidth, MacScale, 100);
  C.Constraints.MaxHeight := MulDiv (C.Constraints.MaxHeight, MacScale, 100);
  if (C is TCustomListView) then begin
    for I := 0 to TListView (C).Columns.Count - 1 do begin
      if (TListView (C).Columns[I].Width > 0) then begin
        TListView (C).Columns[I].Width := MulDiv (TListView (C).Columns[I].Width, MacScale, 100);
      end;
    end;
  end;
  if (C is TPageControl) then TPageControl (C).Relayout;
  if (C is TWinControl) then begin
    W := TWinControl (C);
    for I := 0 to W.ControlCount - 1 do ScaleControl (W.Controls[I], false);
  end;
end;


// While the form is enlarged, the anchors must not move anything: every control
// gets its new place explicitly. Afterwards they apply again, from the new places.
type
  TAnchorList = array of record
    Control: TControl;
    Anchors: TAnchors;
  end;


procedure   ReleaseAnchors (C: TControl; var List: TAnchorList);
var
  I: Integer;
begin
  if (C.Align = alNone) then begin
    SetLength (List, Length (List) + 1);
    List[High (List)].Control := C;
    List[High (List)].Anchors := C.Anchors;
    C.Anchors := [akLeft, akTop];
  end;
  if (C is TWinControl) then begin
    for I := 0 to TWinControl (C).ControlCount - 1 do ReleaseAnchors (TWinControl (C).Controls[I], List);
  end;
end;


function    MacPx (N: Integer): Integer;
begin
  Result := MulDiv (N, MacScale, 100);
end;


procedure   GrowChildren (W: TWinControl; DX, DY: Integer);
var
  I, L, T, CW, CH: Integer;
  C: TControl;
  A: TAnchors;
begin
  for I := 0 to W.ControlCount - 1 do begin
    C := W.Controls[I];
    if (C is TTabSheet) then begin
      GrowChildren (TWinControl (C), DX, DY);
      continue;
    end;
    case C.Align of
      alNone: A := C.Anchors;
      alTop: A := [akLeft, akTop, akRight];
      alBottom: A := [akLeft, akRight, akBottom];
      alLeft: A := [akLeft, akTop, akBottom];
      alRight: A := [akTop, akRight, akBottom];
      alClient: A := [akLeft, akTop, akRight, akBottom];
      else A := [akLeft, akTop];
    end;
    L := C.Left; T := C.Top; CW := C.Width; CH := C.Height;
    if (akRight in A) then begin
      if (akLeft in A) then Inc (CW, DX) else Inc (L, DX);
    end;
    if (akBottom in A) then begin
      if (akTop in A) then Inc (CH, DY) else Inc (T, DY);
    end;
    if (CW < 0) then CW := 0;
    if (CH < 0) then CH := 0;
    if (C is TWinControl) then GrowChildren (TWinControl (C), CW - C.Width, CH - C.Height);
    C.SetBounds (L, T, CW, CH);
  end;
end;


procedure   SetFormClientSize (F: TCustomForm; W, H: Integer);
var
  List: TAnchorList;
  I, DX, DY: Integer;
begin
  DX := W - F.ClientWidth;
  DY := H - F.ClientHeight;
  if (DX = 0) and (DY = 0) then exit;
  F.DisableAlign;
  try
    GrowChildren (F, DX, DY);
    SetLength (List, 0);
    for I := 0 to F.ControlCount - 1 do ReleaseAnchors (F.Controls[I], List);
    F.ClientWidth := W;
    F.ClientHeight := H;
  finally
    F.EnableAlign;
  end;
  for I := 0 to High (List) do List[I].Control.Anchors := List[I].Anchors;
end;


procedure TFormUlf.Loaded;
const
  MethodName = 'Loaded';
begin
  DebOut (self, MethodName, 'begin...');
  // The minimum sizes in the form files include the window frame of Windows and
  // would enlarge the form here: the design size becomes the minimum instead.
  if (ClassName <> 'TMainWindow') then begin
    FHadMinSize := (Constraints.MinWidth > 0) or (Constraints.MinHeight > 0);
    Constraints.MinWidth := 0;
    Constraints.MinHeight := 0;
  end;
  inherited;
  // the fonts named in the form files are those of Windows: take the system font
  Font.Name := 'default';
  Font.Height := 0;
  DebOut (self, MethodName, 'end.');
end;


// Enlarge the form once everything is loaded and before OnCreate sees it.
procedure TFormUlf.AfterConstruction;
var
  List: TAnchorList;
  I: Integer;
begin
  if (ClassName <> 'TMainWindow') then begin
    // without a window the client size is not known and the anchors would start from a wrong one
    HandleNeeded;
    DebOut (self, 'Scale', Format ('before: client %dx%d size %dx%d', [ClientWidth, ClientHeight, Width, Height]));
    DisableAlign;
    try
      SetLength (List, 0);
      for I := 0 to ControlCount - 1 do ReleaseAnchors (Controls[I], List);
      ScaleControl (self, true);
      if (FHadMinSize) then begin
        Constraints.MinWidth := Width;
        Constraints.MinHeight := Height;
      end;
    finally
      EnableAlign;
    end;
    // only now every parent has its final size
    for I := 0 to High (List) do List[I].Control.Anchors := List[I].Anchors;
    DebOut (self, 'Scale', Format ('client %dx%d size %dx%d', [ClientWidth, ClientHeight, Width, Height]));
    for I := 0 to ControlCount - 1 do with Controls[I] do
      DebOut (self, 'Scale', Format ('  %s %d,%d %dx%d', [Name, Left, Top, Width, Height]));
  end;
  inherited;
end;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


end.

