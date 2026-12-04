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
//  The drawing routines for items, bar frames, popup frames and

//
//  macOS port: the Windows version draws its own toolbars and menus in the style
//  of TBX. Here the items (TToolbarElement) are kept as they are, but a menu bar
//  becomes the native main menu, popups become native popup menus and button bars
//  are drawn plainly.
//

unit ToolbarU;

{$mode delphi}{$H+}

interface


uses
  LCLIntf, LCLType, LMessages, LCLProc, Types, SysUtils, Classes, Graphics, Controls, Forms, ImgList, ActnList, Menus;


type

  TToolbarDock = class;
  TPaxonToolbar = class;
  TToolbarElement = class;
  TToolbarPopupMenu = class;

  // What an item shows in a bar (in a menu always image and text)
  TToolbarDisplay = (anStandard,       // image, text only without image
                     anImageAndText,
                     anTextOnly,
                     anImageOnly);

  // Behaviour of a bar when its space is not sufficient
  TToolbarShrink = (lkChevron,       // surplus items are cut off (no chevron on macOS)
                    lkWrap);         // items on several lines

  TToolbarElementActionLink = class (TActionLink)
  protected
    FClient: TToolbarElement;
    procedure   AssignClient (AClient: TObject); override;
    function    IsAutoCheckLinked: Boolean; virtual;
    function    IsCaptionLinked: Boolean; override;
    function    IsCheckedLinked: Boolean; override;
    function    IsEnabledLinked: Boolean; override;
    function    IsGroupIndexLinked: Boolean; override;
    function    IsHintLinked: Boolean; override;
    function    IsImageIndexLinked: Boolean; override;
    function    IsShortCutLinked: Boolean; override;
    function    IsVisibleLinked: Boolean; override;
    function    IsOnExecuteLinked: Boolean; override;
    procedure   SetAutoCheck (Value: Boolean); override;
    procedure   SetCaption (const Value: String); override;
    procedure   SetChecked (Value: Boolean); override;
    procedure   SetEnabled (Value: Boolean); override;
    procedure   SetGroupIndex (Value: Integer); override;
    procedure   SetHint (const Value: String); override;
    procedure   SetImageIndex (Value: Integer); override;
    procedure   SetShortCut (Value: TShortCut); override;
    procedure   SetVisible (Value: Boolean); override;
    procedure   SetOnExecute (Value: TNotifyEvent); override;
  end;


  TToolbarElement = class (TComponent)
  private
    FActionLink: TToolbarElementActionLink;
    FDisplayMode: TToolbarDisplay;
    FAutoCheck: Boolean;
    FToolbarImages: TCustomImageList;
    FCaption: String;
    FChecked: Boolean;
    FParentElement: TToolbarElement;
    FEnabled: Boolean;
    FBoldText: Boolean;
    FGroupIndex: Integer;
    FHint: String;
    FImageIndex: TImageIndex;
    FChildren: TList;
    FRadioItem: Boolean;
    FShortCut: TShortCut;
    FVisible: Boolean;
    FRootOf: TComponent;      // bar or popup menu if this is its root
    FMenuItem: TMenuItem;     // mirror in a native menu (macOS port)
    FOnClick: TNotifyEvent;
    function    GetAction: TBasicAction;
    function    GetCount: Integer;
    function    GetItem (Index: Integer): TToolbarElement;
    function    IsCaptionStored: Boolean;
    function    IsCheckedStored: Boolean;
    function    IsEnabledStored: Boolean;
    function    IsHintStored: Boolean;
    function    IsImageIndexStored: Boolean;
    function    IsOnClickStored: Boolean;
    function    IsShortCutStored: Boolean;
    function    IsVisibleStored: Boolean;
    function    IsAutoCheckStored: Boolean;
    procedure   SetAction (Value: TBasicAction);
    procedure   SetDisplayMode (Value: TToolbarDisplay);
    procedure   SetToolbarImages (Value: TCustomImageList);
    procedure   SetCaption (const Value: String);
    procedure   SetChecked (Value: Boolean);
    procedure   SetEnabled (Value: Boolean);
    procedure   SetBoldText (Value: Boolean);
    procedure   SetGroupIndex (Value: Integer);
    procedure   SetImageIndex (Value: TImageIndex);
    procedure   SetRadioItem (Value: Boolean);
    procedure   SetShortCut (Value: TShortCut);
    procedure   SetVisible (Value: Boolean);
    procedure   DoActionChange (Sender: TObject);
    procedure   DeselectGroup;
  protected
    procedure   ActionChange (Sender: TObject; CheckDefaults: Boolean); virtual;
    procedure   SignalChange (ArrangeElements: Boolean);
    procedure   GetChildren (Proc: TGetChildProc; Root: TComponent); override;
    procedure   Notification (AComponent: TComponent; Operation: TOperation); override;
    procedure   SetChildOrder (Child: TComponent; Order: Integer); override;
    procedure   SetParentComponent (Value: TComponent); override;
  public
    constructor Create (AOwner: TComponent); override;
    destructor  Destroy; override;
    function    GetParentComponent: TComponent; override;
    function    HasParent: Boolean; override;
    procedure   Add (Element: TToolbarElement);
    procedure   Insert (Index: Integer; Element: TToolbarElement);
    procedure   Remove (Element: TToolbarElement);
    procedure   Clear;
    function    IndexOf (Element: TToolbarElement): Integer;
    procedure   Click; virtual;
    procedure   InitiateAction; virtual;
    function    IsSubmenu: Boolean; virtual;
    function    IsSeparator: Boolean; virtual;
    function    TreeRoot: TToolbarElement;
    function    OwnerToolbar: TPaxonToolbar;
    function    EffectiveImages: TCustomImageList;
    function    ShortcutLabel: String;
    function    AcceleratorChar: Char;
    property    Count: Integer read GetCount;
    property    Items[Index: Integer]: TToolbarElement read GetItem; default;
    property    Parent: TToolbarElement read FParentElement;
    property    MenuItem: TMenuItem read FMenuItem write FMenuItem;
  published
    property    Action: TBasicAction read GetAction write SetAction;
    property    DisplayMode: TToolbarDisplay read FDisplayMode write SetDisplayMode default anStandard;
    property    AutoCheck: Boolean read FAutoCheck write FAutoCheck stored IsAutoCheckStored default false;
    property    ToolbarImages: TCustomImageList read FToolbarImages write SetToolbarImages;
    property    Caption: String read FCaption write SetCaption stored IsCaptionStored;
    property    Checked: Boolean read FChecked write SetChecked stored IsCheckedStored default false;
    property    Enabled: Boolean read FEnabled write SetEnabled stored IsEnabledStored default true;
    property    BoldText: Boolean read FBoldText write SetBoldText default false;
    property    GroupIndex: Integer read FGroupIndex write SetGroupIndex default 0;
    property    Hint: String read FHint write FHint stored IsHintStored;
    property    ImageIndex: TImageIndex read FImageIndex write SetImageIndex stored IsImageIndexStored default -1;
    property    RadioItem: Boolean read FRadioItem write SetRadioItem default false;
    property    ShortCut: TShortCut read FShortCut write SetShortCut stored IsShortCutStored default 0;
    property    Visible: Boolean read FVisible write SetVisible stored IsVisibleStored default true;
    property    OnClick: TNotifyEvent read FOnClick write FOnClick stored IsOnClickStored;
  end;


  TToolbarSubmenu = class (TToolbarElement)
  public
    function    IsSubmenu: Boolean; override;
  end;


  TToolbarSeparator = class (TToolbarElement)
  public
    function    IsSeparator: Boolean; override;
  end;


  // Position of an item in a bar (client coordinates)
  TElementSlot = record
    Element: TToolbarElement;
    R: TRect;
  end;

  TElementSlots = array of TElementSlot;


  TToolbarDock = class (TCustomControl)
  private
    FBackgroundOnToolbars: Boolean;
    FArranging: Boolean;
  protected
    procedure   AlignControls (AControl: TControl; var ARect: TRect); override;
    procedure   Loaded; override;
    procedure   Paint; override;
    procedure   Resize; override;
  public
    constructor Create (AOwner: TComponent); override;
    procedure   ArrangeElements;
    function    ToolbarCount: Integer;
  published
    property    BackgroundOnToolbars: Boolean read FBackgroundOnToolbars write FBackgroundOnToolbars default true;
    property    Color default clNone;
    property    Cursor;
    property    Visible;
    property    OnMouseDown;
    property    OnMouseMove;
    property    OnMouseUp;
    property    OnResize;
  end;


  TPaxonToolbar = class (TCustomControl)
  private
    FUpdateLevel: Integer;
    FArrangeNeeded: Boolean;
    FImageOverText: Boolean;
    FToolbarImages: TCustomImageList;
    FAssignedImagesLink: TChangeLink;
    FDockRow: Integer;
    FPressedElement: TToolbarElement;
    FHotElement: TToolbarElement;
    FShowElementHints: Boolean;
    FShrink: TToolbarShrink;
    FMenuBar: Boolean;
    FElementSlots: TElementSlots;
    FProcessShortCuts: Boolean;
    FStretch: Boolean;
    FUpdateActions: Boolean;
    FRootElement: TToolbarElement;
    FMainMenu: TMainMenu;
    FPopup: TPopupMenu;
    FContentHeight: Integer;
    procedure   ToolbarImagesChanged (Sender: TObject);
    function    GetCurrentDock: TToolbarDock;
    procedure   SetImageOverText (Value: Boolean);
    procedure   SetToolbarImages (Value: TCustomImageList);
    procedure   SetDockRow (Value: Integer);
    procedure   SetShrink (Value: TToolbarShrink);
    procedure   SetMenuBar (Value: Boolean);
    procedure   SetStretch (Value: Boolean);
    function    Layout (WidthPx: Integer; Apply: Boolean): TPoint;
    function    MeasureElement (E: TToolbarElement): TPoint;
    procedure   DrawElement (E: TToolbarElement; const R: TRect);
    procedure   RebuildMainMenu;
    procedure   MenuItemClick (Sender: TObject);
    procedure   UpdateActionsOfElements;
  protected
    procedure   Resize; override;
    procedure   GetChildren (Proc: TGetChildProc; Root: TComponent); override;
    procedure   Loaded; override;
    procedure   MouseDown (Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure   MouseMove (Shift: TShiftState; X, Y: Integer); override;
    procedure   MouseUp (Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure   MouseLeave; override;
    procedure   Notification (AComponent: TComponent; Operation: TOperation); override;
    procedure   Paint; override;
    procedure   SetChildOrder (Child: TComponent; Order: Integer); override;
  public
    constructor Create (AOwner: TComponent); override;
    destructor  Destroy; override;
    procedure   BeginUpdate;
    procedure   EndUpdate;
    procedure   InitiateAction; override;
    procedure   ElementChanged (Element: TToolbarElement; ArrangeElements: Boolean);
    function    ElementAt (const P: TPoint): TToolbarElement;
    function    ElementRect (Element: TToolbarElement): TRect;
    function    ContentSize (LengthValue: Integer): TPoint;
    function    MinimumLength: Integer;
    procedure   ArrangeElements;
    procedure   FitInto (WidthPx, FitHeight: Integer);
    function    IsShortCut (ShortcutKey: TShortCut): Boolean;
    function    OpenMenu (Element: TToolbarElement; ByKeyboard: Boolean): Boolean;
    property    CurrentDock: TToolbarDock read GetCurrentDock;
    property    Items: TToolbarElement read FRootElement;
  published
    property    ImageOverText: Boolean read FImageOverText write SetImageOverText default false;
    property    Caption;
    property    Color default clNone;
    property    DockRow: Integer read FDockRow write SetDockRow default 0;
    property    ShowElementHints: Boolean read FShowElementHints write FShowElementHints default false;
    property    Images: TCustomImageList read FToolbarImages write SetToolbarImages;
    property    Shrink: TToolbarShrink read FShrink write SetShrink default lkChevron;
    property    MenuBar: Boolean read FMenuBar write SetMenuBar default false;
    property    ParentShowHint;
    property    ProcessShortCuts: Boolean read FProcessShortCuts write FProcessShortCuts default false;
    property    ShowHint;
    property    Stretch: Boolean read FStretch write SetStretch default false;
    property    UpdateActions: Boolean read FUpdateActions write FUpdateActions default true;
    property    Visible;
  end;


  TToolbarPopupMenu = class (TComponent)
  private
    FToolbarImages: TCustomImageList;
    FRootElement: TToolbarElement;
    FClicked: TToolbarElement;
    procedure   SetToolbarImages (Value: TCustomImageList);
    procedure   MenuItemClick (Sender: TObject);
  protected
    procedure   GetChildren (Proc: TGetChildProc; Root: TComponent); override;
    procedure   Notification (AComponent: TComponent; Operation: TOperation); override;
    procedure   SetChildOrder (Child: TComponent; Order: Integer); override;
  public
    constructor Create (AOwner: TComponent); override;
    destructor  Destroy; override;
    procedure   Popup (X, Y: Integer);
    property    Items: TToolbarElement read FRootElement;
  published
    property    Images: TCustomImageList read FToolbarImages write SetToolbarImages;
  end;


// Menu shortcuts use Cmd on macOS where Windows uses Ctrl.
function    MacShortCut (S: TShortCut): TShortCut;


implementation


const
  PadX = 7;            // space left and right of an item
  PadY = 4;
  Gap = 4;             // between image and text
  SeparatorWidth = 9;
  MinRowHeight = 24;


function    MacShortCut (S: TShortCut): TShortCut;
var
  Key: Word;
  Shift: TShiftState;
begin
  ShortCutToKey (S, Key, Shift);
  if (ssCtrl in Shift) then Shift := Shift - [ssCtrl] + [ssMeta];
  // Alt+F4 has no meaning on macOS; Cmd+Q is provided by the application menu.
  if (Key = VK_F4) and (ssAlt in Shift) then begin
    Result := 0;
  end else begin
    Result := KeyToShortCut (Key, Shift);
  end;
end;


// Text without the '&' that marks the accelerator; U = its position (0: none)
function    WithoutPrefix (const S: String; out U: Integer): String;
var
  I: Integer;
begin
  Result := '';
  U := 0;
  I := 1;
  while (I <= Length (S)) do begin
    if (S[I] = '&') and (I < Length (S)) then begin
      Inc (I);
      if (S[I] <> '&') and (U = 0) then U := Length (Result) + 1;
    end;
    Result := Result + S[I];
    Inc (I);
  end;
end;


function    ToolbarCaption (const S: String): String;
var
  U: Integer;
begin
  result := WithoutPrefix (S, U);
  if (Copy (result, Length (result) - 2, 3) = '...') then begin
    SetLength (result, Length (result) - 3);
  end else if (Length (result) > 0) and (result[Length (result)] = ':') then begin
    SetLength (result, Length (result) - 1);
  end;
end;


// Fills a native menu with the children of an item
procedure   FillMenu (Target: TMenuItem; Source: TToolbarElement; Handler: TNotifyEvent; UseMacShortCuts: Boolean);
var
  I: Integer;
  E: TToolbarElement;
  M: TMenuItem;
begin
  for I := 0 to Source.Count - 1 do begin
    E := Source[I];
    M := TMenuItem.Create (Target);
    if (E.IsSeparator) then begin
      M.Caption := '-';
    end else begin
      M.Caption := E.Caption;
      M.Enabled := E.Enabled;
      M.Checked := E.Checked;
      M.RadioItem := E.RadioItem or (E.GroupIndex <> 0);
      if (UseMacShortCuts) then M.ShortCut := MacShortCut (E.ShortCut);
      M.Tag := PtrInt (E);
      if (E.IsSubmenu) then begin
        FillMenu (M, E, Handler, UseMacShortCuts);
      end else begin
        M.OnClick := Handler;
      end;
    end;
    M.Visible := E.Visible;
    E.MenuItem := M;
    Target.Add (M);
  end;
end;


procedure   ForgetMenuItems (Source: TToolbarElement);
var
  I: Integer;
begin
  Source.MenuItem := nil;
  for I := 0 to Source.Count - 1 do ForgetMenuItems (Source[I]);
end;


procedure   UpdateActionsOf (Source: TToolbarElement);
var
  I: Integer;
begin
  for I := 0 to Source.Count - 1 do begin
    Source[I].InitiateAction;
    if (Source[I].Count > 0) then UpdateActionsOf (Source[I]);
  end;
end;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


procedure   TToolbarElementActionLink.AssignClient (AClient: TObject);
begin
  FClient := AClient as TToolbarElement;
end;


function    TToolbarElementActionLink.IsAutoCheckLinked: Boolean;
begin
  result := FClient.AutoCheck = (Action as TCustomAction).AutoCheck;
end;


function    TToolbarElementActionLink.IsCaptionLinked: Boolean;
begin
  result := inherited IsCaptionLinked and (FClient.Caption = (Action as TCustomAction).Caption);
end;


function    TToolbarElementActionLink.IsCheckedLinked: Boolean;
begin
  result := inherited IsCheckedLinked and (FClient.Checked = (Action as TCustomAction).Checked);
end;


function    TToolbarElementActionLink.IsEnabledLinked: Boolean;
begin
  result := inherited IsEnabledLinked and (FClient.Enabled = (Action as TCustomAction).Enabled);
end;


function    TToolbarElementActionLink.IsGroupIndexLinked: Boolean;
begin
  result := inherited IsGroupIndexLinked and (FClient.GroupIndex = (Action as TCustomAction).GroupIndex);
end;


function    TToolbarElementActionLink.IsHintLinked: Boolean;
begin
  result := inherited IsHintLinked and (FClient.Hint = (Action as TCustomAction).Hint);
end;


function    TToolbarElementActionLink.IsImageIndexLinked: Boolean;
begin
  result := inherited IsImageIndexLinked and (FClient.ImageIndex = (Action as TCustomAction).ImageIndex);
end;


function    TToolbarElementActionLink.IsShortCutLinked: Boolean;
begin
  result := inherited IsShortCutLinked and (FClient.ShortCut = (Action as TCustomAction).ShortCut);
end;


function    TToolbarElementActionLink.IsVisibleLinked: Boolean;
begin
  result := inherited IsVisibleLinked and (FClient.Visible = (Action as TCustomAction).Visible);
end;


function    TToolbarElementActionLink.IsOnExecuteLinked: Boolean;
begin
  result := inherited IsOnExecuteLinked and (@FClient.OnClick = @Action.OnExecute);
end;


procedure   TToolbarElementActionLink.SetAutoCheck (Value: Boolean);
begin
  if (IsAutoCheckLinked) then FClient.AutoCheck := Value;
end;


procedure   TToolbarElementActionLink.SetCaption (const Value: String);
begin
  if (IsCaptionLinked) then FClient.Caption := Value;
end;


procedure   TToolbarElementActionLink.SetChecked (Value: Boolean);
begin
  if (IsCheckedLinked) then FClient.Checked := Value;
end;


procedure   TToolbarElementActionLink.SetEnabled (Value: Boolean);
begin
  if (IsEnabledLinked) then FClient.Enabled := Value;
end;


procedure   TToolbarElementActionLink.SetGroupIndex (Value: Integer);
begin
  if (IsGroupIndexLinked) then FClient.GroupIndex := Value;
end;


procedure   TToolbarElementActionLink.SetHint (const Value: String);
begin
  if (IsHintLinked) then FClient.Hint := Value;
end;


procedure   TToolbarElementActionLink.SetImageIndex (Value: Integer);
begin
  if (IsImageIndexLinked) then FClient.ImageIndex := Value;
end;


procedure   TToolbarElementActionLink.SetShortCut (Value: TShortCut);
begin
  if (IsShortCutLinked) then FClient.ShortCut := Value;
end;


procedure   TToolbarElementActionLink.SetVisible (Value: Boolean);
begin
  if (IsVisibleLinked) then FClient.Visible := Value;
end;


procedure   TToolbarElementActionLink.SetOnExecute (Value: TNotifyEvent);
begin
  if (IsOnExecuteLinked) then FClient.OnClick := Value;
end;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
//  TToolbarElement
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


constructor TToolbarElement.Create (AOwner: TComponent);
begin
  inherited Create (AOwner);
  FEnabled := true;
  FVisible := true;
  FImageIndex := -1;
  FChildren := TList.Create;
end;


destructor  TToolbarElement.Destroy;
var
  I: Integer;
  K: TToolbarElement;
begin
  if (assigned (FParentElement)) then FParentElement.Remove (self);
  // Children belong to the item, even if the form owns them
  for I := FChildren.Count - 1 downto 0 do begin
    K := TToolbarElement(FChildren[I]);
    K.FParentElement := nil;
    FChildren.Delete (I);
    K.Free;
  end;
  FreeAndNil (FChildren);
  FreeAndNil (FActionLink);
  inherited Destroy;
end;


function    TToolbarElement.GetCount: Integer;
begin
  result := FChildren.Count;
end;


function    TToolbarElement.GetItem (Index: Integer): TToolbarElement;
begin
  result := TToolbarElement(FChildren[Index]);
end;


procedure   TToolbarElement.Add (Element: TToolbarElement);
begin
  Insert (FChildren.Count, Element);
end;


procedure   TToolbarElement.Insert (Index: Integer; Element: TToolbarElement);
begin
  if (Element.FParentElement = self) then exit;
  if (assigned (Element.FParentElement)) then Element.FParentElement.Remove (Element);
  if (Index < 0) then Index := 0;
  if (Index > FChildren.Count) then Index := FChildren.Count;
  FChildren.Insert (Index, Element);
  Element.FParentElement := self;
  SignalChange (true);
end;


procedure   TToolbarElement.Remove (Element: TToolbarElement);
var
  L: TPaxonToolbar;
begin
  if (FChildren.Remove (Element) >= 0) then begin
    Element.FParentElement := nil;
    L := OwnerToolbar;
    if (assigned (L)) then begin
      if (L.FHotElement = Element) then L.FHotElement := nil;
      if (L.FPressedElement = Element) then L.FPressedElement := nil;
    end;
    SignalChange (true);
  end;
end;


procedure   TToolbarElement.Clear;
var
  I: Integer;
begin
  for I := FChildren.Count - 1 downto 0 do TToolbarElement(FChildren[I]).Free;
end;


function    TToolbarElement.IndexOf (Element: TToolbarElement): Integer;
begin
  result := FChildren.IndexOf (Element);
end;


function    TToolbarElement.TreeRoot: TToolbarElement;
begin
  result := self;
  while (assigned (result.FParentElement)) do result := result.FParentElement;
end;


function    TToolbarElement.OwnerToolbar: TPaxonToolbar;
var
  W: TToolbarElement;
begin
  W := TreeRoot;
  if (W.FRootOf is TPaxonToolbar) then result := TPaxonToolbar(W.FRootOf) else result := nil;
end;


function    TToolbarElement.EffectiveImages: TCustomImageList;
var
  E: TToolbarElement;
begin
  // Images of the parent items, otherwise of the bar or popup menu
  result := nil;
  E := FParentElement;
  while (assigned (E)) do begin
    if (assigned (E.FToolbarImages)) then begin
      result := E.FToolbarImages;
      exit;
    end;
    if (E.FRootOf is TPaxonToolbar) then begin
      result := TPaxonToolbar(E.FRootOf).Images;
      exit;
    end;
    if (E.FRootOf is TToolbarPopupMenu) then begin
      result := TToolbarPopupMenu(E.FRootOf).Images;
      exit;
    end;
    E := E.FParentElement;
  end;
end;


function    TToolbarElement.ShortcutLabel: String;
begin
  if (FShortCut <> 0) then result := ShortCutToText (FShortCut) else result := '';
end;


function    TToolbarElement.AcceleratorChar: Char;
var
  U: Integer;
  S: String;
begin
  S := WithoutPrefix (FCaption, U);
  if (U > 0) then result := AnsiUpperCase (S[U])[1] else result := #0;
end;


function    TToolbarElement.IsSubmenu: Boolean;
begin
  result := false;
end;


function    TToolbarElement.IsSeparator: Boolean;
begin
  result := false;
end;


procedure   TToolbarElement.SignalChange (ArrangeElements: Boolean);
var
  L: TPaxonToolbar;
begin
  if (csLoading in ComponentState) or (csDestroying in ComponentState) then exit;
  L := OwnerToolbar;
  if (assigned (L)) then L.ElementChanged (self, ArrangeElements);
end;


procedure   TToolbarElement.DeselectGroup;
var
  I: Integer;
  E: TToolbarElement;
begin
  if (FGroupIndex = 0) or (not assigned (FParentElement)) then exit;
  for I := 0 to FParentElement.Count - 1 do begin
    E := FParentElement[I];
    if (E <> self) and (E.FGroupIndex = FGroupIndex) and (E.FChecked) then E.Checked := false;
  end;
end;


procedure   TToolbarElement.Click;
begin
  if (not FEnabled) then exit;
  if (FAutoCheck) and not (assigned (FActionLink) and (FActionLink.Action is TCustomAction) and
                           TCustomAction(FActionLink.Action).AutoCheck) then begin
    if (FGroupIndex <> 0) then Checked := true else Checked := not FChecked;
  end;
  if (assigned (FOnClick)) and ((Action = nil) or (@FOnClick <> @Action.OnExecute)) then begin
    FOnClick (self);
  end else if (not (csDesigning in ComponentState)) and (assigned (FActionLink)) then begin
    FActionLink.Execute (self);
  end else if (assigned (FOnClick)) then begin
    FOnClick (self);
  end;
end;


procedure   TToolbarElement.InitiateAction;
begin
  if (assigned (FActionLink)) then FActionLink.Update;
end;


function    TToolbarElement.GetAction: TBasicAction;
begin
  if (assigned (FActionLink)) then result := FActionLink.Action else result := nil;
end;


procedure   TToolbarElement.SetAction (Value: TBasicAction);
begin
  if (Value = nil) then begin
    FreeAndNil (FActionLink);
  end else begin
    if (FActionLink = nil) then FActionLink := TToolbarElementActionLink.Create (self);
    FActionLink.Action := Value;
    FActionLink.OnChange := DoActionChange;
    ActionChange (Value, csLoading in Value.ComponentState);
    Value.FreeNotification (self);
  end;
end;


procedure   TToolbarElement.DoActionChange (Sender: TObject);
begin
  if (Sender = Action) then ActionChange (Sender, false);
end;


procedure   TToolbarElement.ActionChange (Sender: TObject; CheckDefaults: Boolean);
begin
  if (Sender is TCustomAction) then with TCustomAction(Sender) do begin
    if (not CheckDefaults) or (self.AutoCheck = false) then self.AutoCheck := AutoCheck;
    if (not CheckDefaults) or (self.Caption = '') then self.Caption := Caption;
    if (not CheckDefaults) or (self.Checked = false) then self.Checked := Checked;
    if (not CheckDefaults) or (self.Enabled = true) then self.Enabled := Enabled;
    if (not CheckDefaults) or (self.GroupIndex = 0) then self.GroupIndex := GroupIndex;
    if (not CheckDefaults) or (self.Hint = '') then self.Hint := Hint;
    if (not CheckDefaults) or (self.ImageIndex = -1) then self.ImageIndex := ImageIndex;
    if (not CheckDefaults) or (self.ShortCut = scNone) then self.ShortCut := ShortCut;
    if (not CheckDefaults) or (self.Visible = true) then self.Visible := Visible;
    if (not CheckDefaults) or not assigned (self.OnClick) then self.OnClick := OnExecute;
  end;
end;


procedure   TToolbarElement.Notification (AComponent: TComponent; Operation: TOperation);
begin
  inherited Notification (AComponent, Operation);
  if (Operation = opRemove) then begin
    if (AComponent = Action) then Action := nil;
    if (AComponent = FToolbarImages) then FToolbarImages := nil;
  end;
end;


function    TToolbarElement.IsAutoCheckStored: Boolean;
begin
  result := (FActionLink = nil) or not FActionLink.IsAutoCheckLinked;
end;


function    TToolbarElement.IsCaptionStored: Boolean;
begin
  result := (FActionLink = nil) or not FActionLink.IsCaptionLinked;
end;


function    TToolbarElement.IsCheckedStored: Boolean;
begin
  result := (FActionLink = nil) or not FActionLink.IsCheckedLinked;
end;


function    TToolbarElement.IsEnabledStored: Boolean;
begin
  result := (FActionLink = nil) or not FActionLink.IsEnabledLinked;
end;


function    TToolbarElement.IsHintStored: Boolean;
begin
  result := (FActionLink = nil) or not FActionLink.IsHintLinked;
end;


function    TToolbarElement.IsImageIndexStored: Boolean;
begin
  result := (FActionLink = nil) or not FActionLink.IsImageIndexLinked;
end;


function    TToolbarElement.IsOnClickStored: Boolean;
begin
  result := (FActionLink = nil) or not FActionLink.IsOnExecuteLinked;
end;


function    TToolbarElement.IsShortCutStored: Boolean;
begin
  result := (FActionLink = nil) or not FActionLink.IsShortCutLinked;
end;


function    TToolbarElement.IsVisibleStored: Boolean;
begin
  result := (FActionLink = nil) or not FActionLink.IsVisibleLinked;
end;


procedure   TToolbarElement.SetDisplayMode (Value: TToolbarDisplay);
begin
  if (FDisplayMode <> Value) then begin
    FDisplayMode := Value;
    SignalChange (true);
  end;
end;


procedure   TToolbarElement.SetToolbarImages (Value: TCustomImageList);
begin
  if (FToolbarImages <> Value) then begin
    FToolbarImages := Value;
    if (assigned (Value)) then Value.FreeNotification (self);
    SignalChange (true);
  end;
end;


procedure   TToolbarElement.SetCaption (const Value: String);
begin
  if (FCaption <> Value) then begin
    FCaption := Value;
    SignalChange (true);
  end;
end;


procedure   TToolbarElement.SetChecked (Value: Boolean);
begin
  if (FChecked <> Value) then begin
    FChecked := Value;
    if (Value) then DeselectGroup;
    SignalChange (false);
  end;
end;


procedure   TToolbarElement.SetEnabled (Value: Boolean);
begin
  if (FEnabled <> Value) then begin
    FEnabled := Value;
    SignalChange (false);
  end;
end;


procedure   TToolbarElement.SetBoldText (Value: Boolean);
begin
  if (FBoldText <> Value) then begin
    FBoldText := Value;
    SignalChange (true);
  end;
end;


procedure   TToolbarElement.SetGroupIndex (Value: Integer);
begin
  if (FGroupIndex <> Value) then begin
    FGroupIndex := Value;
    if (FChecked) then DeselectGroup;
  end;
end;


procedure   TToolbarElement.SetImageIndex (Value: TImageIndex);
begin
  if (FImageIndex <> Value) then begin
    FImageIndex := Value;
    SignalChange (true);
  end;
end;


procedure   TToolbarElement.SetRadioItem (Value: Boolean);
begin
  if (FRadioItem <> Value) then begin
    FRadioItem := Value;
    SignalChange (false);
  end;
end;


procedure   TToolbarElement.SetShortCut (Value: TShortCut);
begin
  if (FShortCut <> Value) then begin
    FShortCut := Value;
    SignalChange (false);
  end;
end;


procedure   TToolbarElement.SetVisible (Value: Boolean);
begin
  if (FVisible <> Value) then begin
    FVisible := Value;
    SignalChange (true);
  end;
end;


procedure   TToolbarElement.GetChildren (Proc: TGetChildProc; Root: TComponent);
var
  I: Integer;
begin
  for I := 0 to FChildren.Count - 1 do begin
    if (TToolbarElement(FChildren[I]).Owner = Root) then Proc (TToolbarElement(FChildren[I]));
  end;
end;


function    TToolbarElement.GetParentComponent: TComponent;
begin
  if (assigned (FParentElement)) then begin
    if (assigned (FParentElement.FRootOf)) then result := FParentElement.FRootOf else result := FParentElement;
  end else begin
    result := nil;
  end;
end;


function    TToolbarElement.HasParent: Boolean;
begin
  result := true;
end;


procedure   TToolbarElement.SetParentComponent (Value: TComponent);
begin
  if (assigned (FParentElement)) then FParentElement.Remove (self);
  if (Value is TPaxonToolbar) then begin
    TPaxonToolbar(Value).Items.Add (self);
  end else if (Value is TToolbarPopupMenu) then begin
    TToolbarPopupMenu(Value).Items.Add (self);
  end else if (Value is TToolbarElement) then begin
    TToolbarElement(Value).Add (self);
  end;
end;


procedure   TToolbarElement.SetChildOrder (Child: TComponent; Order: Integer);
var
  I: Integer;
begin
  I := FChildren.IndexOf (Child);
  if (I >= 0) and (Order >= 0) and (Order < FChildren.Count) then FChildren.Move (I, Order);
end;


function    TToolbarSubmenu.IsSubmenu: Boolean;
begin
  result := true;
end;


function    TToolbarSeparator.IsSeparator: Boolean;
begin
  result := true;
end;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


constructor TToolbarDock.Create (AOwner: TComponent);
begin
  inherited Create (AOwner);
  ControlStyle := ControlStyle + [csAcceptsControls];
  FBackgroundOnToolbars := true;
  Color := clNone;
  Align := alTop;
  Height := 9;
end;


procedure   TToolbarDock.Loaded;
begin
  inherited Loaded;
  ArrangeElements;
end;


procedure   TToolbarDock.Resize;
begin
  inherited Resize;
  ArrangeElements;
end;


procedure   TToolbarDock.AlignControls (AControl: TControl; var ARect: TRect);
begin
  // The bars are arranged by ArrangeElements, not by the LCL
  ArrangeElements;
end;


procedure   TToolbarDock.Paint;
begin
  if (Color <> clNone) and (Color <> clDefault) then begin
    Canvas.Brush.Color := Color;
    Canvas.FillRect (ClientRect);
  end;
end;


function    TToolbarDock.ToolbarCount: Integer;
var
  I: Integer;
begin
  result := 0;
  for I := 0 to ControlCount - 1 do begin
    if (Controls[I] is TPaxonToolbar) then Inc (result);
  end;
end;


procedure   TToolbarDock.ArrangeElements;
var
  I, J, Y, H, Row, NextRow: Integer;
  L: TPaxonToolbar;
begin
  if (FArranging) or (csLoading in ComponentState) or (csDestroying in ComponentState) then exit;
  FArranging := true;
  try
    Y := 0;
    Row := -MaxInt;
    repeat
      // next higher row
      NextRow := MaxInt;
      for I := 0 to ControlCount - 1 do begin
        if (Controls[I] is TPaxonToolbar) then begin
          J := TPaxonToolbar(Controls[I]).DockRow;
          if (J > Row) and (J < NextRow) then NextRow := J;
        end;
      end;
      if (NextRow = MaxInt) then break;
      Row := NextRow;
      for I := 0 to ControlCount - 1 do begin
        if (Controls[I] is TPaxonToolbar) then begin
          L := TPaxonToolbar(Controls[I]);
          if (L.DockRow = Row) and (L.Visible) and (not L.MenuBar) then begin
            H := L.ContentSize (ClientWidth).Y;
            L.SetBounds (0, Y, ClientWidth, H);
            L.Layout (ClientWidth, true);
            Inc (Y, H);
          end;
        end;
      end;
    until false;
    if (Y <> Height) then Height := Y;
  finally
    FArranging := false;
  end;
end;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


constructor TPaxonToolbar.Create (AOwner: TComponent);
begin
  inherited Create (AOwner);
  ControlStyle := ControlStyle + [csCaptureMouse, csClickEvents, csDoubleClicks] - [csAcceptsControls];
  FRootElement := TToolbarElement.Create (nil);
  FRootElement.FRootOf := self;
  FAssignedImagesLink := TChangeLink.Create;
  FAssignedImagesLink.OnChange := ToolbarImagesChanged;
  FUpdateActions := true;
  Color := clNone;
  Width := 23;
  Height := 22;
end;


destructor  TPaxonToolbar.Destroy;
begin
  ForgetMenuItems (FRootElement);
  FreeAndNil (FRootElement);
  FreeAndNil (FAssignedImagesLink);
  inherited Destroy;
end;


procedure   TPaxonToolbar.ToolbarImagesChanged (Sender: TObject);
begin
  ArrangeElements;
end;


function    TPaxonToolbar.GetCurrentDock: TToolbarDock;
begin
  if (Parent is TToolbarDock) then result := TToolbarDock(Parent) else result := nil;
end;


procedure   TPaxonToolbar.SetImageOverText (Value: Boolean);
begin
  if (FImageOverText <> Value) then begin
    FImageOverText := Value;
    ArrangeElements;
  end;
end;


procedure   TPaxonToolbar.SetToolbarImages (Value: TCustomImageList);
begin
  if (FToolbarImages = Value) then exit;
  if (assigned (FToolbarImages)) then FToolbarImages.UnRegisterChanges (FAssignedImagesLink);
  FToolbarImages := Value;
  if (assigned (FToolbarImages)) then begin
    FToolbarImages.RegisterChanges (FAssignedImagesLink);
    FToolbarImages.FreeNotification (self);
  end;
  ArrangeElements;
end;


procedure   TPaxonToolbar.SetDockRow (Value: Integer);
begin
  if (FDockRow <> Value) then begin
    FDockRow := Value;
    if (assigned (CurrentDock)) then CurrentDock.ArrangeElements;
  end;
end;


procedure   TPaxonToolbar.SetShrink (Value: TToolbarShrink);
begin
  if (FShrink <> Value) then begin
    FShrink := Value;
    ArrangeElements;
  end;
end;


procedure   TPaxonToolbar.SetMenuBar (Value: Boolean);
begin
  if (FMenuBar <> Value) then begin
    FMenuBar := Value;
    if (FMenuBar) then Visible := false;
    if (not (csLoading in ComponentState)) then RebuildMainMenu;
  end;
end;


procedure   TPaxonToolbar.SetStretch (Value: Boolean);
begin
  FStretch := Value;
end;


procedure   TPaxonToolbar.GetChildren (Proc: TGetChildProc; Root: TComponent);
begin
  FRootElement.GetChildren (Proc, Root);
end;


procedure   TPaxonToolbar.SetChildOrder (Child: TComponent; Order: Integer);
begin
  FRootElement.SetChildOrder (Child, Order);
end;


procedure   TPaxonToolbar.Notification (AComponent: TComponent; Operation: TOperation);
begin
  inherited Notification (AComponent, Operation);
  if (Operation = opRemove) then begin
    if (AComponent = FToolbarImages) then FToolbarImages := nil;
    if (AComponent = FMainMenu) then FMainMenu := nil;
    if (AComponent = FPopup) then FPopup := nil;
  end;
end;


procedure   TPaxonToolbar.Loaded;
begin
  inherited Loaded;
  if (FMenuBar) then begin
    Visible := false;
    RebuildMainMenu;
  end else begin
    ArrangeElements;
  end;
end;


procedure   TPaxonToolbar.RebuildMainMenu;
var
  F: TCustomForm;
begin
  if (not FMenuBar) or (csDestroying in ComponentState) or (csDesigning in ComponentState) then exit;
  F := GetParentForm (self);
  if (not assigned (F)) then exit;
  if (not assigned (FMainMenu)) then begin
    FMainMenu := TMainMenu.Create (F);
    FMainMenu.FreeNotification (self);
  end;
  ForgetMenuItems (FRootElement);
  FMainMenu.Items.Clear;
  FillMenu (FMainMenu.Items, FRootElement, MenuItemClick, true);
  if (F.Menu <> FMainMenu) then F.Menu := FMainMenu;
end;


procedure   TPaxonToolbar.MenuItemClick (Sender: TObject);
var
  E: TToolbarElement;
begin
  E := TToolbarElement ((Sender as TMenuItem).Tag);
  if (assigned (E)) then E.Click;
end;


procedure   TPaxonToolbar.BeginUpdate;
begin
  Inc (FUpdateLevel);
end;


procedure   TPaxonToolbar.EndUpdate;
begin
  Dec (FUpdateLevel);
  if (FUpdateLevel = 0) and (FArrangeNeeded) then ArrangeElements;
end;


procedure   TPaxonToolbar.UpdateActionsOfElements;
begin
  UpdateActionsOf (FRootElement);
end;


procedure   TPaxonToolbar.InitiateAction;
begin
  inherited InitiateAction;
  if (FUpdateActions) then UpdateActionsOfElements;
end;


procedure   TPaxonToolbar.ElementChanged (Element: TToolbarElement; ArrangeElements: Boolean);
var
  M: TMenuItem;
begin
  if (csDestroying in ComponentState) or (csLoading in ComponentState) then exit;
  if (FMenuBar) then begin
    M := Element.MenuItem;
    if (ArrangeElements) and ((not assigned (M)) or (Element.Count <> M.Count)) then begin
      RebuildMainMenu;
    end else if (assigned (M)) and (not Element.IsSeparator) then begin
      M.Caption := Element.Caption;
      M.Enabled := Element.Enabled;
      M.Checked := Element.Checked;
      M.Visible := Element.Visible;
      M.ShortCut := MacShortCut (Element.ShortCut);
    end;
  end else begin
    if (ArrangeElements) then self.ArrangeElements else Invalidate;
  end;
end;


function    TPaxonToolbar.MeasureElement (E: TToolbarElement): TPoint;
var
  Img: TCustomImageList;
  HasImage, HasText: Boolean;
  T: TSize;
begin
  if (E.IsSeparator) then begin
    result := Point (SeparatorWidth, MinRowHeight);
    exit;
  end;
  Img := E.EffectiveImages;
  HasImage := (assigned (Img)) and (E.ImageIndex >= 0) and (E.DisplayMode <> anTextOnly);
  HasText := (E.DisplayMode in [anImageAndText, anTextOnly]) or (not HasImage);
  result := Point (2 * PadX, 2 * PadY);
  T.cx := 0;
  T.cy := 0;
  if (HasText) then begin
    if (E.BoldText) then Canvas.Font.Style := [fsBold] else Canvas.Font.Style := [];
    T := Canvas.TextExtent (ToolbarCaption (E.Caption));
    // reserve the width of bold text so that the bar does not jump
    if (not E.BoldText) then Inc (T.cx, 4);
  end;
  if (HasImage) and (HasText) and (FImageOverText) then begin
    if (Img.Width > T.cx) then Inc (result.X, Img.Width) else Inc (result.X, T.cx);
    Inc (result.Y, Img.Height + 2 + T.cy);
  end else begin
    if (HasImage) then Inc (result.X, Img.Width);
    if (HasImage) and (HasText) then Inc (result.X, Gap);
    Inc (result.X, T.cx);
    if (HasImage) and (Img.Height > T.cy) then Inc (result.Y, Img.Height) else Inc (result.Y, T.cy);
  end;
  if (E.IsSubmenu) then Inc (result.X, 10);
  if (result.Y < MinRowHeight) then result.Y := MinRowHeight;
end;


// Arranges the visible items into WidthPx (0: one line). Result: size of the content.
function    TPaxonToolbar.Layout (WidthPx: Integer; Apply: Boolean): TPoint;
var
  I, N, X, Y, RowH, RowStart, J: Integer;
  E: TToolbarElement;
  S: TPoint;
  Slots: TElementSlots;
begin
  result := Point (0, 0);
  if (not HandleAllocated) and (not Apply) and (Parent = nil) then begin
    result := Point (0, MinRowHeight);
    exit;
  end;
  SetLength (Slots, FRootElement.Count);
  N := 0;
  X := 0;
  Y := 0;
  RowH := 0;
  RowStart := 0;
  Canvas.Font := Font;
  for I := 0 to FRootElement.Count - 1 do begin
    E := FRootElement[I];
    if (not E.Visible) then continue;
    S := MeasureElement (E);
    if (FShrink = lkWrap) and (WidthPx > 0) and (X > 0) and (X + S.X > WidthPx) then begin
      for J := RowStart to N - 1 do Slots[J].R.Bottom := Y + RowH;
      Inc (Y, RowH);
      X := 0;
      RowH := 0;
      RowStart := N;
    end;
    Slots[N].Element := E;
    Slots[N].R := Rect (X, Y, X + S.X, Y + S.Y);
    Inc (N);
    Inc (X, S.X);
    if (S.Y > RowH) then RowH := S.Y;
    if (X > result.X) then result.X := X;
  end;
  for J := RowStart to N - 1 do Slots[J].R.Bottom := Y + RowH;
  if (RowH = 0) then RowH := MinRowHeight;
  result.Y := Y + RowH;
  if (Apply) then begin
    SetLength (Slots, N);
    FElementSlots := Slots;
    FContentHeight := result.Y;
  end;
end;


function    TPaxonToolbar.ContentSize (LengthValue: Integer): TPoint;
begin
  result := Layout (LengthValue, false);
end;


function    TPaxonToolbar.MinimumLength: Integer;
var
  I, W: Integer;
begin
  result := 0;
  Canvas.Font := Font;
  for I := 0 to FRootElement.Count - 1 do begin
    if (FRootElement[I].Visible) then begin
      W := MeasureElement (FRootElement[I]).X;
      if (W > result) then result := W;
    end;
  end;
end;


procedure   TPaxonToolbar.ArrangeElements;
begin
  if (csLoading in ComponentState) or (csDestroying in ComponentState) then exit;
  if (FMenuBar) then exit;
  if (FUpdateLevel > 0) then begin
    FArrangeNeeded := true;
    exit;
  end;
  FArrangeNeeded := false;
  if (assigned (CurrentDock)) then begin
    CurrentDock.ArrangeElements;
  end else begin
    Layout (ClientWidth, true);
  end;
  Invalidate;
end;


procedure   TPaxonToolbar.FitInto (WidthPx, FitHeight: Integer);
begin
  SetBounds (Left, Top, WidthPx, ContentSize (WidthPx).Y);
  Layout (WidthPx, true);
end;


procedure   TPaxonToolbar.Resize;
begin
  inherited Resize;
  if (not FMenuBar) and (not assigned (CurrentDock)) then Layout (ClientWidth, true);
end;


function    TPaxonToolbar.ElementAt (const P: TPoint): TToolbarElement;
var
  I: Integer;
begin
  result := nil;
  for I := 0 to High (FElementSlots) do begin
    if (PtInRect (FElementSlots[I].R, P)) then begin
      if (not FElementSlots[I].Element.IsSeparator) then result := FElementSlots[I].Element;
      exit;
    end;
  end;
end;


function    TPaxonToolbar.ElementRect (Element: TToolbarElement): TRect;
var
  I: Integer;
begin
  for I := 0 to High (FElementSlots) do begin
    if (FElementSlots[I].Element = Element) then begin
      result := FElementSlots[I].R;
      exit;
    end;
  end;
  result := Rect (0, 0, 0, 0);
end;


procedure   TPaxonToolbar.DrawElement (E: TToolbarElement; const R: TRect);
var
  Img: TCustomImageList;
  HasImage, HasText: Boolean;
  S: String;
  T: TSize;
  X, Y, W: Integer;
  F: TRect;
begin
  if (E.IsSeparator) then begin
    Canvas.Pen.Color := clGrayText;
    X := (R.Left + R.Right) div 2;
    Canvas.Line (X, R.Top + 5, X, R.Bottom - 5);
    exit;
  end;

  F := R;
  InflateRect (F, -1, -2);
  Canvas.Pen.Style := psClear;
  if (E.Checked) or ((E = FPressedElement) and (E = FHotElement)) then begin
    Canvas.Brush.Color := clHighlight;
    Canvas.RoundRect (F.Left, F.Top, F.Right, F.Bottom, 8, 8);
    Canvas.Font.Color := clHighlightText;
  end else if (E = FHotElement) and (E.Enabled) then begin
    Canvas.Brush.Color := clBtnShadow;
    Canvas.RoundRect (F.Left, F.Top, F.Right, F.Bottom, 8, 8);
    Canvas.Font.Color := clBtnText;
  end else begin
    if (E.Enabled) then Canvas.Font.Color := clBtnText else Canvas.Font.Color := clGrayText;
  end;
  Canvas.Pen.Style := psSolid;
  Canvas.Brush.Style := bsClear;

  Img := E.EffectiveImages;
  HasImage := (assigned (Img)) and (E.ImageIndex >= 0) and (E.DisplayMode <> anTextOnly);
  HasText := (E.DisplayMode in [anImageAndText, anTextOnly]) or (not HasImage);
  S := ToolbarCaption (E.Caption);
  if (E.BoldText) then Canvas.Font.Style := [fsBold] else Canvas.Font.Style := [];
  T.cx := 0;
  T.cy := 0;
  if (HasText) then T := Canvas.TextExtent (S);

  if (HasImage) and (HasText) and (FImageOverText) then begin
    Y := R.Top + ((R.Bottom - R.Top) - (Img.Height + 2 + T.cy)) div 2;
    Img.Draw (Canvas, (R.Left + R.Right - Img.Width) div 2, Y, E.ImageIndex, E.Enabled);
    Canvas.TextOut ((R.Left + R.Right - T.cx) div 2, Y + Img.Height + 2, S);
  end else begin
    W := T.cx;
    if (HasImage) then Inc (W, Img.Width);
    if (HasImage) and (HasText) then Inc (W, Gap);
    X := R.Left + PadX;
    if (HasImage) then begin
      Img.Draw (Canvas, X, (R.Top + R.Bottom - Img.Height) div 2, E.ImageIndex, E.Enabled);
      Inc (X, Img.Width + Gap);
    end;
    if (HasText) then Canvas.TextOut (X, (R.Top + R.Bottom - T.cy) div 2, S);
  end;
  Canvas.Brush.Style := bsSolid;
end;


procedure   TPaxonToolbar.Paint;
var
  I: Integer;
begin
  if (FMenuBar) then exit;
  Canvas.Font := Font;
  if (Color <> clNone) and (Color <> clDefault) then begin
    Canvas.Brush.Color := Color;
    Canvas.FillRect (ClientRect);
  end else if (assigned (CurrentDock)) and (CurrentDock.Color <> clNone) and (CurrentDock.Color <> clDefault)
          and (CurrentDock.BackgroundOnToolbars) then begin
    Canvas.Brush.Color := CurrentDock.Color;
    Canvas.FillRect (ClientRect);
  end;
  for I := 0 to High (FElementSlots) do DrawElement (FElementSlots[I].Element, FElementSlots[I].R);
end;


procedure   TPaxonToolbar.MouseDown (Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  E: TToolbarElement;
begin
  inherited MouseDown (Button, Shift, X, Y);
  if (Button <> mbLeft) then exit;
  E := ElementAt (Point (X, Y));
  if (assigned (E)) and (E.Enabled) then begin
    if (E.IsSubmenu) then begin
      OpenMenu (E, false);
    end else begin
      FPressedElement := E;
      FHotElement := E;
      Invalidate;
    end;
  end;
end;


procedure   TPaxonToolbar.MouseMove (Shift: TShiftState; X, Y: Integer);
var
  E: TToolbarElement;
begin
  inherited MouseMove (Shift, X, Y);
  E := ElementAt (Point (X, Y));
  if (E <> FHotElement) then begin
    FHotElement := E;
    if (FShowElementHints) then begin
      Application.CancelHint;
      if (assigned (E)) then begin
        Hint := GetShortHint (E.Hint);
        ShowHint := (Hint <> '');
      end else begin
        Hint := '';
      end;
    end;
    Invalidate;
  end;
end;


procedure   TPaxonToolbar.MouseUp (Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  E: TToolbarElement;
begin
  inherited MouseUp (Button, Shift, X, Y);
  if (Button <> mbLeft) then exit;
  E := FPressedElement;
  FPressedElement := nil;
  Invalidate;
  if (assigned (E)) and (ElementAt (Point (X, Y)) = E) then E.Click;
end;


procedure   TPaxonToolbar.MouseLeave;
begin
  inherited MouseLeave;
  if (assigned (FHotElement)) then begin
    FHotElement := nil;
    Invalidate;
  end;
end;


function    TPaxonToolbar.OpenMenu (Element: TToolbarElement; ByKeyboard: Boolean): Boolean;
var
  R: TRect;
  P: TPoint;
begin
  result := false;
  if (FMenuBar) or (not assigned (Element)) or (not Element.IsSubmenu) then exit;
  FreeAndNil (FPopup);
  FPopup := TPopupMenu.Create (self);
  UpdateActionsOf (Element);
  FillMenu (FPopup.Items, Element, MenuItemClick, false);
  R := ElementRect (Element);
  P := ClientToScreen (Point (R.Left, R.Bottom));
  FPopup.Popup (P.X, P.Y);
  result := true;
end;


function    FindShortCut (Source: TToolbarElement; ShortcutKey: TShortCut): TToolbarElement;
var
  I: Integer;
begin
  for I := 0 to Source.Count - 1 do begin
    result := Source[I];
    if (result.ShortCut = ShortcutKey) and (ShortcutKey <> 0) and (not result.IsSeparator) then exit;
    if (result.Count > 0) then begin
      result := FindShortCut (result, ShortcutKey);
      if (assigned (result)) then exit;
    end;
  end;
  result := nil;
end;


function    TPaxonToolbar.IsShortCut (ShortcutKey: TShortCut): Boolean;
var
  E: TToolbarElement;
begin
  result := false;
  if (not FProcessShortCuts) then exit;
  E := FindShortCut (FRootElement, ShortcutKey);
  if (assigned (E)) then begin
    E.InitiateAction;
    if (E.Enabled) then begin
      E.Click;
      result := true;
    end;
  end;
end;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


constructor TToolbarPopupMenu.Create (AOwner: TComponent);
begin
  inherited Create (AOwner);
  FRootElement := TToolbarElement.Create (nil);
  FRootElement.FRootOf := self;
end;


destructor  TToolbarPopupMenu.Destroy;
begin
  FreeAndNil (FRootElement);
  inherited Destroy;
end;


procedure   TToolbarPopupMenu.SetToolbarImages (Value: TCustomImageList);
begin
  FToolbarImages := Value;
  if (assigned (Value)) then Value.FreeNotification (self);
end;


procedure   TToolbarPopupMenu.GetChildren (Proc: TGetChildProc; Root: TComponent);
begin
  FRootElement.GetChildren (Proc, Root);
end;


procedure   TToolbarPopupMenu.SetChildOrder (Child: TComponent; Order: Integer);
begin
  FRootElement.SetChildOrder (Child, Order);
end;


procedure   TToolbarPopupMenu.Notification (AComponent: TComponent; Operation: TOperation);
begin
  inherited Notification (AComponent, Operation);
  if (Operation = opRemove) and (AComponent = FToolbarImages) then FToolbarImages := nil;
end;


procedure   TToolbarPopupMenu.MenuItemClick (Sender: TObject);
begin
  FClicked := TToolbarElement ((Sender as TMenuItem).Tag);
end;


procedure   TToolbarPopupMenu.Popup (X, Y: Integer);
var
  M: TPopupMenu;
  E: TToolbarElement;
  I: Integer;
  AnyVisible: Boolean;
begin
  AnyVisible := false;
  for I := 0 to FRootElement.Count - 1 do begin
    if (FRootElement[I].Visible) and (not FRootElement[I].IsSeparator) then AnyVisible := true;
  end;
  if (not AnyVisible) then exit;
  FClicked := nil;
  M := TPopupMenu.Create (self);
  try
    UpdateActionsOf (FRootElement);
    FillMenu (M.Items, FRootElement, MenuItemClick, false);
    M.Popup (X, Y);
    // The click may arrive only after the menu has closed.
    Application.ProcessMessages;
  finally
    ForgetMenuItems (FRootElement);
    M.Free;
  end;
  E := FClicked;
  FClicked := nil;
  if (assigned (E)) then E.Click;
end;


end.
