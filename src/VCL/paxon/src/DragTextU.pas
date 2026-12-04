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


unit DragTextU;

{$mode delphi}{$H+}

interface


// Starts dragging a text out of the program. macOS port: not available;
// the result 0 means that nothing was dropped.
function    DragText (const Text: String): Longint;


implementation


function    DragText (const Text: String): Longint;
begin
  Result := 0;
end;


end.
