unit SYNC_LiveChat_MediaPlugin;

// Copyright (c) 2026 VRAMの魔術師
// SPDX-License-Identifier: GPL-3.0-only
// 透明なメディアオブジェクトの初期画像を AviUtl2 の標準描画へ渡す。

interface

uses AviUtl2FilterTypes;

const
  LIVECHAT_REQUIRED_VERSION = 2011600;

// DLL 所有の登録テーブルを返す。呼出側では解放しない。
function GetLiveChatMediaTable: PFILTER_PLUGIN_TABLE;

implementation

uses System.Math, System.SyncObjs, System.SysUtils, Winapi.Windows,
  PluginFilterTable, LiveChat_Canvas, LiveChat_Model, LiveChat_Parameters, LiveChat_Renderer;

type
  TLiveChatSession = class
  private
    FLock: TCriticalSection;
    FRenderer: TChatRenderer;
  public
    constructor Create;
    destructor Destroy; override;
    // ホストの画像・設定のポインターはこの呼出しの間だけ使用する。
    function Render(Video: PFILTER_PROC_VIDEO): Byte;
  end;

var
  Registered: Boolean;

constructor TLiveChatSession.Create;
begin
  inherited;
  FLock := TCriticalSection.Create;
  FRenderer := TChatRenderer.Create;
end;

destructor TLiveChatSession.Destroy;
begin
  FRenderer.Free;
  FLock.Free;
  inherited;
end;

function ResolveDimension(Requested, ObjectSize, SceneSize, DesignSize, Maximum: Integer): Integer;
begin
  if Requested > 0 then Exit(EnsureRange(Requested, 1, Maximum));
  if ObjectSize > 0 then Exit(Min(ObjectSize, Maximum));
  if SceneSize > 0 then Exit(Min(SceneSize, DesignSize));
  Result := DesignSize;
end;

function TLiveChatSession.Render(Video: PFILTER_PROC_VIDEO): Byte;
var
  Width, Height, SceneWidth, SceneHeight: Integer;
  Settings: TChatSettings;
  Pixels: TChatPixels;
begin
  Settings := ReadChatSettings;
  SceneWidth := 0;
  SceneHeight := 0;
  if Video^.Scene <> nil then
  begin
    SceneWidth := Video^.Scene^.Width;
    SceneHeight := Video^.Scene^.Height;
  end;
  Width := ResolveDimension(Settings.Width, Video^.Object_^.Width, SceneWidth, 560, MAX_CHAT_WIDTH);
  Height := ResolveDimension(Settings.Height, Video^.Object_^.Height, SceneHeight, 640, MAX_CHAT_HEIGHT);
  FLock.Acquire;
  try
    Pixels := FRenderer.Render(Width, Height, Video^.Object_^.Time, Settings);
    Video^.SetImageData(@Pixels[0], Width, Height);
    Result := 1;
  finally
    FLock.Release;
  end;
end;

function ProcVideo(Video: PFILTER_PROC_VIDEO): Byte; cdecl;
begin
  Result := 0;
  if (Video = nil) or (Video^.Object_ = nil) or (Video^.UserData = nil) or
    not Assigned(Video^.SetImageData) then Exit;
  try
    Result := TLiveChatSession(Video^.UserData).Render(Video);
  except
    on E: Exception do OutputDebugStringW(PWideChar('SYNC_LiveChat render: ' + E.Message));
  end;
end;

function CreateSession(EffectID: Int64): Pointer; cdecl;
begin
  Result := nil;
  try
    Result := TLiveChatSession.Create;
  except
    // メモリ確保の失敗は nil で伝える。
  end;
end;

procedure DestroySession(EffectID: Int64; UserData: Pointer); cdecl;
begin
  try
    TLiveChatSession(UserData).Free;
  except
    // Delphi の例外をホストに伝播させない。
  end;
end;

function GetLiveChatMediaTable: PFILTER_PLUGIN_TABLE;
begin
  if not Registered then
  begin
    SetupPluginTable(FILTER_FLAG_VIDEO or FILTER_FLAG_INPUT or FILTER_FLAG_USERDATA,
      '配信チャット演出', 'SYNC', '配信チャット演出 / SYNC_LiveChat v1.0.0', ProcVideo, nil);
    RegisterLiveChatParameters;
    GetPluginTable^.Func_Create := CreateSession;
    GetPluginTable^.Func_Destroy := DestroySession;
    Registered := True;
  end;
  Result := GetPluginTable;
end;

end.
