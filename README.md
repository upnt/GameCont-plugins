# GameCont-plugins

[GameCont](https://github.com/upnt/GameCont) の「プラグイン」に出る一覧です。プラグインのソースコードと zip は、それぞれのリポジトリにあります。

- 登録: `plugins/<ID>.json`
- アプリが読む一覧: <https://upnt.github.io/GameCont-plugins/plugins.json>

## プラグインを載せる・更新する

1. [GameCont-plugin-template](https://github.com/upnt/GameCont-plugin-template) から公開のリポジトリを作り、プラグインを書きます。
2. `src/plugin.json` の `version` と同じ番号のタグ（`v1.0.0`）を push します。GitHub Actions が zip を作り、証明書を付けて Release に載せます。
3. このリポジトリをフォークし、`./register.ps1 <所有者>/<リポジトリ> 1.0.0` を実行して PR を出します。

更新のたびに 2 と 3 を行います。公開した Release と zip は、消したり差し替えたりしないでください。インストールできなくなります。

## 検査

PR では、`build.ps1` が次のことを確かめます。

- zip の SHA-256 が登録と同じ
- 登録されたリポジトリ、コミット、タグから、`release-plugin.yml` の `v1` で作られた（[Artifact Attestations](https://docs.github.com/actions/security-for-github-actions/using-artifact-attestations)）
- `plugin.json` の内容が正しく、`author` がリポジトリの所有者と同じ

分かるのは、zip の出どころだけです。プログラムが安全かどうかは、PR の確認でソースコードを読んで判断します。

## 管理

- `main` に入ると `publish.yml` が一覧を作り、`github-pages` の承認のあとで公開します。
- 問題のあるプラグインは、`plugins/<ID>.json` を消すと一覧から外れます。すでにインストールした人からは消えません。
- `build-plugin.yml` と `release-plugin.yml` は、`v1` のタグで呼び出されます。変えたら `v1` を動かします。呼び出し方の互換が切れるときは `v2` を作り、`build.ps1` の `$signers` に足します。

最初に設定すること:

| 場所 | 設定 |
| --- | --- |
| Settings → Pages | Source を GitHub Actions にする |
| Settings → Environments → `github-pages` | Required reviewers に自分を入れる（1 人で運用するなら Prevent self-review はオフ） |
| Settings → Rules | `main` は PR と Check の成功を必須に、タグ `v*` は自分だけが作成・変更できるようにする |
| Settings → Actions | 外部の人の PR は、毎回承認してから動かす |

手元の zip で試すときは、次のように一覧を作り、GameCont の環境変数 `GAMECONT_PLUGIN_CATALOG` にその場所を入れます。

```powershell
./build.ps1 -LocalPackages <zip のあるフォルダー>
```

## ライセンス

[MIT License](LICENSE)。各プラグインのライセンスは、それぞれのリポジトリを参照してください。
