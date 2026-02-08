#!/usr/bin/env bash
set -euo pipefail

# run.sh — Scan a project for TODO/FIXME/HACK/XXX comments
# Usage: ./run.sh [OPTIONS] <directory>

FORMAT="text"
COUNT_MODE=false
TAGS="TODO,FIXME,HACK,XXX"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --format) FORMAT="$2"; shift 2 ;;
    --count) COUNT_MODE=true; shift ;;
    --tags) TAGS="$2"; shift 2 ;;
    --help)
      echo "Usage: run.sh [OPTIONS] <directory>"
      echo ""
      echo "Scan a project for TODO/FIXME/HACK/XXX comments."
      echo ""
      echo "Options:"
      echo "  --format text|json   Output format (default: text)"
      echo "  --count              Show summary counts only"
      echo "  --tags TAG1,TAG2     Custom tags to search (default: TODO,FIXME,HACK,XXX)"
      echo "  --help               Show this help"
      exit 0
      ;;
    -*) echo "Error: unknown option: $1" >&2; exit 2 ;;
    *)
      if [[ -z "${DIR:-}" ]]; then
        DIR="$1"; shift
      else
        echo "Error: unexpected argument: $1" >&2; exit 2
      fi
      ;;
  esac
done

if [[ -z "${DIR:-}" ]]; then
  echo "Error: directory argument required" >&2
  echo "Usage: run.sh [OPTIONS] <directory>" >&2
  exit 2
fi

if [[ ! -d "$DIR" ]]; then
  echo "Error: directory not found: $DIR" >&2
  exit 2
fi

# Build grep pattern from tags
IFS=',' read -ra TAG_ARRAY <<< "$TAGS"
pattern=""
for tag in "${TAG_ARRAY[@]}"; do
  tag=$(echo "$tag" | tr -d ' ')
  if [[ -n "$pattern" ]]; then
    pattern="$pattern|"
  fi
  pattern="$pattern$tag"
done

# Find all matching lines in text files, skipping binary files (-I)
matches=$(grep -rn -I -E "\\b(${pattern})(\\([^)]*\\))?[: ]" "$DIR" 2>/dev/null || true)

if [[ -z "$matches" ]]; then
  echo "No items found."
  exit 0
fi

# Parse matches into structured data
declare -a m_files m_lines m_types m_priorities m_texts

while IFS= read -r match_line; do
  # Extract file:line:content
  file="${match_line%%:*}"
  rest="${match_line#*:}"
  linenum="${rest%%:*}"
  content="${rest#*:}"

  # Make path relative to DIR
  rel_file="${file#$DIR/}"
  if [[ "$rel_file" == "$file" ]]; then
    rel_file="${file#$DIR}"
  fi

  # Determine which tag matched
  matched_tag=""
  matched_priority=""
  for tag in "${TAG_ARRAY[@]}"; do
    tag=$(echo "$tag" | tr -d ' ')
    if echo "$content" | grep -qE "$tag"; then
      matched_tag="$tag"
      # Extract priority if present: TAG(priority)
      prio=$(echo "$content" | grep -oE "${tag}\\([^)]+\\)" | head -1 | sed "s/${tag}(//;s/)//") || true
      if [[ -n "$prio" ]]; then
        matched_priority="$prio"
      fi
      break
    fi
  done

  [[ -z "$matched_tag" ]] && continue

  # Clean up content — extract just the comment text after the tag
  clean_text=$(echo "$content" | sed 's/^[[:space:]]*//' | sed 's/^[//*#-]*//' | sed 's/^[[:space:]]*//')

  m_files+=("$rel_file")
  m_lines+=("$linenum")
  m_types+=("$matched_tag")
  m_priorities+=("$matched_priority")
  m_texts+=("$clean_text")
done <<< "$matches"

total=${#m_files[@]}

if [[ $total -eq 0 ]]; then
  echo "No items found."
  exit 0
fi

# --- Count mode ---
if [[ "$COUNT_MODE" == true ]]; then
  echo "Summary:"
  for tag in "${TAG_ARRAY[@]}"; do
    tag=$(echo "$tag" | tr -d ' ')
    count=0
    for ((i = 0; i < total; i++)); do
      if [[ "${m_types[$i]}" == "$tag" ]]; then
        ((count++))
      fi
    done
    if [[ $count -gt 0 ]]; then
      echo "  $tag: $count"
    fi
  done
  echo "  total: $total"
  exit 0
fi

# --- JSON output ---
if [[ "$FORMAT" == "json" ]]; then
  echo "["
  for ((i = 0; i < total; i++)); do
    comma=","
    [[ $i -eq $((total - 1)) ]] && comma=""
    prio="${m_priorities[$i]}"
    if [[ -n "$prio" ]]; then
      prio_field="\"priority\": \"$prio\""
    else
      prio_field="\"priority\": null"
    fi
    # Escape quotes in text
    escaped_text=$(echo "${m_texts[$i]}" | sed 's/"/\\"/g')
    echo "  {\"file\": \"${m_files[$i]}\", \"line\": ${m_lines[$i]}, \"type\": \"${m_types[$i]}\", $prio_field, \"text\": \"$escaped_text\"}$comma"
  done
  echo "]"
  exit 0
fi

# --- Text output (grouped by file) ---
current_file=""
for ((i = 0; i < total; i++)); do
  if [[ "${m_files[$i]}" != "$current_file" ]]; then
    if [[ -n "$current_file" ]]; then
      echo ""
    fi
    current_file="${m_files[$i]}"
    echo "$current_file:"
  fi
  prio="${m_priorities[$i]}"
  if [[ -n "$prio" ]]; then
    echo "  L${m_lines[$i]} [${m_types[$i]}($prio)] ${m_texts[$i]}"
  else
    echo "  L${m_lines[$i]} [${m_types[$i]}] ${m_texts[$i]}"
  fi
done
