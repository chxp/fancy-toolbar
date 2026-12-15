#!/bin/sh
# 用真实的 Emacs（Xvfb + KWin）给四套主题各截一条工具栏，拼成 images/themes-live.png。
# 用法：sh dev/build-live.sh        （需要 Xvfb / kwin_x11 / xdotool / wmctrl / ImageMagick）
# 想验证别的倾角：FANCY_ANGLE=40 sh dev/build-live.sh
set -e
cd "$(dirname "$0")/.."

# 会话名与缓冲区名各 218 宽，832 的默认帧连默认推挤间距都放不下：截图时把帧
# 加宽到 130 列（≈1330 像素），间距用默认的 238，看到的就是真实版面。
# 裁剪坐标不再写死，按 harness 打印的窗口几何算：工具栏那一行在客户区顶边
# 往下 27 像素处（菜单栏占掉上面那截），行高 20（16 像素徽章 + 上下各半个 AA）。
for t in slant-right mixed slant-left arrow; do
    # FANCY_SESSION 顶一个假会话名：截图环境里没装 easysession，
    # 不给的话会话名徽章按 predicate 藏起来，图里就看不到它。
    FANCY_THEME="$t" FANCY_SESSION="${FANCY_SESSION-work}" \
        FANCY_GAP="${FANCY_GAP-238}" FANCY_WIDTH="${FANCY_WIDTH-130}" \
        sh dev/x11/harness.sh dev/x11/init-theme.el "live-$t" \
        > "dev/x11/live-$t.log" 2>&1
    geo=$(awk '/^geometry:/{print $2, $3; exit}' "dev/x11/live-$t.log")
    x=${geo%%,*}; rest=${geo#* }; w=${rest%x*}
    y=$(awk '/^geometry:/{print $2}' "dev/x11/live-$t.log" | cut -d, -f2)
    convert "dev/x11/live-$t-1.png" -crop "${w}x20+${x}+$((y + 27))" +repage \
        -resize 150% "dev/out/live-$t.png"
    # harness 只收拾 Xvfb 与 kwin，emacs 留着会占住下一轮的窗口名，
    # 让 wmctrl 抓到上一个窗口（尺寸就是错的），所以这里亲自收掉。
    pkill -x emacs 2>/dev/null || true
    sleep 1
done

montage -background white -tile 1x -geometry +0+0 \
    dev/out/live-slant-right.png dev/out/live-mixed.png \
    dev/out/live-slant-left.png dev/out/live-arrow.png \
    images/themes-live.png

echo "生成完毕：images/themes-live.png（依次 slant-right / mixed / slant-left / arrow）"
