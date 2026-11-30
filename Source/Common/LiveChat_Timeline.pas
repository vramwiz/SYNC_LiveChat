unit LiveChat_Timeline;

// Copyright (c) 2026 VRAMの魔術師
// SPDX-License-Identifier: GPL-3.0-only
// 投稿バッチとスクロール位置をオブジェクトの経過秒から評価する。

interface

uses LiveChat_Model;

type
  TChatRowBounds = record
    Top, Bottom: Int64; // コメント列全体における画像ピクセル座標
  end;

  TChatBatch = record
    Time: Double;
    Count: Integer;
    StartOffset: Double;
    TargetOffset: Int64;
  end;

  TChatPosition = record
    Count: Integer;
    Offset: Int64;
  end;

  TChatTimeline = class
  private
    FBatches: TArray<TChatBatch>;
    FSpeed: Double;
  public
    // 投稿時刻・行位置・速度の更新時に呼ぶ。配列の要素数は一致させる。
    procedure Rebuild(const Comments: TArray<TChatComment>;
      const Bounds: TArray<TChatRowBounds>; DefaultWait: Int64; Speed: Double);
    // 現在までに投稿済みの件数と、表示領域の下端に来るコメント列の座標を返す。
    function Evaluate(Seconds: Double): TChatPosition;
  end;

implementation

uses System.Math;

function OffsetAt(const Batch: TChatBatch; Seconds, Speed: Double): Double;
begin
  Result := Min(Batch.TargetOffset + 0.0,
    Batch.StartOffset + Max(0.0, Seconds - Batch.Time) * Speed);
end;

procedure TChatTimeline.Rebuild(const Comments: TArray<TChatComment>;
  const Bounds: TArray<TChatRowBounds>; DefaultWait: Int64; Speed: Double);
var
  I, Count: Integer;
  Wait, Time: Int64;
  BatchTime: Double;
begin
  FSpeed := Speed;
  SetLength(FBatches, Length(Comments));
  Count := 0;
  Time := 0;
  for I := 0 to High(Comments) do
  begin
    Wait := Comments[I].Wait;
    if Wait < 0 then Wait := DefaultWait;
    Inc(Time, Min(Wait, High(Int64) - Time));
    BatchTime := Time / 100;
    if (Count = 0) or (FBatches[Count - 1].Time < BatchTime) then
    begin
      FBatches[Count].Time := BatchTime;
      if Count > 0 then
        FBatches[Count].StartOffset := OffsetAt(FBatches[Count - 1], BatchTime, FSpeed);
      Inc(Count);
    end;
    FBatches[Count - 1].Count := I + 1;
    FBatches[Count - 1].TargetOffset := Bounds[I].Bottom;
    // 最初の同時投稿はすぐに下揃えで表示する。以後は列全体が一定速で上がる。
    if Count = 1 then FBatches[0].StartOffset := Bounds[I].Bottom;
  end;
  SetLength(FBatches, Count);
end;

function TChatTimeline.Evaluate(Seconds: Double): TChatPosition;
var
  L, H, Mid: Integer;
begin
  Result := Default(TChatPosition);
  if IsNan(Seconds) or (Seconds < 0) then Exit;
  L := 0;
  H := Length(FBatches);
  while L < H do
  begin
    Mid := L + (H - L) div 2;
    if FBatches[Mid].Time <= Seconds + 1E-9 then L := Mid + 1
    else H := Mid;
  end;
  if L = 0 then Exit;
  Result.Count := FBatches[L - 1].Count;
  Result.Offset := Trunc(OffsetAt(FBatches[L - 1], Seconds, FSpeed) + 1E-8);
end;

end.
