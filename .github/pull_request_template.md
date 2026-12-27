<!-- plugins/<ID>.json だけを変えてください。./register.ps1 <リポジトリ> <版> で作れます -->

- プラグインの説明（初回）／変更点（更新）:
- 通信先と、送る内容（無ければ「なし」）:
- 書き込み・削除するファイル、起動するプログラム（無ければ「なし」）:

## 確認する人へ

- [ ] `plugins/<ID>.json` 以外を変えていない（特に `.github/` と `*.ps1`）
- [ ] 更新なら、`repository` が前と同じ
- [ ] 登録された `commit` のソースコードを読んだ（更新なら、前の `commit` との差分）
- [ ] 通信、ファイル操作、プログラムの起動が、説明のとおり
- [ ] NuGet パッケージ、同梱された DLL、`.csproj` / `.props` / `.targets` に不審なものが無い
- [ ] `lib/` の `GameCont.PluginApi` が、[ひな形](https://github.com/upnt/GameCont-plugin-template/tree/main/lib)のものと同じ（SHA-256 で比べる）
- [ ] Check が成功している
