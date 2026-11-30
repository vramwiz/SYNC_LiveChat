library SYNC_LiveChat;

// Copyright (c) 2026 VRAMの魔術師
// SPDX-License-Identifier: GPL-3.0-only

// 配信チャット演出の AviUtl2 DLL 境界。登録と終了の入口を公開する。
// Delphi 例外は C コールバックの外へ漏らさない。

{$ALIGN 8}

uses
  AviUtl2FilterTypes in 'Source\Lib\AviUtl2FilterTypes.pas',
  PluginFilterTable in 'Source\Lib\FilterTable\PluginFilterTable.pas',
  LiveChat_Model in 'Source\Common\LiveChat_Model.pas',
  LiveChat_Timeline in 'Source\Common\LiveChat_Timeline.pas',
  LiveChat_Canvas in 'Source\Common\LiveChat_Canvas.pas',
  LiveChat_AvatarArt in 'Source\Common\LiveChat_AvatarArt.pas',
  LiveChat_Renderer in 'Source\Common\LiveChat_Renderer.pas',
  FontPickerForm in 'Source\Lib\FontPicker\FontPickerForm.pas',
  LiveChat_Parameters in 'Source\Plugin\Filter\LiveChat_Parameters.pas',
  SYNC_LiveChat_MediaPlugin in 'Source\Plugin\Filter\SYNC_LiveChat_MediaPlugin.pas';

{$R *.res}

// ホストのバージョンを確認し、DLL 所有の登録テーブルを初期化する。
// 非対応バージョンと初期化失敗は 0 を返す。
function InitializePlugin(Version: Cardinal): Byte; cdecl;
begin
  Result := 0;
  try
    if Version < LIVECHAT_REQUIRED_VERSION then Exit;
    GetLiveChatMediaTable;
    Result := 1;
  except
    // 初期化失敗は戻り値でホストへ伝える。
  end;
end;

// 描画資源はホストのfunc_destroyでエフェクトごとに解放する。
procedure UninitializePlugin; cdecl;
begin
end;

// 公式 SDK 形式の最低対応バージョン番号を返す。
function RequiredVersion: Cardinal; cdecl;
begin
  Result := LIVECHAT_REQUIRED_VERSION;
end;

// DLL 所有の登録テーブルを返す。取得失敗時は nil を返す。
function GetFilterPluginTable: PFILTER_PLUGIN_TABLE; cdecl;
begin
  Result := nil;
  try
    Result := GetLiveChatMediaTable;
  except
    // 登録失敗時はテーブルを返さずホスト側へ判断を委ねる。
  end;
end;

exports
  RequiredVersion name 'RequiredVersion',
  InitializePlugin name 'InitializePlugin',
  UninitializePlugin name 'UninitializePlugin',
  GetFilterPluginTable name 'GetFilterPluginTable';

begin
end.
