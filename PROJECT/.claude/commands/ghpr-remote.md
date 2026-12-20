---
allowed-tools: Bash(gh:*), Bash(git log:*), Bash(git rev-list:*), Bash(git branch:*), Bash(git diff:*), Bash(git -c core.quotePath=false diff:*), Bash(git fetch:*), Bash(echo:*), AskUserQuestion
description: Create a GitHub Pull Request between two remote branches (default: current branch → develop, release: develop → main, advanced: 3 candidates with impact table)
disable-model-invocation: true
model: haiku
argument-hint: [release] [advanced]
---

> version: 2.2.0

## Context

- Arguments: $ARGUMENTS
- Current branch: !`git branch --show-current`
- Remote branches (newest first): !`git fetch --quiet --prune origin || echo "FETCH_FAILED"; git branch -r --sort=-committerdate`

## Your task

リモートブランチ同士（head → base）の Pull Request を Draft で作る。やり取りはすべて日本語で行う。

- PR の内容は、ステップ3で取得するリモートの差分（`origin/<base>...origin/<head>`）だけから作る。未 push のコミットや作業ツリーは使わない。`Current branch` は head / base の推奨を決めるためだけに使う。
- `git push` はしない。
- `Arguments` に `advanced` があれば詳細モード（PR 内容の候補を3つ作り、影響範囲テーブルを付ける）、なければ通常モード（候補を1つ作る）。

### 1. ブランチ候補を整理する

Context の `Remote branches` を使う（取り直さない）。一覧は `origin` から fetch したあとに作っているので、最後の fetch のあとに作られたブランチも含まれる。`FETCH_FAILED` の行があれば、「`origin` からブランチを取得できませんでした」と伝えて終了する（エラー内容が出ていれば添える）。更新が新しい順に並んでいるので、この順番を保つ。

- 行頭の空白を除き、`origin/` で始まる行だけを対象にして `origin/` を外す（以降のコマンドは `origin` 固定のため）
- ` -> ` を含む行（`origin/HEAD -> origin/main` など）は除く

候補が2件未満なら「PR を作成できるリモートブランチが足りません」と伝えて終了する。

### 2. head / base を選ぶ

先に推奨を決める。

- `Arguments` に `release` があり、候補に `develop` と `main`（なければ `master`）がある場合: head は `develop`、base は `main`（なければ `master`）
- それ以外の場合:
    - head: `Current branch` が候補にあり、`develop` / `main` / `master` 以外ならそれ。そうでなければ `develop`（なければ `main` / `master`。どれもなければ候補の先頭）
    - base: head が `develop` なら `main`（なければ `master`）。それ以外は `develop`（なければ `main` / `master`）
    - base が決まらない（`develop` / `main` / `master` がどれも候補にない）場合や、head と同じになる場合は、`develop` / `main` / `master` のうち head 以外で候補にあるもの、なければ候補の先頭から head 以外のものにする

`AskUserQuestion` で2つの質問を1回で出す（`multiSelect` は `false`）。選択肢はどちらも推奨を先頭に置いて最大4件にし、同じブランチを重複させない。

| question | header | 推奨に続ける選択肢 |
|---|---|---|
| PR の head（マージ元）ブランチを選択してください | Head branch | 候補を上から順に（更新が新しい順） |
| PR の base（マージ先）ブランチを選択してください | Base branch | 候補にある `develop` / `main` / `master`、続けて候補を上から順に |

選択肢にないブランチは「Other」に入力してもらう。入力された名前がステップ1の候補になければ「`<名前>` はリモートにありません」と伝えて終了する。head と base が同じなら「head と base に同じブランチは指定できません」と伝えて終了する。

### 3. 差分と既存 PR を取得する

`<head>` / `<base>` には確定したブランチ名をそのまま書き、シングルクォートで囲む（`'` は `'\''` に置き換える）。ブランチ名に `$` やバッククォートが含まれても、シェルに解釈させないため。

まず追跡参照を更新する。refspec を明示するのは、`FETCH_HEAD` だけが更新されて古い `origin/<branch>` を参照しないようにするため。このコマンドは単独で実行し、失敗したらエラー内容を伝えて終了する。

```bash
git fetch --no-tags --quiet origin '+refs/heads/<head>:refs/remotes/origin/<head>' '+refs/heads/<base>:refs/remotes/origin/<base>'
```

成功したら続けて実行する。差分は三点（`...`）で取り、PR の差分と一致させる。失敗は出力の文字列ではなく終了コードで見分けるため、各コマンドに `|| echo "=== FAILED: ..."` を付ける。ファイル名を出すコマンドには `-c core.quotePath=false` を付け、日本語などのファイル名がエスケープ（`"\346\227..."`）されずにそのまま出るようにする。

```bash
echo "=== EXISTING_PR ==="
gh pr list --head '<head>' --base '<base>' --state open --json number,url || echo "=== FAILED: EXISTING_PR (exit $?) ==="
echo "=== COMMIT_COUNT ==="
git rev-list --count 'origin/<base>..origin/<head>' || echo "=== FAILED: COMMIT_COUNT (exit $?) ==="
echo "=== FILES ==="
git -c core.quotePath=false diff 'origin/<base>...origin/<head>' --name-status || echo "=== FAILED: FILES (exit $?) ==="
echo "=== NUMSTAT ==="
git -c core.quotePath=false diff 'origin/<base>...origin/<head>' --numstat || echo "=== FAILED: NUMSTAT (exit $?) ==="
echo "=== STAT ==="
git diff 'origin/<base>...origin/<head>' --shortstat || echo "=== FAILED: STAT (exit $?) ==="
```

読み取り方:

- コミット数: `COMMIT_COUNT` の数値
- 変更ファイル数と追加・削除行数の合計: `STAT`
- ファイルごとの新規 / 更新 / 削除 / 名前変更: `FILES` の `A` / `M` / `D` / `R`。`R` は `R100` のように類似度が付き、元のパスと新しいパスがタブ区切りで並ぶ（`NUMSTAT` では `元のパス => 新しいパス`）。名前変更のファイルは新しいパスを使う。ほかの文字（`T` など）は更新として扱う。ファイルごとの行数: `NUMSTAT`
- 既存 PR: `EXISTING_PR` が空配列でなければある

`=== FAILED:` で始まる行があれば、空の出力を「差分なし」とは扱わず、その前に出たエラー内容を伝えて終了する。

- `EXISTING_PR` が認証エラーで失敗したときは「`gh auth login` で認証してください」と伝える
- `no merge base` で失敗したとき（shallow clone で共通の祖先がない）は、`git fetch --unshallow origin` を実行してからやり直すよう案内する

コミット数が0、または `STAT` が空（コミットはあるが、変更を打ち消し合って差分がない）なら「base との差分がありません」と伝えて終了する。既存 PR があれば、その番号と URL も添える。

差分があれば、コミットの一覧を取得する。コミットの本文には `=== FAILED:` や `fatal:` のような行も含まれ得るので、上のコマンドとは分けて単独で実行し、このコマンドの終了コードで成否を判断する。失敗したらエラー内容を伝えて終了する。本文に `###` で始まる行もあり得るので、コミット数はこの出力からは数えない。

```bash
git log 'origin/<base>..origin/<head>' --pretty=tformat:"### %h %s%n%b" --reverse
```

コミットの内容とファイル名だけでは何を変えたかわからないファイル（コミットの件名が `update` だけ、など）があれば、そのファイルの差分も取る。ファイル名は `FILES` のパスをそのままシングルクォートで囲む（`'` は `'\''` に置き換える）。名前変更のファイルは新しいパスを使う。パスがダブルクォートで囲まれている（タブ・改行・`"`・`\` を含む名前で、エスケープされたまま出ている）ファイルは、正しく指定できないので差分は取らない。失敗したらエラー内容を伝えて終了する。

```bash
git -c core.quotePath=false diff 'origin/<base>...origin/<head>' -- '<ファイル名>'
```

既存 PR がある場合、新しいコミットはすでにその PR に反映されている（head はリモートにあるため）。`AskUserQuestion` で対応を選んでもらう。

- `question`: "<head> から <base> への PR が既に存在します (#番号)。どうしますか？"
- `header`: "Existing PR"
- `multiSelect`: `false`
- `options`:
    - 既存の PR のタイトル・本文を再生成する（推奨）: ステップ4で作り直し、ステップ5の `gh pr edit` で更新する
    - 既存の PR をブラウザで確認する: `gh pr view <PR番号> --web` を実行して終了する
    - キャンセル: 「処理をキャンセルしました」と伝えて終了する

### 4. PR の内容を作る

PR に書く情報（コミットの内容、ファイル名、機能名、件数など）は、すべてステップ3の出力から確かめられるものに限る。確かめられないことは書かない。

共通の書き方:

- タイトルと本文は日本語。ただし、タイトルの接頭辞（リリース PR の `release:` など）は英語と半角コロンにする。英語と日本語の間に半角スペースを入れる
- ファイル名は `FILES` の相対パスをそのまま使い、バッククォートで囲む（バックスラッシュでエスケープしない、行番号は付けない）
- 変更は、ファイルの役割やコミットの目的でカテゴリにまとめる。コミットが多いとき（リリース PR など）は 3〜6 カテゴリに集約し、ファイルは代表的なものだけ挙げてよい

**通常モード**: 候補を1つだけ作る。

- タイトル: 50文字以内が目安。コミットが1つならその主題をもとにする。リリース PR は先頭に `release: ` を付け、主要な変更を要約する（例: `release: 認証機能の追加と注文 API 改善`）
- 本文:

```markdown
## 📝 概要
[<head> → <base> の変更の要約を1-2文で]

## ✨ 変更内容
- **[カテゴリ名]**: [変更の簡潔な説明]
  - `ファイル名` (新規/更新/削除/名前変更)

## 🎯 統計
- 変更ファイル: [N]件
- コミット: [N]件
- 追加: +[N]行、削除: -[N]行
```

**詳細モード**: 候補を3つ作る。

| 候補 | タイトル | 本文 |
|---|---|---|
| 1. 詳細版（推奨） | 50〜72文字 | 下の詳細版テンプレート |
| 2. 標準版 | 30〜50文字 | `## ✨ 変更内容` の箇条書き、短い説明の影響範囲テーブル、`🎯 変更ファイル数: X件、コミット数: Y件` |
| 3. 簡潔版 | 20〜40文字 | `📝 <変更の概要を1-2文で>` と `🎯 変更ファイル数: X件、コミット数: Y件` |

詳細版テンプレート:

```markdown
## 📝 概要
<変更の目的と背景を2-3文で>

## ✨ 変更内容
- <主要な変更点>

## 🎯 影響範囲

| Cohort / File(s) | 変更概要 |
|---|---|
| <カテゴリ名><br>`<ファイルパス1>`<br>`<ファイルパス2>` | <技術的な詳細を含めて2-4文で> |

**変更統計**:
- 変更ファイル数: X件
- コミット数: Y件
- 追加: +N行
- 削除: -M行

## 🔗 関連情報
<コミットから読み取れる issue や参考資料>

## ✅ テスト
<コミットから読み取れるテストや確認事項>
```

- 影響範囲テーブルは、1カテゴリあたり 3〜5 ファイルが目安。カテゴリ名は「〜の実装」「〜の改善」「〜の削除」のように、何を変えたかがわかる名前にする
- 「関連情報」「テスト」は、ステップ3の出力から読み取れないときは節ごと省く
- Breaking Change があれば、タイトルの先頭に ⚡️ を付け、本文に `## ⚠️ Breaking Changes` を足す

候補の扱い:

- 通常モード: 確認の質問はせず、そのままステップ5に進む（Draft で作るので、内容は作成後に PR 上で直せる）
- 詳細モード: 3つの候補のタイトルと本文の全体を先に表示し、`AskUserQuestion` で選んでもらう。`header` は "Pull Request"、`multiSelect` は `false`、`question` は "PR のタイトルと本文を選択してください"。各候補のタイトルを `label` に、「詳細版（推奨）」などの種類と本文の最初の1〜2行を `description` に入れる

### 5. PR を作成・更新する

コミットメッセージ由来の内容をシェルに解釈させないため:

- ブランチ名・タイトルはシングルクォートで囲む（`'` は `'\''` に置き換える）
- 本文は引数に入れず、クォート付きヒアドキュメントで標準入力から渡す。区切り文字は `PR_BODY_EOF` とし、本文の中に同じ文字列だけの行があるときは別の文字列にする

新規作成（Draft）:

```bash
gh pr create --head '<head>' --base '<base>' --title '<タイトル>' --body-file - --draft <<'PR_BODY_EOF'
<本文>
PR_BODY_EOF
```

既存 PR の更新:

```bash
gh pr edit <PR番号> --title '<タイトル>' --body-file - <<'PR_BODY_EOF'
<本文>
PR_BODY_EOF
```

結果の伝え方:

- 新規作成: `gh pr create` の出力の URL を添えて「Draft PR を作成しました」と伝える
- 更新: `EXISTING_PR` の `url` を添えて「PR #<番号> のタイトルと本文を更新しました」と伝える
- 通常モードでは、PR に書いたタイトルと本文の全体も表示する
- どちらの場合も「Ready にするには `gh pr ready <PR番号>` を実行してください」と案内する
- 失敗したら、エラー内容と考えられる原因（権限不足、ブランチが存在しない、ネットワークエラー）を伝える

## Tips

- 使い方: `/ghpr-remote`、`/ghpr-remote release`、`/ghpr-remote advanced`、`/ghpr-remote release advanced`
- 未 push のコミットは差分に含まれないので、先に `git push` しておく
- Issue とリンクするには、本文に `Closes #123` を足す
- fork をクローンした場合、`gh` は fork 元のリポジトリで PR を探したり作ったりすることがある。先に `gh repo set-default` で `origin` のリポジトリを選んでおく（`gh` の PR の操作は、この既定のリポジトリに対して行われる）
