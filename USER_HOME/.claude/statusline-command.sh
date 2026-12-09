#!/bin/bash

# Read JSON input from stdin
input=$(cat)

# Extract data from JSON (one value per line)
{
    read -r cwd
    read -r model
    read -r context_pct
    read -r five_hour_used
    read -r five_hour_resets_at
    read -r seven_day_used
    read -r seven_day_resets_at
} < <(jq -r '
    .workspace.current_dir,
    .model.display_name,
    (.context_window.used_percentage // "" | if . == "" then . else floor end),
    (.rate_limits.five_hour.used_percentage // ""),
    (.rate_limits.five_hour.resets_at // ""),
    (.rate_limits.seven_day.used_percentage // ""),
    (.rate_limits.seven_day.resets_at // "")
' <<< "$input")

# Get git branch (empty outside a git repository; skip optional locks)
git_branch=$(git -C "$cwd" --no-optional-locks branch --show-current 2>/dev/null)

# Context window percentage
context_info="(unused context)"
if [ -n "$context_pct" ]; then
    context_info="${context_pct}% context"
fi

# Format " | <icon> <used>% (↺<time until reset>)" for a rate limit window
format_rate_limit() {
    local icon=$1 used=$2 resets_at=$3
    if [ -z "$used" ] || [ -z "$resets_at" ]; then
        return
    fi

    local remaining_sec=$((resets_at - $(date +%s)))
    local reset_str
    if [ "$remaining_sec" -le 0 ]; then
        reset_str="まもなくリセット"
    else
        local remaining_min=$((remaining_sec / 60))
        local days=$((remaining_min / 1440))
        local hours=$((remaining_min % 1440 / 60))
        local mins=$((remaining_min % 60))
        if [ "$days" -gt 0 ]; then
            reset_str="${days}d${hours}h"
        elif [ "$hours" -gt 0 ]; then
            reset_str="${hours}h${mins}m"
        else
            reset_str="${mins}m"
        fi
    fi
    printf " | %s %s%% (↺%s)" "$icon" "$used" "$reset_str"
}

rate_info="$(format_rate_limit ⚡ "$five_hour_used" "$five_hour_resets_at")$(format_rate_limit 📅 "$seven_day_used" "$seven_day_resets_at")"

# Output the status line
printf "📁 %s | 🌿 %s | 🤖 %s | 📏 %s%s" "${cwd##*/}" "$git_branch" "$model" "$context_info" "$rate_info"
