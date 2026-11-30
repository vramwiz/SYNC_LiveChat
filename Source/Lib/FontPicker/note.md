# フォント選択 UI（FontPicker）

`FontPickerForm.pas` は、Windows のフォント一覧とサンプル文字を表示する Delphi VCL 用のモーダルフォームです。`SYNC_Headline` のフォント選択 UI を元にしていますが、ヘッドライン固有のユニットや AviUtl2 SDK には依存しません。

## 使い方

1. `FontPickerForm.pas` と `LICENSE` を利用するプロジェクト内にコピーします。共通ライブラリのフォルダを直接参照する必要はありません。
2. `.dpr` にユニットを相対パスで登録するか、コピー先を Delphi のユニット検索パスに追加します。呼び出し側の `uses` に `FontPickerForm` を追加します。
3. 設定ボタンのイベントなど、UI スレッドから `SelectFontFamily` を呼び出します。描画・音声処理のコールバックからは呼び出しません。

```pascal
uses FontPickerForm;

function EditFont(var FontName: string): Boolean;
begin
  Result := SelectFontFamily(FontName, 'フォント選択', 'Aa 123 あいう');
end;
```

- 第1引数には現在のフォント名を渡します。空、または一覧にない名前なら、一覧の先頭が初期選択になります。
- 第2引数はウィンドウのタイトル、第3引数はプレビュー文字列です。
- OK か一覧のダブルクリックで `True` を返し、第1引数を更新します。キャンセル時は `False` を返し、第1引数は変わりません。
- フォント名の保存、文字サイズ・色・書体スタイルの指定、実際の文字描画は呼び出し側の担当です。AviUtl2 プラグインでは確定時だけ対象オブジェクトの設定へ保存します。
- 一覧は VCL の `Screen.Fonts` に基づきます。フォントを追加で読み込んだり、AviUtl2 独自のフォントフォルダを走査したりはしません。

このユニットのライセンスは `GPL-3.0-only` です。同梱の `LICENSE` を参照してください。
