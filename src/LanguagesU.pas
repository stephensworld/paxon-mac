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


unit LanguagesU;

{$mode delphi}{$H+}


interface


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


uses
  LCLIntf, LCLType, Types, PaxWin, LMessages, Messages, SysUtils, Classes, Controls, Forms, StdCtrls, ComCtrls;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


type
  TLanguageList = class
  private
    class function  CheckVersion (Language: String): Boolean;
  public
    class function  SelectLanguage (RestartWarning: Boolean): String;
    class procedure LoadResourceModule;
    class function  GetFriendlyName (Language: String): String;
  end;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


implementation

uses
  Dialogs;

//
//  macOS port: the Windows version loads its translations from resource DLLs made
//  with the Delphi translation tools (Paxon-EN.pxl, Paxon-FR.pxl). These cannot be
//  loaded here, so the program runs in its built-in language, German.
//

const
  SOnlyGerman = 'Die macOS-Version von Paxon gibt es bisher nur auf Deutsch.';


class function  TLanguageList.CheckVersion (Language: String): Boolean;
begin
  result := (CompareText (Language, 'DE') = 0);
end;


class function  TLanguageList.SelectLanguage (RestartWarning: Boolean): String;
begin
  MessageDlg ('Paxon', SOnlyGerman, mtInformation, [mbOK], 0);
  result := 'DE';
end;


class procedure TLanguageList.LoadResourceModule;
begin
end;


class function  TLanguageList.GetFriendlyName (Language: String): String;
begin
  if (CompareText (Language, 'DE') = 0) then result := 'Deutsch' else result := Language;
end;


end.
