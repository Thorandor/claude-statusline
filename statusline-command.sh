#!/bin/bash
# Claude Code status line: current folder, model, a context-window bar, and
# Claude plan usage bars (5h / 7d). Reads the status JSON on stdin (jq-parsed);
# plan usage is fetched from the OAuth usage endpoint and cached for 60s.
input=$(cat)

# --- colors ---
RESET=$'\033[0m'; DIM=$'\033[2m'
GREEN=$'\033[32m'; YELLOW=$'\033[33m'; RED=$'\033[31m'

# colored_bar PCT YELLOW_AT RED_AT -> prints "[bar] PCT%" colored by thresholds:
# green below YELLOW_AT, yellow up to and including RED_AT, red above RED_AT.
colored_bar() {
  local pct="$1" yat="$2" rat="$3" filled empty bar fill pad color
  filled=$((pct * 10 / 100))
  [ "$filled" -gt 10 ] && filled=10
  [ "$filled" -lt 0 ] && filled=0
  empty=$((10 - filled))
  bar=""
  [ "$filled" -gt 0 ] && printf -v fill "%${filled}s" && bar="${fill// /█}"
  [ "$empty" -gt 0 ] && printf -v pad "%${empty}s" && bar="${bar}${pad// /░}"
  if [ "$pct" -lt "$yat" ]; then color="$GREEN"
  elif [ "$pct" -le "$rat" ]; then color="$YELLOW"
  else color="$RED"; fi
  printf '%s[%s] %s%%%s' "$color" "$bar" "$pct" "$RESET"
}

# --- folder + model + context window (one jq pass over the stdin JSON) ---
# Tab-join the fields, then split with parameter expansion (no process
# substitution, which injects a stray CR on git-bash and breaks arithmetic).
parsed=$(echo "$input" | jq -r '[.model.display_name // "Claude", .workspace.current_dir // "", (.context_window.used_percentage // 0)] | @tsv')
MODEL=${parsed%%$'\t'*}
rest=${parsed#*$'\t'}
DIR=${rest%%$'\t'*}
PCT=${rest##*$'\t'}
PCT=${PCT%%.*}
FOLDER="${DIR##*[/\\]}"
[ -z "$FOLDER" ] && FOLDER="$DIR"

# --- Claude plan usage (cached, fetched at most once per 60s) ---
CRED="$HOME/.claude/.credentials.json"
CACHE="$HOME/.claude/.usage-cache.json"
TTL=60
now=$(date +%s)
mtime=0
[ -f "$CACHE" ] && mtime=$(stat -c %Y "$CACHE" 2>/dev/null || echo 0)
if [ $((now - mtime)) -ge "$TTL" ]; then
  TOKEN=$(jq -r '.claudeAiOauth.accessToken // empty' "$CRED" 2>/dev/null)
  ok=0
  if [ -n "$TOKEN" ]; then
    resp=$(curl -s --max-time 5 https://api.anthropic.com/api/oauth/usage \
      -H "Authorization: Bearer $TOKEN" \
      -H "anthropic-beta: oauth-2025-04-20" \
      -H "Content-Type: application/json")
    vals=$(echo "$resp" | jq -c '{h5:(.five_hour.utilization), d7:(.seven_day.utilization)}' 2>/dev/null)
    if echo "$vals" | jq -e '.h5 != null and .d7 != null' >/dev/null 2>&1; then
      echo "$vals" > "$CACHE.tmp" && mv "$CACHE.tmp" "$CACHE" && ok=1
    fi
  fi
  # On failure, bump the timestamp so we keep any prior data and do not retry
  # (or block) on every render until the next 60s window.
  [ "$ok" -eq 0 ] && touch "$CACHE" 2>/dev/null
fi
H5=""; D7=""
if [ -s "$CACHE" ]; then
  ucache=$(jq -r '[(.h5 // ""), (.d7 // "")] | @tsv' "$CACHE" 2>/dev/null)
  H5=${ucache%%$'\t'*}
  D7=${ucache##*$'\t'}
  H5=${H5%%.*}; D7=${D7%%.*}
fi

# usage_seg LABEL PCT -> "<label> [bar] pct%", or a dim placeholder if no data.
usage_seg() {
  local label="$1" pct="$2"
  if [ -z "$pct" ]; then
    printf '%s%s [░░░░░░░░░░] --%%%s' "$DIM" "$label" "$RESET"
  else
    printf '%s%s%s %s' "$DIM" "$label" "$RESET" "$(colored_bar "$pct" 50 80)"
  fi
}

printf '📂 %s  ★ %s  %sContext%s %s  %s  %s\n' \
  "$FOLDER" "$MODEL" \
  "$DIM" "$RESET" "$(colored_bar "$PCT" 50 70)" \
  "$(usage_seg 5h "$H5")" "$(usage_seg 7d "$D7")"
