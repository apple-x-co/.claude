---
description: CodeRabbit CLI を使用してAI駆動の包括的なコードレビューを実施。バグ、セキュリティ脆弱性、パフォーマンス問題を検出
allowed-tools: Bash(coderabbit:*)
argument-hint: [--committed|--uncommitted] [--include-untracked] [--base <branch>|--base-commit <commit>] [--dir <path>] [--deep] [--fresh] [-c <file>...]
---

> version: 1.3.4

# CodeRabbit CLI - AI Code Review

ローカルにインストールされた CodeRabbit CLI でコードレビューを実施し、結果を日本語で報告する。

## 実行するコマンド

```bash
# 引数が指定されている場合
coderabbit review --agent <引数から組み立てたオプション>

# 引数が指定されていない場合（デフォルト）
coderabbit review --agent --include-untracked
```

オプションの組み立て（引数がコマンドとして実行されないようにする）:
- `$ARGUMENTS` をそのままコマンドに埋め込まない。`argument-hint` にあるオプションだけを取り出して組み立てる
- オプションの値（ブランチ名・コミット・パス・ファイル）はシングルクォートで囲む（`'` は `'\''` に置換）
- それ以外の文字列（`;`、`&&`、`|`、`` ` ``、`$(` などを含むもの）が含まれる場合は実行せず、使えるオプションを示して指定し直してもらう

組み合わせられないオプション:
- `--committed` と `--uncommitted` / `--include-untracked`
- `--base` と `--base-commit`

レビューは 7〜30 分以上かかることがある。Bash ツールのタイムアウト（最大10分）で中断されないよう、`run_in_background: true` で実行し、完了通知を待ってから結果を読み取る。

## レビュー範囲

| オプション | レビュー範囲 |
|---|---|
| （指定なし） | コミット済み・ステージ済み・追跡ファイルの未ステージの変更（未追跡ファイルは含まない） |
| `--committed` | コミット済みの変更のみ |
| `--uncommitted` | 未コミットの変更（ステージ済み・追跡ファイルの未ステージの変更） |
| `--include-untracked` | 未追跡ファイルも含める（指定なし・`--uncommitted` と組み合わせ可能） |
| `--base <branch>` | 指定ブランチとの比較 |
| `--base-commit <commit>` | 現在のブランチ上の指定コミットとの比較 |
| `--dir <path>` | 指定ディレクトリ内の変更のみ |
| `--deep` | PR レビューと同じ詳細なレビューポリシーを使う |
| `--fresh` | 前回のローカルチェックポイントを使わずにレビューする |
| `-c <file>...` | 追加の指示ファイルを渡す（例: プロジェクトのルールを書いた `CLAUDE.md`） |

## レビュー結果の処理

1. CodeRabbit の出力（`--agent` の構造化された指摘）を読み取る
2. 重要度順（Critical → Major → Minor → Trivial → Info）に並べ、カテゴリ別に整理して報告する
3. 各問題について具体的な修正提案を示す
4. 修正はユーザーが頼んだときだけ行う

## 使用例

```bash
# 引数なし（デフォルトで --include-untracked を使用）
/code-review-coderabbit

# 未コミットの変更のみをレビュー（未追跡ファイルを含む）
/code-review-coderabbit --uncommitted --include-untracked

# コミット済みの変更のみをレビュー
/code-review-coderabbit --committed

# 特定のベースブランチと比較
/code-review-coderabbit --base develop

# 現在のブランチ上の特定のコミットと比較
/code-review-coderabbit --base-commit abc1234

# 詳細なレビューポリシーでレビュー
/code-review-coderabbit --deep

# プロジェクトのルールを渡してレビュー
/code-review-coderabbit -c CLAUDE.md
```

## Tips

- 直前のレビュー結果は `coderabbit review findings` で再表示できます（再レビューせずに指摘を確認したいとき）
- 指摘を直したあとは、最初と同じオプション（引数なしで実行した場合は既定の `--include-untracked`。ほかに `--deep`、`-c` など）に `--fresh` を付けて `/code-review-coderabbit` を実行すると、前回のチェックポイントを使わずにレビューし直し、Critical・Major が残っていないか確認できます。最初に `--committed` で見た場合は、修正をコミットしてから実行してください（コミットしていない修正は `--committed` の範囲に入らないため）

## CodeRabbit CLI のインストール

まだインストールしていない場合:

```bash
curl -fsSL https://cli.coderabbit.ai/install.sh | sh
coderabbit auth login
```

インストール後、シェルを再起動するか、以下を実行:
```bash
source ~/.$(basename $SHELL)rc
```

インストール済みの場合は `coderabbit update` で最新版に更新してください（上記のオプションは v0.9 系で確認）。
