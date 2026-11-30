unit LiveChat_Canvas;

// Copyright (c) 2026 VRAMの魔術師
// SPDX-License-Identifier: GPL-3.0-only
// DirectWrite の文字レイアウトと、透明な Direct2D 描画面を管理する。

interface

uses System.Types, Winapi.Windows, Winapi.D2D1, AviUtl2FilterTypes;

type
  TChatPixels = TArray<TPIXEL_RGBA>;

  TChatCanvas = class
  private
    FDWrite: IDWriteFactory;
    FFactory: ID2D1Factory;
    FTarget: ID2D1DCRenderTarget;
    FBrush: ID2D1SolidColorBrush;
    FDC: HDC;
    FBitmap: HBITMAP;
    FPreviousBitmap: HGDIOBJ;
    FBits: PByte;
    FWidth, FHeight: Integer;
    procedure ReleaseSurface;
    procedure EnsureSurface(Width, Height: Integer);
    procedure SetColor(Color: COLORREF; Alpha: Byte);
  public
    constructor Create;
    destructor Destroy; override;
    // 折り返しまたは一行省略表示の書式を作る。サイズの単位は画像ピクセル。
    function TextFormat(const Family: string; Size: Integer; Bold, Wrap: Boolean): IDWriteTextFormat;
    function TextLayout(const Text: string; const Format: IDWriteTextFormat;
      Width: Single): IDWriteTextLayout;
    // 描画中は指定矩形で切り抜く。BeginFrame と EndFrame は対にする。
    procedure BeginFrame(Width, Height: Integer; const Clip: TRect);
    procedure EndFrame;
    procedure Fill(const Rect: TD2D1RectF; Color: COLORREF; Alpha: Byte; Radius: Single = 0);
    procedure FillEllipse(const Shape: TD2D1Ellipse; Color: COLORREF);
    procedure FillTriangle(const A, B, C: TD2D1Point2F; Color: COLORREF);
    procedure DrawLayout(X, Y: Single; const Layout: IDWriteTextLayout; Color: COLORREF);
    // 下端が Bottom の範囲の BGRA を AviUtl2 のストレート RGBA へ変換する。
    procedure CopyPixels(var Pixels: TChatPixels; const Bounds: TRect);
  end;

function LayoutMetrics(const Layout: IDWriteTextLayout): TDwriteTextMetrics;

implementation

uses System.Math, System.SysUtils, System.Win.ComObj, Winapi.DXGIFormat, LiveChat_Model;

constructor TChatCanvas.Create;
begin
  inherited;
  OleCheck(DWriteCreateFactory(DWRITE_FACTORY_TYPE_SHARED, IDWriteFactory, IUnknown(FDWrite)));
  OleCheck(D2D1CreateFactory(D2D1_FACTORY_TYPE_MULTI_THREADED, ID2D1Factory, nil, FFactory));
end;

destructor TChatCanvas.Destroy;
begin
  ReleaseSurface;
  inherited;
end;

procedure TChatCanvas.ReleaseSurface;
begin
  FBrush := nil;
  FTarget := nil;
  if FPreviousBitmap <> 0 then SelectObject(FDC, FPreviousBitmap);
  if FBitmap <> 0 then DeleteObject(FBitmap);
  if FDC <> 0 then DeleteDC(FDC);
  FPreviousBitmap := 0;
  FBitmap := 0;
  FDC := 0;
  FBits := nil;
  FWidth := 0;
  FHeight := 0;
end;

procedure TChatCanvas.EnsureSurface(Width, Height: Integer);
var
  Info: TBitmapInfo;
  Props: TD2D1RenderTargetProperties;
  ScreenDC: HDC;
begin
  if (Width = FWidth) and (Height = FHeight) then Exit;
  ReleaseSurface;
  try
    ScreenDC := GetDC(0);
    if ScreenDC = 0 then RaiseLastOSError;
    try
      FDC := CreateCompatibleDC(ScreenDC);
    finally
      ReleaseDC(0, ScreenDC);
    end;
    if FDC = 0 then RaiseLastOSError;
    Info := Default(TBitmapInfo);
    Info.bmiHeader.biSize := SizeOf(Info.bmiHeader);
    Info.bmiHeader.biWidth := Width;
    Info.bmiHeader.biHeight := -Height;
    Info.bmiHeader.biPlanes := 1;
    Info.bmiHeader.biBitCount := 32;
    Info.bmiHeader.biCompression := BI_RGB;
    FBitmap := CreateDIBSection(FDC, Info, DIB_RGB_COLORS, Pointer(FBits), 0, 0);
    if FBitmap = 0 then RaiseLastOSError;
    FPreviousBitmap := SelectObject(FDC, FBitmap);
    if FPreviousBitmap = 0 then RaiseLastOSError;
    Props := Default(TD2D1RenderTargetProperties);
    Props.&type := D2D1_RENDER_TARGET_TYPE_SOFTWARE;
    Props.pixelFormat.format := DXGI_FORMAT_B8G8R8A8_UNORM;
    Props.pixelFormat.alphaMode := D2D1_ALPHA_MODE_PREMULTIPLIED;
    Props.dpiX := 96;
    Props.dpiY := 96;
    OleCheck(FFactory.CreateDCRenderTarget(Props, FTarget));
    OleCheck(FTarget.BindDC(FDC, Rect(0, 0, Width, Height)));
    FTarget.SetTextAntialiasMode(D2D1_TEXT_ANTIALIAS_MODE_GRAYSCALE);
    OleCheck(FTarget.CreateSolidColorBrush(D2D1ColorF(0, 0, 0, 1), nil, FBrush));
    FWidth := Width;
    FHeight := Height;
  except
    ReleaseSurface;
    raise;
  end;
end;

function TChatCanvas.TextFormat(const Family: string; Size: Integer;
  Bold, Wrap: Boolean): IDWriteTextFormat;
var
  Weight: DWRITE_FONT_WEIGHT;
  Sign: IDWriteInlineObject;
  Trim: TDwriteTrimming;
begin
  Weight := DWRITE_FONT_WEIGHT_NORMAL;
  if Bold then Weight := DWRITE_FONT_WEIGHT_SEMI_BOLD;
  if Failed(FDWrite.CreateTextFormat(PWideChar(Family), nil, Weight,
    DWRITE_FONT_STYLE_NORMAL, DWRITE_FONT_STRETCH_NORMAL, Size, 'ja-jp', Result)) then
    OleCheck(FDWrite.CreateTextFormat(DEFAULT_FONT, nil, Weight,
      DWRITE_FONT_STYLE_NORMAL, DWRITE_FONT_STRETCH_NORMAL, Size, 'ja-jp', Result));
  if Wrap then
    OleCheck(Result.SetWordWrapping(DWRITE_WORD_WRAPPING_WRAP))
  else
  begin
    OleCheck(Result.SetWordWrapping(DWRITE_WORD_WRAPPING_NO_WRAP));
    Trim := Default(TDwriteTrimming);
    Trim.granularity := DWRITE_TRIMMING_GRANULARITY_CHARACTER;
    OleCheck(FDWrite.CreateEllipsisTrimmingSign(Result, Sign));
    OleCheck(Result.SetTrimming(Trim, Sign));
  end;
end;

function TChatCanvas.TextLayout(const Text: string; const Format: IDWriteTextFormat;
  Width: Single): IDWriteTextLayout;
begin
  Result := nil;
  if Text <> '' then
    OleCheck(FDWrite.CreateTextLayout(PWideChar(Text), Length(Text), Format, Width,
      1E8, Result));
end;

function LayoutMetrics(const Layout: IDWriteTextLayout): TDwriteTextMetrics;
begin
  Result := Default(TDwriteTextMetrics);
  if Layout <> nil then OleCheck(Layout.GetMetrics(Result));
end;

procedure TChatCanvas.BeginFrame(Width, Height: Integer; const Clip: TRect);
begin
  EnsureSurface(Width, Height);
  FTarget.BeginDraw;
  FTarget.Clear(D2D1ColorF(0, 0, 0, 0));
  FTarget.PushAxisAlignedClip(D2D1RectF(Clip.Left, Clip.Top, Clip.Right, Clip.Bottom),
    D2D1_ANTIALIAS_MODE_ALIASED);
end;

procedure TChatCanvas.EndFrame;
var
  Status: HRESULT;
begin
  FTarget.PopAxisAlignedClip;
  Status := FTarget.EndDraw;
  if Failed(Status) then
  begin
    ReleaseSurface; // 次のフレームで作り直せるようにする。
    OleCheck(Status);
  end;
  GdiFlush;
end;

procedure TChatCanvas.SetColor(Color: COLORREF; Alpha: Byte);
begin
  FBrush.SetColor(D2D1ColorF(GetRValue(Color) / 255, GetGValue(Color) / 255,
    GetBValue(Color) / 255, Alpha / 255));
end;

procedure TChatCanvas.Fill(const Rect: TD2D1RectF; Color: COLORREF; Alpha: Byte;
  Radius: Single);
var
  Shape: TD2D1RoundedRect;
begin
  SetColor(Color, Alpha);
  if Radius <= 0 then
    FTarget.FillRectangle(Rect, FBrush)
  else
  begin
    Shape.rect := Rect;
    Shape.radiusX := Radius;
    Shape.radiusY := Radius;
    FTarget.FillRoundedRectangle(Shape, FBrush);
  end;
end;

procedure TChatCanvas.FillEllipse(const Shape: TD2D1Ellipse; Color: COLORREF);
begin
  SetColor(Color, 255);
  FTarget.FillEllipse(Shape, FBrush);
end;

procedure TChatCanvas.FillTriangle(const A, B, C: TD2D1Point2F; Color: COLORREF);
var
  Path: ID2D1PathGeometry;
  Sink: ID2D1GeometrySink;
begin
  OleCheck(FFactory.CreatePathGeometry(Path));
  OleCheck(Path.Open(Sink));
  Sink.BeginFigure(A, D2D1_FIGURE_BEGIN_FILLED);
  Sink.AddLine(B);
  Sink.AddLine(C);
  Sink.EndFigure(D2D1_FIGURE_END_CLOSED);
  OleCheck(Sink.Close);
  SetColor(Color, 255);
  FTarget.FillGeometry(Path, FBrush, nil);
end;

procedure TChatCanvas.DrawLayout(X, Y: Single; const Layout: IDWriteTextLayout;
  Color: COLORREF);
begin
  if Layout = nil then Exit;
  SetColor(Color, 255);
  FTarget.DrawTextLayout(D2D1PointF(X, Y), Layout, FBrush, D2D1_DRAW_TEXT_OPTIONS_CLIP);
end;

procedure TChatCanvas.CopyPixels(var Pixels: TChatPixels; const Bounds: TRect);
var
  X, Y, At, A: Integer;
  Source: PByte;
  Dest: PPIXEL_RGBA;
begin
  for Y := Bounds.Top to Bounds.Bottom - 1 do
  begin
    At := Y * FWidth + Bounds.Left;
    Source := FBits + At * 4;
    Dest := @Pixels[At];
    for X := Bounds.Left to Bounds.Right - 1 do
    begin
      A := PByte(Source + 3)^;
      if A <> 0 then
      begin
        Dest^.A := A;
        if A = 255 then
        begin
          Dest^.R := PByte(Source + 2)^;
          Dest^.G := PByte(Source + 1)^;
          Dest^.B := Source^;
        end
        else
        begin
          Dest^.R := Min(255, (PByte(Source + 2)^ * 255 + A div 2) div A);
          Dest^.G := Min(255, (PByte(Source + 1)^ * 255 + A div 2) div A);
          Dest^.B := Min(255, (Source^ * 255 + A div 2) div A);
        end;
      end;
      Inc(Source, 4);
      Inc(Dest);
    end;
  end;
end;

end.
