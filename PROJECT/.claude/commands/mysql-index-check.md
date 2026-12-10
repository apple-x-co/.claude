---
allowed-tools: AskUserQuestion, Bash(find:*), Bash(cat:*), Bash(ls:*), Bash(grep:*)
description: MySQLのスキーマ定義とSQLクエリを分析し、本当に不足しているインデックスを検出する
---

> version: 1.2.3

## Your task

MySQL のスキーマ定義ファイルと SQL クエリファイルのアクセスパターンを照合し、本当に不足しているインデックスだけを特定する。やり取りはすべて日本語で行う。

### 1. 前提を確認する

先に `find . -name '*.sql' -not -path '*/vendor/*' -not -path '*/node_modules/*'` で `.sql` ファイルのあるディレクトリを探す。

見つかったら、続けて `AskUserQuestion` で次の4つを1回で聞く（`multiSelect` は `false`、選択肢は各質問で最大4件）。選択肢にないもの（`../sql` のようにカレントディレクトリの外にあるディレクトリなど）は「Other」に入力してもらう。

1件も見つからなかったときは終了せず、スキーマ定義と SQL クエリのディレクトリをチャットで聞く（`../sql` のようにカレントディレクトリの外のパスでもよい）。ディレクトリの質問は、候補がないと `AskUserQuestion` に必要な2つ以上の選択肢を作れないため。答えをもらったら、残りの2つ（MySQL ver、Small table）を `AskUserQuestion` で聞く。

| question | header | 選択肢 |
|---|---|---|
| スキーマ定義（CREATE TABLE）のディレクトリはどれですか？ | Schema dir | 見つかったディレクトリ最大3件（`CREATE TABLE` を含むものを優先）、プロジェクト全体（`.`） |
| SQL クエリのディレクトリはどれですか？ | Query dir | 見つかったディレクトリ最大3件（`SELECT` を含むものを優先）、プロジェクト全体（`.`） |
| MySQL のバージョンはどれですか？ | MySQL ver | MySQL 8.0 / Aurora MySQL 3.x、MySQL 8.4、MySQL 5.7 / Aurora MySQL 2.x |
| 件数の少ないマスターテーブル（数十件以下）はありますか？ | Small table | なし、わからない（ある場合は Other にテーブル名を入力） |

バージョンによる違い（MySQL 5.7 / 8.0 / 8.4 リファレンスによる）:

- 1カラムの `ORDER BY col DESC` は、通常のインデックスを逆向きに読んで処理できる。降順インデックスは要らない
- `ORDER BY a ASC, b DESC` のように昇順と降順が混ざる場合、MySQL 8.0 以降 / Aurora MySQL 3.x なら `(a ASC, b DESC)` のインデックスで処理できる。8.0 より前はインデックス定義の `DESC` が無視されるため、この形には対応できないことを結果に注記する
- 関数インデックス（式のインデックス）は MySQL 8.0.13 以降で使える

### 2. スキーマを解析する（既存インデックスの抽出）

テーブルごとに、次のすべてから既存インデックスを抽出する。

| 種別 | 定義の例 | 有効な範囲 |
|---|---|---|
| PRIMARY KEY | `PRIMARY KEY (col1, col2)` | 左端からのプレフィックス |
| CREATE TABLE 内のインデックス | `KEY idx (col1, col2)`、`INDEX idx (...)`、`UNIQUE KEY uk (...)` | 左端からのプレフィックス |
| 別の文で追加したインデックス | `CREATE [UNIQUE] INDEX idx ON tbl (...)`、`ALTER TABLE tbl ADD INDEX / ADD UNIQUE ...` | 左端からのプレフィックス |
| FK の自動インデックス | `CONSTRAINT fk FOREIGN KEY (col) REFERENCES ...` | FK のカラム（そのカラムで始まるインデックスがなければ InnoDB が自動で作る） |

FK の自動インデックスで足りるパターン（そのカラムだけの検索や JOIN）は「不足」として報告しない（最も多い誤報告のパターン）。ただし `WHERE fk_col = ? ORDER BY col` のように複合インデックスが要るパターンは、FK のインデックスだけでは足りないので、ステップ4の複合インデックスの候補として扱う。

複合インデックス `(col1, col2, col3)` は、`col1`、`(col1, col2)`、`(col1, col2, col3)` での検索に効く。`col2` 単独には効かない。

### 3. クエリのアクセスパターンを解析する

各クエリでテーブルを特定し、次を抽出する。カラム単位だけでなく、同じクエリの中での組み合わせ（WHERE の等価条件と ORDER BY / GROUP BY など）も記録する。

対象:

- `WHERE` のカラム（等価条件か範囲条件かも記録する。`UPDATE` / `DELETE` の `WHERE` も含む）
- `JOIN ... ON` のカラム
- `WHERE` の等価条件と同じクエリで使われる `ORDER BY` / `GROUP BY` のカラム（複合インデックスにすると、ソートやグループ化を省ける）
- `WHERE` のない `ORDER BY` のうち、`LIMIT` が付いているもの（先頭の数行だけ読めば済むので、インデックスが使われやすい）

対象外:

- `WHERE` も `LIMIT` もない `ORDER BY`（全件を読むなら、テーブルを読んでソートするほうが安いことが多く、インデックスはおそらく使われない）
- `WHERE` と組み合わせず `GROUP BY` だけに使われるカラム（インデックスで GROUP BY を処理できる場合もあるが、効果は集計の仕方で大きく変わるため、単独の候補にはしない）
- `SELECT` 句、`INSERT` の値、`UPDATE` の `SET` だけに出るカラム
- ステップ1で件数が少ないと答えたテーブル（全件を読むほうが速い）
- 先頭がワイルドカードの `LIKE`（`LIKE '%abc'` など）。インデックスは使われない

### 4. 突き合わせる

ステップ3のパターンごとに、ステップ2の既存インデックス（左端からのプレフィックスを含む）で足りるかを確かめ、足りないものを「不足候補」にする。

- 単独カラムの候補: `WHERE` / `JOIN ON` のカラム
- 複合インデックスの候補: 同じクエリで `WHERE` の等価条件と `ORDER BY` / `GROUP BY` が使われている場合、等価条件のカラムを先に、`ORDER BY` / `GROUP BY` のカラムを後ろに並べる。`ORDER BY` / `GROUP BY` のカラムのうち、等価条件のカラムとして先に並べたものは重ねない（例: `WHERE tenant_id = ? ORDER BY tenant_id, created_at` → `(tenant_id, created_at)`）
- `ORDER BY ... LIMIT` の候補: `WHERE` のない `ORDER BY` に `LIMIT` が付いている場合、`ORDER BY` のカラム（優先度は低い）
- 既存インデックスの左端プレフィックスでカバーされていれば「不足なし」とする。ただし次の場合はカバーされていない
    - 条件のカラムに関数をかけている（`DATE(created_at) = ...` など）。普通のインデックス `(created_at)` は使われず、同じ式の関数インデックスか生成カラムのインデックスが要る（下の注記を参照）
    - `ORDER BY` に ASC と DESC が混ざっている（`ORDER BY a ASC, b DESC` など）。インデックスの各カラムの向きが `ORDER BY` と同じか、すべて逆でないとソートに使えない。8.0 以降は DESC 付きのインデックス（`(a ASC, b DESC)`）で対応できる。5.7 は DESC を無視するので、混在した並び順にはインデックスを使えない
        - 等価条件で定数に固定されたカラムは、向きの判定から外す（`WHERE tenant_id = ? ORDER BY tenant_id ASC, created_at DESC` は `ORDER BY created_at DESC` と同じ扱いで、`(tenant_id, created_at)` で足りる）。リファレンスにこの形そのものの例はないので、結果には「`EXPLAIN` で `Using filesort` が出ないことを確かめる」と注記する

補足して注記すること:

- `IS NULL` / `IS NOT NULL` の条件は、ほぼ全件が NULL または非 NULL のように絞り込みが弱いと、インデックスがあってもオプティマイザが使わないことが多い
- カラムに関数をかけた条件（`DATE(col) = ...` など）には、同じ式の関数インデックス（MySQL 8.0.13 以降）を使う方法がある。クエリの式とインデックスの式が一致しないと使われない。8.0.13 より前（5.7 / Aurora MySQL 2.x を含む）では、式を生成カラムにして、そのカラムにインデックスを張る方法がある

### 5. 結果を報告する

不足が見つかったテーブルだけを報告する（不足のないテーブルは省く）。各テーブルは次の形式で書く。

````
### テーブル名（コメント名があれば併記）
**既存インデックス**:
- PRIMARY: col
- idx_xxx: (col1, col2) → col1 単独・(col1, col2) プレフィックスが有効
- FK自動: col → 参照先テーブル.col

**不足インデックス候補**:
| カラム | 使用パターン | クエリ数 | 代表クエリファイル名 |
|-------|------------|---------|-----------------|
| col   | WHERE      | N       | xxx.sql         |
| (col_a, col_b) | WHERE col_a = ? ORDER BY col_b | N | yyy.sql |

**推奨 SQL**:
```sql
CREATE INDEX idx_テーブル名_N ON テーブル名 (col);
```
````

最後に総括を書く。

```
## 総括

- 分析テーブル数: N
- 分析クエリ数: N
- 不足インデックスが見つかったテーブル: N
- 検出された不足インデックス総数: N

### 優先度別まとめ
- 高（WHERE / JOIN ON で頻繁に使用）: ...
- 中（WHERE で使用、クエリ数少）: ...
- 低（WHERE のない ORDER BY ... LIMIT、IS NULL のパターンなど、効果が限られるもの）: ...
```
