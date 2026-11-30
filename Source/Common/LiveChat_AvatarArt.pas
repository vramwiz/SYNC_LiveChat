unit LiveChat_AvatarArt;

// Copyright (c) 2026 VRAMの魔術師
// SPDX-License-Identifier: GPL-3.0-only
// 丸型の一文字アイコン・人物・動物の顔を、外部画像なしで描画する。

interface

uses Winapi.D2D1, LiveChat_Model, LiveChat_Canvas;

type
  TAvatarGlyph = record
    Layout: IDWriteTextLayout;
    Offset: TD2D1Point2F;
  end;

// 一文字アイコンの文字を計測する。レイアウトは描画側で再利用できる。
function LayoutAvatarGlyph(Canvas: TChatCanvas; const Format: IDWriteTextFormat;
  const Avatar: TChatAvatar; Size: Integer): TAvatarGlyph;

// 描画中のキャンバスに、Size ピクセルのアイコンを描く。X、Y は左上座標。
procedure DrawChatAvatar(Canvas: TChatCanvas; X, Y, Size: Integer;
  const Avatar: TChatAvatar; const Glyph: TAvatarGlyph);

implementation

uses Winapi.Windows;

const
  FACE_INK = $00302C27;
  FACE_OUTLINE = $00221917;
  OUTLINE_SIZE = 1.8;
  FACE_SCALE = 1.12;
  EYE_GLINT = $00FAFDFE;

type
  TAvatarPainter = record
    Canvas: TChatCanvas;
    Left, Top, Scale: Single;
    function Point(X, Y: Single): TD2D1Point2F;
    procedure Oval(X, Y, RX, RY: Single; Color: COLORREF);
    procedure OutlinedOval(X, Y, RX, RY: Single; Color: COLORREF);
    procedure Triangle(X1, Y1, X2, Y2, X3, Y3: Single; Color: COLORREF);
    procedure Person(Seed: Cardinal);
    procedure Animal(Seed: Cardinal);
  end;

function LayoutAvatarGlyph(Canvas: TChatCanvas; const Format: IDWriteTextFormat;
  const Avatar: TChatAvatar; Size: Integer): TAvatarGlyph;
var
  Metrics: TDwriteTextMetrics;
begin
  Result := Default(TAvatarGlyph);
  if (Avatar.Kind <> akInitial) or (Format = nil) then Exit;
  Result.Layout := Canvas.TextLayout(Avatar.Initial, Format, Size);
  Metrics := LayoutMetrics(Result.Layout);
  Result.Offset := D2D1PointF((Size - Metrics.width) * 0.5 - Metrics.left,
    (Size - Metrics.height) * 0.5 - Metrics.top);
end;

function TAvatarPainter.Point(X, Y: Single): TD2D1Point2F;
begin
  Result := D2D1PointF(Left + X * Scale, Top + Y * Scale);
end;

procedure TAvatarPainter.Oval(X, Y, RX, RY: Single; Color: COLORREF);
begin
  Canvas.FillEllipse(D2D1Ellipse(Point(X, Y), RX * Scale, RY * Scale), Color);
end;

procedure TAvatarPainter.OutlinedOval(X, Y, RX, RY: Single; Color: COLORREF);
begin
  Oval(X, Y, RX + OUTLINE_SIZE, RY + OUTLINE_SIZE, FACE_OUTLINE);
  Oval(X, Y, RX, RY, Color);
end;

procedure TAvatarPainter.Triangle(X1, Y1, X2, Y2, X3, Y3: Single; Color: COLORREF);
begin
  Canvas.FillTriangle(Point(X1, Y1), Point(X2, Y2), Point(X3, Y3), Color);
end;

procedure TAvatarPainter.Person(Seed: Cardinal);
const
  SKIN_TONES: array[0..3] of COLORREF = ($00ADE1FF, $007FB8EC, $005C8DCC, $00436FA4);
  HAIR_TONES: array[0..3] of COLORREF = ($00382C22, $00404163, $002F3E7A, $00352E38);
  SHIRT_TONES: array[0..3] of COLORREF = ($00E5FFF2, $00F7D8F9, $00F3E9CF, $00ACF3FF);
var
  Skin, Hair, Shirt: COLORREF;
begin
  Skin := SKIN_TONES[(Seed shr 5) and 3];
  Hair := HAIR_TONES[(Seed shr 9) and 3];
  Shirt := SHIRT_TONES[(Seed shr 13) and 3];
  OutlinedOval(50, 79, 25, 13, Shirt);
  Oval(50, 72, 8, 7, Skin);
  OutlinedOval(50, 44, 28, 30, Hair);
  OutlinedOval(27, 51, 6, 7, Skin);
  OutlinedOval(73, 51, 6, 7, Skin);
  OutlinedOval(50, 50, 23, 25, Skin);
  case Seed mod 3 of
    0:
      begin
        Oval(40, 31, 17, 11, Hair);
        Oval(60, 29, 15, 10, Hair);
      end;
    1:
      begin
        Oval(39, 31, 16, 12, Hair);
        Oval(54, 27, 15, 10, Hair);
        Oval(66, 32, 11, 8, Hair);
      end;
    2:
      begin
        Oval(39, 25, 13, 11, Hair);
        Oval(52, 23, 13, 10, Hair);
        Oval(64, 30, 12, 10, Hair);
      end;
  end;
  Oval(41, 50, 3.3, 4, FACE_INK);
  Oval(59, 50, 3.3, 4, FACE_INK);
  Oval(50, 63, 6, 3, $003D365A);
  Oval(35, 58, 4, 2, $007D88DE);
  Oval(65, 58, 4, 2, $007D88DE);
end;

procedure TAvatarPainter.Animal(Seed: Cardinal);
const
  COATS: array[0..3] of COLORREF = ($0092CCFA, $00CBDFFF, $0090B4D7, $00F2F6FF);
  EAR = $00ADA4F6;
  MUZZLE = $00E2F3FF;
var
  Coat: COLORREF;
  Kind: Cardinal;
begin
  Coat := COATS[(Seed shr 5) and 3];
  Kind := Seed mod 3;
  case Kind of
    0: // 猫の三角耳
      begin
        Triangle(21, 16.5, 52, 36, 18, 54, FACE_OUTLINE);
        Triangle(79, 16.5, 48, 36, 82, 54, FACE_OUTLINE);
        Triangle(22, 19, 48, 36, 20, 52, Coat);
        Triangle(78, 19, 52, 36, 80, 52, Coat);
        Triangle(27, 29, 37, 37, 25, 43, EAR);
        Triangle(73, 29, 63, 37, 75, 43, EAR);
      end;
    1: // ウサギの長い耳
      begin
        OutlinedOval(38, 31, 9, 21, Coat);
        OutlinedOval(62, 31, 9, 21, Coat);
        Oval(38, 27, 4, 13, EAR);
        Oval(62, 27, 4, 13, EAR);
      end;
    2: // クマの丸い耳
      begin
        OutlinedOval(28, 34, 12, 12, Coat);
        OutlinedOval(72, 34, 12, 12, Coat);
        Oval(28, 34, 6, 6, EAR);
        Oval(72, 34, 6, 6, EAR);
      end;
  end;
  OutlinedOval(50, 55, 31, 25, Coat);
  Oval(50, 65, 18, 10, MUZZLE);
  Oval(38, 53, 4, 5, FACE_INK);
  Oval(62, 53, 4, 5, FACE_INK);
  Oval(37, 52, 1.3, 1.3, EYE_GLINT);
  Oval(61, 52, 1.3, 1.3, EYE_GLINT);
  Oval(50, 61, 4.5, 3.5, FACE_INK);
  Oval(50, 69, 4, 2, $00645385);
  Oval(29, 61, 4, 2.5, EAR);
  Oval(71, 61, 4, 2.5, EAR);
end;

procedure DrawChatAvatar(Canvas: TChatCanvas; X, Y, Size: Integer;
  const Avatar: TChatAvatar; const Glyph: TAvatarGlyph);
var
  Painter: TAvatarPainter;
begin
  if Size < 4 then Exit;
  Painter.Canvas := Canvas;
  Painter.Left := X;
  Painter.Top := Y;
  Painter.Scale := Size / 100;
  Painter.Oval(50, 50, 50, 50, Avatar.Color);
  if Size < 8 then Exit;
  if Avatar.Kind <> akInitial then
  begin
    // 円の中心を保ったまま顔のシルエットを拡大する。
    Painter.Left := X - Size * (FACE_SCALE - 1) * 0.5;
    Painter.Top := Y - Size * (FACE_SCALE - 1) * 0.5;
    Painter.Scale := Painter.Scale * FACE_SCALE;
  end;
  case Avatar.Kind of
    akInitial: Canvas.DrawLayout(X + Glyph.Offset.x, Y + Glyph.Offset.y, Glyph.Layout,
      Avatar.InitialInk);
    akPerson: Painter.Person(Avatar.Seed);
    akAnimal: Painter.Animal(Avatar.Seed);
  end;
end;

end.
