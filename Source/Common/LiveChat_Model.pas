unit LiveChat_Model;

// Copyright (c) 2026 VRAMの魔術師
// SPDX-License-Identifier: GPL-3.0-only
// コメントの書式解析、描画設定、名前から再現できるアイコンの定義。

interface

uses Winapi.Windows;

const
  DEFAULT_FONT = 'Yu Gothic UI';
  MAX_CHAT_WIDTH = 3840;
  MAX_CHAT_HEIGHT = 2160;

type
  TChatGeometry = record
    NameSize, BodySize, AvatarSize, RowGap, IconGap, Padding: Integer;
    FontFamily: string;
    function SameAs(const Other: TChatGeometry): Boolean;
  end;

  TChatColors = record
    NameColor, BodyColor, DonationAccent, DonationText: COLORREF;
  end;

  TChatSettings = record
    Text: string;
    DefaultWait: Int64; // センチ秒
    ScrollSpeed: Double; // 画像ピクセル/秒
    Width, Height: Integer; // 0 は自動
    Geometry: TChatGeometry;
    Colors: TChatColors;
  end;

  TChatAvatarKind = (akInitial, akPerson, akAnimal);

  TChatAvatar = record
    Color: COLORREF;
    Kind: TChatAvatarKind;
    Seed: Cardinal;
    Initial: string;
    InitialInk: COLORREF;
  end;

  TChatComment = record
    Name, Body, Donation: string;
    Wait: Int64; // センチ秒。-1 は標準待機時間。
    Avatar: TChatAvatar;
  end;

// 改行で区切られた入力を投稿順に返す。空行は投稿時刻に影響しない。
function ParseChat(const Text: string): TArray<TChatComment>;

implementation

uses System.Character, System.SysUtils, System.Generics.Collections;

function TChatGeometry.SameAs(const Other: TChatGeometry): Boolean;
begin
  Result := (NameSize = Other.NameSize) and (BodySize = Other.BodySize) and
    (AvatarSize = Other.AvatarSize) and (RowGap = Other.RowGap) and
    (IconGap = Other.IconGap) and (Padding = Other.Padding) and
    (FontFamily = Other.FontFamily);
end;

function IsSpace(C: Char): Boolean;
begin
  Result := (C = ' ') or (C = #9) or (C = #$3000);
end;

function TrimChat(const S: string): string;
var
  First, Last: Integer;
begin
  First := 1;
  Last := Length(S);
  while (First <= Last) and IsSpace(S[First]) do Inc(First);
  while (Last >= First) and IsSpace(S[Last]) do Dec(Last);
  Result := Copy(S, First, Last - First + 1);
end;

function ReadNumber(const S: string; Stop: Integer; Time: Boolean;
  out Value: Int64): Boolean;
var
  I, Digit, FractionDigits: Integer;
  Whole, Fraction: Int64;
  Limit: Int64;
begin
  Result := False;
  Whole := 0;
  Fraction := 0;
  FractionDigits := 0;
  Limit := High(Int64);
  if Time then Limit := Limit div 100;
  I := 2;
  while (I < Stop) and CharInSet(S[I], ['0'..'9']) do
  begin
    Digit := Ord(S[I]) - Ord('0');
    if Whole > (Limit - Digit) div 10 then Exit;
    Whole := Whole * 10 + Digit;
    Inc(I);
  end;
  if I = 2 then Exit;
  if Time and (I < Stop) and (S[I] = '.') then
  begin
    Inc(I);
    while (I < Stop) and CharInSet(S[I], ['0'..'9']) and (FractionDigits < 2) do
    begin
      Fraction := Fraction * 10 + Ord(S[I]) - Ord('0');
      Inc(FractionDigits);
      Inc(I);
    end;
    if FractionDigits = 0 then Exit;
    if FractionDigits = 1 then Fraction := Fraction * 10;
  end;
  if I <> Stop then Exit;
  if Time then
  begin
    if Whole > (High(Int64) - Fraction) div 100 then Exit;
    Whole := Whole * 100 + Fraction;
  end;
  Value := Whole;
  Result := True;
end;

function TakePrefix(var Line: string; Marker: Char; out Value: Int64): Boolean;
var
  Stop, First: Integer;
begin
  Result := False;
  Value := -1;
  if (Length(Line) < 3) or (Line[1] <> Marker) then Exit;
  Stop := 2;
  while (Stop <= Length(Line)) and not IsSpace(Line[Stop]) do Inc(Stop);
  if (Stop > Length(Line)) or not ReadNumber(Line, Stop, Marker = '@', Value) then Exit;
  First := Stop + 1;
  while (First <= Length(Line)) and IsSpace(Line[First]) do Inc(First);
  Line := Copy(Line, First, MaxInt);
  Result := True;
end;

function FormatYen(Amount: Int64): string;
var
  I: Integer;
begin
  Result := IntToStr(Amount);
  I := Length(Result) - 2;
  while I > 1 do
  begin
    Insert(',', Result, I);
    Dec(I, 3);
  end;
  Result := '¥' + Result;
end;

function ReadAvatarCodePoint(const Name: string; var Cursor: Integer): UCS4Char;
begin
  if (Cursor < Length(Name)) and Char.IsSurrogatePair(Name, Cursor - 1) then
  begin
    Result := Char.ConvertToUtf32(Name, Cursor - 1);
    Inc(Cursor, 2);
  end
  else
  begin
    Result := Ord(Name[Cursor]);
    Inc(Cursor);
  end;
end;

function IsRegionalIndicator(CodePoint: UCS4Char): Boolean;
begin
  Result := (CodePoint >= $1F1E6) and (CodePoint <= $1F1FF);
end;

function AvatarInitial(const Name: string): string;
var
  Cursor, Next: Integer;
  CodePoint: UCS4Char;
  RegionalPair: Boolean;
begin
  // Name は空欄補完済み。濁点や絵文字の修飾も先頭文字に付けたまま取り出す。
  Cursor := 1;
  RegionalPair := IsRegionalIndicator(ReadAvatarCodePoint(Name, Cursor));
  while Cursor <= Length(Name) do
  begin
    Next := Cursor;
    CodePoint := ReadAvatarCodePoint(Name, Next);
    if (CodePoint = $200D) and (Next <= Length(Name)) then
      ReadAvatarCodePoint(Name, Next)
    else if not ((Char.GetUnicodeCategory(CodePoint) in
      [TUnicodeCategory.ucCombiningMark, TUnicodeCategory.ucEnclosingMark,
       TUnicodeCategory.ucNonSpacingMark]) or
      ((CodePoint >= $1F3FB) and (CodePoint <= $1F3FF)) or
      (RegionalPair and IsRegionalIndicator(CodePoint))) then Break;
    Cursor := Next;
    RegionalPair := False;
  end;
  Result := Copy(Name, 1, Cursor - 1);
end;

function MakeAvatar(const Name: string): TChatAvatar;
type
  TAvatarColors = record
    Base, Ink: COLORREF;
  end;
const
  PALETTE: array[0..5] of TAvatarColors = (
    (Base:$003A31D5; Ink:$00FFFFFF),
    (Base:$001D9CF8; Ink:$002B1731),
    (Base:$0064BC16; Ink:$00232410),
    (Base:$00E65B1E; Ink:$00FFFFFF),
    (Base:$00CD4A93; Ink:$00FFFFFF),
    (Base:$0024CFF9; Ink:$002B231A));
var
  C: Char;
  Hash: Cardinal;
  Colors: TAvatarColors;
begin
  Hash := 2166136261;
  for C in Name do
    Hash := Cardinal((UInt64(Hash xor Ord(C)) * 16777619) and $FFFFFFFF);
  Result := Default(TChatAvatar);
  Colors := PALETTE[Hash mod Cardinal(Length(PALETTE))];
  Result.Color := Colors.Base;
  Result.Kind := TChatAvatarKind((Hash xor (Hash shr 16)) mod 3);
  Result.Seed := Hash shr 8;
  if Result.Kind = akInitial then
  begin
    Result.Initial := AvatarInitial(Name);
    Result.InitialInk := Colors.Ink;
  end;
end;

function ParseChat(const Text: string): TArray<TChatComment>;
var
  Entries: TList<TChatComment>;
  Avatars: TDictionary<string, TChatAvatar>;
  First, I: Integer;

  procedure AddLine(const Raw: string);
  var
    Line, Name: string;
    Entry: TChatComment;
    Split: Integer;
    Amount: Int64;
  begin
    Line := TrimChat(Raw);
    if Line = '' then Exit;
    Entry := Default(TChatComment);
    TakePrefix(Line, '@', Entry.Wait);
    if TakePrefix(Line, '$', Amount) then Entry.Donation := FormatYen(Amount);
    Split := 1;
    while (Split <= Length(Line)) and (Line[Split] <> ':') and
      (Line[Split] <> '：') do Inc(Split);
    if Split <= Length(Line) then
    begin
      Name := TrimChat(Copy(Line, 1, Split - 1));
      Entry.Body := TrimChat(Copy(Line, Split + 1, MaxInt));
    end
    else
      Entry.Body := Line;
    if Name = '' then Name := 'ゲスト';
    if (Entry.Body = '') and (Entry.Donation = '') then Exit;
    Entry.Name := Name;
    if not Avatars.TryGetValue(Name, Entry.Avatar) then
    begin
      Entry.Avatar := MakeAvatar(Name);
      Avatars.Add(Name, Entry.Avatar);
    end;
    Entries.Add(Entry);
  end;

begin
  Entries := TList<TChatComment>.Create;
  Avatars := nil;
  try
    Avatars := TDictionary<string, TChatAvatar>.Create;
    First := 1;
    I := 1;
    while I <= Length(Text) do
    begin
      if CharInSet(Text[I], [#13, #10]) then
      begin
        AddLine(Copy(Text, First, I - First));
        if (Text[I] = #13) and (I < Length(Text)) and (Text[I + 1] = #10) then Inc(I);
        First := I + 1;
      end;
      Inc(I);
    end;
    AddLine(Copy(Text, First, MaxInt));
    Result := Entries.ToArray;
  finally
    Avatars.Free;
    Entries.Free;
  end;
end;

end.
