#!/usr/bin/env bash
# devdeck — Claude Code 状态行（精简版）
#   作用：① 打印一行简洁状态（模型 / 上下文用量 / 本次花费）
#         ② 把 5h / 7d 额度写到 /tmp/claude_ratelimit，供 tmux 状态栏的 rlbar 渲染进度条
# 接入：在 ~/.claude/settings.json 里设
#   { "statusLine": { "type": "command", "command": "~/.claude/statusline.sh" } }
# 依赖：python3（仅用于解析 stdin 的 JSON）

input=$(cat)

eval "$(python3 -c "
import json, sys, time

d = json.loads(sys.stdin.read())
m  = d.get('model', {})
cw = d.get('context_window', {})
rl = d.get('rate_limits', {})
cost = d.get('cost', {})

def q(s): return '\"' + str(s).replace('\"','') + '\"'

print('model=' + q(m.get('display_name','Unknown')))
print('used_pct=' + q(cw.get('used_percentage','') or 0))
print('total_cost=' + str(cost.get('total_cost_usd', 0) or 0))

h5 = rl.get('five_hour', {})
d7 = rl.get('seven_day', {})
print('h5_pct=' + q(h5.get('used_percentage','') or ''))
print('d7_pct=' + q(d7.get('used_percentage','') or ''))

now = time.time()
def countdown(ts):
    if not ts: return '-'
    r = int(ts - now)
    if r <= 0: return 'now'
    h, mm = r // 3600, (r % 3600) // 60
    return f'{h}h{mm:02d}m' if h > 0 else f'{mm}m'
print('h5_reset=' + q(countdown(h5.get('resets_at', 0))))
print('d7_reset=' + q(countdown(d7.get('resets_at', 0))))
" <<< "$input")"

# 写额度原始数据给 rlbar：'h5pct h5reset d7pct d7reset'（进度条按主题在 tmux 侧生成）
{
  [ -n "$h5_pct" ] && printf '%s %s %s %s' \
    "$(printf '%.0f' "$h5_pct")" "${h5_reset:--}" \
    "$(printf '%.0f' "${d7_pct:-0}")" "${d7_reset:--}" > /tmp/claude_ratelimit
} 2>/dev/null

# 上下文用量进度条
ctx=${used_pct%%.*}; [ -z "$ctx" ] && ctx=0; [ "$ctx" -gt 100 ] && ctx=100
fill=$((ctx / 10)); empty=$((10 - fill)); bar=''
for i in $(seq 1 "$fill");  do bar="$bar█"; done
for i in $(seq 1 "$empty"); do bar="$bar░"; done

cost_str=$(awk -v c="$total_cost" 'BEGIN { printf "$%.2f", c }')

# 配色（与 Claude 橙一致；不依赖具体主题）
o="\033[38;2;227;108;57m"; w="\033[38;2;180;180;180m"; s="\033[38;2;130;130;130m"; r="\033[0m"
sep="  ${s}│${r}  "
printf "%b" "${o}🤖${r} ${w}${model}${r} ${sep} ${o}📦${r} ${o}${bar}${r} ${w}${ctx}%${r} ${sep} ${o}💰${r} ${w}${cost_str}${r}"
