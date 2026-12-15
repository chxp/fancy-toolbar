#!/bin/sh
# 把 dev/out/*.svg 转成 images/ 下的 PNG；需要 inkscape 与 ImageMagick。
# Emacs 用哪个由 EMACS 环境变量决定，默认 PATH 里的 emacs；版本号会画进
# Emacs 按钮的预览图里，所以想要 31.1 的效果就：
#   EMACS=/opt/emacs-31.1/bin/emacs-31.1 sh dev/build-preview.sh
set -e
cd "$(dirname "$0")/.."

"${EMACS:-emacs}" --batch -l dev/render-preview.el
mkdir -p images

for f in dev/out/*.svg; do
    inkscape --export-type=png --export-dpi=288 -o "${f%.svg}.png" "$f" >/dev/null 2>&1
done

# 九种形状纵向排列，留一点间距
montage -background white -tile 1x -gravity west -geometry +0+6 \
    dev/out/01-rounded.png dev/out/02-outline.png dev/out/03-capsule.png \
    dev/out/04-arrow.png dev/out/05-rect.png dev/out/06-tab.png \
    dev/out/07-slant-right.png dev/out/08-slant-left.png dev/out/09-chevron.png \
    images/shapes.png

# 一行模拟工具栏
convert -background white -gravity center +append \
    dev/out/row-1.png dev/out/row-2.png dev/out/row-3.png \
    dev/out/row-4.png dev/out/row-5.png \
    images/toolbar-row.png

# 时钟描边粗细 / 字号对比，第二行是当前默认
montage -background white -tile 1x -gravity west -geometry +10+8 \
    -label 'stroke 4 / font 16' dev/out/clock-w4f16.png \
    -label 'stroke 4 / font 15 (default)' dev/out/clock-w4f15.png \
    -label 'stroke 3 / font 15' dev/out/clock-w3f15.png \
    -label 'stroke 2 / font 15' dev/out/clock-w2f15.png \
    images/clock-widths.png

# Emacs 按钮的三种样式，做成一张带标注的对比图。
# 前两种要在 Emacs 安装目录里找得到 emacs.svg 才会渲染出来；缺哪张就只拼有的。
set --
if [ -f dev/out/emacs-1-icon.png ]; then
    set -- "$@" -label 'icon' dev/out/emacs-1-icon.png
fi
if [ -f dev/out/emacs-2-icon-version.png ]; then
    set -- "$@" -label 'icon-version (default)' dev/out/emacs-2-icon-version.png
fi
set -- "$@" -label 'drawn (built-in)' dev/out/emacs-3-drawn.png

montage -background white -tile 3x1 -gravity north -geometry +20+6 \
    "$@" images/emacs-icon-styles.png

# 默认布局：默认主题是 slant-right，直接拼它那一套部件：
# Emacs 按钮（色块）、会话名、标签页、缓冲区名、推挤空白、链式时钟、
# 最小间距、最小化 / 最大化 / 关闭。预览里的推挤间距用 60 像素（真实默认是 238）。
convert -background white -gravity center +append \
    dev/out/theme-slant-right-emacs-button.png \
    dev/out/theme-slant-right-session-name.png \
    dev/out/theme-slant-right-tab-name.png \
    dev/out/theme-slant-right-buffer-name.png \
    dev/out/theme-slant-right-gap-push.png \
    dev/out/theme-slant-right-clock.png \
    dev/out/theme-slant-right-gap-min.png \
    dev/out/theme-slant-right-min.png \
    dev/out/theme-slant-right-max.png \
    dev/out/theme-slant-right-close.png \
    images/default-layout.png

# 四套主题，一行一套，从上到下：slant-right（默认）、mixed、slant-left、arrow
# 标注只用 ASCII：ImageMagick 的 -label 找不到中文字体。
set --
for t in slant-right mixed slant-left arrow; do
    convert -background white -gravity center +append \
        "dev/out/theme-$t-emacs-button.png" \
        "dev/out/theme-$t-session-name.png" \
        "dev/out/theme-$t-tab-name.png" \
        "dev/out/theme-$t-buffer-name.png" \
        "dev/out/theme-$t-gap-push.png" \
        "dev/out/theme-$t-clock.png" \
        "dev/out/theme-$t-gap-min.png" \
        "dev/out/theme-$t-min.png" \
        "dev/out/theme-$t-max.png" \
        "dev/out/theme-$t-close.png" \
        "dev/out/theme-$t-strip.png"
    set -- "$@" -pointsize 20 -label "$t" "dev/out/theme-$t-strip.png"
done

montage -background white -tile 1x -gravity west -geometry +10+26 \
    "$@" images/themes.png

# 倾角对照：斜切 15° / 30°（默认）/ 45°，箭头 30° / 45°（默认）/ 60°。
# 每行是三块拼在一起的链，接缝处的斜线应该是一条直线。
montage -background white -tile 1x -gravity west -geometry +10+10 \
    -pointsize 20 \
    -label 'slant 15' dev/out/angle-slant-15.png \
    -label 'slant 30 (default)' dev/out/angle-slant-30.png \
    -label 'slant 45' dev/out/angle-slant-45.png \
    -label 'arrow 30' dev/out/angle-arrow-30.png \
    -label 'arrow 45 (default)' dev/out/angle-arrow-45.png \
    -label 'arrow 60' dev/out/angle-arrow-60.png \
    images/angles.png

echo "生成完毕：images/ 下的 shapes、toolbar-row、clock-widths、emacs-icon-styles、default-layout、themes、angles"
