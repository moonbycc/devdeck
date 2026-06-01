#!/usr/bin/env bash
# devdeck —— 客户端（本机/笔记本）安装。在本机的仓库目录里运行：  bash install-client.sh
# 作用：写 ~/.devdeck.conf（开发机地址）、装 mosh/fzf、从开发机拉命令文件、接入 shell。
# 前提：本机已经能 `ssh <开发机>` 连上（认证方式是你自己的事：密钥 / 密码 / Kerberos…）。
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
echo "▶ devdeck 客户端安装"

# 1) 开发机地址 -> ~/.devdeck.conf
if [ -f "$HOME/.devdeck.conf" ]; then
  # shellcheck disable=SC1090
  . "$HOME/.devdeck.conf"
fi
if [ -z "${DEVHOST:-}" ]; then
  printf "请输入开发机地址（如 me@dev.example.com 或 dev@203.0.113.10）: "
  read -r DEVHOST
fi
[ -z "${DEVHOST:-}" ] && { echo "✗ 未提供开发机地址，中止"; exit 1; }
printf 'DEVHOST="%s"\n' "$DEVHOST" > "$HOME/.devdeck.conf"
echo "  ✓ ~/.devdeck.conf  (DEVHOST=$DEVHOST)"

# 2) 依赖：mosh + fzf（mac 用 brew；其它系统用各自包管理器）
for t in mosh fzf; do
  if ! command -v "$t" >/dev/null 2>&1; then
    if command -v brew >/dev/null 2>&1; then
      echo "  · 安装 $t ..."; brew install "$t" || echo "  ⚠ $t 安装失败，请手动安装"
    else
      echo "  ⚠ 缺少 $t，且没有 Homebrew。请用系统包管理器安装 $t 后重跑。"
    fi
  fi
done

# 3) 用一条复用连接拉命令文件（只认证一次）
CM="/tmp/cm-devdeck-$$"
ssh -o ControlMaster=auto -o ControlPath="$CM" -o ControlPersist=60 -fN "$DEVHOST" 2>/dev/null
echo "▶ 从开发机拉取命令文件 ..."
ssh -o ControlPath="$CM" "$DEVHOST" 'cat ~/devcmds.zsh' > "$HOME/.devcmds.zsh" 2>/dev/null
ssh -o ControlPath="$CM" "$DEVHOST" 'cat ~/devport.sh'  > "$HOME/.devport"     2>/dev/null
ssh -o ControlPath="$CM" -O exit "$DEVHOST" 2>/dev/null
chmod +x "$HOME/.devport" 2>/dev/null
if [ ! -s "$HOME/.devcmds.zsh" ]; then
  echo "✗ 拉取失败：本机连不上开发机，或开发机上还没装（先在开发机跑 install-server.sh）。"
  echo "  也可以直接用仓库里的副本： cp $HERE/client/devcmds.zsh ~/.devcmds.zsh; cp $HERE/client/devport.sh ~/.devport"
  exit 1
fi
echo "  ✓ ~/.devcmds.zsh ~/.devport"

# 4) 接入 shell 启动文件（zsh / bash 都试）
LINE='[ -f ~/.devcmds.zsh ] && source ~/.devcmds.zsh'
for rc in "$HOME/.zshrc" "$HOME/.bashrc"; do
  [ -e "$rc" ] || continue
  grep -q '\.devcmds\.zsh' "$rc" 2>/dev/null || printf '\n%s\n' "$LINE" >> "$rc"
done
# 都不存在时，至少给 zsh 建一个
[ -e "$HOME/.zshrc" ] || [ -e "$HOME/.bashrc" ] || printf '%s\n' "$LINE" > "$HOME/.zshrc"

echo
echo "✓ 客户端安装完成！开个新终端（或 source 你的 shell 启动文件），然后："
echo "    dev          连开发机 + 弹任务菜单"
echo "    dev <任务>   直达/新建某任务"
echo "    devall       为每个任务各开一个窗口"
echo "    devport      端口转发控制台"
echo "    devtheme     切主题"
echo "    devsync      以后一键同步最新命令"
