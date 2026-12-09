# SYNC_LiveChat 作業ノート

## プロジェクト構成

- 作業フォルダーは `D:\DelphiProg\MyApp\SYNC_LiveChat`。Delphi プロジェクトは `SYNC_LiveChat`、グループは「SYNC」、登録名は「配信チャット演出」。
- コピー元は `D:\DelphiProg\MyApp\SYNC_WeatherFX`。本番は `SYNC_LiveChat.dproj` / `SYNC_LiveChat.auf2` の1つ。メディアオブジェクトは `FLAG_INPUT` で登録し、透明 RGBA を標準描画に渡す。
- DLL エクスポート、SDK 型、項目登録、リソース、ライセンスとビルド設定を継承した。複数行入力に必要な `FILTER_ITEM_TEXT` と `AddText` を公式 SDK の 2026-11-14 版に照合して追加した。
- Setup には SYNC_LiveChat の配布 ZIP 作成バッチとカタログを置く。同梱物は Setup の README を参照する。

## ビルド

Delphi 37.0 のプロジェクトルートで、Win64 Debug と Release を順にビルドする。最後に Release を配置する。

```powershell
cmd /c 'call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat" && msbuild SYNC_LiveChat.dproj /t:Rebuild /p:Config=Debug /p:Platform=Win64'
cmd /c 'call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat" && msbuild SYNC_LiveChat.dproj /t:Rebuild /p:Config=Release /p:Platform=Win64'
```

- Debug / Release の出力先は `C:\ProgramData\aviutl2\Plugin\SYNC_LiveChat\`。DCU は `Win64\Debug\DCU` / `Win64\Release\DCU` に出力する。
- ビルド後イベントはコピー元の `copy ... && del ...` を使い、DLL を AUF2 へコピーした後で削除する。Release は RSM も削除する。ビルド後に警告0・エラー0、AUF2 の更新と残留ファイルを確認する。
- デバッガーホストは両構成とも参考元の `D:\aviutl2_v2.1.16\aviutl2.exe`。v1.0.1 のデバッグ時は、IDE のデバッガーホストに v2.1.21 以降を指定する。
- ユニット追加時は `.dpr` の `in` と `.dproj` の `DCCReference` を両方更新する。IDE で既に開いている場合はプロジェクトを開き直して参照を読み込む。

## 描画と設定

- `LiveChat_Model` は入力が変わったときに解析し、発言者名ごとにアイコンの種類と色を決める。投稿間隔は1/100秒単位で加算する。
- `LiveChat_Timeline` は同じ時刻の行をまとめ、完了時のスクロール量を事前に計算する。毎フレーム、オブジェクト内時間を使って投稿位置を二分探索する。
- `LiveChat_Renderer` は行の高さ、可視行の文字レイアウト、直近の RGBA をオブジェクトごとに再利用する。文字サイズ、書体、メモ、描画寸法が変われば高さを計り直す。
- `LiveChat_AvatarArt` は丸型の一文字・人物・動物のアイコンを描く。一文字のレイアウトは可視行ごとに再利用する。
- `LiveChat_Canvas` は DirectWrite で折り返し、Direct2D で描画する。最終出力はアルファ付き RGBA。 [DirectWrite の折り返し](https://learn.microsoft.com/en-us/windows/win32/api/dwrite/ne-dwrite-dwrite_word_wrapping) [Direct2D の DC 描画先](https://learn.microsoft.com/en-us/windows/win32/api/d2d1/nf-d2d1-id2d1factory-createdcrendertarget)
- `LiveChat_Parameters` は SDK の `FILTER_ITEM_FONT` を登録する。標準項目が未選択なら旧非表示項目「書体データ」を読み、それも空なら既定の書体を使う。専用ボタン・フォームは削除。描画は保存値を更新せず、従来どおり Windows の DirectWrite システムフォントを使用する。

## 検査とソース管理

`Tests/run_tests.ps1` は本番 AUF2 を読み込み、登録・透明度・投稿タイミング・シーク・アイコン・折り返し・投げ銭・同時投稿を検査する。標準と異なる出力を検査するときは `-PluginPath`、サンプル PNG の出力には `-PreviewPath` を指定する。IDE や AviUtl2 の画面確認は別途行う。

- 日本語を含む Delphi ソースと Windows PowerShell 用のスクリプトは UTF-8 BOM と CRLF を使用する。ユニット先頭に責務を記載し、公開処理の入出力や所有権を必要に応じて説明する。
- SDK ABI は公式定義と照合する。ホスト所有のポインターを処理後に保持せず、DLL 境界で Delphi 例外を捕捉する。
- コピー元の描画コード、検査データ、AUP2、IDE 個人設定と Git 履歴はコピー対象外。

## 初回検査（2026-11-30）

- Win64 Debug と Release の Rebuild はいずれも警告0・エラー0。両構成の AUF2 を読み込む検査に合格した。ログは `Win64/BuildLogs`、初期サンプルの描画画像は `Win64/Verification/Sample.png`。
- 1,201件の同時投稿を含む入力で、表示範囲の切り抜き、シーク時の画素一致、スクロール終了後の静止を確認した。フォントは登録と保存値の描画反映まで検査した。AviUtl2 上のダイアログ操作は未確認。
- Setup 全5ファイルと、共通のリソース・ライセンスの SHA-256 がコピー元と一致することを確認した。

## アイコン更新（2026-11-30）

- 原色を中心とする丸型の一文字・人物・動物アイコンに更新した。種類と配色は発言者名から決まる。一文字には発言者名の先頭を使う。
- Debug・Release とも Rebuild は警告0・エラー0。本番 AUF2 で赤の一文字、黄の猫、青の人物、通常コメントと投げ銭コメントの同一アイコンを確認した。

## コメントカードと顔の輪郭（2026-11-30）

- 通常コメントと投げ銭コメントのカード左端から縦線を削除した。人物・動物の顔は円の中心を基準に12%拡大し、シルエットに濃い縁を追加した。
- Debug・Release の Rebuild は警告0・エラー0。本番 AUF2 でカードの左端と右端の画素を照合し、縦線を削除したことを検査した。検査済みの Release を標準出力先へ配置し、SHA-256 の一致を確認した。

## 共通 FontPicker の取り込み（2026-11-30）

- AviUtl2PluginLib の FontPickerForm.pas、LICENSE、note.md を Source/Lib/FontPicker へコピーし、3ファイルとも SHA-256 の一致を確認した。
- 「フォント設定」を共通フォームへ接続した。書体データには従来どおりフォント名を保存する。
- Win64 Debug・Release は警告0・エラー0。本番 AUF2 を検査プロセスにロードし、保存済みのフォントが初期選択されること、キャンセルと同じ書体の確定では書き込まないこと、別の書体を確定すると対象オブジェクトへ保存されることを確認した。通常の描画検査も両構成で合格した。

## v1.0.0 の配布（2026-11-30）

- Setup のバッチを SYNC_LiveChat 用へ変更した。配布 ZIP には AUF2、README、描画例、GPL-3.0 と同梱コンポーネントのライセンスを含める。
- 公開用カタログは SYNC_LiveChat.catalog.json。v1.0.0 の本体の XXH3-128 は 9c63ce4f568e855d6fb4573bc75e2566。公開先は [GitHub Releases](https://github.com/vramwiz/SYNC_LiveChat/releases/tag/v1.0.0)。
