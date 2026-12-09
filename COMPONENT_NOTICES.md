# ライセンスと共通基盤の由来

配信チャット演出（SYNC_LiveChat） Copyright (c) 2026 VRAMの魔術師

ソースコードは GNU General Public License v3.0（GPL-3.0-only）です。[GPL-3.0 全文](LICENSE)

AviUtl2との接続には、VRAMの魔術師が作成したDelphi用SDKを使用しています。

## 継承元

- **SYNC_WeatherFX** の Delphi プロジェクト、DLL の公開関数、SDK 定義、設定項目登録処理、配布フォルダーを引き継ぎました。
- **SYNC_AquaFX**、**SYNC_ParticleFX**、**SYNC_Mine**、**SYNC_PhotoShot**、**SYNC_Nicomea** はプロジェクト構成と共通基盤の継承元です。**Syncroh2 / SYNC_Lyrics** は設定項目登録処理の由来です。
- **SYNC_Headline** のメディアオブジェクト登録、複数行テキスト項目、フォント名の選択方法を参照しました。
- **AviUtl2PluginLib / FontPicker** の共通フォント選択フォームは v1.0.0 で使用していました。v1.0.1 ではソースと本体から削除しました。Copyright (c) 2026 VRAMの魔術師、GPL-3.0-only。[FontPicker のライセンス全文](https://github.com/vramwiz/SYNC_LiveChat/blob/v1.0.0/Source/Lib/FontPicker/LICENSE)
