#!/bin/bash
# 在 Xvfb + KWin 里跑一个 Emacs，用来复现/验证 fancy-header-line。
# 用法：harness.sh <init.el> <输出前缀>
set -u
INIT="$1"; OUT="${2:-shot}"
DIR="$(cd "$(dirname "$0")" && pwd)"
export DISPLAY=:99

pkill -x Xvfb 2>/dev/null; pkill -x kwin_x11 2>/dev/null; sleep 1
Xvfb :99 -screen 0 1600x900x24 >"$DIR/xvfb.log" 2>&1 &
sleep 2
kwin_x11 >"$DIR/kwin.log" 2>&1 &
sleep 3
xprop -root _NET_SUPPORTING_WM_CHECK >/dev/null 2>&1 || { echo "!! 没有窗口管理器"; exit 1; }

/opt/emacs-31.1/bin/emacs -Q -l "$INIT" >"$DIR/emacs.log" 2>&1 &
EPID=$!
sleep 6
if ! kill -0 $EPID 2>/dev/null; then echo "!! emacs 已退出"; cat "$DIR/emacs.log"; exit 1; fi
WID=$(wmctrl -l | awk '/GNU Emacs/{print $1; exit}')
echo "emacs=$EPID window=$WID"
eval "$(xdotool getwindowgeometry --shell "$WID")"
echo "geometry: ${X},${Y} ${WIDTH}x${HEIGHT}"

snap () { import -window root "$DIR/${OUT}-$1.png" 2>/dev/null; }
ticks () { awk '{print $14+$15}' /proc/$EPID/stat 2>/dev/null; }
geo () { eval "$(xdotool getwindowgeometry --shell "$WID")"; echo "${X},${Y} ${WIDTH}x${HEIGHT}"; }

# 空闲 5 秒的 CPU 占用（相对一个核）
A=$(ticks); sleep 5; B=$(ticks)
echo "idle cpu = $(awk -v a="$A" -v b="$B" 'BEGIN{printf "%.2f%%", (b-a)/5.0}')"
snap 1

# 分屏：C-x 2
xdotool windowactivate --sync "$WID" 2>/dev/null; sleep 0.5
xdotool key --clearmodifiers ctrl+x; sleep 0.3; xdotool key 2
sleep 1.2; snap 2

# 空白处拖动
PX=$((X + WIDTH/2)); PY=$((Y + 30))
xdotool mousemove $PX $PY; sleep 0.4
xdotool mousedown 1; sleep 0.4
xdotool mousemove $((PX+150)) $((PY+90)); sleep 0.5
xdotool mouseup 1; sleep 1
echo "after-drag: $(geo)"; snap 3
echo "--- emacs log ---"; grep -v "Gtk-WARNING\|Theme parsing\|^$" "$DIR/emacs.log" | head -20
