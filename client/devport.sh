#!/usr/bin/env bash
# devport —— 端口转发可视化控制台（空格开/关）。装在本机 ~/.devport，由 devport() 调用。
# 主题颜色读自开发机当前 devtheme。开发机地址来自 ~/.devdeck.conf。
[ -f "$HOME/.devdeck.conf" ] && source "$HOME/.devdeck.conf"
: "${DEVHOST:?请在 ~/.devdeck.conf 设置 DEVHOST}"
CM="$HOME/.ssh/cm-dev"
SELF="$HOME/.devport"

_fwded(){ lsof -nP -iTCP -sTCP:LISTEN 2>/dev/null | awk '$1=="ssh"{n=split($9,a,":");print a[n]}' | sort -u; }
_list(){
  local raw fwded p g
  raw=$(ssh -o ControlPath="$CM" "$DEVHOST" 'ss -Htlnp 2>/dev/null')
  fwded=$(_fwded)
  echo "$raw" | awk '{n=split($4,a,":");p=a[n];g="-";if(match($0,/"[^"]+"/))g=substr($0,RSTART+1,RLENGTH-2);if(p+0>=1024)print p"\t"g}' \
    | sort -t$'\t' -k1,1n -u \
    | while IFS=$'\t' read -r p g; do
        if echo "$fwded" | grep -qx "$p"; then
          printf '%-6s \033[1;38;5;46m●已转发\033[0m  \033[38;5;46m%s\033[0m\n' "$p" "${g%% *}"
        else
          printf '%-6s \033[38;5;243m○未转发\033[0m  \033[38;5;208m%s\033[0m\n' "$p" "${g%% *}"
        fi
      done
}
_toggle(){
  local p="$1"; [ -z "$p" ] && return
  local f="$HOME/.devfwd"
  if _fwded | grep -qx "$p"; then
    ssh -o ControlPath="$CM" -O cancel -L "${p}:localhost:${p}" "$DEVHOST" 2>/dev/null
    [ -f "$f" ] && { grep -vxF "$p:$p" "$f" > "$f.t" 2>/dev/null; mv "$f.t" "$f"; }
  else
    ssh -o ControlPath="$CM" -O forward -L "${p}:localhost:${p}" "$DEVHOST" 2>/dev/null
    touch "$f"; grep -qxF "$p:$p" "$f" 2>/dev/null || echo "$p:$p" >> "$f"
  fi
}
case "${1:-}" in
  __list)   _list; exit 0;;
  __toggle) _toggle "$2"; exit 0;;
esac

command -v fzf >/dev/null 2>&1 || { echo "本机需要 fzf：brew install fzf"; exit 1; }
ssh -o ControlPath="$CM" -O check "$DEVHOST" 2>/dev/null \
  || ssh -o ControlMaster=auto -o ControlPath="$CM" -o ControlPersist=yes -fN "$DEVHOST"

# 读开发机当前主题，套用 fzf 配色
T=$(ssh -o ControlPath="$CM" "$DEVHOST" 'cat ~/.devtheme 2>/dev/null'); T=${T:-magi}
TH_FZF=''; eval "$(ssh -o ControlPath="$CM" "$DEVHOST" "\$HOME/.local/bin/devtheme __emit $T" 2>/dev/null)"
: "${TH_FZF:=bg:#000000,fg:#ff8c00,border:#ff6600,prompt:#ff6600,pointer:#ff0000,header:#ff7000,preview-fg:-1,preview-bg:-1}"
: "${TH_RULE:=━}"; : "${TH_TITLE:=MAGI}"; : "${TH_SUB:=}"; : "${TH_ORG:=NERV}"; : "${TH_PROMPT:=▶ }"; : "${TH_POINTER:=▶}"
bar=$(printf '%*s' 46 ''); bar=${bar// /$TH_RULE}
HDR="$bar
  $TH_TITLE · 端口转发
  $TH_SUB
  绿●已转发   灰○未转发   空格=开/关转发 · ESC=退出"

_list | fzf --ansi --reverse --header-first --header="$HDR" \
  --border=sharp --border-label=" $TH_ORG · 端口转发 " --border-label-pos=3 \
  --prompt="$TH_PROMPT" --pointer="$TH_POINTER" \
  --color="$TH_FZF" \
  --bind "space:execute-silent(bash \"$SELF\" __toggle {1})+reload(bash \"$SELF\" __list)" \
  --bind "enter:execute-silent(bash \"$SELF\" __toggle {1})+reload(bash \"$SELF\" __list)"
