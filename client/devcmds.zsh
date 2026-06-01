# ~/.devcmds.zsh —— devdeck 客户端命令（在本机 shell 里用）。
# 纯函数定义，无 heredoc，source 不会卡。由 install-client.sh 安装、devsync 更新。
#
# 开发机地址从 ~/.devdeck.conf 读取（内容形如：DEVHOST="me@dev.example.com"）。
[ -f "$HOME/.devdeck.conf" ] && source "$HOME/.devdeck.conf"
: "${DEVHOST:?请在 ~/.devdeck.conf 设置 DEVHOST=\"用户@主机\"（或运行 install-client.sh）}"
_DEV_CM="$HOME/.ssh/cm-dev"

# devsync —— 从开发机同步最新的命令文件（开发机为命令源）
devsync() {
  echo "⟳ 从开发机同步..."
  local c p
  c=$(ssh "$DEVHOST" 'cat ~/devcmds.zsh' 2>/dev/null)
  p=$(ssh "$DEVHOST" 'cat ~/devport.sh' 2>/dev/null)
  [[ -z "$c" || -z "$p" ]] && { echo "✗ 拉取失败（开发机连不上，或文件不存在）"; return 1; }
  printf '%s\n' "$c" > "$HOME/.devcmds.zsh"
  printf '%s\n' "$p" > "$HOME/.devport"; chmod +x "$HOME/.devport" 2>/dev/null
  source "$HOME/.devcmds.zsh"
  echo "✓ 已同步 (dev / devall / fwd / devport / devtheme / devsync)"
}

# dev          连开发机并弹任务选择器
# dev <任务>   直达/新建名为 <任务> 的会话
dev() {
  if [[ -n "$1" ]]; then
    MOSH_TITLE_NOPREFIX=1 mosh "$DEVHOST" -- tmux new-session -A -s "$1"
  else
    MOSH_TITLE_NOPREFIX=1 mosh "$DEVHOST" -- sh -c 'exec "$HOME/.local/bin/tpick"'
  fi
}

# devall —— 为开发机上每个任务各开一个本机终端窗口（默认 Ghostty，可改）
devall() {
  local gh; gh=$(command -v ghostty || echo /Applications/Ghostty.app/Contents/MacOS/ghostty)
  local sessions; sessions=$(ssh "$DEVHOST" 'tmux list-sessions -F "#{session_name}" 2>/dev/null' | grep -vE '^_')
  [[ -z "$sessions" ]] && { echo "开发机上没有任务"; return; }
  echo "$sessions" | while read -r s; do
    [[ -z "$s" ]] && continue
    "$gh" -e env MOSH_TITLE_NOPREFIX=1 mosh "$DEVHOST" -- tmux new-session -A -s "$s" >/dev/null 2>&1 &
  done
  echo "已为这些任务各开一个窗口："; echo "$sessions"
}

# ---- 端口转发（替代 IDE 的转发功能；走独立 SSH ControlMaster，因 mosh 不支持转发）----
_DEV_FWD="$HOME/.devfwd"   # 记住的转发集（每行 本机端口:开发机端口）；断线/重开窗口后据此自动恢复
_dev_master() {
  ssh -o ControlPath="$_DEV_CM" -O check "$DEVHOST" 2>/dev/null && return 0
  ssh -o ControlMaster=auto -o ControlPath="$_DEV_CM" -o ControlPersist=yes \
      -o ServerAliveInterval=15 -o ServerAliveCountMax=3 -fN "$DEVHOST"
}
_fwd_remember(){ touch "$_DEV_FWD"; grep -qxF "$1:$2" "$_DEV_FWD" 2>/dev/null || echo "$1:$2" >> "$_DEV_FWD"; }
_fwd_forget(){ [[ -f "$_DEV_FWD" ]] || return 0; grep -vxF "$1:$2" "$_DEV_FWD" > "$_DEV_FWD.t" 2>/dev/null; mv "$_DEV_FWD.t" "$_DEV_FWD"; }
fwd() {   # fwd <开发机端口> [本机端口]
  [[ -z "$1" ]] && { echo "用法: fwd <开发机端口> [本机端口]"; return 1; }
  local r="$1" l="${2:-$1}"; _dev_master || return 1
  ssh -o ControlPath="$_DEV_CM" -O forward -L "${l}:localhost:${r}" "$DEVHOST" \
    && { _fwd_remember "$l" "$r"; echo "✓ http://localhost:${l}  →  开发机:${r}（已记住，断线重开自动恢复）"; }
}
unfwd() { # unfwd <开发机端口> [本机端口]
  [[ -z "$1" ]] && { echo "用法: unfwd <开发机端口> [本机端口]"; return 1; }
  local r="$1" l="${2:-$1}"
  ssh -o ControlPath="$_DEV_CM" -O cancel -L "${l}:localhost:${r}" "$DEVHOST" 2>/dev/null
  _fwd_forget "$l" "$r"; echo "✓ 已取消 本机:${l}"
}
fwdstop() { ssh -o ControlPath="$_DEV_CM" -O exit "$DEVHOST" 2>/dev/null; echo "已断开转发连接（记住的转发仍在；fwdrestore 或重开窗口可恢复，fwdclear 清空记录）"; }
fwdclear(){ : > "$_DEV_FWD" 2>/dev/null; echo "已清空记住的转发"; }
fwdrestore() {
  [[ -s "$_DEV_FWD" ]] || { echo "没有记住的转发"; return 0; }
  _dev_master || return 1
  local n=0 l r
  while IFS=: read -r l r; do
    [[ -z "$l" ]] && continue
    ssh -o ControlPath="$_DEV_CM" -O forward -L "${l}:localhost:${r}" "$DEVHOST" 2>/dev/null && n=$((n+1))
  done < "$_DEV_FWD"
  echo "✓ 已恢复 $n 条端口转发"
}
# 新开窗口时：若转发连接已断且有记住的转发，则后台静默恢复
if [[ $- == *i* && -s "$_DEV_FWD" ]]; then
  ssh -o ControlPath="$_DEV_CM" -O check "$DEVHOST" 2>/dev/null || ( fwdrestore >/dev/null 2>&1 & )
fi

# devport —— 端口转发可视化控制台（空格开/关），脚本本体在 ~/.devport
devport() {
  [[ -f "$HOME/.devport" ]] || { echo "缺少 ~/.devport，请先 devsync"; return 1; }
  bash "$HOME/.devport"
}

# devtheme —— 切主题（实际在开发机执行）。devtheme=弹预览选择器；devtheme cyber=直接切
devtheme() {
  if [[ -n "$1" ]]; then
    ssh "$DEVHOST" '$HOME/.local/bin/devtheme '"$1"
  else
    ssh -t "$DEVHOST" '$HOME/.local/bin/devtheme'
  fi
}
