# ライセンスと共通基盤の由来

配信チャット演出（SYNC_LiveChat） Copyright (c) 2026 VRAMの魔術師

ソースコードは GNU General Public License v3.0（GPL-3.0-only）です。SDK 由来の定義には MIT ライセンスの表示も同梱します。[GPL-3.0 全文](LICENSE)

## AviUtl ExEdit2 Plugin SDK

- Copyright (c) 2025 Kenkun
- MIT ライセンス
- 対象は `Source/Lib/AviUtl2FilterTypes.pas` の SDK 型定義とコールバック ABI です。[MIT ライセンス全文](ThirdParty/LICENSE.AviUtl2-SDK.txt)

## 継承元

- **SYNC_WeatherFX** の Delphi プロジェクト、DLL の公開関数、SDK 定義、設定項目登録処理、配布フォルダーを引き継ぎました。
- **SYNC_AquaFX**、**SYNC_ParticleFX**、**SYNC_Mine**、**SYNC_PhotoShot**、**SYNC_Nicomea** はプロジェクト構成と共通基盤の継承元です。**Syncroh2 / SYNC_Lyrics** は設定項目登録処理の由来です。
- **SYNC_Headline** のメディアオブジェクト登録、複数行テキスト項目、フォント名の選択方法を参照しました。
- **AviUtl2PluginLib / FontPicker** の共通フォント選択フォームを使用します。Copyright (c) 2026 VRAMの魔術師、GPL-3.0-only。[FontPicker のライセンス全文](Source/Lib/FontPicker/LICENSE)
