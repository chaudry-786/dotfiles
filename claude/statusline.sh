#!/bin/bash
# Claude Code status line, as rounded capsules (ALIGN below: left or right):
#
#   ( 203k) (weekly 33% 󰈼 40% ↻ 4d) (─●┃────) (5h 5% ↻ 2h10m) (󰚩 Opus 5.5) ( 35m   dotfiles   master ● ↑1)
#    tokens   weekly used, target      pace      5-hour limit      model         session, project, git
#
# "Soft tints" design: calm capsules are greyed-down colours (256-colour palette). Tokens, weekly and 5-hour fill
# dim amber (watch it) or bright red (act now) only when they need action; model, time and git never change colour.
# Claude Code pipes session JSON on stdin; see `statusLine` in ~/.claude/settings.json.

ALIGN=right         # left or right

# ---- when to worry about context (tokens) ------------------------------------
CTX_WARN=300000     # amber from here
CTX_HIGH=500000     # red from here: time to /compact

# ---- weekly limit ----------------------------------------------------------------
# The target after the flag is the % of the week gone: staying on it reaches 100%
# exactly at the reset.
# The pace capsule's needle (●) shows how far off the target (┃) you are, left = under,
# right = over. It measures the pace you can still afford: (100 - used) / (100 - target).
# 1.0 is an even pace; 0.5 means halving your use from now on. So the same gap counts
# for more late in the week, when there's less time left to make it up.
PACE_WARN=0.9       # amber below this: slow down a little
PACE_HIGH=0.75      # red below this: slow down a lot
PACE_FULL=0.6       # needle at the end of the scale (and 1/0.6 = 1.67 at the other end)

# ---- 5-hour limit: plain percentage ------------------------------------------------
FIVE_WARN=50        # amber from here
FIVE_HIGH=80        # red from here

input=$(cat)
IFS=$'\x1f' read -r model ctx ms cwd proj five five_reset week week_reset < <(jq -r '
  (.context_window.current_usage // {}) as $u
  | [ .model.display_name // "Claude",
      ((($u.input_tokens // 0) + ($u.cache_creation_input_tokens // 0) + ($u.cache_read_input_tokens // 0))
        as $sum | if $sum > 0 then $sum else (.context_window.total_input_tokens // 0) end | floor),
      (.cost.total_duration_ms // 0 | floor),
      (.workspace.current_dir // .cwd // ""),
      (.workspace.project_dir // .workspace.current_dir // .cwd // ""),
      (.rate_limits.five_hour.used_percentage // "" | tostring | split(".")[0] // ""),
      (.rate_limits.five_hour.resets_at // "" | tostring | split(".")[0] // ""),
      (.rate_limits.seven_day.used_percentage // "" | tostring | split(".")[0] // ""),
      (.rate_limits.seven_day.resets_at // "" | tostring | split(".")[0] // "")
    ] | map(tostring) | join("\u001f")' <<<"$input")
now=$(date +%s)

# ---- colours: 256-colour palette numbers ------------------------------------------
# Claude Code draws the status line in 256 colours and rounds 24-bit colours badly,
# so everything here is a palette number that shows exactly as intended.
fg() { printf '\e[38;5;%sm' "$1"; }
bg() { printf '\e[48;5;%sm' "$1"; }
reset=$'\e[0m'
bold=$'\e[1m'
nobold=$'\e[22m'

# "Soft tints" design: calm capsules in greyed-down colours with dark text
tint_tok=65            # #5f875f  green
tint_week=96           # #875f87  mauve
tint_five=66           # #5f8787  teal
tint_model=60          # #5f5f87  blue
tint_ink=235           # #262626  dark text on the tints
# alerts
amber=94               # #875f00  watch it
red=124                # #af0000  act now
alert_ink=223          # #ffd7af  cream text on alerts
# session / git capsule
quiet_bg=236           # #303030
dim=243                # #767676
mute=246               # #949494

# ---- helpers ---------------------------------------------------------------------
dur() {   # seconds -> 42s, 17m, 2h05m
    local s=$1
    if   (( s < 60 ));   then printf '%ss' "$s"
    elif (( s < 3600 )); then printf '%sm' $(( s / 60 ))
    else                      printf '%sh%02dm' $(( s / 3600 )) $(( s % 3600 / 60 ))
    fi
}
dh() {    # seconds -> whole days, or hours when under a day: 3d, 22h, <1h
    local s=$1
    if   (( s >= 86400 )); then printf '%sd' $(( s / 86400 ))
    elif (( s >= 3600 ));  then printf '%sh' $(( s / 3600 ))
    else                        printf '<1h'
    fi
}
kfmt() {  # tokens -> 950, 12k, 200k, 1.2M
    local n=$1
    if   (( n < 1000 ));    then printf '%s' "$n"
    elif (( n < 1000000 )); then printf '%sk' $(( (n + 500) / 1000 ))
    else                         printf '%s.%sM' $(( n / 1000000 )) $(( n % 1000000 / 100000 ))
    fi
}

out=""
cap_l=$''      # rounded left end
cap_r=$''      # rounded right end
seg() {   # seg <bg> <text>: one rounded capsule, a space between capsules
    [ -n "$out" ] && out+=" "
    out+="$(fg "$1")${cap_l}$(bg "$1")$2$(bg "$1") ${reset}$(fg "$1")${cap_r}${reset}"
}
# alert <level 0|1|2> <label> <value> <extra> <calm tint>: tinted capsule, or filled amber/red
alert() {
    case $1 in
        0) seg "$5"       "$(fg "$tint_ink")$2${bold}$3${nobold}$4" ;;
        1) seg "$amber"   "$(fg "$alert_ink")$2${bold}$3${nobold}$4" ;;
        *) seg "$red"     "$(fg "$alert_ink")$2${bold}$3${nobold}$4" ;;
    esac
}

# ---- context tokens -----------------------------------------------------------------------
ctx=${ctx:-0}
if   (( ctx < CTX_WARN )); then l=0
elif (( ctx < CTX_HIGH )); then l=1
else                            l=2
fi
alert "$l" "" $''" $(kfmt "$ctx")" "" "$tint_tok"

# ---- weekly limit, and the pace needle ------------------------------------------------------
if [ -n "$week" ]; then
    extra=""; gauge=""
    if [ -n "$week_reset" ] && (( week_reset > now )); then
        left=$(( week_reset - now ))
        target=$(( (604800 - left) * 100 / 604800 ))         # % of the week gone
        extra=" "$'\xf3\xb0\x88\xbc'" ${target}% ↻ $(dh "$left")"   # chequered flag
        # needle position -3..3 (0 = on target) and colour level, from the affordable pace
        read -r pos gl < <(awk -v u="$week" -v t="$target" -v w="$PACE_WARN" -v h="$PACE_HIGH" -v f="$PACE_FULL" 'BEGIN {
            r = (100 - u) / (100 - t)
            if (r < 0.01) r = 0.01
            p = log(r) / log(f) * 3                            # r < 1 (over) -> right
            p = (p < 0) ? int(p - 0.5) : int(p + 0.5)
            if (p > 3) p = 3; if (p < -3) p = -3
            print p, (r < h) ? 2 : (r < w) ? 1 : 0 }')
        for i in -3 -2 -1 0 1 2 3; do
            if   (( i == pos )); then gauge+="●"
            elif (( i == 0 ));   then gauge+="┃"
            else                      gauge+="─"
            fi
        done
    fi
    alert 0 "weekly " "${week}%" "$extra" "$tint_week"   # always calm: the needle warns
    [ -n "$gauge" ] && alert "$gl" "" "$gauge" "" "$tint_week"
fi

# ---- 5-hour limit ---------------------------------------------------------------------------
if [ -n "$five" ]; then
    l=0; extra=""
    (( five >= FIVE_WARN )) && l=1
    (( five >= FIVE_HIGH )) && l=2
    [ -n "$five_reset" ] && (( five_reset > now )) && extra=" ↻ $(dur $(( five_reset - now )))"
    alert "$l" "5h " "${five}%" "$extra" "$tint_five"
fi

# ---- model (always neutral) ----------------------------------------------------------------
seg "$tint_model" "$(fg "$tint_ink")"$'\xf3\xb0\x9a\xa9'" ${model}"

# ---- session time, project + git (quiet) ----------------------------------------------------
name=${proj##*/}
[ -n "$cwd" ] && [ "$cwd" != "$proj" ] && [[ "$cwd" == "$proj"/* ]] && name+="/${cwd#"$proj"/}"
text="$(fg "$dim")"$''" $(dur $(( ${ms:-0} / 1000 )))  "$''" ${name}"

if [ -n "$cwd" ] && st=$(git -C "$cwd" --no-optional-locks status --porcelain=v2 --branch 2>/dev/null); then
    head=$(sed -n 's/^# branch.head //p' <<<"$st")
    [ "$head" = "(detached)" ] && head=$(sed -n 's/^# branch.oid //p' <<<"$st" | cut -c1-7)
    ab=$(sed -n 's/^# branch.ab //p' <<<"$st")              # "+2 -0", missing if no upstream
    dirty=$(grep -c -v -e '^#' -e '^?' <<<"$st")
    text+="  "$''" ${head}$(fg "$mute")"
    (( dirty > 0 )) && text+=" ●"                           # uncommitted changes
    if [ -z "$ab" ]; then
        text+=" local"                                       # no upstream: nothing pushed yet
    else
        read -r ahead behind <<<"${ab//[+-]/}"
        (( ahead > 0 ))  && text+=" ↑${ahead}"               # commits not pushed
        (( behind > 0 )) && text+=" ↓${behind}"              # commits to pull
    fi
fi
seg "$quiet_bg" "$text"

out+="$reset"

# ---- right-align: pad up to the width Claude Code passes in -----------------------------------
# Starts with a reset so the leading spaces aren't trimmed as whitespace.
cols=${COLUMNS:-$(tput cols 2>/dev/null || echo 0)}
visible=$(printf '%s' "$out" | sed 's/\x1b\[[0-9;]*m//g')
# Claude Code indents its footer and cuts lines that reach its last 2 columns,
# so a 4-column margin is the closest to the right edge that never gets cut
# (measured in a 120-column pane: margin 3 cuts the line, 4 fits).
pad=$(( cols - ${#visible} - 4 ))
[ "$ALIGN" = right ] && (( pad > 0 )) && printf '%s%*s' "$reset" "$pad" ''
printf '%s' "$out"
