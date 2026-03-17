#!/usr/bin/env bash
# Code Health Analyzer - メトリクス収集スクリプト
# 使い方: bash analyze.sh [対象パス]

set -euo pipefail

TARGET="${1:-.}"

# 対象パスの存在確認
if [ ! -d "$TARGET" ] && [ ! -f "$TARGET" ]; then
  echo '{"error": "指定されたパスが見つかりません: '"$TARGET"'"}'
  exit 1
fi

# 除外パターン（node_modules, .git, dist, build, vendor 等）
EXCLUDE_DIRS="node_modules|\.git|dist|build|vendor|\.next|coverage|__pycache__|\.venv|venv"

# --- ファイル一覧取得 ---
FILES=$(find "$TARGET" -type f \
  \( -name "*.ts" -o -name "*.tsx" -o -name "*.js" -o -name "*.jsx" \
     -o -name "*.py" -o -name "*.go" -o -name "*.rs" -o -name "*.rb" \
     -o -name "*.java" -o -name "*.swift" -o -name "*.kt" \
     -o -name "*.vue" -o -name "*.svelte" -o -name "*.css" -o -name "*.scss" \) \
  2>/dev/null | grep -Ev "$EXCLUDE_DIRS" || true)

if [ -z "$FILES" ]; then
  echo '{"file_count": 0, "total_lines": 0, "large_files": [], "long_functions": [], "todos": [], "console_logs": [], "note": "対象ファイルが見つかりませんでした"}'
  exit 0
fi

# --- ファイル数 ---
FILE_COUNT=$(echo "$FILES" | wc -l | tr -d ' ')

# --- 総行数 ---
TOTAL_LINES=0
if [ -n "$FILES" ]; then
  TOTAL_LINES=$(echo "$FILES" | xargs wc -l 2>/dev/null | tail -1 | awk '{print $1}')
fi

# --- 800行超のファイル検出 ---
LARGE_FILES="["
FIRST=true
while IFS= read -r file; do
  [ -z "$file" ] && continue
  lines=$(wc -l < "$file" 2>/dev/null | tr -d ' ')
  if [ "$lines" -gt 800 ]; then
    if [ "$FIRST" = true ]; then
      FIRST=false
    else
      LARGE_FILES+=","
    fi
    LARGE_FILES+="{\"file\": \"$file\", \"lines\": $lines}"
  fi
done <<< "$FILES"
LARGE_FILES+="]"

# --- 50行超の関数検出（簡易版: function/def/func キーワードベース） ---
LONG_FUNCTIONS="["
FIRST=true
while IFS= read -r file; do
  [ -z "$file" ] && continue
  # 関数定義行を検出して、次の関数定義または EOF までの行数を概算
  func_lines=$(grep -n -E '^\s*(export\s+)?(async\s+)?function\s|^\s*(const|let|var)\s+\w+\s*=\s*(async\s+)?\(|^\s*def\s+|^\s*func\s+|^\s*(public|private|protected)\s+.*\(|^\s*fn\s+' "$file" 2>/dev/null | while IFS=: read -r linenum rest; do
    # ファイル全体の行数
    total=$(wc -l < "$file" | tr -d ' ')
    echo "$linenum:$total:$file:$rest"
  done)

  if [ -n "$func_lines" ]; then
    prev_line=""
    prev_file=""
    prev_name=""
    while IFS=: read -r linenum total fname rest; do
      if [ -n "$prev_line" ]; then
        func_length=$((linenum - prev_line))
        if [ "$func_length" -gt 50 ]; then
          if [ "$FIRST" = true ]; then
            FIRST=false
          else
            LONG_FUNCTIONS+=","
          fi
          # 関数名を簡易抽出
          clean_name=$(echo "$prev_name" | sed 's/["{]//g' | head -c 60)
          LONG_FUNCTIONS+="{\"file\": \"$prev_file\", \"line\": $prev_line, \"length\": $func_length, \"name\": \"$clean_name\"}"
        fi
      fi
      prev_line=$linenum
      prev_file=$fname
      prev_name=$rest
    done <<< "$func_lines"
    # 最後の関数チェック
    if [ -n "$prev_line" ] && [ -n "$total" ]; then
      func_length=$((total - prev_line))
      if [ "$func_length" -gt 50 ]; then
        if [ "$FIRST" = true ]; then
          FIRST=false
        else
          LONG_FUNCTIONS+=","
        fi
        clean_name=$(echo "$prev_name" | sed 's/["{]//g' | head -c 60)
        LONG_FUNCTIONS+="{\"file\": \"$prev_file\", \"line\": $prev_line, \"length\": $func_length, \"name\": \"$clean_name\"}"
      fi
    fi
  fi
done <<< "$FILES"
LONG_FUNCTIONS+="]"

# --- TODO/FIXME/HACK 検出 ---
TODOS="["
FIRST=true
if [ -n "$FILES" ]; then
  while IFS= read -r line; do
    [ -z "$line" ] && continue
    # file:linenum:content の形式をパース（contentにコロンが含まれる場合を考慮）
    file=$(echo "$line" | cut -d: -f1)
    linenum=$(echo "$line" | cut -d: -f2)
    content=$(echo "$line" | cut -d: -f3-)
    [ -z "$file" ] || [ -z "$linenum" ] && continue
    if [ "$FIRST" = true ]; then
      FIRST=false
    else
      TODOS+=","
    fi
    # JSON安全にエスケープ
    safe_content=$(echo "$content" | sed 's/\\/\\\\/g; s/"/\\"/g' | head -c 100)
    TODOS+="{\"file\": \"$file\", \"line\": $linenum, \"content\": \"$safe_content\"}"
  done < <(echo "$FILES" | xargs grep -Hn -E '(TODO|FIXME|HACK|XXX)\b' 2>/dev/null | head -50 || true)
fi
TODOS+="]"

# --- console.log 検出 ---
CONSOLE_LOGS="["
FIRST=true
if [ -n "$FILES" ]; then
  while IFS= read -r line; do
    [ -z "$line" ] && continue
    file=$(echo "$line" | cut -d: -f1)
    linenum=$(echo "$line" | cut -d: -f2)
    content=$(echo "$line" | cut -d: -f3-)
    [ -z "$file" ] || [ -z "$linenum" ] && continue
    if [ "$FIRST" = true ]; then
      FIRST=false
    else
      CONSOLE_LOGS+=","
    fi
    safe_content=$(echo "$content" | sed 's/\\/\\\\/g; s/"/\\"/g' | head -c 100)
    CONSOLE_LOGS+="{\"file\": \"$file\", \"line\": $linenum, \"content\": \"$safe_content\"}"
  done < <(echo "$FILES" | xargs grep -Hn 'console\.log' 2>/dev/null | head -50 || true)
fi
CONSOLE_LOGS+="]"

# --- JSON出力 ---
cat <<EOF
{
  "file_count": $FILE_COUNT,
  "total_lines": $TOTAL_LINES,
  "large_files": $LARGE_FILES,
  "long_functions": $LONG_FUNCTIONS,
  "todos": $TODOS,
  "console_logs": $CONSOLE_LOGS
}
EOF
