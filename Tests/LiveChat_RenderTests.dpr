program LiveChat_RenderTests;

// Copyright (c) 2026 VRAMの魔術師
// SPDX-License-Identifier: GPL-3.0-only
// 本番 AUF2 のバイナリを、ホストの公開コールバックと同じ形で検査する。

{$APPTYPE CONSOLE}
{$R+}
{$Q+}

uses
  Winapi.Windows, System.SysUtils, System.Types, System.Classes,
  System.Diagnostics, Vcl.Imaging.pngimage,
  AviUtl2FilterTypes in '..\Source\Lib\AviUtl2FilterTypes.pas';

type
  TInitialize = function(Version: Cardinal): Byte; cdecl;
  TRequired = function: Cardinal; cdecl;
  TUninitialize = procedure; cdecl;
  TGetTable = function: PFILTER_PLUGIN_TABLE; cdecl;
  TPixels = TArray<TPIXEL_RGBA>;
  TFrame = record
    Width, Height: Integer;
    Pixels: TPixels;
  end;
  PItemList = ^TItemList;
  TItemList = array[0..99] of Pointer;

var
  Table: PFILTER_PLUGIN_TABLE;
  Scene: TSCENE_INFO;
  Obj: TOBJECT_INFO;
  Video: TFILTER_PROC_VIDEO;
  Frame: TFrame;
  Memo: string;
  SavedText: PWideChar;
  MemoItem: PFILTER_ITEM_TEXT;

procedure Check(OK: Boolean; const Message: string);
begin
  if not OK then raise Exception.Create(Message);
end;

function FindItem(const Name, Kind: string): Pointer;
var
  Items: PItemList;
  Index: Integer;
  Item: PFILTER_ITEM_STRING;
begin
  Items := PItemList(Table^.Items);
  for Index := 0 to High(Items^) do
  begin
    Item := Items^[Index];
    if Item = nil then Break;
    if (string(Item^.ItemType) = Kind) and (string(Item^.Name) = Name) then Exit(Item);
  end;
  raise Exception.CreateFmt('Item not registered: %s (%s)', [Name, Kind]);
end;

procedure SetImage(Data: PPIXEL_RGBA; Width, Height: Integer); cdecl;
begin
  if (Data = nil) or (Width <= 0) or (Height <= 0) or
    (Int64(Width) * Height > 3840 * 2160) then Exit;
  Frame.Width := Width;
  Frame.Height := Height;
  SetLength(Frame.Pixels, Width * Height);
  Move(Data^, Frame.Pixels[0], Length(Frame.Pixels) * SizeOf(Data^));
end;

function Render(Seconds: Double): TFrame;
begin
  Obj.Time := Seconds;
  Frame := Default(TFrame);
  Check(Table^.Func_Proc_Video(@Video) = 1, 'Video render failed at ' + FloatToStr(Seconds));
  Check(Length(Frame.Pixels) > 0, 'Video callback did not upload pixels');
  Result := Frame;
end;

procedure SetText(const Text: string);
begin
  Memo := Text;
  MemoItem^.Value := PWideChar(Memo);
end;

procedure SetTrack(const Name: string; Value: Double);
begin
  PFILTER_ITEM_TRACK(FindItem(Name, 'track'))^.Value := Value;
end;

function SameFrame(const A, B: TFrame): Boolean;
begin
  Result := (A.Width = B.Width) and (A.Height = B.Height) and
    CompareMem(@A.Pixels[0], @B.Pixels[0], Length(A.Pixels) * SizeOf(TPIXEL_RGBA));
end;

function Pixel(const Image: TFrame; X, Y: Integer): PPIXEL_RGBA;
begin
  Result := @Image.Pixels[Y * Image.Width + X];
end;

function Bands(const Image: TFrame): TArray<TRect>;
var
  Y, Index: Integer;
  Inside: Boolean;
begin
  Result := nil;
  Inside := False;
  for Y := 0 to Image.Height - 1 do
    if Pixel(Image, Image.Width div 2, Y)^.A > 0 then
    begin
      if not Inside then
      begin
        SetLength(Result, Length(Result) + 1);
        Index := High(Result);
        Result[Index] := Rect(0, Y, Image.Width, Y + 1);
        Inside := True;
      end
      else
        Result[High(Result)].Bottom := Y + 1;
    end
    else
      Inside := False;
end;

procedure CheckClipping(const Image: TFrame; Pad: Integer);
var
  X, Y: Integer;
  P: PPIXEL_RGBA;
begin
  for Y := 0 to Image.Height - 1 do
    for X := 0 to Image.Width - 1 do
      if (X < Pad) or (X >= Image.Width - Pad) or (Y < Pad) or
        (Y >= Image.Height - Pad) then
      begin
        P := Pixel(Image, X, Y);
        Check((P^.R or P^.G or P^.B or P^.A) = 0, 'Viewport padding is not transparent');
      end;
end;

procedure CheckTiming;
var
  A, B, Moving, Settled: TFrame;
  Rows: TArray<TRect>;
  Card: TPIXEL_RGBA;
begin
  SetText('@0 赤:一番' + #13#10 + '@0.25 青:二番' + #10 + '黄:三番' + #13 + '@0 緑:四番');
  A := Render(0);
  Rows := Bands(A);
  Check(Length(Rows) = 1, 'Initial post is not visible at zero');
  Card := Pixel(A, A.Width - 34, Rows[0].Top + 10)^;
  Check((Card.A = 234) and (Abs(Card.R - 25) <= 1) and (Abs(Card.G - 36) <= 1)
    and (Abs(Card.B - 48) <= 1), 'The card is not straight RGBA');
  Check(SameFrame(A, Render(0.24)), 'Explicit positive wait shortened');
  Check(SameFrame(A, Render(0.25)), 'Scroll jumped at the start of a post');
  Check(not SameFrame(A, Render(0.30)), 'Scroll did not start after the post');
  B := Render(0.92);
  Check(Length(Bands(B)) = 2, 'Unexpected posts before the default wait');
  Check(SameFrame(B, Render(0.95)), 'Simultaneous posts shifted the existing viewport');
  Moving := Render(1.02);
  Check(not SameFrame(B, Moving), 'Simultaneous posts did not enter');
  Settled := Render(10);
  Check(Length(Bands(Settled)) = 4, 'Simultaneous posts did not settle as separate rows');
  Check(SameFrame(Settled, Render(60)), 'Final scroll position drifted');
  Check(SameFrame(Moving, Render(1.02)) and SameFrame(A, Render(0)), 'Reverse seek changed pixels');
  SetTrack('スクロール速度（px/秒）', 100);
  Check(not SameFrame(Moving, Render(1.02)), 'Scroll speed is not applied');
  SetTrack('スクロール速度（px/秒）', 640);
  Check(SameFrame(Moving, Render(1.02)), 'Restoring speed did not restore the frame');
  SetTrack('標準待機時間（秒）', 1.5);
  Check(SameFrame(B, Render(1.02)), 'Changing default wait did not reschedule');
  SetTrack('標準待機時間（秒）', 0.7);
  CheckClipping(Settled, 14);
  Writeln('PASS explicit, default and simultaneous posting, speed, reverse seeks and final hold');
end;

procedure CheckSampleAvatars(const Image: TFrame);
const
  ICON_LEFT = 24;
  ICON_SIZE = 42;
  CENTER = ICON_SIZE div 2;
  COLORS: array[0..2] of COLORREF = ($003A31D5, $0024CFF9, $00E65B1E);
  REPEATED_AT: array[0..2] of Integer = (3, 5, 4);
var
  Rows: TArray<TRect>;
  I, X, Y, Top, OtherTop, MidY: Integer;
  P: PPIXEL_RGBA;
  Color: COLORREF;
begin
  Rows := Bands(Image);
  Check(Length(Rows) = 6, 'The six sample posts did not appear in the default viewport');
  for I := 0 to High(Rows) do
  begin
    MidY := (Rows[I].Top + Rows[I].Bottom) div 2;
    for X := 16 to 18 do
      Check(CompareMem(Pixel(Image, X, MidY), Pixel(Image, Image.Width - X - 1, MidY),
        SizeOf(TPIXEL_RGBA)), 'Unexpected stripe along the left edge of the card');
  end;
  for I := 0 to High(COLORS) do
  begin
    Top := Rows[I].Top + 10;
    P := Pixel(Image, ICON_LEFT, Top);
    Check(P^.A = 234, 'Avatar fills the corner of its square bounds');
    Color := COLORS[I];
    P := Pixel(Image, ICON_LEFT + 3, Top + CENTER);
    Check((P^.A = 255) and (RGB(P^.R, P^.G, P^.B) = Color), 'Avatar base color is missing');
    P := Pixel(Image, ICON_LEFT + CENTER, Top + CENTER);
    Check(RGB(P^.R, P^.G, P^.B) <> Color, 'Avatar character or face is missing');
    OtherTop := Rows[REPEATED_AT[I]].Top + 10;
    // 円内だけ比較する。投げ銭カードと通常カードでは円外の背景が異なる。
    for Y := 8 to ICON_SIZE - 9 do
    begin
      X := ICON_LEFT + 8;
      Check(CompareMem(Pixel(Image, X, Top + Y), Pixel(Image, X, OtherTop + Y),
        (ICON_SIZE - 16) * SizeOf(TPIXEL_RGBA)), 'Repeated author changed icon');
    end;
  end;
  Writeln('PASS round avatars and stripe-free normal and donation cards');
end;

procedure CheckTextAndAvatar;
var
  A, B, C, Donation: TFrame;
  Rows: TArray<TRect>;
  I, Top: Integer;
  Different: Boolean;
  Font: PFILTER_ITEM_STRING;
  NativeFont: PFILTER_ITEM_FONT;
  OriginalFont, OriginalNative: PWideChar;
begin
  SetText('@0 同じ：$250 @3:本文の記号');
  A := Render(0);
  SetText(#13#10 + '@0.00 同じ:$250 @3:本文の記号' + #13#10#13#10);
  Check(SameFrame(A, Render(0)), 'Colon normalization and blank lines changed pixels');
  SetText('@0 同じ：別のコメント');
  B := Render(0);
  SetText('@0 違う：別のコメント');
  C := Render(0);
  Rows := Bands(A);
  Check((Length(Rows) = 1) and (Length(Bands(B)) = 1), 'Avatar test visibility');
  Top := Rows[0].Top + 10;
  Different := False;
  for I := Top to Top + 41 do
  begin
    Check(CompareMem(Pixel(A, 24, I), Pixel(B, 24, I), 42 * 4), 'Avatar changed for the same name');
    if not CompareMem(Pixel(B, 24, I), Pixel(C, 24, I), 42 * 4) then Different := True;
  end;
  Check(Different, 'Different names share the test avatar');
  SetText('@0 $1000 同じ:$250 @3:本文の記号');
  Donation := Render(0);
  Check(not SameFrame(A, Donation), 'Donation did not change styling');
  SetText('@0 $2000 同じ:$250 @3:本文の記号');
  Check(not SameFrame(Donation, Render(0)), 'Donation amount was not rendered');
  SetText('@0 同じ:' + StringOfChar('W', 200) + '日本語🙂の折り返し');
  SetTrack('表示幅（0＝自動）', 320);
  A := Render(0);
  SetTrack('表示幅（0＝自動）', 560);
  B := Render(0);
  Rows := Bands(A);
  Check((A.Width = 320) and (B.Width = 560) and (Length(Rows) = 1) and
    (Rows[0].Height > Bands(B)[0].Height), 'Unspaced text did not wrap or adjust height');
  CheckClipping(A, 14);
  Font := FindItem('書体データ', 'string');
  NativeFont := FindItem('フォント', 'font');
  OriginalFont := Font^.Value;
  OriginalNative := NativeFont^.Value;
  try
    NativeFont^.Value := '';
    Font^.Value := 'Consolas';
    A := Render(0);
    Check(not SameFrame(B, A), 'Legacy font family is not applied');
    Font^.Value := OriginalFont;
    NativeFont^.Value := 'Consolas';
    Check(SameFrame(A, Render(0)), 'Native selection did not override the legacy family');
  finally
    NativeFont^.Value := OriginalNative;
    Font^.Value := OriginalFont;
  end;
  Check(SameFrame(B, Render(0)), 'Restoring saved font did not restore pixels');
  SetTrack('表示幅（0＝自動）', 0);
  Writeln('PASS CRLF/LF/CR, literal punctuation, long wrapping, stable icons, donations and saved font');
end;

procedure CheckBurst;
var
  Builder: TStringBuilder;
  Clock: TStopwatch;
  I: Integer;
  A, B: TFrame;
begin
  Clock := TStopwatch.StartNew;
  Builder := TStringBuilder.Create;
  try
    Builder.AppendLine('@0 先頭:準備');
    Builder.AppendLine('@0.01 盛況:始まり');
    for I := 1 to 1200 do Builder.AppendLine('@0 発言者' + IntToStr(I) + ':一斉投稿');
    SetText(Builder.ToString);
  finally
    Builder.Free;
  end;
  SetTrack('スクロール速度（px/秒）', 5000);
  A := Render(0.6);
  B := Render(200);
  Check(not SameFrame(A, B), 'Burst did not scroll');
  Check(Length(Bands(B)) >= 7, 'Burst rows are missing or overlapping');
  CheckClipping(B, 14);
  Check(SameFrame(B, Render(400)) and SameFrame(A, Render(0.6)), 'Burst seek or final hold changed pixels');
  SetTrack('スクロール速度（px/秒）', 640);
  Writeln('PASS 1,201 simultaneous posts, clipped rows and stable seeks (', Clock.ElapsedMilliseconds, ' ms)');
end;

procedure SavePreview(const Image: TFrame; const Path: string);
var
  Png: TPngImage;
  X, Y: Integer;
  Color, Alpha: PByte;
  P: PPIXEL_RGBA;
begin
  Png := TPngImage.CreateBlank(COLOR_RGBALPHA, 8, Image.Width, Image.Height);
  try
    for Y := 0 to Image.Height - 1 do
    begin
      Color := Png.Scanline[Y];
      Alpha := PByte(Png.AlphaScanline[Y]);
      for X := 0 to Image.Width - 1 do
      begin
        P := Pixel(Image, X, Y);
        Color^ := P^.B;
        PByte(Color + 1)^ := P^.G;
        PByte(Color + 2)^ := P^.R;
        Alpha^ := P^.A;
        Inc(Color, 3);
        Inc(Alpha);
      end;
    end;
    Png.SaveToFile(Path);
  finally
    Png.Free;
  end;
end;

procedure Run;
var
  Module: HMODULE;
  Initialize: TInitialize;
  Uninitialize: TUninitialize;
  Required: TRequired;
  GetTable: TGetTable;
  A: TFrame;
begin
  Check(ParamCount > 0, 'Provide the AUF2 path');
  Module := LoadLibraryW(PWideChar(ParamStr(1)));
  Check(Module <> 0, 'AUF2 load failed: ' + SysErrorMessage(GetLastError));
  try
    @Initialize := GetProcAddress(Module, 'InitializePlugin');
    @Uninitialize := GetProcAddress(Module, 'UninitializePlugin');
    @Required := GetProcAddress(Module, 'RequiredVersion');
    @GetTable := GetProcAddress(Module, 'GetFilterPluginTable');
    Check(Assigned(Initialize) and Assigned(Uninitialize) and Assigned(Required) and
      Assigned(GetTable), 'Missing exported entry points');
    Check((Required = 2012100) and (Initialize(2012099) = 0) and (Initialize(2012100) = 1),
      'Minimum version check failed');
    try
      Table := GetTable;
      Check(Table <> nil, 'Plugin table is nil');
      Check((string(Table^.Name) = '配信チャット演出') and (string(Table^.Label_) = 'SYNC'),
        'Wrong registration name or group');
      Check((Table^.Flag = (FILTER_FLAG_VIDEO or FILTER_FLAG_INPUT or FILTER_FLAG_USERDATA))
        and not Assigned(Table^.Func_Proc_Audio), 'Not a video-only media object');
      Check(FindItem('フォント', 'font') <> nil, 'Native font item is missing');
      Check(SizeOf(TFILTER_ITEM_FONT) = 3*SizeOf(Pointer), 'Unexpected font item ABI');
      for var Entry in PItemList(Table^.Items)^ do
      begin
        if Entry = nil then Break;
        Check(string(PFILTER_ITEM_STRING(Entry)^.ItemType) <> 'button', 'Legacy font button persists');
      end;
      MemoItem := FindItem('コメント（1行につき1件）', 'text');
      SavedText := MemoItem^.Value;
      Check(Pos(#13#10, SavedText) > 0, 'Missing multiline sample');
      Scene.Width := 1920;
      Scene.Height := 1080;
      Video.Scene := @Scene;
      Video.Object_ := @Obj;
      Video.SetImageData := SetImage;
      Video.UserData := Table^.Func_Create(1);
      Check(Video.UserData <> nil, 'Could not create object session');
      try
        A := Render(0);
        Check((A.Width = 560) and (A.Height = 640) and (Length(Bands(A)) = 2), 'Default viewport/sample');
        CheckClipping(A, 14);
        A := Render(8);
        CheckSampleAvatars(A);
        if ParamCount >= 2 then SavePreview(A, ParamStr(2));
        Obj.Width := 440;
        Obj.Height := 520;
        A := Render(0);
        Check((A.Width = 440) and (A.Height = 520), 'Host object size is ignored');
        Obj.Width := 0;
        Obj.Height := 0;
        Scene.Width := 360;
        Scene.Height := 500;
        A := Render(0);
        Check((A.Width = 360) and (A.Height = 500), 'Auto viewport is larger than scene');
        Scene.Width := 1920;
        Scene.Height := 1080;
        SetText('@0.50 田中:開始');
        Check((Length(Bands(Render(0.49))) = 0) and (Length(Bands(Render(0.5))) = 1),
          'First explicit wait was ignored');
        SetText('');
        A := Render(0);
        Check(Length(Bands(A)) = 0, 'Clearing the memo did not clear the frame');
        CheckClipping(A, A.Height);
        Writeln('PASS exports, registration, sample, blank image and viewport sizing');
        CheckTiming;
        CheckTextAndAvatar;
        CheckBurst;
      finally
        MemoItem^.Value := SavedText;
        Table^.Func_Destroy(1, Video.UserData);
      end;
    finally
      Uninitialize;
    end;
  finally
    FreeLibrary(Module);
  end;
end;

begin
  try
    Run;
  except
    on E: Exception do
    begin
      Writeln(ErrOutput, 'FAIL ', E.ClassName, ': ', E.Message);
      ExitCode := 1;
    end;
  end;
end.
