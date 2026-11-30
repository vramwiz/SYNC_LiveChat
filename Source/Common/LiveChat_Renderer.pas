unit LiveChat_Renderer;

// Copyright (c) 2026 VRAMの魔術師
// SPDX-License-Identifier: GPL-3.0-only
// オブジェクトごとのコメント列、見えている文字レイアウト、RGBA 画像を保持する。

interface

uses System.Types, Winapi.Windows, Winapi.D2D1, LiveChat_Model,
  LiveChat_Timeline, LiveChat_Canvas, LiveChat_AvatarArt;

type
  TChatRenderer = class
  private type
    TRow = record
      NameWidth, NameHeight, AmountHeight, HeaderHeight, BadgeWidth: Integer;
    end;
    TTextLayouts = record
      Name, Body, Amount: IDWriteTextLayout;
      AvatarGlyph: TAvatarGlyph;
    end;
  private
    FCanvas: TChatCanvas;
    FTimeline: TChatTimeline;
    FOutput: TChatPixels;
    FText: string;
    FComments: TArray<TChatComment>;
    FRows: TArray<TRow>;
    FBounds: TArray<TChatRowBounds>;
    FLayouts: TArray<TTextLayouts>;
    FCachedFirst: Integer;
    FNameFormat, FBodyFormat, FAmountFormat, FAvatarFormat: IDWriteTextFormat;
    FGeometry: TChatGeometry;
    FColors: TChatColors;
    FWidth, FHeight: Integer;
    FClip: TRect;
    FAvatarSize, FInset, FIconLeft, FTextLeft, FTextWidth, FBadgeGap: Integer;
    FDefaultWait: Int64;
    FSpeed: Double;
    FFrameValid: Boolean;
    FLastFirst, FLastEnd: Integer;
    FLastOffset: Int64;
    procedure PrepareGeometry(Width, Height: Integer; const Geometry: TChatGeometry);
    procedure MeasureRows;
    procedure CacheVisibleLayouts(First, AfterLast: Integer);
    procedure DrawRow(Index, Y: Integer);
    procedure FindVisible(const Position: TChatPosition; out First, AfterLast: Integer);
  public
    constructor Create;
    destructor Destroy; override;
    // 秒はオブジェクト内の経過時間。画像は次の描画まで借用できる。
    function Render(Width, Height: Integer; Seconds: Double;
      const Settings: TChatSettings): TChatPixels;
  end;

implementation

uses System.Math, System.SysUtils;

const
  BODY_GAP = 3;
  NORMAL_CARD = $00302419;
  DONATION_CARD = $00412B26;

constructor TChatRenderer.Create;
begin
  inherited;
  FTimeline := TChatTimeline.Create;
end;

destructor TChatRenderer.Destroy;
begin
  FTimeline.Free;
  FCanvas.Free;
  inherited;
end;

procedure TChatRenderer.PrepareGeometry(Width, Height: Integer;
  const Geometry: TChatGeometry);
var
  Padding, CardWidth, Gap: Integer;
begin
  Padding := Min(Geometry.Padding, Min(Width, Height) div 4);
  FClip := Rect(Padding, Padding, Width - Padding, Height - Padding);
  CardWidth := FClip.Width;
  FInset := Min(10, CardWidth div 10);
  FAvatarSize := Min(Geometry.AvatarSize, CardWidth div 4);
  Gap := Min(Geometry.IconGap, CardWidth div 8);
  FIconLeft := FClip.Left + FInset;
  FTextLeft := FIconLeft + FAvatarSize + Gap;
  FTextWidth := FClip.Right - FInset - FTextLeft;
  FBadgeGap := Min(8, FTextWidth div 8);
end;

procedure TChatRenderer.MeasureRows;
var
  Index, Header, BodyHeight, Height, NameHeight, AmountHeight, BadgeWidth: Integer;
  Offset: Int64;
  Row: TRow;
  Metrics: TDwriteTextMetrics;
begin
  FLayouts := nil;
  SetLength(FRows, Length(FComments));
  SetLength(FBounds, Length(FComments));
  if Length(FComments) = 0 then Exit;
  if FCanvas = nil then FCanvas := TChatCanvas.Create;
  FNameFormat := FCanvas.TextFormat(FGeometry.FontFamily, FGeometry.NameSize, True, False);
  FBodyFormat := FCanvas.TextFormat(FGeometry.FontFamily, FGeometry.BodySize, False, True);
  FAmountFormat := FCanvas.TextFormat(FGeometry.FontFamily, FGeometry.NameSize, True, False);
  FAvatarFormat := nil;
  if FAvatarSize >= 8 then
    FAvatarFormat := FCanvas.TextFormat(DEFAULT_FONT, Round(FAvatarSize * 0.55), True, False);
  Offset := 0;
  for Index := 0 to High(FComments) do
  begin
    BadgeWidth := 0;
    AmountHeight := 0;
    if (FComments[Index].Donation <> '') and (FTextWidth >= 4) then
    begin
      Metrics := LayoutMetrics(FCanvas.TextLayout(FComments[Index].Donation, FAmountFormat,
        FTextWidth));
      BadgeWidth := Min(FTextWidth div 2, Ceil(Metrics.width) + 14);
      AmountHeight := Ceil(Metrics.height);
    end;
    Row := Default(TRow);
    Row.NameWidth := FTextWidth;
    if BadgeWidth > 0 then Dec(Row.NameWidth, BadgeWidth + FBadgeGap);
    Metrics := LayoutMetrics(FCanvas.TextLayout(FComments[Index].Name, FNameFormat, Row.NameWidth));
    NameHeight := Ceil(Metrics.height);
    Header := NameHeight;
    if BadgeWidth > 0 then Header := Max(Header, AmountHeight + 4);
    Row.NameHeight := NameHeight;
    Row.BadgeWidth := BadgeWidth;
    Row.AmountHeight := AmountHeight;
    Row.HeaderHeight := Header;
    Metrics := LayoutMetrics(FCanvas.TextLayout(FComments[Index].Body, FBodyFormat, FTextWidth));
    BodyHeight := Ceil(Metrics.height);
    Height := Header;
    if BodyHeight > 0 then Inc(Height, BODY_GAP + BodyHeight);
    Height := Max(FAvatarSize, Height) + FInset * 2;
    FRows[Index] := Row;
    FBounds[Index].Top := Offset;
    FBounds[Index].Bottom := Offset + Height;
    Offset := FBounds[Index].Bottom + FGeometry.RowGap;
  end;
end;

procedure TChatRenderer.CacheVisibleLayouts(First, AfterLast: Integer);
var
  Index, Previous, AmountInset: Integer;
  Layouts: TArray<TTextLayouts>;
begin
  if (FCachedFirst = First) and (Length(FLayouts) = AfterLast - First) then Exit;
  SetLength(Layouts, AfterLast - First);
  for Index := First to AfterLast - 1 do
  begin
    Previous := Index - FCachedFirst;
    if (Previous >= 0) and (Previous <= High(FLayouts)) then
      Layouts[Index - First] := FLayouts[Previous]
    else
    begin
      Layouts[Index - First].Name := FCanvas.TextLayout(FComments[Index].Name,
        FNameFormat, FRows[Index].NameWidth);
      Layouts[Index - First].Body := FCanvas.TextLayout(FComments[Index].Body,
        FBodyFormat, FTextWidth);
      Layouts[Index - First].AvatarGlyph := LayoutAvatarGlyph(FCanvas, FAvatarFormat,
        FComments[Index].Avatar, FAvatarSize);
      if FRows[Index].BadgeWidth > 0 then
      begin
        AmountInset := Min(7, (FRows[Index].BadgeWidth - 1) div 2);
        Layouts[Index - First].Amount := FCanvas.TextLayout(FComments[Index].Donation,
          FAmountFormat, FRows[Index].BadgeWidth - 2 * AmountInset);
      end;
    end;
  end;
  FLayouts := Layouts;
  FCachedFirst := First;
end;

procedure TChatRenderer.DrawRow(Index, Y: Integer);
var
  Row: TRow;
  Layouts: TTextLayouts;
  CardColor: COLORREF;
  Height, HeaderTop, BadgeLeft, BadgeTop, AmountInset: Integer;
  Radius: Single;
begin
  Row := FRows[Index];
  Layouts := FLayouts[Index - FCachedFirst];
  Height := Integer(FBounds[Index].Bottom - FBounds[Index].Top);
  CardColor := NORMAL_CARD;
  if FComments[Index].Donation <> '' then CardColor := DONATION_CARD;
  Radius := Min(8, FClip.Width div 4);
  FCanvas.Fill(D2D1RectF(FClip.Left, Y, FClip.Right, Y + Height), CardColor, 234, Radius);
  HeaderTop := Y + FInset;
  DrawChatAvatar(FCanvas, FIconLeft, HeaderTop, FAvatarSize, FComments[Index].Avatar,
    Layouts.AvatarGlyph);
  FCanvas.DrawLayout(FTextLeft, HeaderTop + (Row.HeaderHeight - Row.NameHeight) div 2,
    Layouts.Name, FColors.NameColor);
  if Row.BadgeWidth > 0 then
  begin
    BadgeLeft := FTextLeft + Row.NameWidth + FBadgeGap;
    BadgeTop := HeaderTop + (Row.HeaderHeight - Row.AmountHeight - 4) div 2;
    AmountInset := Min(7, (Row.BadgeWidth - 1) div 2);
    FCanvas.Fill(D2D1RectF(BadgeLeft, BadgeTop, BadgeLeft + Row.BadgeWidth,
      BadgeTop + Row.AmountHeight + 4), FColors.DonationAccent, 216, 4);
    FCanvas.DrawLayout(BadgeLeft + AmountInset, BadgeTop + 2, Layouts.Amount,
      FColors.DonationText);
  end;
  FCanvas.DrawLayout(FTextLeft, HeaderTop + Row.HeaderHeight + BODY_GAP,
    Layouts.Body, FColors.BodyColor);
end;

procedure TChatRenderer.FindVisible(const Position: TChatPosition; out First, AfterLast: Integer);
var
  L, H, Mid: Integer;
  Top: Int64;
begin
  Top := Position.Offset - FClip.Height;
  L := 0;
  H := Position.Count;
  while L < H do
  begin
    Mid := L + (H - L) div 2;
    if FBounds[Mid].Bottom <= Top then L := Mid + 1 else H := Mid;
  end;
  First := L;
  while (L < Position.Count) and (FBounds[L].Top < Position.Offset) do Inc(L);
  AfterLast := L;
end;

function TChatRenderer.Render(Width, Height: Integer; Seconds: Double;
  const Settings: TChatSettings): TChatPixels;
var
  Changed: Boolean;
  Position: TChatPosition;
  First, AfterLast, I: Integer;
  BaseY: Int64;
  Drawn: TRect;
begin
  Changed := (FWidth <> Width) or (FHeight <> Height) or
    not FGeometry.SameAs(Settings.Geometry);
  if FText <> Settings.Text then
  begin
    FComments := ParseChat(Settings.Text);
    FText := Settings.Text;
    Changed := True;
  end;
  if Changed then
  begin
    FFrameValid := False;
    FWidth := -1;
    PrepareGeometry(Width, Height, Settings.Geometry);
    FGeometry := Settings.Geometry;
    // 寸法は計算完了後に記録する。途中失敗時は次の呼出しで通し直す。
    MeasureRows;
  end;
  if Changed or (FDefaultWait <> Settings.DefaultWait) or (FSpeed <> Settings.ScrollSpeed) then
  begin
    FFrameValid := False;
    FTimeline.Rebuild(FComments, FBounds, Settings.DefaultWait, Settings.ScrollSpeed);
    FDefaultWait := Settings.DefaultWait;
    FSpeed := Settings.ScrollSpeed;
  end;
  FWidth := Width;
  FHeight := Height;
  Position := FTimeline.Evaluate(Seconds);
  FindVisible(Position, First, AfterLast);
  if First = AfterLast then Position.Offset := 0;
  if FFrameValid and (FLastFirst = First) and (FLastEnd = AfterLast) and
    (FLastOffset = Position.Offset) and CompareMem(@FColors, @Settings.Colors, SizeOf(FColors)) then
    Exit(FOutput);
  FFrameValid := False;
  FColors := Settings.Colors;
  SetLength(FOutput, Width * Height);
  FillChar(FOutput[0], Length(FOutput) * SizeOf(FOutput[0]), 0);
  CacheVisibleLayouts(First, AfterLast);
  if First < AfterLast then
  begin
    BaseY := FClip.Bottom - Position.Offset;
    FCanvas.BeginFrame(Width, Height, FClip);
    try
      for I := First to AfterLast - 1 do DrawRow(I, Integer(BaseY + FBounds[I].Top));
    finally
      FCanvas.EndFrame;
    end;
    Drawn := FClip;
    Drawn.Top := Integer(Max(Int64(FClip.Top), BaseY + FBounds[First].Top));
    Drawn.Bottom := Integer(Min(Int64(FClip.Bottom), BaseY + FBounds[AfterLast - 1].Bottom));
    FCanvas.CopyPixels(FOutput, Drawn);
  end;
  FLastFirst := First;
  FLastEnd := AfterLast;
  FLastOffset := Position.Offset;
  FFrameValid := True;
  Result := FOutput;
end;

end.
