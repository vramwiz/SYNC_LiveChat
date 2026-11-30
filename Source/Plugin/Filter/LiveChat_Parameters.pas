unit LiveChat_Parameters;

// Copyright (c) 2026 VRAMの魔術師
// SPDX-License-Identifier: GPL-3.0-only
// ホストへの設定項目登録と、描画用設定のスナップショットを担当する。

interface

uses LiveChat_Model;

// DLL が所有する初期値とユニコード文字列を登録する。
procedure RegisterLiveChatParameters;
// ホストが現在のコールバック用に設定した値を複製する。
function ReadChatSettings: TChatSettings;

implementation

uses System.Math, System.SysUtils, Winapi.Windows, AviUtl2FilterTypes,
  PluginFilterTable, FontPickerForm;

const
  FONT_ITEM = '書体データ';
  DEFAULT_TEXT =
    '@0 田中:1行に1件。「名前:本文」の順です。' + #13#10 +
    '@0 佐藤:@0 は直前の行と同時に投稿します。' + #13#10 +
    '鈴木:待機指定なしなら「標準待機時間」です。' + #13#10 +
    '@1.50 田中:@1.50 は直前の投稿から1.50秒待ちます。' + #13#10 +
    '@1.00 $1000 鈴木:$1000 は1,000円の投げ銭です。' + #13#10 +
    '$500 佐藤:待機を省いて金額だけ指定できます。';

type
  TTrack = (trWait, trSpeed, trNameSize, trBodySize, trWidth, trHeight,
    trAvatar, trRowGap, trIconGap, trPadding);
  TTrackSpec = record
    Name: PWideChar;
    Initial, Minimum, Maximum, Step: Double;
  end;

const
  TRACKS: array[TTrack] of TTrackSpec = (
    (Name:'標準待機時間（秒）'; Initial:0.7; Minimum:0; Maximum:30; Step:0.01),
    (Name:'スクロール速度（px/秒）'; Initial:640; Minimum:20; Maximum:5000; Step:1),
    (Name:'発言者名の文字サイズ'; Initial:18; Minimum:8; Maximum:128; Step:1),
    (Name:'コメント本文の文字サイズ'; Initial:22; Minimum:8; Maximum:160; Step:1),
    (Name:'表示幅（0＝自動）'; Initial:0; Minimum:0; Maximum:MAX_CHAT_WIDTH; Step:1),
    (Name:'表示高（0＝自動）'; Initial:0; Minimum:0; Maximum:MAX_CHAT_HEIGHT; Step:1),
    (Name:'アイコンサイズ'; Initial:42; Minimum:12; Maximum:160; Step:1),
    (Name:'コメント間隔'; Initial:7; Minimum:0; Maximum:96; Step:1),
    (Name:'アイコンと文字の間隔'; Initial:11; Minimum:0; Maximum:64; Step:1),
    (Name:'表示領域内の余白'; Initial:14; Minimum:0; Maximum:128; Step:1)
  );

var
  MemoItem: TFILTER_ITEM_TEXT;
  FontData: TFILTER_ITEM_STRING;
  FontButton: TFILTER_ITEM_BUTTON;
  HideFont: TFILTER_ITEM_HIDE_RULE;
  TrackItems: array[TTrack] of TFILTER_ITEM_TRACK;
  NameColor, BodyColor, AccentColor, AmountColor: TFILTER_ITEM_COLOR;
  Groups: array[0..4] of TFILTER_ITEM_GROUP;

function TrackValue(Track: TTrack): Double;
begin
  Result := TrackItems[Track].Value;
  if IsNan(Result) then Result := TRACKS[Track].Initial;
  Result := EnsureRange(Result, TRACKS[Track].Minimum, TRACKS[Track].Maximum);
end;

function ItemColor(const Item: TFILTER_ITEM_COLOR): COLORREF;
begin
  Result := RGB(Item.R, Item.G, Item.B);
end;

function ReadChatSettings: TChatSettings;
begin
  Result.Text := string(MemoItem.Value);
  Result.Geometry.FontFamily := string(FontData.Value);
  if Result.Geometry.FontFamily = '' then Result.Geometry.FontFamily := DEFAULT_FONT;
  Result.DefaultWait := Round(TrackValue(trWait) * 100);
  Result.ScrollSpeed := TrackValue(trSpeed);
  Result.Width := Round(TrackValue(trWidth));
  Result.Height := Round(TrackValue(trHeight));
  Result.Geometry.NameSize := Round(TrackValue(trNameSize));
  Result.Geometry.BodySize := Round(TrackValue(trBodySize));
  Result.Geometry.AvatarSize := Round(TrackValue(trAvatar));
  Result.Geometry.RowGap := Round(TrackValue(trRowGap));
  Result.Geometry.IconGap := Round(TrackValue(trIconGap));
  Result.Geometry.Padding := Round(TrackValue(trPadding));
  Result.Colors.NameColor := ItemColor(NameColor);
  Result.Colors.BodyColor := ItemColor(BodyColor);
  Result.Colors.DonationAccent := ItemColor(AccentColor);
  Result.Colors.DonationText := ItemColor(AmountColor);
end;

procedure OpenFont(Edit: PEDIT_SECTION; Obj: OBJECT_HANDLE; Effect, Item: PWideChar); cdecl;
var
  Family, Original, Target: string;
  Stored: PAnsiChar;
  Value: UTF8String;
begin
  if (Edit = nil) or (Obj = nil) or (Effect = nil) or
    not Assigned(Edit^.SetObjectItemValue) then Exit;
  try
    Target := string(Effect);
    Family := DEFAULT_FONT;
    if Assigned(Edit^.GetObjectItemValue) then
    begin
      Stored := Edit^.GetObjectItemValue(Obj, PWideChar(Target), FONT_ITEM);
      if (Stored <> nil) and (Stored^ <> #0) then Family := string(UTF8String(Stored));
    end;
    Original := Family;
    if not SelectFontFamily(Family, '配信チャット演出 - フォント設定', '配信チャット  Aa 123') or
      (Family = Original) then Exit;
    Value := UTF8String(Family);
    if not Edit^.SetObjectItemValue(Obj, PWideChar(Target), FONT_ITEM, PAnsiChar(Value)) then
      MessageBoxW(GetActiveWindow, '書体をオブジェクトに保存できませんでした。',
        '配信チャット演出', MB_OK or MB_ICONERROR);
  except
    on E: Exception do OutputDebugStringW(PWideChar('SYNC_LiveChat font: ' + E.Message));
  end;
end;

procedure AddTracks(First, Last: TTrack);
var
  Track: TTrack;
begin
  for Track := First to Last do
    AddTrack(TrackItems[Track], TRACKS[Track].Name, TRACKS[Track].Initial,
      TRACKS[Track].Minimum, TRACKS[Track].Maximum, TRACKS[Track].Step);
end;

procedure RegisterLiveChatParameters;
begin
  AddText(MemoItem, 'コメント（1行につき1件）', DEFAULT_TEXT);
  AddButton(FontButton, 'フォント設定', OpenFont);
  AddGroup(Groups[0], '投稿とスクロール', 1);
  AddTracks(trWait, trSpeed);
  AddGroup(Groups[1], '文字', 0);
  AddTracks(trNameSize, trBodySize);
  AddColor(NameColor, '発言者名の文字色', $F7, $EB, $A3);
  AddColor(BodyColor, 'コメント本文の文字色', $FF, $F8, $F2);
  AddGroup(Groups[2], 'レイアウト', 0);
  AddTracks(trWidth, trPadding);
  AddGroup(Groups[3], '投げ銭', 0);
  AddColor(AccentColor, '投げ銭コメントの強調色', $EB, $BE, $D1);
  AddColor(AmountColor, '投げ銭金額の文字色', $33, $1E, $20);
  AddGroup(Groups[4], '', 1);
  AddString(FontData, FONT_ITEM, DEFAULT_FONT);
  AddAlwaysHideRule(HideFont, FONT_ITEM);
end;

end.
