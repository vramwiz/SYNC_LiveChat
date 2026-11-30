# SYNC_LiveChat の作業規則

- 作業開始時に `note.md` を読み、公開機能と操作方法を `README.md` で確認する。
- 本番は `SYNC_LiveChat.dproj` / `SYNC_LiveChat.auf2` の1つ。検査用 EXE は本番 AUF2 を読み込む。
- Delphi 37.0 の `rsvars.bat` を呼び、MSBuild で Win64 Debug / Release をビルドする。警告0、エラー0、AUF2 の更新を確認する。
- ユニットを追加するときは `.dpr` の `in` と `.dproj` の `DCCReference` を両方更新する。ビルド設定やデバッガー設定の変更は必要なものに限る。
- IDE と AviUtl2 の起動・画面操作はユーザーの明示依頼がある場合に行う。MSBuild の結果と IDE やホスト上での結果は区別する。
- 日本語を含む `.pas` / `.dpr` / `.ps1` は UTF-8 BOM 付き、CRLF にする。ユニット先頭に責務を記載し、公開処理の入出力や所有権を必要に応じて説明する。
- SDK 型の順序・サイズ・配置を変更するときは公式定義と照合する。ホスト所有ポインターをコールバック外へ保持せず、DLL 境界から Delphi の例外を漏らさない。
- コピー元プロジェクト、ユーザーの AUP2、他のプラグインは変更しない。Setup の ZIP とカタログは SYNC_LiveChat の配布版に対応させる。GitHub への公開はユーザーの依頼がある場合に行う。
