#!/usr/bin/env bash
# Claude Code status line — dir + git branch + model + context + 5h session + 7d weekly
# Requires a Nerd Font.

input=$(cat)

# --- Palette ---
RST=$'\033[0m'
DIM=$'\033[38;5;244m'     # labels / details
SEP_C=$'\033[38;5;238m'   # separators
TRACK_BG=$'\033[48;5;236m' # bar track (background)
BLUE=$'\033[38;5;111m'
MAGENTA=$'\033[38;5;176m'
YELLOW=$'\033[38;5;222m'
GREEN=$'\033[38;5;114m'
ORANGE=$'\033[38;5;215m'
RED=$'\033[38;5;203m'

SEP=" ${SEP_C}│${RST} "

# --- Icons (Nerd Font) ---
I_DIR=""
I_BRANCH=""
I_MODEL="󰚩"
I_CTX="󰍛"
I_5H="󰔟"
I_7D="󰃭"
I_RESET="↻"

# --- Sandbox badge (sbx sets IS_SANDBOX inside the container) ---
sandbox_badge=""
if [ -n "${IS_SANDBOX:-}" ]; then
  sandbox_badge=$'\033[1;97;41m SBX \033[0m '
fi

color_for() {
  local pct=$1
  if   [ "$pct" -ge 80 ]; then printf '%s' "$RED"
  elif [ "$pct" -ge 50 ]; then printf '%s' "$ORANGE"
  else                         printf '%s' "$GREEN"
  fi
}

# make_bar <pct_int> [width] — solid block bar, 1/8-cell precision, dark track
make_bar() {
  local pct=$1 width=${2:-10}
  [ "$pct" -gt 100 ] && pct=100
  local eighths=$(( (pct * width * 8 + 50) / 100 ))
  [ "$pct" -gt 0 ] && [ "$eighths" -eq 0 ] && eighths=1
  local full=$(( eighths / 8 )) part=$(( eighths % 8 ))
  local empty=$(( width - full - (part > 0 ? 1 : 0) ))
  local c; c=$(color_for "$pct")
  local parts=("" "▏" "▎" "▍" "▌" "▋" "▊" "▉")
  local filled="" track="" i
  for (( i=0; i<full;  i++ )); do filled+="█"; done
  for (( i=0; i<empty; i++ )); do track+=" "; done
  local out="${TRACK_BG}${c}${filled}"
  [ "$part" -gt 0 ] && out+="${parts[$part]}"
  out+="${track}${RST}"
  printf '%s %s%d%%%s' "$out" "$c" "$pct" "$RST"
}

# Human-friendly token count: 50000 -> 50k, 1000000 -> 1M
fmt_tokens() {
  local n=$1
  if [ "$n" -ge 1000000 ] && [ $(( n % 1000000 )) -eq 0 ]; then
    printf '%dM' $(( n / 1000000 ))
  elif [ "$n" -ge 1000000 ]; then
    printf '%d.%dM' $(( n / 1000000 )) $(( (n % 1000000) / 100000 ))
  else
    printf '%dk' $(( n / 1000 ))
  fi
}

# Time remaining until epoch: 1h12 / 43m
fmt_remaining() {
  local now diff h m
  now=$(date +%s)
  diff=$(( $1 - now ))
  [ "$diff" -lt 0 ] && diff=0
  h=$(( diff / 3600 )); m=$(( (diff % 3600) / 60 ))
  if [ "$h" -gt 0 ]; then printf '%dh%02d' "$h" "$m"; else printf '%dm' "$m"; fi
}

# --- Directory, branch, model ---
cwd=$(echo "$input" | jq -r '.workspace.current_dir // empty')
[ -z "$cwd" ] && cwd=$(pwd)
short_cwd=$(basename "$cwd")
git_branch=$(git -C "$cwd" -c gc.auto=0 symbolic-ref --short HEAD 2>/dev/null)
model=$(echo "$input" | jq -r '.model.display_name // empty')

head_seg="${BLUE}${I_DIR} ${short_cwd}${RST}"
[ -n "$git_branch" ] && head_seg+="  ${MAGENTA}${I_BRANCH} ${git_branch}${RST}"
[ -n "$model" ]      && head_seg+="${SEP}${YELLOW}${I_MODEL} ${model}${RST}"

# --- Context window ---
used_pct=$(echo "$input" | jq -r '.context_window.used_percentage // empty')
ctx_size=$(echo "$input" | jq -r '.context_window.context_window_size // empty')
total_input=$(echo "$input" | jq -r '.context_window.total_input_tokens // 0')

if [ -n "$used_pct" ] && [ -n "$ctx_size" ]; then
  used_pct_int=$(printf '%.0f' "$used_pct")
  ctx_seg="${DIM}${I_CTX}${RST} $(make_bar "$used_pct_int") ${DIM}$(fmt_tokens "$total_input")/$(fmt_tokens "$ctx_size")${RST}"
else
  ctx_seg="${DIM}${I_CTX} --${RST}"
fi

# --- 5-hour session rate limit ---
five_pct=$(echo "$input" | jq -r '.rate_limits.five_hour.used_percentage // empty')
five_resets=$(echo "$input" | jq -r '.rate_limits.five_hour.resets_at // empty')
session_seg=""
if [ -n "$five_pct" ]; then
  five_pct_int=$(printf '%.0f' "$five_pct")
  session_seg="${DIM}${I_5H} 5h${RST} $(make_bar "$five_pct_int")"
  [ -n "$five_resets" ] && session_seg+=" ${DIM}${I_RESET} $(fmt_remaining "$five_resets")${RST}"
fi

# --- 7-day weekly rate limit ---
week_pct=$(echo "$input" | jq -r '.rate_limits.seven_day.used_percentage // empty')
week_resets=$(echo "$input" | jq -r '.rate_limits.seven_day.resets_at // empty')
week_seg=""
if [ -n "$week_pct" ]; then
  week_pct_int=$(printf '%.0f' "$week_pct")
  week_seg="${DIM}${I_7D} 7d${RST} $(make_bar "$week_pct_int")"
  if [ -n "$week_resets" ]; then
    wr=$(date -r "$week_resets" "+%a %H:%M" 2>/dev/null || date -d "@$week_resets" "+%a %H:%M" 2>/dev/null)
    week_seg+=" ${DIM}${I_RESET} ${wr}${RST}"
  fi
fi

# --- Output ---
out="${sandbox_badge}${head_seg}${SEP}${ctx_seg}"
[ -n "$session_seg" ] && out+="${SEP}${session_seg}"
[ -n "$week_seg" ]    && out+="${SEP}${week_seg}"
printf '%s' "$out"
