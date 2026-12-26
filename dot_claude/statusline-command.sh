#!/bin/sh
# Mimics the starship default prompt (directory + git branch), plus model and context.
input=$(cat)
cwd=$(echo "$input" | jq -r '.workspace.current_dir // .cwd')
model=$(echo "$input" | jq -r '.model.display_name // empty')
used=$(echo "$input" | jq -r '.context_window.used_percentage // empty')
# resets_at may be epoch seconds or ISO-8601 depending on version: normalize to epoch.
limits=$(echo "$input" | jq -r '
  def epoch: if type == "number" then floor
    elif type == "string" then (sub("\\.[0-9]+"; "") | sub("\\+00:00$"; "Z") | fromdateiso8601)
    else empty end;
  [.rate_limits.five_hour.used_percentage // "",
   (.rate_limits.five_hour.resets_at | epoch? // ""),
   .rate_limits.seven_day.used_percentage // "",
   (.rate_limits.seven_day.resets_at | epoch? // "")] | @tsv' 2>/dev/null)
five_pct=$(printf '%s' "$limits" | cut -f1)
five_reset=$(printf '%s' "$limits" | cut -f2)
week_pct=$(printf '%s' "$limits" | cut -f3)
week_reset=$(printf '%s' "$limits" | cut -f4)

dir=$cwd
case "$dir" in
  "$HOME") dir="~" ;;
  "$HOME"/*) dir="~${dir#"$HOME"}" ;;
esac

out=$(printf '\033[1;36m%s\033[0m' "$dir")

branch=$(git -C "$cwd" --no-optional-locks symbolic-ref --short HEAD 2>/dev/null \
  || git -C "$cwd" --no-optional-locks rev-parse --short HEAD 2>/dev/null)
if [ -n "$branch" ]; then
  status=""
  porcelain=$(git -C "$cwd" --no-optional-locks status --porcelain 2>/dev/null)
  [ -n "$porcelain" ] && status=" [!]"
  out="$out on $(printf '\033[1;35m %s%s\033[0m' "$branch" "$status")"
fi

# Colored gauge: green < 50%, yellow < 80%, red otherwise.
gauge() {
  pct=$(printf '%.0f' "$1")
  if [ "$pct" -lt 50 ]; then c='32'; elif [ "$pct" -lt 80 ]; then c='33'; else c='31'; fi
  filled=$(( (pct + 10) / 20 ))
  [ "$filled" -gt 5 ] && filled=5
  case "$filled" in
    0) bar='▱▱▱▱▱' ;; 1) bar='▰▱▱▱▱' ;; 2) bar='▰▰▱▱▱' ;;
    3) bar='▰▰▰▱▱' ;; 4) bar='▰▰▰▰▱' ;; *) bar='▰▰▰▰▰' ;;
  esac
  printf '\033[%sm%s %3s%%\033[0m' "$c" "$bar" "$pct"
}
sep=$(printf ' \033[90m│\033[0m ')

[ -n "$model" ] && out="$out$sep$(printf '\033[34m%s\033[0m' "$model")"
[ -n "$used" ] && out="$out${sep}ctx $(gauge "$used")"

if [ -n "$five_pct" ]; then
  seg="5h $(gauge "$five_pct")"
  [ -n "$five_reset" ] && seg="$seg $(printf '\033[90m(reset %s)\033[0m' "$(date -r "$five_reset" +%H:%M)")"
  out="$out$sep$seg"
fi
if [ -n "$week_pct" ]; then
  seg="sem $(gauge "$week_pct")"
  [ -n "$week_reset" ] && seg="$seg $(printf '\033[90m(reset %s)\033[0m' "$(LC_TIME=fr_FR.UTF-8 date -r "$week_reset" '+%a %d %H:%M')")"
  out="$out$sep$seg"
fi

# Blank braille char (U+2800): renders empty but is not whitespace, so the spacer line is not trimmed.
printf '%s\n\342\240\200' "$out"
