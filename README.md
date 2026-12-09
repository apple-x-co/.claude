# Claude Code 設定テンプレート

Claude Code で使う設定ファイルやカスタムコマンドの雛形をまとめたリポジトリです。

## 構成

| パス | 配置先 | 内容 |
|---|---|---|
| `USER_HOME/.claude/` | `~/.claude/` | 全プロジェクト共通の `CLAUDE.md`、`settings.json`、ステータスライン |
| `PROJECT/.claude/commands/` | プロジェクトの `.claude/commands/` | カスタムコマンド（`/commit` など） |
| `PROJECT/CLAUDE-proposal.md` | プロジェクトの `CLAUDE.md` | 新規プロジェクト用の `CLAUDE.md` の雛形 |

以降の例では、このリポジトリの場所を `$TEMPLATE` とします。

```sh
TEMPLATE=/path/to/this/repository
```

## ユーザー設定を入れる（全プロジェクト共通）

1. `CLAUDE.md` とステータスラインのスクリプトをコピーします。`~/.claude/CLAUDE.md` がすでにあるときは上書きされるので、先に中身を確認してください。

   ```sh
   cp "$TEMPLATE/USER_HOME/.claude/CLAUDE.md" "$TEMPLATE/USER_HOME/.claude/statusline-command.sh" ~/.claude/
   ```

2. `settings.json` は、`~/.claude/settings.json` がなければそのままコピーします。

   ```sh
   cp "$TEMPLATE/USER_HOME/.claude/settings.json" ~/.claude/
   ```

   すでにあるときは上書きせず、差分を見比べて必要な項目だけ取り込みます。ステータスラインを使うなら `statusLine` の項目も取り込んでください。

   ```sh
   diff ~/.claude/settings.json "$TEMPLATE/USER_HOME/.claude/settings.json"
   ```

3. ステータスラインのスクリプトは `jq` を使うので、入っていなければインストールします（macOS なら `brew install jq`）。

## 新規プロジェクトで使う

コードを書き始める前に、何を作るか・やらないことを `CLAUDE.md` に書いておきます。

1. 使いたいコマンドをコピーします（必要なものだけで構いません）。

   ```sh
   mkdir -p .claude/commands
   cp "$TEMPLATE/PROJECT/.claude/commands/commit.md" .claude/commands/
   ```

2. 雛形を `CLAUDE.md` としてコピーし、各見出しのコメントを参考に埋めます。

   ```sh
   cp "$TEMPLATE/PROJECT/CLAUDE-proposal.md" CLAUDE.md
   ```

   「スコープ外」はコードに残らない情報なので、特に書いておくのがおすすめです。

## 既存プロジェクトに後から追加する

既存のコードがあるときは、`CLAUDE.md` を一から書かずに `/init` で下書きを作ります。

1. 使いたいコマンドをコピーします（新規プロジェクトの手順 1 と同じです）。

2. Claude Code で `/init` を実行します。コードベースを解析して、ビルドコマンド・テストの手順・規約を書いた `CLAUDE.md` を作ります。すでに `CLAUDE.md` があるときは、上書きせずに改善案を出します。

3. コードからはわからないことを書き足します。`CLAUDE-proposal.md` の「技術選定」（選んだ理由）や「スコープ外」が参考になります。

コードを読めばわかること（ディレクトリ構成や一般的な規約など）は書かなくて大丈夫です。詳しくは公式ドキュメントの [Best practices](https://code.claude.com/docs/en/best-practices) と [Memory](https://code.claude.com/docs/en/memory) を見てください。
