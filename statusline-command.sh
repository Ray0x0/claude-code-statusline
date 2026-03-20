#!/bin/bash
# Claude Code statusline script
# Based on: https://github.com/loadbalance-sudachi-kun/claude-code-statusline

# ---------- Settings ----------
TIMEZONE="Asia/Tokyo"

input=$(cat)

# ---------- ANSI Colors ----------
GREEN=$'\e[38;2;151;201;195m'
YELLOW=$'\e[38;2;229;192;123m'
RED=$'\e[38;2;224;108;117m'
GRAY=$'\e[38;2;74;88;92m'
BLUE=$'\e[38;2;129;171;249m'
LIGHT_GRAY=$'\e[38;2;139;149;160m'
RESET=$'\e[0m'
DIM=$'\e[2m'

# ---------- Color by percentage ----------
color_for_pct() {
  local pct="$1"
  if [ -z "$pct" ] || [ "$pct" = "null" ]; then
    printf '%s' "$GRAY"
    return
  fi
  local ipct
  ipct=$(printf "%.0f" "$pct" 2>/dev/null || echo "0")
  if [ "$ipct" -ge 80 ]; then
    printf '%s' "$RED"
  elif [ "$ipct" -ge 50 ]; then
    printf '%s' "$YELLOW"
  else
    printf '%s' "$GREEN"
  fi
}

# ---------- Progress bar (10 segments) ----------
progress_bar() {
  local pct="$1"
  local filled
  filled=$(awk "BEGIN{printf \"%d\", int($pct / 10 + 0.5)}" 2>/dev/null || echo 0)
  [ "$filled" -gt 10 ] 2>/dev/null && filled=10
  [ "$filled" -lt 0 ] 2>/dev/null && filled=0
  local bar=""
  for i in $(seq 1 10); do
    if [ "$i" -le "$filled" ]; then
      bar="${bar}▰"
    else
      bar="${bar}▱"
    fi
  done
  printf '%s' "$bar"
}

# ---------- Parse stdin (Node.js) ----------
PARSED=$(printf '%s' "$input" | node -e "
const chunks = [];
process.stdin.on('data', d => chunks.push(d));
process.stdin.on('end', () => {
  try {
    const d = JSON.parse(chunks.join(''));
    const model = d.model || {};
    const model_name = (typeof model === 'object'
      ? model.display_name || model.id
      : model) || 'Unknown';
    const used_pct = (d.context_window && d.context_window.used_percentage) || 0;
    const cwd = d.cwd || '';
    const lines_added = (d.cost && d.cost.total_lines_added) || 0;
    const lines_removed = (d.cost && d.cost.total_lines_removed) || 0;
    const rl = d.rate_limits || {};
    const h5 = rl.five_hour || {};
    const h7 = rl.seven_day || {};
    const h5_pct = h5.used_percentage != null ? Math.round(h5.used_percentage) : '';
    const h5_reset = h5.resets_at || '';
    const h7_pct = h7.used_percentage != null ? Math.round(h7.used_percentage) : '';
    const h7_reset = h7.resets_at || '';
    process.stdout.write([
      model_name, used_pct, cwd, lines_added, lines_removed,
      h5_pct, h5_reset, h7_pct, h7_reset
    ].join('\t'));
  } catch(e) {
    process.stdout.write('Unknown\t0\t\t0\t0\t\t\t\t');
  }
});
" 2>/dev/null)

IFS=$'\t' read -r model_name used_pct cwd lines_added lines_removed \
  FIVE_HOUR_PCT FIVE_HOUR_RESET SEVEN_DAY_PCT SEVEN_DAY_RESET <<< "$PARSED"

model_name="${model_name:-Unknown}"
used_pct="${used_pct:-0}"
lines_added="${lines_added:-0}"
lines_removed="${lines_removed:-0}"

# ---------- Git branch ----------
git_branch=""
if [ -n "$cwd" ] && [ -d "$cwd" ]; then
  git_branch=$(git -C "$cwd" --no-optional-locks rev-parse --abbrev-ref HEAD 2>/dev/null || true)
fi

# ---------- Line stats ----------
git_stats=""
if [ "${lines_added:-0}" -gt 0 ] 2>/dev/null || [ "${lines_removed:-0}" -gt 0 ] 2>/dev/null; then
  git_stats="+${lines_added}/-${lines_removed}"
fi

# ---------- Repo path ----------
repo_path=""
if [ -n "$cwd" ] && [ -d "$cwd" ]; then
  repo_path=$(git -C "$cwd" --no-optional-locks rev-parse --show-toplevel 2>/dev/null || true)
fi
repo_path="${repo_path:-$cwd}"

# ---------- Format reset time ----------
format_reset_time() {
  local val="$1"
  local fmt="$2"  # "hour" or "full"
  [ -z "$val" ] || [ "$val" = "0" ] && echo "" && return

  node -e "
    const val = process.argv[1];
    const fmt = process.argv[2];
    const tz = process.argv[3];
    const dt = /^\d+$/.test(val) ? new Date(parseInt(val) * 1000) : new Date(val);
    if (isNaN(dt.getTime())) { process.stdout.write(''); process.exit(); }
    if (fmt === 'hour') {
      const h = dt.toLocaleString('en-US', { timeZone: tz, hour: 'numeric', hour12: true });
      process.stdout.write(h.replace(' ', '').toLowerCase());
    } else {
      const mon = dt.toLocaleString('en-US', { timeZone: tz, month: 'short' });
      const day = dt.toLocaleString('en-US', { timeZone: tz, day: 'numeric' });
      const h   = dt.toLocaleString('en-US', { timeZone: tz, hour: 'numeric', hour12: true });
      process.stdout.write(mon + ' ' + day + ' at ' + h.replace(' ', '').toLowerCase());
    }
  " "$val" "$fmt" "$TIMEZONE" 2>/dev/null
}

five_reset_display=""
if [ -n "$FIVE_HOUR_RESET" ] && [ "$FIVE_HOUR_RESET" != "0" ]; then
  five_reset_display="Resets $(format_reset_time "$FIVE_HOUR_RESET" "hour") ($TIMEZONE)"
fi

seven_reset_display=""
if [ -n "$SEVEN_DAY_RESET" ] && [ "$SEVEN_DAY_RESET" != "0" ]; then
  seven_reset_display="Resets $(format_reset_time "$SEVEN_DAY_RESET" "full") ($TIMEZONE)"
fi

# ---------- Format context % ----------
ctx_pct_int=0
if [ -n "$used_pct" ] && [ "$used_pct" != "null" ] && [ "$used_pct" != "0" ]; then
  ctx_pct_int=$(printf "%.0f" "$used_pct" 2>/dev/null || echo 0)
fi

# ---------- Line 1: Model │ ctx │ edits │ branch ----------
SEP="${GRAY} │ ${RESET}"
ctx_color=$(color_for_pct "$ctx_pct_int")

line1="${model_name}${SEP}${ctx_color}ctx ${ctx_pct_int}%${RESET}"
[ -n "$git_stats" ]  && line1+="${SEP}${GREEN}diff ${git_stats}${RESET}"
[ -n "$git_branch" ] && line1+="${SEP}${LIGHT_GRAY}br ${git_branch}${RESET}"

# ---------- Line 2: Repo path ----------
line2="${BLUE}Repo ${repo_path}${RESET}"

# ---------- Line 3: 5h ----------
if [ -n "$FIVE_HOUR_PCT" ]; then
  c5=$(color_for_pct "$FIVE_HOUR_PCT")
  bar5=$(progress_bar "$FIVE_HOUR_PCT")
  line3="${c5}5h  ${bar5}  ${FIVE_HOUR_PCT}%${RESET}"
  [ -n "$five_reset_display" ] && line3+="  ${DIM}${five_reset_display}${RESET}"
else
  line3="${GRAY}5h  ▱▱▱▱▱▱▱▱▱▱  --%${RESET}"
fi

# ---------- Line 4: 7d ----------
if [ -n "$SEVEN_DAY_PCT" ]; then
  c7=$(color_for_pct "$SEVEN_DAY_PCT")
  bar7=$(progress_bar "$SEVEN_DAY_PCT")
  line4="${c7}7d  ${bar7}  ${SEVEN_DAY_PCT}%${RESET}"
  [ -n "$seven_reset_display" ] && line4+="  ${DIM}${seven_reset_display}${RESET}"
else
  line4="${GRAY}7d  ▱▱▱▱▱▱▱▱▱▱  --%${RESET}"
fi

# ---------- Output ----------
printf '%s\n' "$line1"
printf '%s\n' "$line2"
printf '%s\n' "$line3"
printf '%s'   "$line4"
