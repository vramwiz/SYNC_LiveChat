# SYNC_LiveChat の配布 ZIP

`make_release_zip.bat` はプラグイン本体、README、描画例、ライセンスを `SYNC_LiveChat.zip` にまとめ、`SYNC_LiveChat.catalog.json` に同梱した AUF2 の XXH3-128 を記録します。

本体の標準参照先は `C:\ProgramData\aviutl2\Plugin\SYNC_LiveChat\SYNC_LiveChat.auf2` です。ハッシュ計算用の `xxhsum.exe` は `Win64\Dependencies\xxHash-0.8.4\` に置くか、PATH に登録します。[xxHash 公式 Windows 版 v0.8.4](https://github.com/Cyan4973/xxHash/releases/download/v0.8.4/xxhsum_win64_v0_8_4.zip)

```bat
Setup\make_release_zip.bat
```

本体やハッシュ計算ツールの場所を指定する場合は、`-ReleaseDirectory` と `-XxhsumPath` を渡します。

```bat
Setup\make_release_zip.bat -ReleaseDirectory "D:\Release\SYNC_LiveChat" -XxhsumPath "D:\Tools\xxhsum.exe"
```

## 配布ファイル

```text
SYNC_LiveChat/
  SYNC_LiveChat.auf2
  README.md
  LICENSE
  THIRD_PARTY_NOTICES.md
  Sample/livechat.png
  ThirdParty/LICENSE.AviUtl2-SDK.txt
  ThirdParty/LICENSE.FontPicker.txt
```

GitHub Releases には `SYNC_LiveChat.zip` と `SYNC_LiveChat.catalog.json` を添付します。カタログの `release_date` には公開日を記録します。
