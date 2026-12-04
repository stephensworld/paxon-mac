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


unit HintU;

{$mode delphi}{$H+}


interface


uses
  Classes, LCLIntf, LCLType, Types, PaxWin, Graphics, LMessages, Messages, Controls, Forms, SysUtils;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


type

  // The Windows version draws its hints itself (background bitmap, shadow).
  // On macOS the hint window of the system is used as it is.
  THintWindowUlf = class (THintWindow)
  end;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


implementation


end.
