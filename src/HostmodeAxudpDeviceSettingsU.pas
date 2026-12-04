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


unit HostmodeAxudpDeviceSettingsU;

{$mode delphi}{$H+}


interface


uses
  LCLIntf, LCLType, Types, PaxWin, LMessages, Messages, SysUtils, Classes, Graphics, Controls, Forms, Dialogs, FormU, StdCtrls, ComCtrls, ExtCtrls, Buttons, PaxCtrls;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


type
  THostmodeAxudpDeviceSettingsForm = class (TFormUlf)
    PageControl: TPageControl;
    TabSheet: TTabSheet;
    HostLabel: TLabel;
    HostEdit: TEdit;
    PortLabel: TLabel;
    PortEdit: TEdit;
    LocalPortLabel: TLabel;
    LocalPortEdit: TEdit;
    InitLabel: TLabel;
    InitMemo: TMemo;
    DeInitLabel: TLabel;
    DeInitMemo: TMemo;
    BtnOk: TButton;
    BtnCancelDialog: TButton;
  private
  public
  end;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

implementation

{$R *.dfm}

////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


end.

