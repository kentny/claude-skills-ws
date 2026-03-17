---
description: コード健全性チェック - プロジェクトのコード品質を分析してレポートを生成する。「コード品質」「コードヘルス」「code health」「品質チェック」に反応。
allowed-tools:
  - Bash
  - Read
  - Glob
  - Grep
---

# Code Health Skill

プロジェクトのコード品質を定量的に分析し、スコア付きレポートを生成する。

## 対象パス

$ARGUMENTS

デフォルト: カレントディレクトリ全体

## 現在のGit状態

!`git diff --stat 2>/dev/null || echo "Git情報なし"`

## 手順

### Step 1: 定量データ収集

バンドルスクリプトを実行してメトリクスを収集する：

```bash
bash "$(dirname "$0")/scripts/analyze.sh" $ARGUMENTS
```

> スクリプトがJSON形式で以下を出力する:
> - ファイル数・行数
> - 800行超のファイル一覧
> - 50行超の関数一覧
> - TODO/FIXME/HACKコメント一覧
> - console.log残存一覧

### Step 2: 品質基準の参照

`references/thresholds.md` を読み込み、収集データをスコアリング基準に照らし合わせる。

### Step 3: レポート生成

品質基準に従い、以下のフォーマットでレポートを生成する：

```
# 🏥 Code Health Report

## Summary
| Metric        | Value | Status |
|---------------|-------|--------|
| Overall Score | XX/100 | 🟢/🟡/🔴 |
| Files         | XX     | -      |
| Total Lines   | XX     | -      |
| Large Files   | XX     | 🟢/🟡/🔴 |
| Long Functions | XX    | 🟢/🟡/🔴 |
| Tech Debt     | XX     | 🟢/🟡/🔴 |
| Debug Code    | XX     | 🟢/🟡/🔴 |

## Critical Issues
（即座に対応が必要な問題）

## Warnings
（改善を推奨する問題）

## Recommendations
（優先度順の改善提案、最大3つ）
```

### Step 4: Git差分との関連付け

直近の変更（git diff）がある場合、変更されたファイルに関連する問題をハイライトする。
