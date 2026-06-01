#!/usr/bin/env bash
# devdeck —— 开发机侧安装。在「开发机」上的仓库目录里运行：  bash install-server.sh
# 作用：装引擎脚本到 ~/.local/bin、装 ~/.tmux.conf、装 statusline、放命令源文件供客户端拉取。
set -eu
HERE="$(cd "$(dirname "$0")" && pwd)"
echo "▶ devdeck 开发机安装（源：$HERE）"

# 1) 依赖检查
miss=0
for t in tmux fzf; do
  command -v "$t" >/dev/null 2>&1 || { echo "  ⚠ 缺少 $t（请用系统包管理器安装，如 apt/yum install $t）"; miss=1; }
done
command -v python3 >/dev/null 2>&1 || echo "  · 提示：没有 python3，statusline 的额度进度条不会有数据（其余功能不受影响）"
[ "$miss" = 1 ] && echo "  → 装好上面缺的依赖后重跑本脚本。"

# 2) 引擎脚本 -> ~/.local/bin
mkdir -p "$HOME/.local/bin"
install -m 0755 "$HERE/server/bin/devtheme" "$HOME/.local/bin/devtheme"
install -m 0755 "$HERE/server/bin/rlbar"    "$HOME/.local/bin/rlbar"
install -m 0755 "$HERE/server/bin/tpick"    "$HOME/.local/bin/tpick"
install -m 0755 "$HERE/server/bin/claude-tmux-status" "$HOME/.local/bin/claude-tmux-status"
echo "  ✓ 引擎脚本 -> ~/.local/bin (devtheme / rlbar / tpick / claude-tmux-status)"
case ":$PATH:" in *":$HOME/.local/bin:"*) :;; *) echo "  ⚠ ~/.local/bin 不在 PATH 里，建议在 shell 启动文件加： export PATH=\"\$HOME/.local/bin:\$PATH\"";; esac

# 3) tmux 配置（备份已有的）
if [ -f "$HOME/.tmux.conf" ] && ! grep -q 'devdeck' "$HOME/.tmux.conf" 2>/dev/null; then
  cp "$HOME/.tmux.conf" "$HOME/.tmux.conf.bak.devdeck" && echo "  · 已备份旧 ~/.tmux.conf -> ~/.tmux.conf.bak.devdeck"
fi
install -m 0644 "$HERE/server/tmux.conf" "$HOME/.tmux.conf"
echo "  ✓ ~/.tmux.conf"

# 4) statusline（可选；需在 ~/.claude/settings.json 里挂上）
mkdir -p "$HOME/.claude"
install -m 0755 "$HERE/server/statusline.sh" "$HOME/.claude/statusline.sh"
echo "  ✓ ~/.claude/statusline.sh"

# 5) 命令源文件放到 $HOME，供客户端 devsync 拉取
install -m 0644 "$HERE/client/devcmds.zsh" "$HOME/devcmds.zsh"
install -m 0644 "$HERE/client/devport.sh"  "$HOME/devport.sh"
echo "  ✓ ~/devcmds.zsh ~/devport.sh（客户端将从这里同步）"

# 6) 默认主题
[ -f "$HOME/.devtheme" ] || "$HOME/.local/bin/devtheme" magi >/dev/null 2>&1 || echo magi > "$HOME/.devtheme"

echo
echo "✓ 开发机安装完成。"
echo "  · 重连/重载 tmux 后生效；已在 tmux 里可 tmux source ~/.tmux.conf"
echo "  · 切主题：  devtheme            （预览选择器，Ctrl-b T 也行）"
echo "  · 任务菜单：tmux 里 Ctrl-b 然后 空格"
echo "  · 额度进度条：把 ~/.claude/statusline.sh 挂到 Claude Code 的 statusLine（见 README）"
echo "  · tab 状态灯：把 server/claude-hooks.example.json 的 hooks 合并进 ~/.claude/settings.json（见 README）"
