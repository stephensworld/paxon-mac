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


unit HostmodeTFWinDeviceSettingsU;

{$mode delphi}{$H+}


interface


uses
  LCLIntf, LCLType, Types, PaxWin, LMessages, Messages, SysUtils, Classes, Graphics, Controls, Forms, Dialogs, FormU, StdCtrls, ComCtrls, ExtCtrls, PanelUlfU, PaxCtrls;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


type
  THostmodeTFWinDeviceSettingsForm = class (TFormUlf)
    PageControl: TPageControl;
    TabSheet: TTabSheet;
    BtnOk: TButton;
    BtnCancelDialog: TButton;
    PanelUlf1: TPanelUlf;
    InitLabel: TLabel;
    InitMemo: TMemo;
    DeInitLabel: TLabel;
    DeInitMemo: TMemo;
  private
  public
  end;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

implementation

{$R *.dfm}

////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


end.

