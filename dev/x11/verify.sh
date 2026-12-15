#!/bin/bash
set -u
export DISPLAY=:99
DIR="$(cd "$(dirname "$0")" && pwd)"
pkill -x Xvfb 2>/dev/null; pkill -x kwin_x11 2>/dev/null; sleep 1
Xvfb :99 -screen 0 1600x900x24 >/dev/null 2>&1 & sleep 2
kwin_x11 >/dev/null 2>&1 & sleep 3
/opt/emacs-31.1/bin/emacs -Q -l "$DIR/init-header-line.el" >"$DIR/emacs.log" 2>&1 &
EPID=$!; sleep 6
WID=$(wmctrl -l | awk '/GNU Emacs/{print $1; exit}')
eval "$(xdotool getwindowgeometry --shell "$WID")"
xdotool windowactivate --sync "$WID"; sleep 0.5
snap () { import -window root "$DIR/final-$1.png" 2>/dev/null; }
ticks () { awk '{print $14+$15}' /proc/$EPID/stat 2>/dev/null; }

A=$(ticks); sleep 5; B=$(ticks)
echo "idle cpu = $(awk -v a="$A" -v b="$B" 'BEGIN{printf "%.2f%%", (b-a)/5.0}')"
snap 1

# 切缓冲区后立刻截图（不等待），验证 header line 同一帧就更新
xdotool key --clearmodifiers ctrl+x; sleep 0.2; xdotool key b
sleep 0.2; xdotool type --delay 20 "*Messages*"; sleep 0.2; xdotool key Return
snap 2
echo "切到 *Messages* 后窗口：$(xdotool getwindowname $WID)"

# 分屏
xdotool key --clearmodifiers ctrl+x; sleep 0.2; xdotool key 2
sleep 1; snap 3

# 拖动空白处
PX=$((X + WIDTH/2)); PY=$((Y + 30))
xdotool mousemove $PX $PY; sleep 0.3
xdotool mousedown 1; sleep 0.3
xdotool mousemove $((PX+140)) $((PY+70)); sleep 0.4
xdotool mouseup 1; sleep 0.8
eval "$(xdotool getwindowgeometry --shell "$WID")"
echo "拖动后: ${X},${Y}"
snap 4
grep -v "Gtk-WARNING\|Theme parsing\|^$" "$DIR/emacs.log" | head -10
