//
//  PAXON Packet Radio Terminal - macOS port
//
//  SPDX-License-Identifier: MIT
//  PAXON is licensed under the MIT License; see LICENSE.md in the project root.
//
//  A TNC in software: AX.25 layer 2 (connected mode, modulo 8) over AXUDP, with
//  the WA8DED hostmode as interface. THostmodeAxudpDevice puts it where the other
//  hostmode devices have a serial port, so everything above is the same.
//
//  AXUDP: every datagram is one AX.25 frame without flags, followed by the frame
//  check sequence (CRC-16 of X.25, low byte first). A datagram that begins with
//  #1 carries the header of "AXUDP2" (text up to a #0) before the frame.
//
//  All methods are called from one thread (the device thread).
//

unit Ax25TncU;

{$mode delphi}{$H+}


interface


uses
  SysUtils, Classes;


const
  AxChannels = 10;          // channels 1..AxChannels, channel 0: monitor and unproto

type

  TAxLinkState = (ls_disc, ls_setup, ls_discreq, ls_info);

  TAxItem = record
    Code: Byte;
    Data: RawByteString;
  end;

  TAxChannel = record
    MyCall: String;
    Queue: array of TAxItem;         // what 'G' fetches
    // the link
    State: TAxLinkState;
    Call: String;
    Digis: array of String;          // the path as we send it
    VS, VR, VA, VSMax: Integer;
    SendBuf: array[0..7] of RawByteString;
    TxQueue: array of RawByteString;
    Retries: Integer;
    T1, T2, T3: QWord;               // times of expiry, 0: not running
    RejSent, WaitAck, RemoteBusy, DiscPending: Boolean;
  end;

  TAxFrame = record
    Dest, Src: String;
    Digis: array of String;
    Repeated: array of Boolean;
    Command: Boolean;
    Ctl: Byte;
    HasPid: Boolean;
    Pid: Byte;
    Info: RawByteString;
  end;

  TAx25Tnc = class
  private
    FSocket: Integer;
    FRemoteAddr: Cardinal;           // network byte order
    FRemotePort: Word;
    FIn, FOut: RawByteString;        // hostmode: from and to the program
    FChan: array[0..AxChannels] of TAxChannel;
    FUnprotoDest: String;
    FUnprotoDigis: array of String;
    FMaxFrame, FFrack, FRetries, FMaxConn: Integer;
    FMonI, FMonU, FMonS: Boolean;
    FLastError: String;
    procedure   Respond (Ch, Code: Byte; const Data: RawByteString);
    procedure   Enqueue (Ch: Integer; Code: Byte; const Data: RawByteString);
    procedure   StatusMsg (Ch: Integer; const Text: String);
    function    PathText (Ch: Integer): String;
    procedure   HostCommand (Ch: Byte; const Cmd: RawByteString);
    procedure   HostData (Ch: Byte; const Data: RawByteString);
    function    CmdConnect (Ch: Integer; Arg: String; out Err: String): Boolean;
    procedure   CmdDisconnect (Ch: Integer);
    procedure   ResetLink (Ch: Integer);
    procedure   LinkDown (Ch: Integer; const Msg: String);
    procedure   LinkUp (Ch: Integer);
    function    T1Value (Ch: Integer): QWord;
    procedure   SendFrame (const Dest, Src: String; const Digis: array of String; Command: Boolean; Ctl: Byte;
                           HasPid: Boolean; const Info: RawByteString);
    procedure   SendCtl (Ch: Integer; Command: Boolean; Ctl: Byte);
    procedure   SendI (Ch, NS: Integer);
    procedure   Transmit (Ch: Integer);
    procedure   Ack (Ch, NR: Integer);
    procedure   Monitor (const F: TAxFrame);
    procedure   Received (const F: TAxFrame);
    procedure   Datagram (const D: RawByteString);
    function    FindLink (const MyCall, Call: String): Integer;
    function    IsMyCall (const Call: String): Boolean;
    function    WaitSocket (Timeout: Integer): Boolean;
  public
    constructor Create;
    destructor  Destroy; override;
    function    Open (const Host: String; RemotePort, LocalPort: Integer): Boolean;
    procedure   Close;
    function    Opened: Boolean;
    // receives the datagrams that are there and serves the timers
    procedure   Poll;
    procedure   HostWrite (const Buffer; Count: Integer);
    function    HostRead (var Buffer; Count: Integer): Integer;
    procedure   Purge;
    property    LastError: String read FLastError;
  end;


// 'dl0tst-0' -> 'DL0TST'; false if this is not a callsign with SSID 0..15
function    AxNormalizeCall (S: String; out Call: String): Boolean;
function    AxCrc (const S: RawByteString): Word;


implementation

uses
  BaseUnix, Unix, Sockets, ctypes;

const
  ctl_sabm = $2F;
  ctl_disc = $43;
  ctl_ua   = $63;
  ctl_dm   = $0F;
  ctl_frmr = $87;
  ctl_ui   = $03;
  ctl_rr   = $01;
  ctl_rnr  = $05;
  ctl_rej  = $09;
  pf_bit   = $10;

  T2Value  = 40;          // ms: delay of an acknowledge, so that one serves several frames
  T3Value  = 180000;      // ms: poll of a silent link
  MaxQueue = 2000;        // items of a channel the program has not fetched yet

type
  PPAnsiChar = ^PAnsiChar;
  THostEnt = record
    h_name: PAnsiChar;
    h_aliases: PPAnsiChar;
    h_addrtype: cint;
    h_length: cint;
    h_addr_list: PPAnsiChar;
  end;
  PHostEnt = ^THostEnt;

function    gethostbyname (Name: PAnsiChar): PHostEnt; cdecl; external 'c' name 'gethostbyname';


function    Now64: QWord;
begin
  Result := GetTickCount64;
end;


function    AxCrc (const S: RawByteString): Word;
var
  I, K: Integer;
  C: Word;
begin
  C := $FFFF;
  for I := 1 to Length (S) do begin
    C := C xor Byte (S[I]);
    for K := 1 to 8 do begin
      if ((C and 1) <> 0) then C := (C shr 1) xor $8408 else C := C shr 1;
    end;
  end;
  Result := not C;
end;


function    AxNormalizeCall (S: String; out Call: String): Boolean;
var
  I, N: Integer;
  Base: String;
begin
  Result := false;
  Call := '';
  S := UpperCase (Trim (S));
  N := 0;
  I := Pos ('-', S);
  if (I > 0) then begin
    N := StrToIntDef (Copy (S, I + 1, MaxInt), -1);
    Base := Copy (S, 1, I - 1);
  end else begin
    Base := S;
  end;
  if (N < 0) or (N > 15) or (Length (Base) < 1) or (Length (Base) > 6) then exit;
  for I := 1 to Length (Base) do begin
    if (not (Base[I] in ['A'..'Z', '0'..'9'])) then exit;
  end;
  if (N = 0) then Call := Base else Call := Base + '-' + IntToStr (N);
  Result := true;
end;


// The seven bytes of an address field
function    EncodeCall (const Call: String; HighBit, Last: Boolean): RawByteString;
var
  I, N: Integer;
  Base: String;
  B: Byte;
begin
  N := 0;
  I := Pos ('-', Call);
  if (I > 0) then begin
    N := StrToIntDef (Copy (Call, I + 1, MaxInt), 0);
    Base := Copy (Call, 1, I - 1);
  end else begin
    Base := Call;
  end;
  SetLength (Result, 7);
  for I := 1 to 6 do begin
    if (I <= Length (Base)) then Result[I] := AnsiChar (Ord (Base[I]) shl 1) else Result[I] := AnsiChar (Ord (' ') shl 1);
  end;
  B := $60 or ((N and 15) shl 1);
  if (HighBit) then B := B or $80;
  if (Last) then B := B or 1;
  Result[7] := AnsiChar (B);
end;


function    DecodeCall (const S: RawByteString; Offset: Integer; out HighBit, Last: Boolean): String;
var
  I, N: Integer;
  C: Char;
begin
  Result := '';
  for I := 0 to 5 do begin
    C := Chr (Byte (S[Offset + I]) shr 1);
    if (C <> ' ') then Result := Result + C;
  end;
  N := (Byte (S[Offset + 6]) shr 1) and 15;
  if (N <> 0) then Result := Result + '-' + IntToStr (N);
  HighBit := (Byte (S[Offset + 6]) and $80) <> 0;
  Last := (Byte (S[Offset + 6]) and 1) <> 0;
end;


function    DecodeFrame (const S: RawByteString; out F: TAxFrame): Boolean;
var
  P, N: Integer;
  DestC, SrcC, Last, H: Boolean;
begin
  Result := false;
  F.Info := '';
  F.HasPid := false;
  F.Pid := 0;
  SetLength (F.Digis, 0);
  SetLength (F.Repeated, 0);
  if (Length (S) < 15) then exit;
  F.Dest := DecodeCall (S, 1, DestC, Last);
  if (Last) then exit;
  F.Src := DecodeCall (S, 8, SrcC, Last);
  P := 15;
  while (not Last) do begin
    if (Length (S) < P + 7) or (Length (F.Digis) >= 8) then exit;
    N := Length (F.Digis);
    SetLength (F.Digis, N + 1);
    SetLength (F.Repeated, N + 1);
    F.Digis[N] := DecodeCall (S, P, H, Last);
    F.Repeated[N] := H;
    Inc (P, 7);
  end;
  if (Length (S) < P) then exit;
  // both bits alike: a frame of the old protocol version, taken as a command
  F.Command := DestC or (not SrcC);
  F.Ctl := Byte (S[P]);
  Inc (P);
  if ((F.Ctl and 1) = 0) or ((F.Ctl and (not pf_bit)) = ctl_ui) then begin
    if (Length (S) < P) then exit;
    F.HasPid := true;
    F.Pid := Byte (S[P]);
    Inc (P);
  end;
  F.Info := Copy (S, P, MaxInt);
  Result := true;
end;


function    JoinCalls (const A: array of String): String;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High (A) do begin
    if (I > 0) then Result := Result + ' ';
    Result := Result + A[I];
  end;
end;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


constructor TAx25Tnc.Create;
var
  N: Integer;
begin
  inherited;
  FSocket := -1;
  FMaxFrame := 7;
  FFrack := 40;           // in 100 ms
  FRetries := 10;
  FMaxConn := AxChannels;
  FUnprotoDest := 'CQ';
  for N := 0 to AxChannels do begin
    FChan[N].MyCall := '';
    FChan[N].State := ls_disc;
  end;
end;


destructor  TAx25Tnc.Destroy;
begin
  Close;
  inherited;
end;


function    TAx25Tnc.Open (const Host: String; RemotePort, LocalPort: Integer): Boolean;
var
  A: TInetSockAddr;
  HE: PHostEnt;
  Flags, One: Integer;
  S: String;
begin
  Result := false;
  Close;
  FLastError := '';
  S := Trim (Host);
  if (S = '') or (RemotePort < 1) or (RemotePort > 65535) or (LocalPort < 0) or (LocalPort > 65535) then begin
    FLastError := 'Adresse oder Port fehlt';
    exit;
  end;
  FRemoteAddr := StrToNetAddr (S).s_addr;
  if (FRemoteAddr = 0) then begin
    HE := gethostbyname (PAnsiChar (AnsiString (S)));
    if (HE = nil) or (HE^.h_addrtype <> AF_INET) or (HE^.h_length <> 4) or (HE^.h_addr_list = nil) or
       (HE^.h_addr_list^ = nil) then begin
      FLastError := 'Adresse nicht gefunden: ' + S;
      exit;
    end;
    Move (HE^.h_addr_list^^, FRemoteAddr, 4);
  end;
  FRemotePort := RemotePort;
  FSocket := fpSocket (AF_INET, SOCK_DGRAM, 0);
  if (FSocket < 0) then begin
    FSocket := -1;
    FLastError := 'Socket: ' + SysErrorMessage (SocketError);
    exit;
  end;
  One := 1;
  fpSetSockOpt (FSocket, SOL_SOCKET, SO_REUSEADDR, @One, SizeOf (One));
  FillChar (A, SizeOf (A), 0);
  A.sin_family := AF_INET;
  A.sin_port := htons (LocalPort);
  A.sin_addr.s_addr := 0;
  if (fpBind (FSocket, @A, SizeOf (A)) <> 0) then begin
    FLastError := Format ('Port %d ist nicht frei', [LocalPort]);
    fpClose (FSocket);
    FSocket := -1;
    exit;
  end;
  Flags := fpFcntl (FSocket, F_GETFL);
  if (Flags >= 0) then fpFcntl (FSocket, F_SETFL, Flags or O_NONBLOCK);
  Purge;
  Result := true;
end;


procedure   TAx25Tnc.Close;
var
  N: Integer;
begin
  if (FSocket >= 0) then begin
    // tell the other stations, as far as one datagram does
    for N := 1 to AxChannels do begin
      if (FChan[N].State <> ls_disc) then SendCtl (N, true, ctl_disc or pf_bit);
    end;
    fpClose (FSocket);
    FSocket := -1;
  end;
  for N := 0 to AxChannels do begin
    ResetLink (N);
    FChan[N].State := ls_disc;
    SetLength (FChan[N].Queue, 0);
  end;
end;


function    TAx25Tnc.Opened: Boolean;
begin
  Result := (FSocket >= 0);
end;


procedure   TAx25Tnc.Purge;
begin
  FIn := '';
  FOut := '';
end;


function    TAx25Tnc.WaitSocket (Timeout: Integer): Boolean;
var
  FDS: TFDSet;
  TV: TTimeVal;
begin
  Result := false;
  if (FSocket < 0) then begin
    Sleep (Timeout);
    exit;
  end;
  fpFD_ZERO (FDS);
  fpFD_SET (FSocket, FDS);
  TV.tv_sec := Timeout div 1000;
  TV.tv_usec := (Timeout mod 1000) * 1000;
  Result := (fpSelect (FSocket + 1, @FDS, nil, nil, @TV) > 0);
end;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
// Hostmode


procedure   TAx25Tnc.Respond (Ch, Code: Byte; const Data: RawByteString);
var
  D: RawByteString;
begin
  FOut := FOut + AnsiChar (Ch) + AnsiChar (Code);
  case Code of
    0: ;
    6, 7: begin
      D := Copy (Data, 1, 256);
      if (D = '') then D := #13;
      FOut := FOut + AnsiChar (Length (D) - 1) + D;
    end;
    else FOut := FOut + Copy (Data, 1, 250) + #0;
  end;
end;


procedure   TAx25Tnc.Enqueue (Ch: Integer; Code: Byte; const Data: RawByteString);
var
  N: Integer;
begin
  N := Length (FChan[Ch].Queue);
  if (N >= MaxQueue) then begin
    // only the monitor is cut: nobody misses a frame there
    if (Ch = 0) then exit;
  end;
  SetLength (FChan[Ch].Queue, N + 1);
  FChan[Ch].Queue[N].Code := Code;
  FChan[Ch].Queue[N].Data := Data;
end;


procedure   TAx25Tnc.StatusMsg (Ch: Integer; const Text: String);
begin
  Enqueue (Ch, 3, Format ('(%d) %s', [Ch, Text]));
end;


function    TAx25Tnc.PathText (Ch: Integer): String;
begin
  Result := FChan[Ch].Call;
  if (Length (FChan[Ch].Digis) > 0) then Result := Result + ' via ' + JoinCalls (FChan[Ch].Digis);
end;


procedure   TAx25Tnc.HostWrite (const Buffer; Count: Integer);
var
  S: RawByteString;
  Ch, Flag: Byte;
  N: Integer;
  Payload: RawByteString;
begin
  if (Count <= 0) then exit;
  SetLength (S, Count);
  Move (Buffer, S[1], Count);
  FIn := FIn + S;
  while (Length (FIn) >= 3) do begin
    Ch := Byte (FIn[1]);
    Flag := Byte (FIn[2]);
    N := Byte (FIn[3]) + 1;
    if (Flag > 1) then begin
      // not a hostmode frame (terminal mode input): skip
      Delete (FIn, 1, 1);
      continue;
    end;
    if (Length (FIn) < 3 + N) then break;
    Payload := Copy (FIn, 4, N);
    Delete (FIn, 1, 3 + N);
    Poll;
    if (Flag = 1) then HostCommand (Ch, Payload) else HostData (Ch, Payload);
  end;
end;


function    TAx25Tnc.HostRead (var Buffer; Count: Integer): Integer;
begin
  Result := Length (FOut);
  if (Result > Count) then Result := Count;
  if (Result > 0) then begin
    Move (FOut[1], Buffer, Result);
    Delete (FOut, 1, Result);
  end;
end;


procedure   TAx25Tnc.HostCommand (Ch: Byte; const Cmd: RawByteString);
var
  S, Arg, Err, U: String;
  C: Char;
  N, I: Integer;
  Item: TAxItem;
  Calls: TStringList;
begin
  S := Cmd;
  if (Ch > AxChannels) then begin
    Respond (Ch, 2, 'INVALID CHANNEL NUMBER');
    exit;
  end;
  if (S = '') or (S[1] < ' ') then begin
    Respond (Ch, 2, 'INVALID COMMAND: ?');
    exit;
  end;
  C := UpCase (S[1]);
  Arg := Trim (Copy (S, 2, MaxInt));
  case C of

    'G': begin
      if (Length (FChan[Ch].Queue) > 0) then begin
        Item := FChan[Ch].Queue[0];
        Delete (FChan[Ch].Queue, 0, 1);
        Respond (Ch, Item.Code, Item.Data);
      end else begin
        // the program polls without pause: this is where it waits, and a datagram ends the wait
        if (Ch = 0) then begin
          WaitSocket (15);
          Poll;
        end;
        Respond (Ch, 0, '');
      end;
    end;

    'V': Respond (Ch, 1, 'AXUDP (AX.25 in Paxon)');

    'I': begin
      if (Arg = '') then begin
        Respond (Ch, 1, FChan[Ch].MyCall);
      end else if (AxNormalizeCall (Arg, U)) then begin
        if (FChan[Ch].State = ls_disc) or (Ch = 0) then FChan[Ch].MyCall := U;
        Respond (Ch, 0, '');
      end else begin
        Respond (Ch, 2, 'INVALID CALLSIGN');
      end;
    end;

    'L': begin
      with FChan[Ch] do begin
        N := 0;
        I := 0;
        for N := 0 to High (Queue) do begin
          if (Queue[N].Code = 3) then Inc (I);
        end;
        case State of
          ls_setup: N := 1;
          ls_discreq: N := 3;
          ls_info: begin
            N := 4;
            if (RejSent) then N := 5;
            if (WaitAck) then N := 6;
            if (RemoteBusy) then begin
              case N of
                4: N := 8;
                5: N := 14;
                6: N := 11;
              end;
            end;
          end;
          else N := 0;
        end;
        Respond (Ch, 1, Format ('%d %d %d %d %d %d', [I, Length (Queue) - I, Length (TxQueue), (VSMax - VA) and 7, Retries, N]));
      end;
    end;

    '@': begin
      if (UpperCase (Copy (Arg, 1, 1)) = 'B') then Respond (Ch, 1, '1000') else Respond (Ch, 0, '');
    end;

    'O': begin
      if (Arg = '') then begin
        Respond (Ch, 1, IntToStr (FMaxFrame));
      end else begin
        N := StrToIntDef (Arg, 0);
        if (N >= 1) and (N <= 7) then FMaxFrame := N;
        Respond (Ch, 0, '');
      end;
    end;

    'F': begin
      if (Arg = '') then begin
        Respond (Ch, 1, IntToStr (FFrack));
      end else begin
        // as with a TNC2 in seconds; larger values are meant in 100 ms
        N := StrToIntDef (Arg, 0);
        if (N >= 1) and (N <= 15) then FFrack := N * 10 else if (N > 15) and (N <= 600) then FFrack := N;
        Respond (Ch, 0, '');
      end;
    end;

    'N': begin
      if (Arg = '') then begin
        Respond (Ch, 1, IntToStr (FRetries));
      end else begin
        N := StrToIntDef (Arg, -1);
        if (N >= 1) and (N <= 127) then FRetries := N;
        Respond (Ch, 0, '');
      end;
    end;

    'Y': begin
      if (Arg = '') then begin
        Respond (Ch, 1, IntToStr (FMaxConn));
      end else begin
        N := StrToIntDef (Arg, -1);
        if (N >= 0) then FMaxConn := N;
        Respond (Ch, 0, '');
      end;
    end;

    'M': begin
      U := UpperCase (Arg);
      if (U = '') then begin
        U := '';
        if (FMonI) then U := U + 'I';
        if (FMonU) then U := U + 'U';
        if (FMonS) then U := U + 'S';
        if (U = '') then U := 'N';
        Respond (Ch, 1, U);
      end else begin
        // '+' and '-' are lists of callsigns to show or to hide: not kept here
        if (U[1] <> '+') and (U[1] <> '-') then begin
          FMonI := (Pos ('I', U) > 0) and (U <> 'N');
          FMonU := (Pos ('U', U) > 0) and (U <> 'N');
          FMonS := (Pos ('S', U) > 0) and (U <> 'N');
        end;
        Respond (Ch, 0, '');
      end;
    end;

    'C': begin
      if (Arg = '') then begin
        if (Ch = 0) then begin
          U := FUnprotoDest;
          if (Length (FUnprotoDigis) > 0) then U := U + ' via ' + JoinCalls (FUnprotoDigis);
          Respond (Ch, 1, U);
        end else if (FChan[Ch].State = ls_disc) then begin
          Respond (Ch, 1, 'CHANNEL NOT CONNECTED');
        end else begin
          Respond (Ch, 1, PathText (Ch));
        end;
      end else if (Ch = 0) then begin
        // the path of the unproto frames
        Calls := TStringList.Create;
        try
          U := StringReplace (UpperCase (Arg), ',', ' ', [rfReplaceAll]);
          if (Length (U) > 2) and (U[2] = ':') then Delete (U, 1, 2);
          ExtractStrings ([' '], [], PChar (U), Calls);
          for N := Calls.Count - 1 downto 0 do begin
            if (Calls[N] = 'VIA') or (Calls[N] = 'V') then Calls.Delete (N)
            else if (AxNormalizeCall (Calls[N], Err)) then Calls[N] := Err
            else Calls.Delete (N);
          end;
          if (Calls.Count > 0) then begin
            FUnprotoDest := Calls[0];
            SetLength (FUnprotoDigis, Calls.Count - 1);
            for N := 1 to Calls.Count - 1 do FUnprotoDigis[N - 1] := Calls[N];
            if (Length (FUnprotoDigis) > 8) then SetLength (FUnprotoDigis, 8);
          end;
        finally
          Calls.Free;
        end;
        Respond (Ch, 0, '');
      end else begin
        if (CmdConnect (Ch, Arg, Err)) then Respond (Ch, 0, '') else Respond (Ch, 2, Err);
      end;
    end;

    'D': begin
      if (Ch > 0) then CmdDisconnect (Ch);
      Respond (Ch, 0, '');
    end;

    '#', '%': Respond (Ch, 2, 'INVALID COMMAND: ' + C);

    // parameters of a transmitter and the like: nothing to set here
    else Respond (Ch, 0, '');

  end;
end;


procedure   TAx25Tnc.HostData (Ch: Byte; const Data: RawByteString);
var
  N: Integer;
begin
  if (Ch > AxChannels) then begin
    Respond (Ch, 2, 'INVALID CHANNEL NUMBER');
  end else if (Ch = 0) then begin
    if (FChan[0].MyCall <> '') and (FSocket >= 0) then begin
      SendFrame (FUnprotoDest, FChan[0].MyCall, FUnprotoDigis, true, ctl_ui, true, Data);
    end;
    Respond (Ch, 0, '');
  end else if (FChan[Ch].State <> ls_info) or (FChan[Ch].DiscPending) then begin
    Respond (Ch, 2, 'CHANNEL NOT CONNECTED');
  end else begin
    N := Length (FChan[Ch].TxQueue);
    SetLength (FChan[Ch].TxQueue, N + 1);
    FChan[Ch].TxQueue[N] := Data;
    Respond (Ch, 0, '');
    Transmit (Ch);
  end;
end;


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
// The link


procedure   TAx25Tnc.ResetLink (Ch: Integer);
var
  N: Integer;
begin
  with FChan[Ch] do begin
    VS := 0;
    VR := 0;
    VA := 0;
    VSMax := 0;
    for N := 0 to 7 do SendBuf[N] := '';
    SetLength (TxQueue, 0);
    Retries := 0;
    T1 := 0;
    T2 := 0;
    T3 := 0;
    RejSent := false;
    WaitAck := false;
    RemoteBusy := false;
    DiscPending := false;
  end;
end;


procedure   TAx25Tnc.LinkDown (Ch: Integer; const Msg: String);
begin
  ResetLink (Ch);
  FChan[Ch].State := ls_disc;
  if (Msg <> '') then StatusMsg (Ch, Msg + ' ' + PathText (Ch));
end;


procedure   TAx25Tnc.LinkUp (Ch: Integer);
begin
  ResetLink (Ch);
  FChan[Ch].State := ls_info;
  FChan[Ch].T3 := Now64 + T3Value;
  StatusMsg (Ch, 'CONNECTED to ' + PathText (Ch));
end;


function    TAx25Tnc.T1Value (Ch: Integer): QWord;
begin
  // every digipeater on the way takes its time, there and back
  Result := QWord (FFrack) * 100 * QWord (2 * Length (FChan[Ch].Digis) + 1);
end;


function    TAx25Tnc.FindLink (const MyCall, Call: String): Integer;
var
  N: Integer;
begin
  Result := -1;
  for N := 1 to AxChannels do begin
    if (FChan[N].State <> ls_disc) and (FChan[N].MyCall = MyCall) and (FChan[N].Call = Call) then begin
      Result := N;
      exit;
    end;
  end;
end;


function    TAx25Tnc.IsMyCall (const Call: String): Boolean;
var
  N: Integer;
begin
  Result := false;
  for N := 1 to AxChannels do begin
    if (FChan[N].MyCall = Call) then begin
      Result := true;
      exit;
    end;
  end;
end;


function    TAx25Tnc.CmdConnect (Ch: Integer; Arg: String; out Err: String): Boolean;
var
  Calls: TStringList;
  N: Integer;
  U: String;
begin
  Result := false;
  Err := '';
  if (FChan[Ch].State <> ls_disc) then begin
    Err := 'CHANNEL ALREADY CONNECTED';
    exit;
  end;
  if (FChan[Ch].MyCall = '') then begin
    Err := 'NO SOURCE CALLSIGN';
    exit;
  end;
  if (FSocket < 0) then begin
    Err := 'NO LINK TO AXUDP';
    exit;
  end;
  Arg := StringReplace (UpperCase (Arg), ',', ' ', [rfReplaceAll]);
  // '1:CALL': the port of a TNC with several
  if (Length (Arg) > 2) and (Arg[2] = ':') then Delete (Arg, 1, 2);
  Calls := TStringList.Create;
  try
    ExtractStrings ([' '], [], PChar (Arg), Calls);
    for N := Calls.Count - 1 downto 0 do begin
      if (Calls[N] = 'VIA') or (Calls[N] = 'V') then begin
        Calls.Delete (N);
      end else if (AxNormalizeCall (Calls[N], U)) then begin
        Calls[N] := U;
      end else begin
        Err := 'INVALID CALLSIGN';
        exit;
      end;
    end;
    if (Calls.Count < 1) or (Calls.Count > 9) then begin
      Err := 'INVALID CALLSIGN';
      exit;
    end;
    if (FindLink (FChan[Ch].MyCall, Calls[0]) >= 0) then begin
      Err := 'STATION ALREADY CONNECTED';
      exit;
    end;
    ResetLink (Ch);
    FChan[Ch].Call := Calls[0];
    SetLength (FChan[Ch].Digis, Calls.Count - 1);
    for N := 1 to Calls.Count - 1 do FChan[Ch].Digis[N - 1] := Calls[N];
  finally
    Calls.Free;
  end;
  FChan[Ch].State := ls_setup;
  SendCtl (Ch, true, ctl_sabm or pf_bit);
  FChan[Ch].T1 := Now64 + T1Value (Ch);
  Result := true;
end;


procedure   TAx25Tnc.CmdDisconnect (Ch: Integer);
begin
  with FChan[Ch] do begin
    case State of
      ls_info: begin
        if ((Length (TxQueue) > 0) or (VA <> VSMax)) and (not DiscPending) then begin
          // what was given to send goes out first; a second 'D' does not wait
          DiscPending := true;
        end else begin
          DiscPending := false;
          SetLength (TxQueue, 0);
          State := ls_discreq;
          Retries := 0;
          WaitAck := false;
          T2 := 0;
          T3 := 0;
          SendCtl (Ch, true, ctl_disc or pf_bit);
          T1 := Now64 + T1Value (Ch);
        end;
      end;
      ls_setup, ls_discreq: begin
        SendCtl (Ch, true, ctl_disc or pf_bit);
        LinkDown (Ch, 'DISCONNECTED fm');
      end;
    end;
  end;
end;


procedure   TAx25Tnc.SendFrame (const Dest, Src: String; const Digis: array of String; Command: Boolean; Ctl: Byte;
                                 HasPid: Boolean; const Info: RawByteString);
var
  S: RawByteString;
  N: Integer;
  C: Word;
  A: TInetSockAddr;
  F: TAxFrame;
begin
  S := EncodeCall (Dest, Command, false) + EncodeCall (Src, not Command, Length (Digis) = 0);
  for N := 0 to High (Digis) do S := S + EncodeCall (Digis[N], false, N = High (Digis));
  S := S + AnsiChar (Ctl);
  if (HasPid) then S := S + #$F0 + Info;
  if (FMonI or FMonU or FMonS) and (DecodeFrame (S, F)) then Monitor (F);
  C := AxCrc (S);
  S := S + AnsiChar (C and $FF) + AnsiChar (C shr 8);
  if (FSocket < 0) then exit;
  FillChar (A, SizeOf (A), 0);
  A.sin_family := AF_INET;
  A.sin_port := htons (FRemotePort);
  A.sin_addr.s_addr := FRemoteAddr;
  fpSendTo (FSocket, @S[1], Length (S), 0, @A, SizeOf (A));
end;


procedure   TAx25Tnc.SendCtl (Ch: Integer; Command: Boolean; Ctl: Byte);
begin
  with FChan[Ch] do begin
    // supervisory frames carry the receive sequence number
    if ((Ctl and 3) = 1) then Ctl := Ctl or (VR shl 5);
    SendFrame (Call, MyCall, Digis, Command, Ctl, false, '');
  end;
end;


procedure   TAx25Tnc.SendI (Ch, NS: Integer);
begin
  with FChan[Ch] do begin
    SendFrame (Call, MyCall, Digis, true, (VR shl 5) or (NS shl 1), true, SendBuf[NS]);
    T2 := 0;
  end;
end;


procedure   TAx25Tnc.Transmit (Ch: Integer);
begin
  with FChan[Ch] do begin
    while (State = ls_info) and (not RemoteBusy) and (not WaitAck) do begin
      if (VS <> VSMax) then begin
        // again what was not acknowledged
        SendI (Ch, VS);
        VS := (VS + 1) and 7;
      end else if (Length (TxQueue) > 0) and (((VSMax - VA) and 7) < FMaxFrame) then begin
        SendBuf[VSMax] := TxQueue[0];
        Delete (TxQueue, 0, 1);
        SendI (Ch, VSMax);
        VSMax := (VSMax + 1) and 7;
        VS := VSMax;
      end else begin
        break;
      end;
      if (T1 = 0) then T1 := Now64 + T1Value (Ch);
    end;
    if (State = ls_info) and (DiscPending) and (Length (TxQueue) = 0) and (VA = VSMax) then CmdDisconnect (Ch);
  end;
end;


procedure   TAx25Tnc.Ack (Ch, NR: Integer);
begin
  with FChan[Ch] do begin
    // outside of what was sent: not for this state of the link
    if (((NR - VA) and 7) > ((VSMax - VA) and 7)) then exit;
    if (NR <> VA) then begin
      while (VA <> NR) do begin
        SendBuf[VA] := '';
        VA := (VA + 1) and 7;
      end;
      Retries := 0;
      if (VA = VSMax) then T1 := 0 else T1 := Now64 + T1Value (Ch);
    end;
    if (((VS - VA) and 7) > ((VSMax - VA) and 7)) then VS := VA;
  end;
end;


// The header as a TNC shows it: 'fm DL1ABC to DB0XYZ via DB0AAA* ctl I21^ pid F0'
procedure   TAx25Tnc.Monitor (const F: TAxFrame);
var
  S, Name, Flag: String;
  N: Integer;
  PF, IsI, IsUI: Boolean;
begin
  PF := (F.Ctl and pf_bit) <> 0;
  IsI := (F.Ctl and 1) = 0;
  IsUI := (F.Ctl and (not pf_bit)) = ctl_ui;
  if (IsI) then begin
    if (not FMonI) then exit;
    Name := Format ('I%d%d', [F.Ctl shr 5, (F.Ctl shr 1) and 7]);
  end else if (IsUI) then begin
    if (not FMonU) then exit;
    Name := 'UI';
  end else begin
    if (not FMonS) then exit;
    if ((F.Ctl and 3) = 1) then begin
      case (F.Ctl and $0F) of
        ctl_rr: Name := 'RR';
        ctl_rnr: Name := 'RNR';
        ctl_rej: Name := 'REJ';
        else Name := 'S?';
      end;
      Name := Name + IntToStr (F.Ctl shr 5);
    end else begin
      case (F.Ctl and (not pf_bit)) of
        ctl_sabm: Name := 'SABM';
        ctl_disc: Name := 'DISC';
        ctl_ua: Name := 'UA';
        ctl_dm: Name := 'DM';
        ctl_frmr: Name := 'FRMR';
        else exit;
      end;
    end;
  end;
  if (F.Command) then begin
    if (PF) then Flag := '+' else Flag := '^';
  end else begin
    if (PF) then Flag := '-' else Flag := 'v';
  end;
  S := 'fm ' + F.Src + ' to ' + F.Dest;
  if (Length (F.Digis) > 0) then begin
    S := S + ' via';
    for N := 0 to High (F.Digis) do begin
      S := S + ' ' + F.Digis[N];
      if (F.Repeated[N]) then S := S + '*';
    end;
  end;
  S := S + ' ctl ' + Name + Flag;
  if (F.HasPid) then S := S + ' pid ' + IntToHex (F.Pid, 2);
  if (F.HasPid) and (F.Info <> '') then begin
    Enqueue (0, 5, S);
    Enqueue (0, 6, Copy (F.Info, 1, 256));
  end else begin
    Enqueue (0, 4, S);
  end;
end;


procedure   TAx25Tnc.Received (const F: TAxFrame);
var
  Ch, N, NR, NS, K: Integer;
  PF: Boolean;
  Back: array of String;
  U: Byte;

  procedure   Answer (Ctl: Byte);
  begin
    SendFrame (F.Src, F.Dest, Back, false, Ctl, false, '');
  end;

begin
  if (FMonI or FMonU or FMonS) then Monitor (F);
  // a frame still on its way through the digipeaters is not for us yet
  for N := 0 to High (F.Digis) do begin
    if (not F.Repeated[N]) then exit;
  end;
  PF := (F.Ctl and pf_bit) <> 0;
  if ((F.Ctl and (not pf_bit)) = ctl_ui) then exit;
  SetLength (Back, Length (F.Digis));
  for N := 0 to High (F.Digis) do Back[N] := F.Digis[High (F.Digis) - N];
  Ch := FindLink (F.Dest, F.Src);

  if ((F.Ctl and 3) = 3) then begin
    // unnumbered frames
    U := F.Ctl and (not pf_bit);
    case U of

      ctl_sabm: begin
        if (Ch >= 0) then begin
          case FChan[Ch].State of
            ls_setup: begin
              // both sides connect at the same time
              FChan[Ch].Digis := Back;
              Answer (ctl_ua or (F.Ctl and pf_bit));
              LinkUp (Ch);
            end;
            ls_info: begin
              Answer (ctl_ua or (F.Ctl and pf_bit));
              // our UA got lost and nothing went over the link yet: it stays as it is
              if (FChan[Ch].VSMax <> 0) or (FChan[Ch].VR <> 0) or (FChan[Ch].VA <> 0) then begin
                ResetLink (Ch);
                FChan[Ch].T3 := Now64 + T3Value;
                StatusMsg (Ch, 'LINK RESET fm ' + PathText (Ch));
              end;
            end;
            ls_discreq: begin
              Answer (ctl_dm or (F.Ctl and pf_bit));
              LinkDown (Ch, 'DISCONNECTED fm');
            end;
          end;
        end else if (IsMyCall (F.Dest)) then begin
          K := -1;
          if (FMaxConn > 0) then begin
            for N := 1 to AxChannels do begin
              if (FChan[N].State = ls_disc) and (FChan[N].MyCall = F.Dest) then begin
                K := N;
                break;
              end;
            end;
          end;
          if (K < 0) then begin
            Answer (ctl_dm or (F.Ctl and pf_bit));
          end else begin
            FChan[K].Call := F.Src;
            FChan[K].Digis := Back;
            Answer (ctl_ua or (F.Ctl and pf_bit));
            LinkUp (K);
          end;
        end;
      end;

      ctl_disc: begin
        if (Ch >= 0) then begin
          Answer (ctl_ua or (F.Ctl and pf_bit));
          LinkDown (Ch, 'DISCONNECTED fm');
        end else if (IsMyCall (F.Dest)) then begin
          Answer (ctl_dm or (F.Ctl and pf_bit));
        end;
      end;

      ctl_ua: begin
        if (Ch >= 0) then begin
          case FChan[Ch].State of
            ls_setup: LinkUp (Ch);
            ls_discreq: LinkDown (Ch, 'DISCONNECTED fm');
          end;
        end;
      end;

      ctl_dm: begin
        if (Ch >= 0) then begin
          if (FChan[Ch].State = ls_setup) then LinkDown (Ch, 'BUSY fm') else LinkDown (Ch, 'DISCONNECTED fm');
        end;
      end;

      ctl_frmr: begin
        if (Ch >= 0) and (FChan[Ch].State = ls_info) then begin
          SendCtl (Ch, false, ctl_dm);
          LinkDown (Ch, 'LINK FAILURE with');
        end;
      end;

    end;
    exit;
  end;

  // information and supervisory frames
  if (Ch < 0) or (FChan[Ch].State <> ls_info) then begin
    if (Ch < 0) and (F.Command) and (PF) and (IsMyCall (F.Dest)) then Answer (ctl_dm or pf_bit);
    exit;
  end;

  NR := F.Ctl shr 5;
  with FChan[Ch] do begin
    T3 := Now64 + T3Value;

    if ((F.Ctl and 1) = 0) then begin

      NS := (F.Ctl shr 1) and 7;
      Ack (Ch, NR);
      if (NS = VR) then begin
        VR := (VR + 1) and 7;
        RejSent := false;
        N := 1;
        repeat
          Enqueue (Ch, 7, Copy (F.Info, N, 256));
          Inc (N, 256);
        until (N > Length (F.Info));
        if (PF) then begin
          SendCtl (Ch, false, ctl_rr or pf_bit);
          T2 := 0;
        end else if (T2 = 0) then begin
          T2 := Now64 + T2Value;
        end;
      end else begin
        if (not RejSent) then begin
          RejSent := true;
          if (PF) then SendCtl (Ch, false, ctl_rej or pf_bit) else SendCtl (Ch, false, ctl_rej);
          T2 := 0;
        end else if (PF) then begin
          SendCtl (Ch, false, ctl_rr or pf_bit);
        end;
      end;

    end else begin

      U := F.Ctl and $0F;
      RemoteBusy := (U = ctl_rnr);
      Ack (Ch, NR);
      if (U = ctl_rej) then begin
        VS := VA;
        WaitAck := false;
        T1 := 0;
      end;
      if (F.Command) and (PF) then begin
        SendCtl (Ch, false, ctl_rr or pf_bit);
        T2 := 0;
      end else if (not F.Command) and (PF) and (WaitAck) then begin
        // the answer to our poll: what it does not acknowledge goes out again
        WaitAck := false;
        VS := VA;
        T1 := 0;
      end;
      // a busy station is asked again until it is ready
      if (RemoteBusy) and (T1 = 0) then T1 := Now64 + T1Value (Ch);

    end;
  end;
  Transmit (Ch);
end;


procedure   TAx25Tnc.Datagram (const D: RawByteString);
var
  S: RawByteString;
  L, I: Integer;
  F: TAxFrame;
begin
  L := Length (D);
  if (L < 17) and (not ((L > 4) and (D[1] = #1))) then exit;
  S := Copy (D, 1, L - 2);
  if (AxCrc (S) <> (Byte (D[L - 1]) or (Word (Byte (D[L])) shl 8))) then exit;
  if (S[1] = #1) then begin
    // AXUDP2: a header of text in front of the frame
    I := Pos (#0, S);
    if (I <= 0) then exit;
    Delete (S, 1, I);
  end;
  if (DecodeFrame (S, F)) then Received (F);
end;


procedure   TAx25Tnc.Poll;
var
  Buf: array[0..2047] of Byte;
  A: TInetSockAddr;
  AL: TSockLen;
  N, Ch, Count: Integer;
  D: RawByteString;
  T: QWord;
begin
  if (FSocket < 0) then exit;

  Count := 0;
  repeat
    AL := SizeOf (A);
    N := fpRecvFrom (FSocket, @Buf, SizeOf (Buf), 0, @A, @AL);
    if (N <= 0) then break;
    // only the station that was set up may talk to us
    if (A.sin_addr.s_addr = FRemoteAddr) then begin
      SetLength (D, N);
      Move (Buf, D[1], N);
      Datagram (D);
    end;
    Inc (Count);
  until (Count >= 64);

  T := Now64;
  for Ch := 1 to AxChannels do begin
    with FChan[Ch] do begin
      if (State = ls_disc) then continue;

      if (T2 <> 0) and (T >= T2) then begin
        T2 := 0;
        if (State = ls_info) then SendCtl (Ch, false, ctl_rr);
      end;

      if (T1 <> 0) and (T >= T1) then begin
        Inc (Retries);
        if (Retries > FRetries) then begin
          case State of
            ls_setup: LinkDown (Ch, 'LINK FAILURE with');
            ls_discreq: LinkDown (Ch, 'DISCONNECTED fm');
            else begin
              SendCtl (Ch, false, ctl_dm);
              LinkDown (Ch, 'LINK FAILURE with');
            end;
          end;
          continue;
        end;
        T1 := T + T1Value (Ch);
        case State of
          ls_setup: SendCtl (Ch, true, ctl_sabm or pf_bit);
          ls_discreq: SendCtl (Ch, true, ctl_disc or pf_bit);
          ls_info: begin
            // ask what arrived; the answer says where to go on
            WaitAck := true;
            SendCtl (Ch, true, ctl_rr or pf_bit);
          end;
        end;
      end;

      if (State = ls_info) and (T3 <> 0) and (T >= T3) then begin
        T3 := T + T3Value;
        if (T1 = 0) then begin
          WaitAck := true;
          SendCtl (Ch, true, ctl_rr or pf_bit);
          T1 := T + T1Value (Ch);
        end;
      end;

      if (State = ls_info) then Transmit (Ch);
    end;
  end;
end;


end.
