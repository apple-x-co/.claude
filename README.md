# Claude Code 設定テンプレート

[Claude Code](https://code.claude.com/docs) で使う設定ファイルとカスタムコマンドの雛形をまとめたリポジトリです。必要なものを自分の環境やプロジェクトにコピーして使います。

## 構成

| パス | コピー先 | 内容 |
|---|---|---|
| `USER_HOME/.claude/CLAUDE.md` | `~/.claude/CLAUDE.md` | 全プロジェクト共通の指示（口調、事実確認、実装方針など） |
| `USER_HOME/.claude/settings.json` | `~/.claude/settings.json` | ユーザー設定（モデル、権限、プラグイン、ステータスラインなど） |
| `USER_HOME/.claude/statusline-command.sh` | `~/.claude/statusline-command.sh` | ステータスラインを表示するスクリプト |
| `PROJECT/.claude/commands/` | プロジェクトの `.claude/commands/` | カスタムコマンド（下の「コマンド一覧」を参照） |

`.claude/commands/` と `memory/` は、このリポジトリを編集するときに使うものです。コピーする必要はありません。

以降の例では、このリポジトリの場所を `$TEMPLATE` とします。

```sh
TEMPLATE=/path/to/this/repository
```

## ユーザー設定を入れる（全プロジェクト共通）

1. `CLAUDE.md` とステータスラインのスクリプトをコピーします。`~/.claude/CLAUDE.md` や `~/.claude/statusline-command.sh` がすでにあるときは上書きされるので、先に中身を確認してください。

   ```sh
   mkdir -p ~/.claude
   cp "$TEMPLATE/USER_HOME/.claude/CLAUDE.md" "$TEMPLATE/USER_HOME/.claude/statusline-command.sh" ~/.claude/
   ```

   `CLAUDE.md` は日本語で書かれていて、「頼まれたときだけ編集する」「確認してから答える」などの方針が入っています。好みに合わせて書き換えてください。

2. `settings.json` は、`~/.claude/settings.json` がなければそのままコピーします。

   ```sh
   cp "$TEMPLATE/USER_HOME/.claude/settings.json" ~/.claude/
   ```

   すでにあるときは上書きせず、差分を見比べて必要な項目だけ取り込みます。ステータスラインを使うなら `statusLine` の項目も取り込んでください。

   ```sh
   diff ~/.claude/settings.json "$TEMPLATE/USER_HOME/.claude/settings.json"
   ```

   主な設定は次のとおりです。

   - `model`: `opus`、`language`: `Japanese`、`outputStyle`: `Concise`
   - `permissions.deny`: `sudo`、`rm -rf`、DB クライアント（`mysql` / `psql` など）の実行、`.env` の読み書き、SSH 鍵（`.ssh/` の中、`id_rsa` / `id_ed25519`、`*.key`）の読み取り、`.ssh/` と `secrets/` の中の書き込みを禁止
     - `Read` / `Edit` の deny が効くのは、Claude の組み込みファイルツールと、Bash で Claude Code が判別できるコマンド（`cat` など）やリダイレクトだけです。スクリプトが中でファイルを開く場合などは防げません。OS レベルで制限するにはサンドボックスを使います（[権限設定のドキュメント](https://code.claude.com/docs/en/permissions)）
   - `permissions.ask`: `rm`、`curl`、`git push` / `git reset` / `git rebase` などは毎回確認
   - `enabledPlugins`: 公式マーケットプレイス（`claude-plugins-official`）のセキュリティ系プラグインと、コミュニティマーケットプレイス（`claude-community`）の `eli5` など。どちらのマーケットプレイスも `extraKnownMarketplaces` に登録しています

3. ステータスラインのスクリプトは `jq` を使うので、入っていなければインストールします（macOS なら `brew install jq`）。表示は次のような形です。

   ```text
   📁 my-app | 🌿 main | 🤖 Opus | 📏 42% context | ⚡ 30% (↺2h15m) | 📅 12% (↺3d4h)
   ```

   左から、ディレクトリ名、Git ブランチ、モデル、コンテキストの使用率、5時間枠と7日枠の利用上限の使用率（↺ はリセットまでの時間）です。利用上限の項目は、その情報がないときは表示されません。

## コマンド一覧

`PROJECT/.claude/commands/` のコマンドです。プロジェクトの `.claude/commands/` に置くと、Claude Code で `/コマンド名` として使えます。必要なものだけコピーしてください。

| コマンド | 内容 | 引数 | 必要なもの |
|---|---|---|---|
| `/commit` | ステージ済みの変更から詳細なコミットメッセージを作り、そのままコミットする | `[advanced]`（候補を3つ出し、選んだものでコミットする） | - |
| `/ghpr-remote` | リモートブランチ間の Pull Request を作る。既定は現在のブランチ → `develop`（今のブランチが `develop` なら `develop` → `main`。`develop` がなければ `main` / `master` にする） | `[release]`（`develop` → `main`）`[advanced]`（候補3つと影響範囲の表） | `gh` |
| `/code-review-codex` | Codex CLI でレビューし、P0〜P3 の優先度付きで指摘を出す | `codex review` のオプション（`--base <branch>` など） | `codex` |
| `/code-review-coderabbit` | CodeRabbit CLI でレビューする | `coderabbit` のオプション（`--base <branch>` など） | `coderabbit` |
| `/code-review-bearsunday` | BEAR.Sunday / Ray.Di の観点で、コミット前の変更をレビューする | なし | - |
| `/gen-claude-md` | これから作るプロジェクトの `CLAUDE.md` を、質問に答えながら作る（コードがない段階の `/init`） | 作りたいもののひとこと説明 | - |
| `/feature` | 新機能・機能変更の計画のたたき台を作る（コードは書かない） | 実現したいことの説明 | - |
| `/implement-task` | 修正・変更依頼を、調査・確認・計画・実装・検証まで進める | 依頼内容 | - |
| `/mysql-index-check` | スキーマ定義（`.sql`）とクエリから、足りないインデックスを探す。MySQL 5.7 / 8.0 / 8.4 に対応 | なし（ディレクトリやバージョンは実行中に質問） | - |

補足:

- `/commit`、`/ghpr-remote`、`/implement-task`、`/gen-claude-md` は、Claude が自分の判断で呼び出さないように `disable-model-invocation: true` を付けています。`/コマンド名` と入力したときだけ動きます。
- `/commit` と `/ghpr-remote` は、速さとコストを考えて `model: haiku` で動きます。
- コードレビュー系のコマンドは指摘を出すだけで、修正は頼んだときだけ行います。
- `/code-review-bearsunday` は BEAR.Sunday のプロジェクト向けです。ファイル内のコメントの位置に、プロジェクト固有の観点を書き足せます。

## プロジェクトに入れる

### コマンドを使えるようにする

使いたいコマンドを、プロジェクトの `.claude/commands/` にコピーします（必要なものだけで構いません）。新規でも既存でも手順は同じです。

```sh
mkdir -p .claude/commands
cp "$TEMPLATE/PROJECT/.claude/commands/commit.md" .claude/commands/
```

### プロジェクトの `CLAUDE.md` を用意する

`CLAUDE.md` は、Claude Code がそのプロジェクトで作業するときに毎回読む説明書です。技術選定の理由や、やらないこと（スコープ外）など、コードを読んでもわからないことを書いておきます。

作り方は、コードがあるかどうかで変わります。

**これからコードを書き始めるとき**は、`/gen-claude-md` をプロジェクトにコピーして実行します（コピーは上の「コマンドを使えるようにする」と同じ手順です）。

```text
/gen-claude-md 社内勉強会の出欠を管理する Web アプリ。Laravel で作る予定
```

ひとことの説明から、「プロジェクト概要」「主要機能」「技術選定」「スコープ外」の下書きを作り、足りないところを質問してきます。答えていくと内容が埋まり、最後に確認してから `CLAUDE.md` に書き込みます。決まっていないことは「（未定）」のままで構いません。

コードが増えてきたら `/init` を実行すると、ビルドやテストのコマンドなどの改善案を出してもらえます。

**すでにコードがあるとき**は、一から書かずに `/init` で下書きを作ります。

1. Claude Code で `/init` を実行します。コードベースを解析して、ビルドコマンド・テストの手順・規約を書いた `CLAUDE.md` を作ります。すでに `CLAUDE.md` があるときは、上書きせずに改善案を出します。
2. コードからはわからないこと（技術を選んだ理由や、やらないこと）を書き足します。

どちらの場合も、コードを読めばわかること（ディレクトリ構成や一般的な規約など）は書かなくて大丈夫です。詳しくは公式ドキュメントの [Best practices](https://code.claude.com/docs/en/best-practices) と [Memory](https://code.claude.com/docs/en/memory) を見てください。
