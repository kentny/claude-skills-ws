# Claude Code: Custom Commands vs Skills デモ

> **[English version](README.md)**

Claude Code の **Custom Commands**（従来方式）と **Skills**（新方式）の違いを、同じ「コード健全性チェック」機能で比較するデモ。

> **公式ドキュメント**: https://code.claude.com/docs/ja/skills

## 背景

Claude Code には、Claude の振る舞いを拡張する仕組みが2つある。

- **Custom Commands** (`.claude/commands/*.md`): 従来からある方式。単一のMarkdownファイルにプロンプトテンプレートを書く。
- **Skills** (`.claude/skills/<name>/SKILL.md`): 新方式。ディレクトリ構成で、スクリプト・リファレンス・自動起動などの機能を持つ。

Custom Commands は引き続き動作するが、Skills は上位互換として追加機能を提供する。このデモでは**同じ機能を両方で実装**し、違いを体感できるようにしている。

## ディレクトリ構成

```
.claude/
├── commands/
│   └── code-health.md              # Custom Command版（単一ファイル）
│
└── skills/
    └── code-health/
        ├── SKILL.md                 # Skill版（メイン定義）
        ├── scripts/
        │   └── analyze.sh          # メトリクス収集スクリプト
        └── references/
            └── thresholds.md       # 品質基準・スコアリングガイド
```

## Custom Command vs Skill 機能比較

| 観点 | Custom Command | Skill                                       |
|------|---------------|---------------------------------------------|
| **ファイル構成** | 単一 `.md` ファイル | ディレクトリ + 複数ファイル                             |
| **自動起動** | 不可（`/` で手動起動のみ） | `description` でキーワードマッチして自動トリガー             |
| **スクリプト同梱** | 不可（Claudeが毎回コマンドを考える） | `scripts/` にバンドル、確定的なロジックで実行                |
| **リファレンス** | 全部プロンプト本文に埋め込むしかない | `references/` に分離、必要時のみロード（＝トークンの節約）        |
| **動的コンテキスト** | `$ARGUMENTS` のみ | `` !`command` `` でシェル出力を実行時に注入              |
| **Frontmatter** | 基本的な `description` 程度 | `allowed-tools`, `model`, `context: fork` 等（後述） |
| **サブエージェント実行** | 不可 | `context: fork` で会話を汚さず隔離実行                    |
| **コンテキスト効率** | プロンプト全文が常にロード | 3段階の漸進的開示（後述）                                  |

### Skill Frontmatter の代表的なフィールド

SKILL.md の先頭に YAML frontmatter を書くことで、Skill の振る舞いを制御できる。

```yaml
---
name: code-health
description: コード品質を分析してレポート生成。「コード品質」「code health」に反応。
allowed-tools:
  - Bash
  - Read
  - Glob
model: sonnet
context: fork
disable-model-invocation: true
---
```

| フィールド | 説明 | 例 |
|-----------|------|-----|
| `description` | Skill の説明。Claude はこの文章をもとに自動起動するかを判断する。キーワードを含めておくとマッチ精度が上がる | `コード品質を分析。「コード品質」「code health」に反応` |
| `allowed-tools` | Skill 実行中に Claude が許可なしで使えるツールをホワイトリスト指定。不要なツールへのアクセスを防ぐ | `Bash`, `Read`, `Glob` |
| `model` | Skill 実行時に使うモデルを指定。軽いタスクには `haiku` でコスト削減、重い分析には `opus` など | `sonnet`, `haiku`, `opus` |
| `context` | `fork` を指定すると、メイン会話とは別のサブエージェントで隔離実行される。会話コンテキストを汚さない | `fork` |
| `disable-model-invocation` | `true` にすると Claude の自動起動を禁止。`/name` での手動呼び出しのみになる。副作用のあるワークフロー（デプロイ等）向け | `true` |
| `user-invocable` | `false` にすると `/` メニューに表示されなくなる。ユーザーが直接呼ぶ必要のないバックグラウンド知識向け | `false` |

Custom Command でも `description` は書けるが、上記のような実行環境の制御はできない。

### コンテキスト効率: 3段階の漸進的開示

Skill は必要な情報を段階的に読み込むことで、コンテキストウィンドウの消費を抑える。

```
第1段階: description のみ（数十文字）
         → Claudeが「このSkillを使うべきか？」を判断

第2段階: SKILL.md を読み込み（手順の概要）
         → 呼び出された時のみ

第3段階: scripts/ を実行、references/ を参照
         → 各ステップで必要になった時のみ
```

Custom Command の場合、プロンプト全文が毎回展開されるため、品質基準やフォーマット定義を含めるほどコンテキストを圧迫する。

## デモ手順

### 1. Custom Command を実行

```
/code-health-command src/
```

単一のプロンプトテンプレートが展開される。分析ロジックは Claude が毎回ゼロから考えるため、実行のたびに結果が異なる可能性がある。

### 2. Skill を自然言語で起動

```
このプロジェクトのコード品質をチェックして
```

SKILL.md の `description` に含まれるキーワード（「コード品質」「コードヘルス」等）にマッチし、Skill が自動起動される。Custom Command ではこの自動起動はできない。

### 3. Skill をスラッシュコマンドで実行

```
/code-health src/
```

`scripts/analyze.sh` が実行されてJSON形式の定量データを収集し、`references/thresholds.md` の基準に従ってスコアリングされたレポートが生成される。

## analyze.sh の出力例

```json
{
  "file_count": 42,
  "total_lines": 3850,
  "large_files": [
    {"file": "src/app.ts", "lines": 920}
  ],
  "long_functions": [
    {"file": "src/utils.ts", "line": 45, "length": 62, "name": "processData"}
  ],
  "todos": [
    {"file": "src/api.ts", "line": 12, "content": "// TODO: エラーハンドリング追加"}
  ],
  "console_logs": [
    {"file": "src/debug.ts", "line": 8, "content": "  console.log(\"debug:\", data)"}
  ]
}
```

## スコアリング基準

100点満点からの減点方式（詳細は `references/thresholds.md`）:

| カテゴリ | 減点 | 根拠 |
|----------|------|------|
| 800行超のファイル | -5点/件 | ファイルが大きすぎると可読性・保守性が低下 |
| 50行超の関数 | -3点/件 | 関数が長いと理解・テストが困難 |
| TODO/FIXME/HACK | -1点/件 | 技術的負債の蓄積 |
| console.log 残存 | -2点/件 | デバッグコードの消し忘れ |

| スコア | 判定 |
|--------|------|
| 80-100 | 🟢 健全 |
| 60-79 | 🟡 要改善 |
| 0-59 | 🔴 要対応 |

## 参考

- [公式ドキュメント: スキルで Claude を拡張する](https://code.claude.com/docs/ja/skills)
- [Agent Skills オープンスタンダード](https://agentskills.io)
