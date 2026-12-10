---
allowed-tools: Bash(git status:*), Bash(git commit:*), Bash(git log:*), Bash(git branch:*), Bash(git diff:*), AskUserQuestion
description: Create a git commit
disable-model-invocation: true
model: haiku
---

> version: 1.3.0

## Context

- Current branch: !`git branch --show-current`
- Git status: !`git status --short`
- Staged changes: !`git diff --cached --patch-with-stat -U1`
- Recent commits: !`git log --oneline -10`

## Your task

ステージ済みの変更からコミットメッセージの候補を3つ作り、ユーザーに選んでもらってコミットする。やり取りはすべて日本語で行う。

### 1. 変更を把握する

- `Staged changes` が空なら「ステージされたファイルがありません。`git add` でファイルをステージしてからコミットしてください。」と伝えて終了する。
- 分析するのは `Staged changes` だけ。未ステージの変更や未追跡ファイルは対象外で、`git add` もしない。
- 変更の種類、影響するファイルとその役割、変更の目的をつかむ。

### 2. 候補を3つ作る

| 順番 | 種類 | 形式 | 例 |
|---|---|---|---|
| 1（推奨） | 詳細版 | `<type>: <主要な変更> <詳細や補足> <branch>` | `feat: ユーザー認証機能を追加し JWT トークンベースの認証を実装 issues/#123` |
| 2 | 標準版 | `<type>: <変更の要約> <branch>` | `feat: ユーザー認証機能を追加 issues/#123` |
| 3 | 簡潔版 | `<type>: <変更内容> <branch>` | `feat: 認証機能追加 issues/#123` |

3つ共通の書式:
- Conventional Commits の type（`feat`/`fix`/`docs`/`refactor`/`chore`/`test`/`style`/`perf` など）は英語、本文は日本語
- 行末に `Current branch` の値をそのまま付ける
- ファイル名やコマンドはバッククォートで囲む
- 英語と日本語の間に半角スペースを入れる
- 1行だけ。本文や `Co-Authored-By` などのフッターは付けない
- 長さはブランチ名込みで 72 文字以内が目安

### 3. ユーザーに選んでもらう

`AskUserQuestion` で、`question` は「コミットメッセージを選択してください」、`header` は「Commit msg」、`multiSelect` は `false` にする。各候補の全文を `label` に、「詳細版」などの特徴を `description` に入れる。

### 4. コミットする

選ばれたメッセージをシングルクォートで囲み、`git commit -m '<メッセージ>'` を実行する（ダブルクォートだとバッククォートがコマンド置換になるため）。メッセージに `'` が含まれるときは `'\''` に置き換える。

結果は `git commit` の出力（ブランチ名、短縮 SHA、変更ファイル数）をもとに日本語で報告し、確認用のコマンドは実行しない。失敗したときはエラー内容をそのまま伝える。
