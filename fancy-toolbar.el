;;; fancy-toolbar.el --- 用 SVG 绘制的可定制工具栏徽章  -*- lexical-binding: t; -*-

;; Copyright (C) 2026 chxp

;; Author: chxp
;; Version: 0.7.1
;; Package-Requires: ((emacs "27.1"))
;; Keywords: tools, convenience

;; This file is not part of GNU Emacs.

;; This program is free software; you can redistribute it and/or modify
;; it under the terms of the GNU General Public License as published by
;; the Free Software Foundation, either version 3 of the License, or
;; (at your option) any later version.

;; This program is distributed in the hope that it will be useful,
;; but WITHOUT ANY WARRANTY; without even the implied warranty of
;; MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
;; GNU General Public License for more details.

;; You should have received a copy of the GNU General Public License
;; along with this program.  If not, see <https://www.gnu.org/licenses/>.

;;; Commentary:

;; fancy-toolbar 把工具栏上的「徽章」拆成互不相干的两层：
;;
;;   形状层（shape）——只负责画背景：圆角矩形、双圆边胶囊、右箭头、
;;                     直角块、文件夹标签，返回「文字可用区域」。
;;   内容层（text） ——显示什么文字、什么颜色、多宽，都可以由字符串
;;                     或函数提供；函数形式会在每次刷新时重新求值。
;;
;; 于是「时钟」「当前缓冲区名」「当前标签页」都只是同一个渲染函数的
;; 不同参数组合；想增加一种外观，只需注册一个形状后端。
;;
;; 把好几段徽章画进同一张图，中间用虚线连着，就是「链式徽章」：
;;
;;   (fancy-toolbar-chain-image
;;    '((:text "2026-12-02" :stroke "#4caf50")
;;      (:text "Wed"        :stroke "#ff9800")
;;      (:text "19:20"      :stroke "#2196f3"))
;;    :shape 'outline)
;;
;; 加载即生效：`fancy-toolbar-auto-setup' 默认非 nil，require 之后
;; 会自动套用 `fancy-toolbar-default-setup'（从左到右：Emacs 图标、
;; 会话名、标签页、缓冲区名、链式时钟、窗口按钮）。想自己拼就先把它
;; 设为 nil：
;;
;;   (setq fancy-toolbar-auto-setup nil)
;;   (require 'fancy-toolbar)
;;   (fancy-toolbar-add-clock-chain)
;;   (fancy-toolbar-add-buffer)
;;   (fancy-toolbar-add-tab)
;;   (fancy-toolbar-add-window-buttons)
;;   (fancy-toolbar-mode 1)
;;
;; 会话名默认取 easysession，也能换 activities 的活动名或 tab-bar 的标签页名，
;; 或者干脆给一个自己的函数（见文件里「会话名」一节）：
;;
;;   (setq fancy-toolbar-session-source 'activities)
;;   (fancy-toolbar-add-session :source (lambda () (system-name)))
;;
;; 只要图片、不要工具栏：
;;
;;   (insert-image (fancy-toolbar-image "hello" :shape 'arrow))
;;   (insert-image (fancy-toolbar-image (lambda () (buffer-name))
;;                                      :shape 'capsule :stroke "#2196f3"))
;;
;; 整套版面叫「主题」，一共四个：`slant-right'（默认，右斜平行四边形）、
;; `mixed'（混合圆角矩形）、`slant-left'（左斜平行四边形）、
;; `arrow'（spaceline 风箭头）。换主题只要一行：
;;
;;   (setq fancy-toolbar-theme 'arrow)   ; 要在 require 之前
;;   (require 'fancy-toolbar)
;;
;; 运行中换也可以：M-x fancy-toolbar-load-theme，或
;; (fancy-toolbar-load-theme 'mixed)。自定义主题用
;; `fancy-toolbar-register-theme' 注册，见文件末尾「主题」一节。
;;
;; 斜切与箭头的角度都能调，量法统一为「斜边与竖直方向的夹角」（锐角）：
;;
;;   (setq fancy-toolbar-slant-angle 45)   ; 斜切默认 30°
;;   (setq fancy-toolbar-arrow-angle 30)   ; 箭头默认 45°（尖角 90°）
;;
;; 单个徽章或整套主题想用别的角度，给 :angle 即可：
;; (fancy-toolbar-load-theme 'arrow :angle 35)。
;;
;; GTK3 构建下工具栏是一个真的 GtkToolbar，每个徽章外面套着
;; GtkToolButton，内距、边框、relief、底色全由 GTK 主题的 CSS 决定，
;; elisp 没有接口去改（详见文件末尾「GTK 外观」一节的说明）。本包可以
;; 替你把那段规则写进 GTK 的用户样式表：
;;
;;   (setq fancy-toolbar-gtk-css-manage t)   ; 要在 require 之前
;;   (require 'fancy-toolbar)
;;
;; 或者手动 M-x fancy-toolbar-gtk-css-install。GTK 只在启动时读一次
;; gtk.css，所以写完要重启 Emacs 才看得到效果。

;;; Code:

;; * 依赖

(require 'svg)
(require 'cl-lib)
(require 'subr-x)
;; 工具栏顺序守卫用到 `seq-filter' / `seq-remove'；Emacs 27 上 seq 不保证预加载
(require 'seq)

;; * 自定义变量
;;   所有默认值都在这里，改这里可以整体换风格，不必动代码。

(defgroup fancy-toolbar nil
  "用 SVG 绘制的工具栏徽章。"
  :group 'tool-bar
  :prefix "fancy-toolbar-")

;; ** 版面

(defcustom fancy-toolbar-height 16
  "徽章高度（像素）。
默认 16，与字号相同：上下几乎没有余量，字形正好顶到边缘，
工具栏最紧凑；想要更松的留白再调大。"
  :type 'integer
  :group 'fancy-toolbar)

(defcustom fancy-toolbar-font-size 16
  "徽章文字字号（像素）。
默认 16；字体大而清楚，配合 16 像素的徽章高度最紧凑。"
  :type 'integer
  :group 'fancy-toolbar)

(defcustom fancy-toolbar-font-family nil
  "徽章文字字体族；nil 表示交给 SVG 渲染器决定。"
  :type '(choice (const :tag "由渲染器决定" nil) string)
  :group 'fancy-toolbar)

(defcustom fancy-toolbar-font-weight "bold"
  "徽章文字字重，如 \"bold\"、\"normal\"。"
  :type 'string
  :group 'fancy-toolbar)

(defcustom fancy-toolbar-padding 6
  "文字与徽章边缘之间的左右留白（像素）。"
  :type 'integer
  :group 'fancy-toolbar)

(defcustom fancy-toolbar-radius 8
  "圆角半径（像素）。
默认 8，在 16 像素高度上就是两端半圆。"
  :type 'integer
  :group 'fancy-toolbar)

;; ** 倾斜角度
;;   斜切与箭头这两种形状只有「斜边」一个自由度，用角度比用像素描述更直观：
;;   同一个角度换到别的徽章高度上，观感不变。两处量法完全一致——都是
;;   **斜边与竖直方向的夹角**（也就是锐角、小角，0 < 角度 < 90）。
;;   为什么量竖直方向而不是水平方向：斜边在水平方向只能跨几像素，
;;   而高度固定 16，竖直方向才是那条「短边」，锐角落在它上面才好念。

(defcustom fancy-toolbar-slant-angle 30
  "斜切形状（`slant-right' / `slant-left'）的倾角，单位是度。

量法：斜边与**竖直方向**的夹角（锐角）。斜边在水平方向的跨度
= 徽章高度 × tan(角度)：

  0°      直上直下，看起来就是普通矩形
  30°     16 像素高时跨 9.24 像素（默认，接近 1:2 的斜度）
  45°     16 像素高时跨 16 像素，斜得很明显
  60° 以上 已经接近箭头，通常不必这么大

只在拼接形状上生效，`rounded' / `capsule' 之类不看这个值。单个徽章或
单套主题要对不同角度，用 `fancy-toolbar-image' 的 :angle 覆盖它。"
  :type 'number
  :group 'fancy-toolbar)

(defcustom fancy-toolbar-arrow-angle 45
  "箭头形状（`chevron'）每侧斜边的倾角，单位是度。

量法与斜切一致：斜边与**竖直方向**的夹角（锐角）。尖端的张角是
2 × 角度，所以默认 45 就是 90° 的直角尖，和原版一样；调小（例如 30）
会得到又长又尖的箭头，调大会变成短而钝的箭头。

尖长（水平方向）= 半个徽章高度 × tan(角度)，16 像素高时默认是 8 像素。"
  :type 'number
  :group 'fancy-toolbar)

(defcustom fancy-toolbar-baseline-ratio 0.36
  "文字基线相对字号的下移比例。
基线取「高度的一半 + 比例 × 字号」。0.36 是按中日韩字形（上伸约
0.88 个字号、下沉约 0.12 个字号）算的居中值，在 16 像素高度上
上下各留不到半像素，既不会切掉笔画，也不会把字挤偏。"
  :type 'number
  :group 'fancy-toolbar)

;; ** 主题

(defcustom fancy-toolbar-theme 'slant-right
  "加载时使用哪套版面（主题）。
一套主题就是一个把徽章摆好的函数，注册在 `fancy-toolbar-themes' 里。
内置四套：

  slant-right  实心右斜平行四边形（默认），两侧都斜，分隔线是「/」。
  mixed        混合圆角矩形：Emacs 图标胶囊 + 圆角实心 + 描边胶囊 + 右箭头。
  slant-left   实心左斜平行四边形，两侧都斜，分隔线是「\\」。
  arrow        实心箭头，spaceline 风格，左边凹口接前一块的尖。

想换主题就在 require 之前设：

  (setq fancy-toolbar-theme \\='arrow)
  (require \\='fancy-toolbar)

运行中换用 `fancy-toolbar-load-theme'，它会把旧徽章清干净再重排。
实心三套的斜边角度见 `fancy-toolbar-slant-angle' / `fancy-toolbar-arrow-angle'。"
  :type 'symbol
  :group 'fancy-toolbar)

;; ** 配色

(defcustom fancy-toolbar-background "#FAFAFA"
  "画布底色，也用作描边形状的填充色。
取工具栏的底色可以让徽章圆角之外不露出突兀的方块。"
  :type 'color
  :group 'fancy-toolbar)

(defcustom fancy-toolbar-fill "#4caf50"
  "实心形状的默认填充色。"
  :type 'color
  :group 'fancy-toolbar)

(defcustom fancy-toolbar-stroke "#4caf50"
  "描边形状的默认描边颜色。"
  :type 'color
  :group 'fancy-toolbar)

(defcustom fancy-toolbar-stroke-width 4
  "描边形状的默认描边宽度（像素）。"
  :type 'integer
  :group 'fancy-toolbar)

(defcustom fancy-toolbar-text-color "#FFFFFF"
  "实心形状上的默认文字颜色。"
  :type 'color
  :group 'fancy-toolbar)

(defcustom fancy-toolbar-outline-text-color "#333333"
  "描边形状（浅底）上的默认文字颜色。"
  :type 'color
  :group 'fancy-toolbar)

(defcustom fancy-toolbar-solid-colors
  '((emacs . "#855CD6")
    (session . "#2196f3")
    (tab . "#2196f3")
    (buffer . "#4caf50")
    (date . "#4caf50")
    (weekday . "#ff9800")
    (time . "#2196f3")
    (control . "#8a8a8a")
    (control-min . "#a3a3a3")
    (control-max . "#8a8a8a")
    (control-close . "#6b6b6b"))
  "实心主题（slant-right / slant-left / arrow）的配色。
取值与 `mixed` 主题同源，只是从「描边 + 浅底」换成「整块实底 + 白字」：
Emacs 徽章沿用 Emacs 紫，会话名与时间同是蓝，缓冲区与日期是绿、星期橙、
窗口按钮灰。

会话名默认给蓝色（#2196f3），和标签页徽章同色——单标签页时标签页徽章
隐藏，会话名就是蓝色；多标签页时两块蓝相邻，接缝自然看不出来，想让它们
分开就给某一块单独换色。

键依次是：emacs、session、tab、buffer、date、weekday、time、control，另加
三个窗口按钮各自的灰（control-min / control-max / control-close，浅 → 深，
好让三个紧挨着的按钮分得清；缺省时退回 control）。

单个主题想改色，不用动这里，给 `fancy-toolbar-load-theme' 传同名键即可：

  (fancy-toolbar-load-theme \\='arrow :buffer \"#2e7d32\")"
  :type '(alist :key-type symbol :value-type color)
  :group 'fancy-toolbar)

;; ** 链式徽章

(defcustom fancy-toolbar-chain-gap 12
  "链式徽章中相邻两段的间距（像素）。
这段间隙里会画一条虚线，把两段串起来。"
  :type 'integer
  :group 'fancy-toolbar)

(defcustom fancy-toolbar-chain-link-color "#888888"
  "链式徽章连接虚线的颜色。"
  :type 'color
  :group 'fancy-toolbar)

(defcustom fancy-toolbar-chain-link-width 2
  "链式徽章连接虚线的粗细（像素）。"
  :type 'integer
  :group 'fancy-toolbar)

(defcustom fancy-toolbar-chain-link-dash "4 2"
  "链式徽章连接虚线的样式，写法同 SVG 的 `stroke-dasharray'。
必须写成字符串，如 \"4 2\"；写成 (\"4\" \"2\") 这样的列表会被
序列化成非法的 \"(4 2)\"，虚线就退化成实线了。nil 表示画实线。"
  :type '(choice (const :tag "实线" nil) string)
  :group 'fancy-toolbar)

(defcustom fancy-toolbar-clock-formats '("%Y-%m-%d" "%a" "%H:%M")
  "链式时钟三段的 `format-time-string' 格式，依次是日期、星期、时间。"
  :type '(repeat string)
  :group 'fancy-toolbar)

(defcustom fancy-toolbar-clock-colors '("#4caf50" "#ff9800" "#2196f3")
  "链式时钟三段的描边色，依次是日期、星期、时间。"
  :type '(repeat color)
  :group 'fancy-toolbar)

(defcustom fancy-toolbar-clock-font-size 15
  "时钟徽章的字号（像素），默认比 `fancy-toolbar-font-size' 小一号。
16 像素高的胶囊配 16 号字正好顶到上下边，字形会被切掉半个像素；
15 号字上下各留一点余量。只影响 `clock' 这个键（`fancy-toolbar-add-clock'
与 `fancy-toolbar-add-clock-chain'），其他徽章仍用全局字号。"
  :type 'integer
  :group 'fancy-toolbar)

;; ** 文本度量

(defcustom fancy-toolbar-ascii-width-ratio 0.62
  "西文字符宽度与字号的比例，用于估算文字总宽。"
  :type 'number
  :group 'fancy-toolbar)

(defcustom fancy-toolbar-wide-width-ratio 1.0
  "全角字符（中日韩等）宽度与字号的比例，用于估算文字总宽。"
  :type 'number
  :group 'fancy-toolbar)

(defcustom fancy-toolbar-width-function nil
  "自定义文字宽度测量函数；nil 表示用 `fancy-toolbar-string-width'。
函数接收 (STRING FONT-SIZE)，返回像素宽度。"
  :type '(choice (const :tag "内置估算" nil) function)
  :group 'fancy-toolbar)

(defcustom fancy-toolbar-max-chars 18
  "徽章文字最多显示的字符数，超出部分用省略号代替。"
  :type 'integer
  :group 'fancy-toolbar)

;; ** 行为

;; *** 图标目录（只管窗口按钮）
;;   默认一个图标都不读：窗口三键直接用字形画成胶囊，不用操心打包时
;;   漏带 svg，也不用猜用户的图标目录在哪。想要真图标就自己指定目录。

(defcustom fancy-toolbar-icon-directory nil
  "窗口按钮的图标目录；nil 表示不用图标，由包自绘字形胶囊。

目录里按 `fancy-toolbar--window-buttons' 给的文件名找 c-min.svg /
c-max.svg / c-close.svg（PNG 也行）。缺哪个文件，那个按钮退回字形
（—、+、×），不报错。

因为 `fancy-toolbar-auto-setup' 在 require 时就把徽章建好了，这项要在
require 之前设；事后改的话先改再调 `fancy-toolbar-default-setup' 重建。"
  :type '(choice (const :tag "包自绘" nil) directory)
  :group 'fancy-toolbar)

(defvar fancy-toolbar--icon-directory-warned nil
  "已经提示过图标目录不存在；避免每次刷新都往回显区刷同一条。")

(defun fancy-toolbar--icon-directory (&optional override)
  "返回窗口按钮实际使用的图标目录（绝对路径）；nil 表示自绘。
OVERRIDE 非空时优先（相对路径按 `default-directory' 展开），否则取
`fancy-toolbar-icon-directory'。指定的目录不存在时提示一次并返回 nil。"
  (let ((dir (or override fancy-toolbar-icon-directory)))
    (cond
     ((null dir) nil)
     ((file-directory-p (expand-file-name dir)) (expand-file-name dir))
     (t
      (unless fancy-toolbar--icon-directory-warned
        (setq fancy-toolbar--icon-directory-warned t)
        (message "fancy-toolbar: 图标目录 %s 不存在，窗口按钮改用字形兜底"
                 (expand-file-name dir)))
      nil))))

(defcustom fancy-toolbar-button-margin 0
  "徽章之间的按钮留白（像素），开启模式时写入 `tool-bar-button-margin'。
默认 0，让徽章紧挨着排；喜欢松一点可以调大。"
  :type 'integer
  :group 'fancy-toolbar)

(defcustom fancy-toolbar-style 'image
  "工具栏显示样式，开启模式时写入 `tool-bar-style'。
徽章文字已经画进图片里，所以默认 `image'，不再额外显示文字。"
  :type '(choice (const :tag "只显示图片" image)
                 (const :tag "图片与文字" both)
                 (const :tag "只显示文字" text))
  :group 'fancy-toolbar)

(defcustom fancy-toolbar-refresh-interval 20
  "动态徽章的刷新间隔（秒）。"
  :type 'number
  :group 'fancy-toolbar)

(defcustom fancy-toolbar-reset-on-mode-change t
  "非 nil 时每次切换 major mode 都清空并重建 `tool-bar-map'。
这能挡住 major mode 与第三方包往工具栏塞按钮，但也会移除它们的按钮。"
  :type 'boolean
  :group 'fancy-toolbar)

;; * 内部工具
;;   只做纯计算，不碰工具栏状态。

;; ** 文本处理

(defun fancy-toolbar-truncate (string max-chars)
  "把 STRING 截断到 MAX-CHARS 个字符，超出部分换成省略号。"
  (if (and (integerp max-chars)
           (> max-chars 0)
           (> (length string) max-chars))
      (concat (substring string 0 (1- max-chars)) "…")
    string))

(defun fancy-toolbar-string-width (string &optional font-size)
  "估算 STRING 在 FONT-SIZE 字号下的像素宽度。
西文按 `fancy-toolbar-ascii-width-ratio'、全角按
`fancy-toolbar-wide-width-ratio' 逐字累加，不做字距微调。"
  (let ((size (or font-size fancy-toolbar-font-size))
        (total 0.0))
    (dolist (char (string-to-list string))
      (setq total (+ total (if (> (char-width char) 1)
                               fancy-toolbar-wide-width-ratio
                             fancy-toolbar-ascii-width-ratio))))
    (ceiling (* size total))))

(defun fancy-toolbar--resolve-text (text)
  "把 TEXT 解析成字符串；函数形式会先求值，nil 视作空串。"
  (cond ((functionp text) (or (funcall text) ""))
        ((stringp text) text)
        ((null text) "")
        (t (format "%s" text))))

;; ** 参数合并

(defun fancy-toolbar--defaults (args defaults)
  "用 DEFAULTS 补齐 ARGS 中缺失的键，返回新的 plist。
ARGS 在前，因此同名键以调用者给出的值为准。"
  (append args
          (cl-loop for (key value) on defaults by #'cddr
                   unless (plist-member args key)
                   append (list key value))))

(defun fancy-toolbar--plist-delete (plist keys)
  "返回删掉 KEYS 中所有键之后的 PLIST。
用于把只属于某一层的参数挑出去，别让它们漏到下一层。"
  (cl-loop for (key value) on plist by #'cddr
           unless (memq key keys)
           append (list key value)))

(defun fancy-toolbar--shape-pad (value spec)
  "计算形状的额外留白。VALUE 可以是数字，也可以是接收 SPEC 的函数。"
  (cond ((functionp value) (funcall value spec))
        ((numberp value) value)
        (t 0)))

;; * 形状后端
;;   一个形状 = 一段画背景的代码 + 左右额外留白 + 默认配色。

;; ** 后端协议
;;   绘制函数签名为 (SVG SPEC)：在 SVG 上画好背景，返回文字区域
;;   (X . WIDTH)。渲染核心只依赖这个返回值来居中文字，因此新形状
;;   可以是任意轮廓（箭头、标签、斜切、甚至不规则多边形）。

(defun fancy-toolbar--stroke-inset (spec)
  "描边形状为让描边不越界而需要的内缩量（描边宽度的一半）。
SPEC 是渲染规格 plist。"
  (/ (float (or (plist-get spec :stroke-width) 0)) 2.0))

(defun fancy-toolbar--arrow-pad (spec)
  "箭头形状右侧为箭头预留的宽度。SPEC 是渲染规格 plist。"
  (* 0.5 (float (plist-get spec :h))))

(defun fancy-toolbar--solid-defaults ()
  "实心形状的默认配色：实底 + 白字。"
  (list :fill fancy-toolbar-fill
        :text-color fancy-toolbar-text-color))

(defun fancy-toolbar--outline-defaults ()
  "描边形状的默认配色：工具底色 + 深色字。"
  (list :fill fancy-toolbar-background
        :stroke fancy-toolbar-stroke
        :text-color fancy-toolbar-outline-text-color))

;; ** 内置形状

;; *** 圆角矩形 rounded

(defun fancy-toolbar--draw-rounded (svg spec)
  "在 SVG 上绘制实心圆角矩形，返回文字区域。
SPEC 是渲染核心准备好的规格 plist（:w、:h、:radius、:fill 等）。
:dx 是绘制起点，链式徽章靠它把多段拼进同一张图。"
  (let ((width (plist-get spec :w))
        (height (plist-get spec :h))
        (radius (plist-get spec :radius))
        (dx (or (plist-get spec :dx) 0)))
    (svg-rectangle svg dx 0 width height
                   :rx radius :ry radius
                   :fill (plist-get spec :fill))
    (cons dx width)))

;; *** 描边圆角矩形 outline

(defun fancy-toolbar--draw-outline (svg spec)
  "在 SVG 上绘制带描边的圆角矩形，返回文字区域。
SPEC 同上。"
  (let* ((width (plist-get spec :w))
         (height (plist-get spec :h))
         (dx (or (plist-get spec :dx) 0))
         (stroke-width (float (or (plist-get spec :stroke-width) 0)))
         (inset (/ stroke-width 2.0))
         (radius (max 0 (- (plist-get spec :radius) inset))))
    (svg-rectangle svg (+ dx inset) inset
                   (- width stroke-width) (- height stroke-width)
                   :rx radius :ry radius
                   :fill (plist-get spec :fill)
                   :stroke (plist-get spec :stroke)
                   :stroke-width stroke-width)
    (cons dx width)))

;; *** 双圆边胶囊 capsule

(defun fancy-toolbar--draw-capsule (svg spec)
  "在 SVG 上绘制两端为半圆的胶囊（双圆边型），返回文字区域。
SPEC 是渲染规格 plist，真正决定外形的是 :h 与 :stroke-width。"
  (let* ((width (plist-get spec :w))
         (height (plist-get spec :h))
         (dx (or (plist-get spec :dx) 0))
         (stroke-width (float (or (plist-get spec :stroke-width) 0)))
         (inset (/ stroke-width 2.0))
         (radius (/ (- height stroke-width) 2.0)))
    (svg-rectangle svg (+ dx inset) inset
                   (- width stroke-width) (- height stroke-width)
                   :rx radius :ry radius
                   :fill (plist-get spec :fill)
                   :stroke (plist-get spec :stroke)
                   :stroke-width stroke-width)
    (cons dx width)))

;; *** 右箭头 arrow

(defun fancy-toolbar--draw-arrow (svg spec)
  "在 SVG 上绘制左圆角、右箭头的块，返回文字区域（不含箭头）。
SPEC 是渲染规格 plist；箭头尖端宽度固定为半个徽章高度。"
  (let* ((width (float (plist-get spec :w)))
         (height (float (plist-get spec :h)))
         (dx (or (plist-get spec :dx) 0))
         (fill (plist-get spec :fill))
         (tip (/ height 2.0))
         (body (- width tip))
         (radius (min (float (plist-get spec :radius)) (/ height 2.0))))
    ;; 主体：先画四角圆矩形，再把右半边补成直角
    (svg-rectangle svg dx 0 body height
                   :rx radius :ry radius
                   :fill fill)
    (svg-rectangle svg (+ dx radius) 0 (- body radius) height :fill fill)
    ;; 箭头
    (svg-polygon svg (list (cons (+ dx body) 0)
                           (cons (+ dx width) (/ height 2.0))
                           (cons (+ dx body) height))
                 :fill fill)
    (cons dx body)))

;; *** 斜切与箭头：左右两侧都斜的形状
;;   工具栏上每块徽章是一张独立的图，图的右边界就是下一块的左边界，
;;   谁也没法盖到谁的上面去。所以「/」「\」「>」这些斜边只能由相邻两块
;;   各画一半：接缝正好压在画布边界上，本块画左邻那一半三角、右邻画
;;   本块那一半三角，两块拼起来才是一条完整的斜线，中间不会夹一条
;;   背景色的缝。
;;
;;   三角用什么颜色？`:join-left' / `:join-right'。渲染核心按工具栏的
;;   实际顺序找出左右邻居，把它们的颜色注进来（见
;;   `fancy-toolbar--join-left'）。邻居不是同族色块（占位块、图标）时
;;   颜色是 nil，那个三角干脆不画——画布底色留着，正好就是工具栏的
;;   底色，于是组与组之间、行尾看到的是一条干净的斜边。
;;
;;   唯一的例外是整行最左的那块：`:flat-left' 非 nil 时左边画直角，
;;   贴满窗口左沿。Emacs 徽章就是这一块。
;;
;;   实现上只有两件东西：**一个矩形**和**贴在两侧的三角形**。
;;   角度（`fancy-toolbar-slant-angle' / `fancy-toolbar-arrow-angle'）唯一
;;   决定的就是三角形的水平跨度，别的坐标一概不动——这也是为什么两套形状
;;   都按角度而不是像素来描述：换个徽章高度，观感不变。

(defconst fancy-toolbar--pi 3.141592653589793
  "圆周率。自己存一份，省得操心 `float-pi' 有没有被加载。")

(defun fancy-toolbar-angle-run (angle &optional height)
  "把倾角 ANGLE（度）换算成斜边在水平方向的跨度（像素）。
ANGLE 量的是斜边与竖直方向的夹角（锐角，也就是小角），跨度为
HEIGHT × tan(ANGLE)；HEIGHT 缺省取 `fancy-toolbar-height'。

  (fancy-toolbar-angle-run 30 16)   ; => 9.24
  (fancy-toolbar-angle-run 45 16)   ; => 16.0

自定义形状想画斜边时可以直接用它，不必自己算三角函数。角度会被夹到
0..89 之间：0 就是直上直下，90 会让 tan 发散。结果保留两位小数——像素
级的精度够用，顺便让写进 SVG 的坐标短一点、也方便测试比对。"
  (let ((height (float (or height fancy-toolbar-height)))
        (angle (max 0 (min 89 (float angle)))))
    ;; 注意 `round' 带第二个参数时返回的是「商取整」后的值，不是乘回去的
    ;; 数，所以这里自己乘回 100 再除。
    (/ (float (round (* 100 (tan (* angle (/ fancy-toolbar--pi 180.0)))
                       height)))
       100.0)))

(defun fancy-toolbar--shape-angle (spec)
  "SPEC 里解析好的倾角（度）；没给就是 0，也就是完全不斜。"
  (float (or (plist-get spec :angle) 0.0)))

(defun fancy-toolbar--slant-width (spec)
  "斜边在水平方向的跨度（像素）= 高度 × tan(:angle)。
两块拼在一起时这条斜线跨在接缝上，每张画布里只看得见一半；
自己收口时整条都落在本块画布里。"
  (fancy-toolbar-angle-run (fancy-toolbar--shape-angle spec)
                           (plist-get spec :h)))

(defun fancy-toolbar--slant-pad (spec)
  "斜切形状左右各让出的留白（半个跨度），免得字形压到斜边上。"
  (/ (fancy-toolbar--slant-width spec) 2.0))

(defun fancy-toolbar--draw-slant (svg spec direction)
  "绘制左右两侧都斜切的实心平行四边形，返回文字区域。
DIRECTION 为 `right' 时分隔线是「/」，为 `left' 时是「\\」。

画法就是「一个矩形 + 两侧各贴一个三角」，角度只改三角的跨度：

  1. 先把整块矩形铺满；
  2. 左侧贴一个三角，右侧贴一个三角，把两侧的角「切」出来；
  3. 三角的颜色：有邻居就是邻居的颜色（视觉上等于它伸过来那半个斜边，
     本块让出去半边），没有邻居就涂画布底色 —— 于是行尾、占位块旁边
     看到的是一条完整的斜边，不会留一截竖边。

三角贴多大，取决于这一侧有没有邻居：接缝那边只贴半个（宽 half = 跨度/2、
高 half-h），另外半个在邻居的画布上，两块拼起来才是完整的一条斜线；
自己收口的那一侧贴满（宽 = 跨度、高 = 整块），否则会留下一个直角缺口。

`:flat-left' 非 nil 表示左边已经没有徽章（整行第一块），左侧不贴三角，
矩形直接贴住窗口左沿。"
  (let* ((width (float (plist-get spec :w)))
         (height (float (plist-get spec :h)))
         (dx (float (or (plist-get spec :dx) 0)))
         (fill (plist-get spec :fill))
         (canvas (or (plist-get spec :background) fancy-toolbar-background))
         (slant (fancy-toolbar--slant-width spec))
         (half (/ slant 2.0))
         (mid (/ height 2.0))
         (left-join (plist-get spec :join-left))
         (right-join (plist-get spec :join-right))
         (flat (plist-get spec :flat-left))
         (slash (eq direction 'right))
         (x1 (+ dx width))
         ;; 接缝那侧半个三角；自己收口那侧整条斜边
         (left-k (if left-join half slant))
         (left-v (if left-join mid height))
         (right-k (if right-join half slant))
         (right-v (if right-join mid height)))
    ;; 1. 主体：一整块矩形。斜角靠下面的三角「切」出来，不用拼多边形，
    ;;    所以换角度时只有三角的跨度在变。
    (svg-rectangle svg dx 0 width height :fill fill)
    ;; 2. 左侧三角：/ 切左上角（竖边在上），\ 切左下角（竖边在下）
    (unless flat
      (svg-polygon svg
                   (if slash
                       (list (cons dx 0.0) (cons (+ dx left-k) 0.0)
                             (cons dx left-v))
                     (list (cons dx (- height left-v)) (cons dx height)
                           (cons (+ dx left-k) height)))
                   :fill (or left-join canvas)))
    ;; 3. 右侧三角：/ 切右下角，\ 切右上角
    (svg-polygon svg
                 (if slash
                     (list (cons x1 (- height right-v)) (cons x1 height)
                           (cons (- x1 right-k) height))
                   (list (cons (- x1 right-k) 0.0) (cons x1 0.0)
                         (cons x1 right-v)))
                 :fill (or right-join canvas))
    (cons (+ dx half) (- width slant))))

(defun fancy-toolbar--chevron-tip (spec)
  "箭头的尖长（像素）：半个徽章高度 × tan(:angle)。
默认角度 45° 时正好是半个徽章高度，也就是 90° 的直角尖。"
  (fancy-toolbar-angle-run (fancy-toolbar--shape-angle spec)
                           (/ (float (or (plist-get spec :h)
                                         fancy-toolbar-height))
                              2.0)))

(defun fancy-toolbar--draw-chevron (svg spec)
  "绘制 spaceline 风格的箭头块，返回文字区域。

同样只有两件东西：一整块矩形 + 左端一个凹口三角 + （收尖时）右端两个
角三角。角度只改三角的跨度（`fancy-toolbar-arrow-angle'）。

左端永远是凹进去的缺口，用 :join-left 的颜色填满，正好接上前一块伸出来
的尖；没有可填的颜色（挨着占位块）时涂画布底色，看起来仍是凹进去的。

右端要不要自己收尖，取决于后面还有没有块（SPEC 的 :join-right）：

  后面还有块 —— 右边留成竖直边，让下一块的凹口把它补成「>」尖。
     两块的分界线因此正好是 (w,0) → (w+tip,半高) → (w,h)，
     上下两端严丝合缝，中间不会夹一条背景色的缝。
  后面没有块 —— 把右上、右下两个角切掉，自己收尖。

`:flat-left' 非 nil（整行第一块）时左边画直角，不挖缺口。"
  (let* ((width (float (plist-get spec :w)))
         (height (float (plist-get spec :h)))
         (dx (float (or (plist-get spec :dx) 0)))
         (fill (plist-get spec :fill))
         (canvas (or (plist-get spec :background) fancy-toolbar-background))
         (tip (fancy-toolbar--chevron-tip spec))
         (mid (/ height 2.0))
         (join (plist-get spec :join-left))
         (flat (plist-get spec :flat-left))
         (tail (not (plist-get spec :join-right)))
         (x1 (+ dx width)))
    ;; 1. 主体矩形
    (svg-rectangle svg dx 0 width height :fill fill)
    ;; 2. 左端凹口：一个顶点朝右的三角，颜色由左邻决定
    (unless flat
      (svg-polygon svg
                   (list (cons dx 0.0) (cons (+ dx tip) mid) (cons dx height))
                   :fill (or join canvas)))
    ;; 3. 右端收尖：把上下两个角三角切掉，斜边就在 (w,半高) 交汇
    (when tail
      (svg-polygon svg
                   (list (cons x1 0.0) (cons (- x1 tip) 0.0) (cons x1 mid))
                   :fill canvas)
      (svg-polygon svg
                   (list (cons x1 height) (cons (- x1 tip) height)
                         (cons x1 mid))
                   :fill canvas))
    (cons (+ dx tip) (- width (* 2 tip)))))

;; *** 直角块 rect
(defun fancy-toolbar--draw-rect (svg spec)
  "在 SVG 上绘制直角矩形，返回文字区域。
SPEC 同上。"
  (let ((width (plist-get spec :w))
        (height (plist-get spec :h))
        (dx (or (plist-get spec :dx) 0)))
    (svg-rectangle svg dx 0 width height :fill (plist-get spec :fill))
    (cons dx width)))

;; *** 文件夹标签 tab

(defun fancy-toolbar--draw-tab (svg spec)
  "在 SVG 上绘制上方圆角、下方直角的标签块，返回文字区域。
SPEC 同上。"
  (let ((width (plist-get spec :w))
        (height (plist-get spec :h))
        (dx (or (plist-get spec :dx) 0))
        (radius (plist-get spec :radius))
        (fill (plist-get spec :fill)))
    (svg-rectangle svg dx 0 width height
                   :rx radius :ry radius :fill fill)
    (svg-rectangle svg dx radius width (- height radius) :fill fill)
    (cons dx width)))

;; ** 形状表

(defvar fancy-toolbar-shapes
  `((rounded
     :draw fancy-toolbar--draw-rounded
     :defaults fancy-toolbar--solid-defaults)
    (outline
     :draw fancy-toolbar--draw-outline
     :pad-left fancy-toolbar--stroke-inset
     :pad-right fancy-toolbar--stroke-inset
     :defaults fancy-toolbar--outline-defaults)
    (capsule
     :draw fancy-toolbar--draw-capsule
     :pad-left fancy-toolbar--stroke-inset
     :pad-right fancy-toolbar--stroke-inset
     :defaults fancy-toolbar--outline-defaults)
    (arrow
     :draw fancy-toolbar--draw-arrow
     :pad-right fancy-toolbar--arrow-pad
     :defaults fancy-toolbar--solid-defaults)
    (slant-right
     :draw (lambda (svg spec) (fancy-toolbar--draw-slant svg spec 'right))
     :pad-left fancy-toolbar--slant-pad
     :pad-right fancy-toolbar--slant-pad
     :angle fancy-toolbar-slant-angle
     :join t
     :defaults fancy-toolbar--solid-defaults)
    (slant-left
     :draw (lambda (svg spec) (fancy-toolbar--draw-slant svg spec 'left))
     :pad-left fancy-toolbar--slant-pad
     :pad-right fancy-toolbar--slant-pad
     :angle fancy-toolbar-slant-angle
     :join t
     :defaults fancy-toolbar--solid-defaults)
    (chevron
     :draw fancy-toolbar--draw-chevron
     :pad-left fancy-toolbar--chevron-tip
     :pad-right fancy-toolbar--chevron-tip
     :angle fancy-toolbar-arrow-angle
     :join t
     :defaults fancy-toolbar--solid-defaults)
    (rect
     :draw fancy-toolbar--draw-rect
     :defaults fancy-toolbar--solid-defaults)
    (tab
     :draw fancy-toolbar--draw-tab
     :defaults fancy-toolbar--solid-defaults))
  "内置形状表，键为形状名，值为属性列表。
:draw 是绘制函数 (SVG SPEC)，返回文字区域 (X . WIDTH)；
:pad-left 与 :pad-right 是额外留白，数字或接收 SPEC 的函数；
:defaults 是返回默认渲染参数 plist 的函数；
:angle 是默认倾角（度），可以写数字，也可以写变量名（如
`fancy-toolbar-slant-angle'），每次渲染时现取值，所以用户改 defcustom
立刻生效；`:angle' 缺省时视为 0（不斜）；
:join 非 nil 表示这块徽章要和邻居拼在一起（斜切、箭头）：装到工具栏上时
由 `fancy-toolbar--join-left' / `--join-right' 算出两侧邻居的颜色并注入
:join-left / :join-right，另由 `--flat-left' 注入「是否行首」。")

(defun fancy-toolbar--default-angle (shape-name)
  "SHAPE-NAME 的默认倾角（度）：取形状表里的 :angle。
:angle 可以写数字，也可以写变量名；都没有时为 0。"
  (let ((angle (plist-get (alist-get shape-name fancy-toolbar-shapes) :angle)))
    (cond ((numberp angle) (float angle))
          ;; nil 也是 symbol，且 `boundp' 对它返回 t，得先挡掉
          ((and angle (symbolp angle) (boundp angle))
           (float (or (symbol-value angle) 0.0)))
          (t 0.0))))

(defun fancy-toolbar-register-shape (name &rest args)
  "注册（或替换）名为 NAME 的形状后端。
ARGS 见 `fancy-toolbar-shapes'。返回 NAME。"
  (declare (indent 1))
  (setf (alist-get name fancy-toolbar-shapes) args)
  name)

;; * 渲染核心

(defun fancy-toolbar--svg-image (svg width height)
  "把 SVG 转成 image 对象，尺寸为 WIDTH×HEIGHT。
`svg-print' 会在每个子节点前插入一个空格，对 `<text>' 来说就是
多出一个前导空格，会让居中的文字整体左移。这里把它删掉。"
  (let ((xml (with-temp-buffer
               (svg-print svg)
               (buffer-string))))
    (create-image (replace-regexp-in-string "\\(<text[^>]*>\\) " "\\1" xml)
                  'svg t :ascent 'center :width width :height height)))

(defun fancy-toolbar--draw-text (svg text spec box)
  "把 TEXT 按 SPEC 画到 SVG 的 BOX 区域。
BOX 由形状后端返回，形式为 (X . WIDTH)。"
  (unless (string-empty-p text)
    (let* ((height (float (plist-get spec :h)))
           (size (float (plist-get spec :font-size)))
           (padding (float (plist-get spec :padding)))
           (align (plist-get spec :align))
           (x (if (eq align 'left)
                  (+ (car box) padding)
                (+ (car box) (/ (float (cdr box)) 2.0))))
           (y (+ (/ height 2.0) (* size fancy-toolbar-baseline-ratio)))
           (attrs (list :x x :y y
                        :fill (plist-get spec :text-color)
                        :font-size size
                        :font-weight (plist-get spec :font-weight)
                        :text-anchor (if (eq align 'left) "start" "middle")))
           (family (plist-get spec :font-family)))
      (when family
        (setq attrs (append attrs (list :font-family family))))
      (apply #'svg-text svg text attrs))))

(defvar fancy-toolbar--render-join-left nil
  "渲染时注入的「左邻徽章颜色」。
`fancy-toolbar--install' 在生成图片时把它绑成邻居的颜色，斜切与箭头形状
据此把切掉的三角补齐。单独调用 `fancy-toolbar-image' 时它是 nil，
三角不填，露出画布底色（也就是工具栏底色）。")

(defvar fancy-toolbar--render-join-right nil
  "渲染时注入的「右邻徽章颜色」；nil 表示右边没有可拼的邻居。
斜切形状据此决定右边缘是「接缝那半个斜边」还是「整条斜边」，
箭头形状据此决定「自己收尖」还是「把尖留给下一块的凹口」。")

(defvar fancy-toolbar--render-flat-left nil
  "渲染时注入：这块徽章左边是否已经没有别的徽章（整行最左）。
为 t 时斜切与箭头形状把左边画成直角，正好贴住窗口左沿。")

(defun fancy-toolbar--spec (text args)
  "把 TEXT 与 ARGS 解析成渲染规格，返回 (LABEL . SPEC)。
LABEL 是截断后的文字；SPEC 已按文字宽度算好 :w，并带上解析好的
形状后端 `:backend'，可直接交给形状绘制函数，也可改 :dx 后拼进大图。"
  (let* ((shape-name (or (plist-get args :shape) 'rounded))
         (shape (or (alist-get shape-name fancy-toolbar-shapes)
                    (error "未知的徽章形状：%S" shape-name)))
         (defaults (let ((fn (plist-get shape :defaults)))
                     (and (functionp fn) (funcall fn))))
         (opt (lambda (key fallback)
                (let ((value (plist-get args key)))
                  (if (null value)
                      (or (plist-get defaults key) fallback)
                    value))))
         (height (funcall opt :height fancy-toolbar-height))
         (font-size (funcall opt :font-size fancy-toolbar-font-size))
         (font-family (funcall opt :font-family fancy-toolbar-font-family))
         (font-weight (funcall opt :font-weight fancy-toolbar-font-weight))
         (padding (funcall opt :padding fancy-toolbar-padding))
         (radius (funcall opt :radius fancy-toolbar-radius))
         (angle (if (plist-member args :angle)
                    (float (plist-get args :angle))
                  (fancy-toolbar--default-angle shape-name)))
         (stroke-width (funcall opt :stroke-width fancy-toolbar-stroke-width))
         (fill (funcall opt :fill fancy-toolbar-fill))
         (stroke (funcall opt :stroke fancy-toolbar-stroke))
         (text-color (funcall opt :text-color fancy-toolbar-text-color))
         (canvas (funcall opt :background fancy-toolbar-background))
         (max-chars (funcall opt :max-chars fancy-toolbar-max-chars))
         (align (or (plist-get args :align) 'center))
         ;; 显式给了 :join-left（哪怕是 nil）就以调用者为准，否则取渲染
         ;; 核心注入的邻居颜色。两者的区别很重要：nil 表示「画直角」。
         (join-left (if (plist-member args :join-left)
                        (plist-get args :join-left)
                      fancy-toolbar--render-join-left))
         (join-right (if (plist-member args :join-right)
                         (plist-get args :join-right)
                       fancy-toolbar--render-join-right))
         (flat-left (if (plist-member args :flat-left)
                        (plist-get args :flat-left)
                      fancy-toolbar--render-flat-left))
         (label (fancy-toolbar-truncate (fancy-toolbar--resolve-text text)
                                        max-chars))
         (spec (list :w 0 :h height :radius radius :align align
                     :fill fill :stroke stroke :stroke-width stroke-width
                     :padding padding :background canvas :dx 0
                     :angle angle
                     :join-left join-left :join-right join-right
                     :flat-left flat-left
                     :backend shape
                     :font-size font-size :font-family font-family
                     :font-weight font-weight :text-color text-color))
         (lead (fancy-toolbar--shape-pad (plist-get shape :pad-left) spec))
         (trail (fancy-toolbar--shape-pad (plist-get shape :pad-right) spec))
         (text-width (funcall (or fancy-toolbar-width-function
                                  #'fancy-toolbar-string-width)
                              label font-size))
         (content-width (max (or (plist-get args :min-width) 0)
                             (+ text-width (* 2 padding))))
         (width (round (or (plist-get args :width)
                           (+ lead content-width trail)))))
    (plist-put spec :w width)
    (cons label spec)))

(defun fancy-toolbar-image (text &rest args)
  "把 TEXT 渲染成一张可放进工具栏的图片。
TEXT 可以是字符串，也可以是返回字符串的函数（每次刷新时求值）。

ARGS 是属性列表，未给出时取对应的 `fancy-toolbar-' 变量默认值：

  :shape        形状名，见 `fancy-toolbar-shapes'，默认 `rounded'。
  :height       徽章高度（像素）。
  :font-size    字号（像素）。
  :font-family  字体族，nil 表示由渲染器决定。
  :font-weight  字重。
  :padding      文字左右留白（像素）。
  :radius       圆角半径（像素）。
  :fill         徽章填充色。
  :stroke       描边颜色。
  :stroke-width 描边宽度（像素）。
  :text-color   文字颜色。
  :background   画布底色，建议与工具栏底色一致。
  :max-chars    最多显示多少个字符。
  :min-width    徽章最小宽度。
  :width        徽章固定总宽度，给出后不再按文字自适应。
  :align        `center'（默认）或 `left'。
  :angle        倾角（度），只对斜切与箭头这类拼接形状有意义：量的是斜边
                与竖直方向的夹角（锐角），跨度 = 高度 × tan(角度)。
                缺省取该形状在 `fancy-toolbar-shapes' 里的 `:angle'
                （斜切是 `fancy-toolbar-slant-angle'、箭头是
                `fancy-toolbar-arrow-angle'）。
  :join-left    左邻徽章的颜色，拼接形状用它补左半个三角；nil 留白。
  :join-right   右邻徽章的颜色，补右半个三角；nil 自己把斜边画完。
  :flat-left    非 nil 表示左边没有徽章（行首），左侧画直角。

后三个平时由渲染核心按工具栏的实际顺序注入，手写只在单独画拼接形状时。

返回 `create-image' 生成的 image 对象。"
  (let* ((pair (fancy-toolbar--spec text args))
         (label (car pair))
         (spec (cdr pair))
         (width (plist-get spec :w))
         (height (plist-get spec :h))
         (shape (plist-get spec :backend))
         (svg (svg-create width height)))
    ;; 先铺画布底色，再让形状覆盖，可避免圆角外缘露出透明或杂色
    (svg-rectangle svg 0 0 width height :fill (plist-get spec :background))
    (let ((box (funcall (plist-get shape :draw) svg spec)))
      (fancy-toolbar--draw-text svg label spec box)
      (fancy-toolbar--svg-image svg width height))))

(defun fancy-toolbar-item (text &rest args)
  "生成一个可直接 `define-key' 的 `menu-item'，内容为 TEXT，参数 ARGS。
凡是能接受 `menu-item' 的地方都能用，例如 `tab-bar-format'、自定义的
`tool-bar-map'，比 `fancy-toolbar-define' 更底层。

ARGS 与 `fancy-toolbar-image' 相同，另外多认 :command 与 :help。"
  (let* ((command (or (plist-get args :command) #'ignore))
         (help (plist-get args :help))
         (help (cond ((functionp help) (or (funcall help) ""))
                     ((stringp help) help)
                     (t (fancy-toolbar--resolve-text text)))))
    `(menu-item "" ,command
                :image ,(apply #'fancy-toolbar-image text args)
                :help ,help)))

;; * 链式徽章
;;   把几段徽章画进同一张图，中间用虚线连起来。默认布局里的
;;   「日期—星期—时间」就是这种样子；段数随意。

(defun fancy-toolbar-chain-image (segments &rest args)
  "把多段文字串成一张链状图片，段与段之间用虚线连接。
SEGMENTS 是段的列表，每段为 plist：
  (:text \"2026-12-02\" :stroke \"#4caf50\")
其中 :text 是本段文字，其余键覆盖 ARGS 里的同名设置。

ARGS 是所有段共用的渲染参数，取值同 `fancy-toolbar-image'，另外多认：
  :gap         段间距（像素），默认 `fancy-toolbar-chain-gap'。
  :link-color  虚线颜色，默认 `fancy-toolbar-chain-link-color'。
  :link-width  虚线粗细，默认 `fancy-toolbar-chain-link-width'。
  :link-dash   虚线样式，默认 `fancy-toolbar-chain-link-dash'。

斜切与箭头这类「要拼接」的形状，段与段之间会自动拼起来：每段的
:join-left 取前一段的填充色、:join-right 取后一段的填充色，最后一段的
右侧再接链外那块（渲染核心注入的右邻颜色）。第一段的 :join-left 与
:flat-left 也取自渲染核心，于是链首到底是斜边还是直角，跟它左边那位
一致。`:gap' 给 0 时不留缝、也不画虚线。

高度与底色取第一段的设置。返回整条链的 image 对象。"
  (unless segments
    (error "链式徽章至少需要一段文字"))
  (let* ((gap (or (plist-get args :gap) fancy-toolbar-chain-gap))
         (link-color (or (plist-get args :link-color)
                         fancy-toolbar-chain-link-color))
         (link-width (or (plist-get args :link-width)
                         fancy-toolbar-chain-link-width))
         (link-dash (if (plist-member args :link-dash)
                        (plist-get args :link-dash)
                      fancy-toolbar-chain-link-dash))
         ;; :join-left 只对第一段有意义（后一段一律继承前一段的颜色），
         ;; 所以从共用参数里摘掉，免得链级设置盖住段间继承。
         (chain-join (if (plist-member args :join-left)
                         (plist-get args :join-left)
                       fancy-toolbar--render-join-left))
         (chain-flat (if (plist-member args :flat-left)
                         (plist-get args :flat-left)
                       fancy-toolbar--render-flat-left))
         (chain-join-right (if (plist-member args :join-right)
                               (plist-get args :join-right)
                             fancy-toolbar--render-join-right))
         (shared (fancy-toolbar--plist-delete
                  args '(:gap :link-color :link-width :link-dash
                        :join-left :join-right :flat-left)))
         (parts nil)
         (previous nil)
         (rest segments))
    (while rest
      (let* ((segment (car rest))
             (own (fancy-toolbar--plist-delete segment '(:text)))
             (join (cond ((plist-member own :join-left)
                          (plist-get own :join-left))
                         (previous (plist-get (cdr previous) :fill))
                         (t chain-join)))
             (flat (if (plist-member own :flat-left)
                       (plist-get own :flat-left)
                     (and (null previous) chain-flat)))
             (part (fancy-toolbar--spec
                    (plist-get segment :text)
                    ;; :join-left / :flat-left 放最前面，`plist-get' 取第一次
                    ;; 出现的值，这样它们必定压过 own/shared 里的同名键。
                    (append (list :join-left join :flat-left flat)
                            own shared))))
        (push part parts)
        (setq previous part
              rest (cdr rest))))
    (setq parts (nreverse parts))
    ;; 右邻颜色要等整条链都解析完才知道：段内取下一段的填充色，最后
    ;; 一段取链外那块。
    (cl-loop for cell on parts
             do (let* ((pair (car cell))
                       (spec (cdr pair))
                       (next-spec (and (cdr cell) (cdr (cadr cell)))))
                  (setcdr pair
                          (plist-put spec :join-right
                                     (if next-spec
                                         (plist-get next-spec :fill)
                                       chain-join-right)))))
    (let* ((height (plist-get (cdar parts) :h))
           (canvas (plist-get (cdar parts) :background))
           (width (round (+ (cl-loop for part in parts
                                     sum (plist-get (cdr part) :w))
                            (* gap (1- (length parts))))))
           (svg (svg-create width height))
           (x 0))
    (svg-rectangle svg 0 0 width height :fill canvas)
    (cl-loop for part in parts
             for index from 0
             do (let* ((label (car part))
                       (spec (cdr part))
                       (backend (plist-get spec :backend)))
                  (plist-put spec :dx x)
                  (fancy-toolbar--draw-text
                   svg label spec
                   (funcall (plist-get backend :draw) svg spec))
                  (setq x (+ x (plist-get spec :w)))
                  (unless (= index (1- (length parts)))
                    (apply #'svg-line svg x (/ height 2.0)
                           (+ x gap) (/ height 2.0)
                           :stroke link-color
                           :stroke-width link-width
                           (when link-dash
                             (list :stroke-dasharray link-dash)))
                    (setq x (+ x gap)))))
      (fancy-toolbar--svg-image svg width height))))

;; * 工具栏管理
;; 提前声明，供下面的函数引用（真正的定义在 `define-minor-mode' 里）
(defvar fancy-toolbar-mode)

;; ** 徽章记录

(cl-defstruct (fancy-toolbar--widget (:constructor fancy-toolbar--widget-create)
                                     (:copier nil))
  "工具栏徽章的注册记录。"
  (key nil)        ; 工具栏中的唯一符号
  (text nil)       ; 字符串或返回字符串的函数（也可以为 nil，改用 :image）
  (args nil)       ; 原始渲染参数
  (command #'ignore)
  (help nil)       ; 字符串或返回字符串的函数
  (predicate nil)  ; 何时显示
  (last-label nil)
  (last-join nil)) ; 上次用的邻居信息 (左色 右色 是否行首)，变了就得重画

(defvar fancy-toolbar-widgets nil
  "已注册的徽章列表，按注册顺序排列，也就是工具栏上的显示顺序。")

;; ** 左邻颜色
;;   斜切与箭头形状要靠邻居的颜色把切角补上，而「邻居」只有在工具栏这种
;;   有先后顺序的容器里才存在，所以这段逻辑放在这里，不放进渲染核心：
;;   渲染函数依旧是纯的，谁调用谁负责告诉它左边是谁。

(defun fancy-toolbar--previous-widget (widget)
  "返回 `fancy-toolbar-widgets' 里排在 WIDGET 前一位的徽章；没有则 nil。"
  (let (previous)
    (catch 'done
      (dolist (item fancy-toolbar-widgets)
        (if (eq item widget)
            (throw 'done t)
          (setq previous item))))
    previous))

(defun fancy-toolbar--next-widget (widget)
  "返回 `fancy-toolbar-widgets' 里排在 WIDGET 后一位的徽章；没有则 nil。"
  (cadr (memq widget fancy-toolbar-widgets)))

(defun fancy-toolbar--hidden-p (widget)
  "WIDGET 此刻是否（因为 predicate）不显示。"
  (let ((predicate (fancy-toolbar--widget-predicate widget)))
    (and predicate (not (funcall predicate)))))

(defun fancy-toolbar--shape-joins-p (widget)
  "WIDGET 用的形状是否参与「和左邻拼在一起」。"
  (let* ((args (fancy-toolbar--widget-args widget))
         (shape (alist-get (or (plist-get args :shape) 'rounded)
                           fancy-toolbar-shapes)))
    (and (plist-get shape :join) t)))

(defun fancy-toolbar--surface-color (widget)
  "WIDGET 看起来是什么底色，用来给邻居补切角；判断不了时返回 nil。
`:surface' 是显式声明（图标类徽章没有 :fill，用它告诉邻居自己是什么色）；
实心形状取 :fill；描边形状取画布底色（它的外圈就是底色）。图标与链式
徽章的颜色不在参数里，又没声明时一律当作「断开」，绝不瞎猜。"
  (let ((args (fancy-toolbar--widget-args widget)))
    (cond
     ((plist-get args :surface) (plist-get args :surface))
     ((or (plist-get args :image) (plist-get args :file)) nil)
     (t
      (let* ((shape (alist-get (or (plist-get args :shape) 'rounded)
                               fancy-toolbar-shapes))
             (defaults (let ((fn (plist-get shape :defaults)))
                         (and (functionp fn) (funcall fn)))))
        (or (plist-get args :fill) (plist-get defaults :fill)))))))

(defun fancy-toolbar--visible-previous (widget)
  "`fancy-toolbar-widgets' 里排在 WIDGET 前面、此刻真的显示的那一块。
只有「当前不显示」的徽章会被跳过——比如只剩一个标签页时的标签页徽章。"
  (let ((previous (fancy-toolbar--previous-widget widget)))
    (while (and previous (fancy-toolbar--hidden-p previous))
      (setq previous (fancy-toolbar--previous-widget previous)))
    previous))

(defun fancy-toolbar--visible-next (widget)
  "`fancy-toolbar-widgets' 里排在 WIDGET 后面、此刻真的显示的那一块。"
  (let ((next (fancy-toolbar--next-widget widget)))
    (while (and next (fancy-toolbar--hidden-p next))
      (setq next (fancy-toolbar--next-widget next)))
    next))

(defun fancy-toolbar--join-left (widget)
  "WIDGET 左侧那块徽章的颜色；nil 表示左边没有可拼的色块。
左边整块都没有（行首）与「左邻不是同族色块」都返回 nil，区别在
`fancy-toolbar--flat-left'：前者要画直角贴住窗口，后者该画斜边。"
  (when (fancy-toolbar--shape-joins-p widget)
    (let ((previous (fancy-toolbar--visible-previous widget)))
      (and previous (fancy-toolbar--surface-color previous)))))

(defun fancy-toolbar--join-right (widget)
  "WIDGET 右边那块徽章的颜色；nil 表示右边没有可拼的邻居。
只有「形状本身也拼接、而且颜色判断得出来」的邻居才算数：占位块、
图标、链式徽章后面都当作没有邻居，斜边就在自己这里收口、箭头自己收尖。"
  (when (fancy-toolbar--shape-joins-p widget)
    (let ((next (fancy-toolbar--visible-next widget)))
      (and next
           (fancy-toolbar--shape-joins-p next)
           (fancy-toolbar--surface-color next)))))

(defun fancy-toolbar--flat-left (widget)
  "WIDGET 左边是否已经没有别的徽章。
为 t 表示这是整行最左的一块，斜切与箭头形状该把左侧画成直角贴住窗口。"
  (null (fancy-toolbar--visible-previous widget)))

;; ** 注册与注销

(defun fancy-toolbar-define (key text &rest args)
  "注册或更新一个工具栏徽章，KEY 是工具栏里的唯一符号。
TEXT 为字符串或返回字符串的函数；ARGS 就是
`fancy-toolbar-image' 的渲染参数，另外多认几个控制项：

  :command    点击时执行的命令，默认 `ignore'。
  :help       鼠标悬停提示，可以是函数。
  :predicate  返回非 nil 时才显示，用于按条件隐藏徽章。
  :image      直接给定 image 对象或返回 image 的函数，跳过 SVG 渲染。
  :file       直接给定 SVG/PNG 图标文件，用于窗口按钮一类图标。
  :surface    这块徽章的「表面颜色」，只在 :image / :file 时有意义：
              邻居靠它把接缝那半个三角补成正确的颜色（图标类徽章没有
              :fill，只能显式声明）。
  :shape      即使图片自己画，也写一份形状名：邻居据此判断这块参不参与
              拼接（实心主题的 Emacs 徽章就是这样）。

返回新建的徽章记录。"
  (let ((widget (fancy-toolbar--widget-create
                 :key key
                 :text text
                 :args args
                 :command (or (plist-get args :command) #'ignore)
                 :help (plist-get args :help)
                 :predicate (plist-get args :predicate))))
    (setq fancy-toolbar-widgets
          (if (cl-find key fancy-toolbar-widgets :key #'fancy-toolbar--widget-key)
              (mapcar (lambda (item)
                        (if (eq key (fancy-toolbar--widget-key item))
                            widget
                          item))
                      fancy-toolbar-widgets)
            (append fancy-toolbar-widgets (list widget))))
    (when fancy-toolbar-mode
      (fancy-toolbar--install widget t))
    widget))

(defun fancy-toolbar-undefine (key)
  "注销 KEY 对应的徽章，并把它从工具栏上移除。"
  (setq fancy-toolbar-widgets
        (cl-remove key fancy-toolbar-widgets :key #'fancy-toolbar--widget-key))
  (when (boundp 'tool-bar-map)
    (define-key tool-bar-map (vector key) nil))
  (force-mode-line-update t))

;; ** 写入工具栏

(defun fancy-toolbar--dynamic-image-p (widget)
  "判断 WIDGET 的图片是不是每次刷新都要重新生成。
`:image' 给函数时（例如链式时钟），内容不受文字控制，只能无条件重绘。"
  (functionp (plist-get (fancy-toolbar--widget-args widget) :image)))

(defun fancy-toolbar--widget-image (widget label)
  "生成徽章 WIDGET 的图片，LABEL 是其当前文字。
渲染期间把邻居信息绑进三个 `fancy-toolbar--render-*' 变量：左右邻居
的颜色用来补切角，左边有没有徽章决定要不要画直角贴窗口。链式图的
后续段会各自继承前一段的颜色。"
  (let ((args (fancy-toolbar--widget-args widget))
        (fancy-toolbar--render-join-left (fancy-toolbar--join-left widget))
        (fancy-toolbar--render-join-right (fancy-toolbar--join-right widget))
        (fancy-toolbar--render-flat-left (fancy-toolbar--flat-left widget)))
    (cond
     ((plist-get args :image)
      (let ((image (plist-get args :image)))
        (if (functionp image) (funcall image) image)))
     ((plist-get args :file)
      ;; 图标按徽章高度缩放：SVG 的名义尺寸常是 48 像素，原样塞进 16 像素
      ;; 高的工具栏会把整条工具栏撑高。只给 :height 时按原比例算宽度。
      (let* ((file (expand-file-name (plist-get args :file)))
             (type (and (file-exists-p file) (ignore-errors (image-type file)))))
        (when (and type (image-type-available-p type))
          (create-image file type nil
                        :height (or (plist-get args :height)
                                    fancy-toolbar-height)
                        :ascent 'center))))
     (t
      (apply #'fancy-toolbar-image label args)))))

;; *** 顺序：不靠「插在哪」，靠整批重写
;;
;;   工具栏上的顺序比想象中难维持，两个原语都不好使：
;;     `define-key'       只对**新**键前插，已有键原地改写；
;;     `define-key-after' 的 AFTER 参数在 Emacs 31 上并不真的插到指定键后面
;;                       （实测一律排到末尾），而且 `define-key ... nil' 只是把
;;                       值改成 nil，格子还留在原位置。
;;   于是「先隐藏、后出现」的徽章会被甩到窗口按钮后面去——predicate 是常见
;;   的触发条件：启动时 easysession 还没载入会话名，会话名徽章先隐藏，等会话
;;   载好再出现，结果跑到了工具栏最右边（要等某次整批重建才归位）。
;;   所以顺序不做「插在哪」的算术，而是发现顺序不对就把自家键整格删掉、
;;   按 `fancy-toolbar-widgets' 的顺序重写一遍。

(defvar fancy-toolbar--rewriting nil
  "正在整批重写 `tool-bar-map'；置 t 时不再触发重排，免得递归。")

(defun fancy-toolbar--widget-keys ()
  "所有已注册徽章的键，按注册顺序。"
  (mapcar #'fancy-toolbar--widget-key fancy-toolbar-widgets))

(defun fancy-toolbar--tool-bar-keys ()
  "`tool-bar-map' 顶层的键，按工具栏上从左到右的顺序。"
  (let (keys)
    (map-keymap (lambda (key _) (push key keys)) tool-bar-map)
    (nreverse keys)))

(defun fancy-toolbar--order-ok-p ()
  "工具栏上自家徽章的先后是否与 `fancy-toolbar-widgets' 一致。
别的包塞进 `tool-bar-map' 的按钮不参与比较，免得把它们也一起搬来搬去。"
  (let ((our-keys (fancy-toolbar--widget-keys))
        (keys (fancy-toolbar--tool-bar-keys)))
    (equal (seq-filter (lambda (key) (lookup-key tool-bar-map (vector key)))
                       our-keys)
           (seq-filter (lambda (key) (memq key our-keys)) keys))))

(defun fancy-toolbar--drop-our-keys ()
  "把本包的键从 `tool-bar-map' 里连同格子一起删掉，别人的按钮原样留着。
`define-key ... nil' 只清值不清格子，所以这里直接动 alist。"
  (when (eq (car-safe tool-bar-map) 'keymap)
    (let ((our-keys (fancy-toolbar--widget-keys)))
      (setcdr tool-bar-map
              (seq-remove (lambda (cell)
                            (and (consp cell) (memq (car cell) our-keys)))
                          (cdr tool-bar-map))))))

(defun fancy-toolbar--rewrite ()
  "按 `fancy-toolbar-widgets' 的顺序把徽章整批重写进 `tool-bar-map'。
本包的键先全删、再按顺序追加，位置一定对得上；别人的按钮留在原处不动。"
  (let ((fancy-toolbar--rewriting t))
    (fancy-toolbar--drop-our-keys)
    (dolist (widget fancy-toolbar-widgets)
      (fancy-toolbar--install widget t))))

(defun fancy-toolbar--set-key (key definition)
  "把 KEY 的 DEFINITION 写进 `tool-bar-map'。
已有键原地更新；新键追加到末尾（两个原语都只能这么干），随后如果整体
顺序不对就整批重写一遍。"
  (let ((slot (vector key)))
    (if (lookup-key tool-bar-map slot)
        (define-key tool-bar-map slot definition)
      (define-key-after tool-bar-map slot definition))
    (unless (or fancy-toolbar--rewriting (fancy-toolbar--order-ok-p))
      (fancy-toolbar--rewrite)))
  (when (fboundp 'tool-bar--flush-cache)
    (tool-bar--flush-cache))
  (force-mode-line-update t))

(defun fancy-toolbar--install (widget &optional force)
  "把徽章 WIDGET 写入 `tool-bar-map'。
内容没有变化时直接跳过，FORCE 非空则无条件重绘。"
  (let* ((key (fancy-toolbar--widget-key widget))
         (slot (vector key))
         (predicate (fancy-toolbar--widget-predicate widget))
         (visible (if predicate (funcall predicate) t)))
    (cond
     ((not visible)
      (when (lookup-key tool-bar-map slot)
        (define-key tool-bar-map slot nil)
        (setf (fancy-toolbar--widget-last-label widget) nil
              (fancy-toolbar--widget-last-join widget) nil)
        (when (fboundp 'tool-bar--flush-cache)
          (tool-bar--flush-cache))
        (force-mode-line-update t)))
     (t
      (let* ((label (fancy-toolbar--resolve-text (fancy-toolbar--widget-text widget)))
             ;; 左邻的显示/隐藏会改变这一块要补的切角颜色与「是否行首」，
             ;; 右邻则决定斜边怎么收口、箭头要不要自己收尖——都算「内容」。
             (join (list (fancy-toolbar--join-left widget)
                         (fancy-toolbar--join-right widget)
                         (fancy-toolbar--flat-left widget)))
             (help (fancy-toolbar--widget-help widget))
             (help (cond ((functionp help) (or (funcall help) label))
                         ((stringp help) help)
                         (t label))))
        (when (or force
                  (fancy-toolbar--dynamic-image-p widget)
                  (null (lookup-key tool-bar-map slot))
                  (not (equal label (fancy-toolbar--widget-last-label widget)))
                  (not (equal join (fancy-toolbar--widget-last-join widget))))
          (setf (fancy-toolbar--widget-last-label widget) label
                (fancy-toolbar--widget-last-join widget) join)
          (fancy-toolbar--set-key
           key
           `(menu-item "" ,(fancy-toolbar--widget-command widget)
                       :image ,(fancy-toolbar--widget-image widget label)
                       :help ,help))))))))

(defun fancy-toolbar-apply (&optional reset)
  "把已注册的徽章按顺序写入 `tool-bar-map'。
RESET 非空时先清空 `tool-bar-map'，会顺带丢掉其他包插入的按钮。"
  (interactive "P")
  (when reset
    (setq tool-bar-map (make-sparse-keymap)))
  (dolist (widget fancy-toolbar-widgets)
    (fancy-toolbar--install widget t))
  (force-mode-line-update t))

(defun fancy-toolbar-refresh (&optional force)
  "重新渲染所有徽章，仅当显示内容变化时才真正改动工具栏。
FORCE 非空时强制全部重绘。"
  (interactive "p")
  (dolist (widget fancy-toolbar-widgets)
    (fancy-toolbar--install widget force)))

;; ** 全局模式

(defvar fancy-toolbar--timer nil
  "动态徽章的刷新定时器。")

(defvar fancy-toolbar--saved-tool-bar-settings nil
  "开启模式前 `tool-bar-button-margin' 与 `tool-bar-style' 的原值。
关闭模式时按它还原，免得改动留在全局。")

(defun fancy-toolbar--take-over-tool-bar ()
  "接管工具栏外观：去掉按钮留白，只显示图片。"
  (unless fancy-toolbar--saved-tool-bar-settings
    (setq fancy-toolbar--saved-tool-bar-settings
          (list tool-bar-button-margin tool-bar-style)))
  (setq tool-bar-button-margin fancy-toolbar-button-margin
        tool-bar-style fancy-toolbar-style))

(defun fancy-toolbar--restore-tool-bar ()
  "还原接管前的 `tool-bar-button-margin' 与 `tool-bar-style'。"
  (when fancy-toolbar--saved-tool-bar-settings
    (setq tool-bar-button-margin (nth 0 fancy-toolbar--saved-tool-bar-settings)
          tool-bar-style (nth 1 fancy-toolbar--saved-tool-bar-settings)
          fancy-toolbar--saved-tool-bar-settings nil)))

(defun fancy-toolbar--stop-timer ()
  "停掉刷新定时器。"
  (when (timerp fancy-toolbar--timer)
    (cancel-timer fancy-toolbar--timer))
  (setq fancy-toolbar--timer nil))

(defun fancy-toolbar--timer-tick ()
  "定时器回调：刷新所有动态徽章。"
  (when fancy-toolbar-mode
    (ignore-errors (fancy-toolbar-refresh))))

(defun fancy-toolbar--after-major-mode ()
  "切换 major mode 后重建工具栏，挡住模式自带的按钮。"
  (when fancy-toolbar-mode
    (fancy-toolbar-apply fancy-toolbar-reset-on-mode-change)))

(defun fancy-toolbar--state-change (&rest _)
  "缓冲区或标签页变化后刷新工具栏。"
  (when fancy-toolbar-mode
    (fancy-toolbar-refresh)))

;;;###autoload
(define-minor-mode fancy-toolbar-mode
  "全局开关：用 fancy-toolbar 接管工具栏。
开启后由 `fancy-toolbar-widgets' 中的徽章组成工具栏，
并每隔 `fancy-toolbar-refresh-interval' 秒刷新一次动态内容。"
  :global t
  :group 'fancy-toolbar
  (if fancy-toolbar-mode
      (progn
        (tool-bar-mode 1)
        (fancy-toolbar--take-over-tool-bar)
        (fancy-toolbar--stop-timer)
        (add-hook 'after-change-major-mode-hook #'fancy-toolbar--after-major-mode)
        (add-hook 'buffer-list-update-hook #'fancy-toolbar--state-change)
        (when (boundp 'tab-bar-post-tab-change-functions)
          (add-hook 'tab-bar-post-tab-change-functions #'fancy-toolbar--state-change))
        (setq fancy-toolbar--timer
              (run-with-timer fancy-toolbar-refresh-interval
                              fancy-toolbar-refresh-interval
                              #'fancy-toolbar--timer-tick))
        (fancy-toolbar-apply t))
    (fancy-toolbar--stop-timer)
    (fancy-toolbar--restore-tool-bar)
    (remove-hook 'after-change-major-mode-hook #'fancy-toolbar--after-major-mode)
    (remove-hook 'buffer-list-update-hook #'fancy-toolbar--state-change)
    (when (boundp 'tab-bar-post-tab-change-functions)
      (remove-hook 'tab-bar-post-tab-change-functions #'fancy-toolbar--state-change))))

;; * 预设徽章
;;   这些函数只是把常用参数打包，想改外观传同名参数覆盖即可。

;; ** 时钟

(defun fancy-toolbar-add-clock (&rest args)
  "添加显示日期、星期与时间的时钟徽章。
ARGS 覆盖默认设置，常用项：
  :format     时间格式串，默认 \"%Y-%m-%d %a %H:%M\"。
  :shape      形状，默认 `capsule'（双圆边）。
  :stroke     描边颜色。
  :font-size  字号，默认 `fancy-toolbar-clock-font-size'（比全局小一号）。"
  (let ((time-format (or (plist-get args :format) "%Y-%m-%d %a %H:%M")))
    (apply #'fancy-toolbar-define 'clock
           (lambda () (format-time-string time-format))
           (fancy-toolbar--defaults
            args
            (list :shape 'capsule
                  :stroke "#2196f3"
                  :font-size fancy-toolbar-clock-font-size
                  ;; 时间格式可以自定义，别让默认截断把秒或时区切掉
                  :max-chars 40
                  :help (lambda ()
                          (format-time-string "当前时间：%Y-%m-%d %A %H:%M")))))))

;; *** 链式时钟

(defun fancy-toolbar-clock-segments (&optional formats time)
  "按 FORMATS 把 TIME 拆成三段文字，默认依次是日期、星期、时间。"
  (let ((formats (or formats fancy-toolbar-clock-formats))
        (time (or time (current-time))))
    (cl-loop for format in formats
             collect (format-time-string format time))))

(defun fancy-toolbar-add-clock-chain (&rest args)
  "添加三段式链状时钟：日期、星期、时间各占一段，中间用虚线相连。
ARGS 覆盖默认设置，常用项：
  :colors    三段颜色列表，默认 `fancy-toolbar-clock-colors'。
  :color-key 三段颜色作用在哪个参数上，默认 `:stroke'（描边 + 浅底）；
             实心主题给 `:fill'（整块实底 + 白字）。
  :formats   三段的时间格式列表，默认 `fancy-toolbar-clock-formats'。
  :gap       段间距（像素）；给 0 就是无缝拼接。
  :shape     每段的形状，默认 `capsule'（两端半圆）。
  :font-size 字号，默认 `fancy-toolbar-clock-font-size'（比全局小一号）。
  :help      悬停提示，可以是函数。
其余参数原样交给 `fancy-toolbar-chain-image'。
本函数与 `fancy-toolbar-add-clock' 用同一个键 `clock'，二者选其一。"
  (let* ((colors (or (plist-get args :colors) fancy-toolbar-clock-colors))
         (color-key (or (plist-get args :color-key) :stroke))
         (formats (or (plist-get args :formats) fancy-toolbar-clock-formats))
         (shape (or (plist-get args :shape) 'capsule))
         (render-args (fancy-toolbar--defaults
                       (fancy-toolbar--plist-delete args
                                                    '(:colors :color-key :formats))
                       (list :shape shape
                             :font-size fancy-toolbar-clock-font-size)))
         (segments (lambda ()
                     (cl-loop for text in (fancy-toolbar-clock-segments formats)
                              for color in colors
                              collect (list :text text color-key color)))))
    (apply #'fancy-toolbar-define
           'clock
           (lambda () (format-time-string "%Y-%m-%d %a %H:%M"))
           (append
            (list
             ;; 顶层也写一份 :shape：它不参与渲染（图片由 :image 直接给），只让
             ;; 「左邻颜色」的推断知道这条链是要拼接的形状；:surface 同理，告诉
             ;; 右邻这条链的末端是什么颜色，好让它把切角补对。
             :shape shape
             :surface (car (last colors))
             :image (lambda () (apply #'fancy-toolbar-chain-image
                                      (funcall segments) render-args))
             :help (or (plist-get args :help)
                       (lambda () (format-time-string "当前时间：%Y-%m-%d %A %H:%M")))
             :command (or (plist-get args :command) #'ignore))
            ;; 整条链是同一张图，倾角也记一份，读参数时不用再翻图片
            (when (plist-member render-args :angle)
              (list :angle (plist-get render-args :angle)))))))

;; ** 缓冲区名

(defun fancy-toolbar-add-buffer (&rest args)
  "添加显示当前缓冲区名的徽章。ARGS 覆盖默认设置。"
  (apply #'fancy-toolbar-define 'buffer-name
         (lambda () (buffer-name))
         (fancy-toolbar--defaults
          args
          (list :shape 'rounded
                :fill "#4caf50"
                :min-width 140
                :help (lambda () (format "当前缓冲区：%s" (buffer-name)))))))

;; ** 标签页名

(defun fancy-toolbar-add-tab (&rest args)
  "添加显示当前标签页名的徽章，仅在存在多个标签页时出现。
ARGS 覆盖默认设置。"
  (apply #'fancy-toolbar-define 'tab-name
         (lambda ()
           (or (ignore-errors
                 (alist-get 'name
                            (nth (tab-bar--current-tab-index) (tab-bar-tabs))))
               ""))
         (fancy-toolbar--defaults
          args
          (list :shape 'arrow
                :fill "#2196f3"
                :min-width 160
                :predicate (lambda () (> (length (tab-bar-tabs)) 1))
                :help (lambda () "当前标签页")))))

;; ** 会话名
;;
;;   Emacs 徽章和缓冲区名之间那块「你现在在哪个会话/活动里」的徽章。
;;   名字从哪来不该写死：easysession 有 `easysession-get-session-name'，
;;   activities 把活动挂在 frame 参数上，tab-bar 的标签页名也算一种「工作区」。
;;   所以做成一张来源表——徽章只认「一个无参、返回字符串的函数」，来源
;;   随便换、随便加，不必动本包。默认用 easysession。

(defvar fancy-toolbar-session-sources
  '((easysession
     :label "easysession"
     :getter fancy-toolbar--session-easysession
     :hooks (easysession-after-load-hook
             easysession-after-reset-hook
             easysession-new-session-hook))
    (activities
     :label "activities"
     :getter fancy-toolbar--session-activities
     :advice (activities-switch activities-resume))
    (workspace
     :label "workspace（tab-bar 标签页名）"
     :getter fancy-toolbar--session-workspace))
  "会话名来源表，`fancy-toolbar-session-source' 从这里的键里挑。
每项是 (KEY . PLIST)：

  :label   鼠标提示里用的名字（字符串）。
  :getter  无参函数，返回当前名字的字符串；没有可用名字时返回 nil。
  :hooks   名字会变时该跑的 hook 变量列表，挂的是
           `fancy-toolbar--session-refresh'。
  :advice  同上，但对没有 hook 可用的包，改为 advice 挂在这些命令后面。

不主动 require 任何第三方包：getter 里先看 `fboundp'，用户没装就自然
返回 nil，徽章随之隐藏。加自己的来源用
`fancy-toolbar-register-session-source'，别直接改这张表。")

(defun fancy-toolbar--session-easysession ()
  "easysession 的当前会话名；没加载过会话时返回 nil。"
  (when (fboundp 'easysession-get-session-name)
    (let ((name (ignore-errors (easysession-get-session-name))))
      (and (stringp name) (not (string-empty-p name)) name))))

(defun fancy-toolbar--session-activities ()
  "activities 当前活动的名字；没有活动时返回 nil。
`activities-current' 给的是 activity 结构体，取纯名字用
`activities-activity-name'——不要 `activities-name-for'，
它会把 `activities-name-prefix'（\"α: \"）也带上，和工具栏其它字不搭。"
  (when (fboundp 'activities-current)
    (let* ((activity (ignore-errors (activities-current)))
           (name (cond ((null activity) nil)
                       ((and (fboundp 'activities-activity-name)
                             (ignore-errors
                               (activities-activity-name activity))))
                       ((stringp activity) activity)
                       ((symbolp activity) (symbol-name activity)))))
      (and (stringp name) (not (string-empty-p name)) name))))

(defun fancy-toolbar--session-workspace ()
  "当前 tab-bar 标签页的名字；标签页没被显式命名时返回 nil。
没命名时 tab 名跟着缓冲区走，显示出来和旁边的缓冲区徽章重复，
所以只认 `tab-bar-rename-tab' 起过的名字。"
  (when (fboundp 'tab-bar--current-tab)
    (let ((tab (ignore-errors (tab-bar--current-tab))))
      (when (alist-get 'explicit-name tab)
        (let ((name (alist-get 'name tab)))
          (and (stringp name) (not (string-empty-p name)) name))))))

(defcustom fancy-toolbar-session-source 'easysession
  "会话名徽章取谁的名字。
取 `fancy-toolbar-session-sources' 里的键：`easysession'（默认）、
`activities'、`workspace'；也可以直接给一个返回字符串的函数——想接
persp-mode、项目名、远端主机名都行。nil 表示默认布局不插这块徽章。

运行中改完调 `fancy-toolbar-refresh' 就能换过来（徽章每次求值都重读这项）。
想让**新**来源也享受「切一下就重画」，再跑一次
`fancy-toolbar-default-setup'（刷新钩子是按建徽章时的来源挂的）；不重跑也能
正常显示，只是新来源的变化要等 `fancy-toolbar-refresh-interval' 的定时刷新。
想换整块徽章的外观（形状、颜色、宽度）用 `fancy-toolbar-add-session'。"
  :type '(choice (const :tag "easysession 会话名" easysession)
                 (const :tag "activities 活动名" activities)
                 (const :tag "tab-bar 标签页名" workspace)
                 (function :tag "自定义函数")
                 (const :tag "不显示" nil))
  :group 'fancy-toolbar)

(defcustom fancy-toolbar-session-prefix ""
  "会话名徽章里名字前面的标记，默认什么都不加。
想写成 \"ES: work\"、\"α work\" 就设成 \"ES: \"。"
  :type 'string
  :group 'fancy-toolbar)

(defcustom fancy-toolbar-session-auto-refresh t
  "非 nil 时挂上来源表登记的 hook / advice，切会话、切活动后立即重画。
nil 表示只靠 `fancy-toolbar-refresh-interval' 的定时刷新（最慢要等一个
周期），或者你自己在配置里挂 `fancy-toolbar-refresh'。"
  :type 'boolean
  :group 'fancy-toolbar)

(defun fancy-toolbar-session-source-getter (source)
  "把 SOURCE 解析成取名函数；SOURCE 为 nil 时返回 nil。
SOURCE 是函数就直接用；是符号就查 `fancy-toolbar-session-sources'，
查不到直接报错并列出可用的——总比默默显示一个空徽章好。"
  (cond
   ((null source) nil)
   ((functionp source) source)
   ((symbolp source)
    (let ((entry (alist-get source fancy-toolbar-session-sources)))
      (unless entry
        (error "未注册的会话名来源：%S（可用：%S）"
               source (mapcar #'car fancy-toolbar-session-sources)))
      (plist-get entry :getter)))
   (t (error "会话名来源要么是符号、要么是函数：%S" source))))

(defun fancy-toolbar--session-source-label (source)
  "把 SOURCE 转成给人看的名字，用在鼠标提示里。"
  (cond
   ((functionp source) "会话")
   ((null source) "会话")
   (t (or (plist-get (alist-get source fancy-toolbar-session-sources) :label)
          (format "%s" source)))))

(defun fancy-toolbar-session-name (&optional source)
  "返回 SOURCE 当前的名字；没有名字或来源不可用时返回 nil。
SOURCE 默认 `fancy-toolbar-session-source'。getter 返回 symbol 也收，
转成字符串；空字符串一律当作「没有名字」。"
  (let ((getter (fancy-toolbar-session-source-getter
                 (or source fancy-toolbar-session-source))))
    (when getter
      (let ((name (ignore-errors (funcall getter))))
        (cond ((and (stringp name) (not (string-empty-p name))) name)
              ((and (symbolp name) name) (symbol-name name)))))))

(defvar fancy-toolbar--session-watched nil
  "已经挂过刷新回调的来源键。
`add-hook' 自己会去重，advice 不会（同一函数挂两次就跑两次），所以记一笔。")

(defun fancy-toolbar--session-refresh (&rest _)
  "来源变化后的回调：工具栏正开着就重画一遍。"
  (when fancy-toolbar-mode
    (fancy-toolbar-refresh)))

(defun fancy-toolbar--session-watch (source)
  "给 SOURCE 挂上「名字变了就重画」的回调，只挂一次。
`fancy-toolbar-session-auto-refresh' 为 nil 时什么都不做。"
  (when (and fancy-toolbar-session-auto-refresh
             source
             (symbolp source)
             (not (memq source fancy-toolbar--session-watched)))
    (let ((entry (alist-get source fancy-toolbar-session-sources)))
      (dolist (hook (plist-get entry :hooks))
        (add-hook hook #'fancy-toolbar--session-refresh))
      (dolist (command (plist-get entry :advice))
        (unless (and (fboundp 'advice-member-p)
                     (advice-member-p #'fancy-toolbar--session-refresh command))
          (advice-add command :after #'fancy-toolbar--session-refresh))))
    (push source fancy-toolbar--session-watched)))

(defun fancy-toolbar-add-session (&rest args)
  "添加显示「当前在哪个会话/活动/工作区」的徽章，默认插在 Emacs 徽章后面。
名字每次刷新时现取，切会话后不用手动重建。

ARGS 里这三个是本函数自己的：
  :source    来源：`fancy-toolbar-session-sources' 的键，或返回字符串的
             函数；不写就用 `fancy-toolbar-session-source'（且**每次求值
             都重读**它，所以运行中改这个变量再 refresh 就能换来源）。
             显式给 nil 表示不要这块徽章。
  :prefix    名字前的标记，默认 `fancy-toolbar-session-prefix'。
  :predicate 额外条件；名字为空时无论如何都隐藏（这条是内置的）。
其余参数（:shape、:fill、:min-width……）原样交给 `fancy-toolbar-define'。

想知道自己配的来源为什么没显示，用
`fancy-toolbar-list-session-sources' 看当前值。"
  (let* ((implicit (not (plist-member args :source)))
         (explicit (plist-get args :source))
         ;; IMPLICIT 时把「读哪个来源」推迟到求值那一刻：用户改了
         ;; `fancy-toolbar-session-source'，一次 refresh 就换过来，不必重建徽章。
         (pick (lambda () (if implicit fancy-toolbar-session-source explicit)))
         (prefix (if (plist-member args :prefix)
                     (plist-get args :prefix)
                   fancy-toolbar-session-prefix))
         (extra (plist-get args :predicate))
         (name (lambda ()
                 ;; 未注册的键会报错，这里只当作「没有名字」
                 (ignore-errors (fancy-toolbar-session-name (funcall pick))))))
    (when (or implicit explicit)
      (fancy-toolbar--session-watch (funcall pick))
      (apply #'fancy-toolbar-define
             'session-name
             (lambda ()
               (let ((current (funcall name)))
                 (if current (concat (or prefix "") current) "")))
             (fancy-toolbar--defaults
              ;; :predicate 要换成下面合并后的那个，先摘掉，别留下两个
              (fancy-toolbar--plist-delete args '(:source :prefix :predicate))
              (list :shape 'arrow
                    :fill "#2196f3"
                    :min-width 90
                    :predicate
                    (lambda ()
                      (and (funcall name)
                           (or (null extra) (funcall extra))))
                    :help
                    (lambda ()
                      (let ((current (funcall name)))
                        (if current
                            (format "%s：%s"
                                    (fancy-toolbar--session-source-label
                                     (funcall pick))
                                    current)
                          "当前没有会话名")))))))))

(defun fancy-toolbar-register-session-source (key label getter &rest args)
  "注册或更新会话名来源 KEY：LABEL 是提示用的名字，GETTER 返回字符串或 nil。
ARGS 可给 :hooks 与 :advice，含义见 `fancy-toolbar-session-sources'。

  (fancy-toolbar-register-session-source
   \\='host \"主机\" (lambda () (system-name)))
  (setq fancy-toolbar-session-source \\='host)"
  (setf (alist-get key fancy-toolbar-session-sources)
        (append (list :label label :getter getter) args))
  key)

;;;###autoload
(defun fancy-toolbar-list-session-sources ()
  "列出会话名来源与当前取到的名字。"
  (interactive)
  (dolist (entry fancy-toolbar-session-sources)
    (let ((key (car entry)))
      (message "%-12s %-24s %s%s"
               key
               (or (plist-get (cdr entry) :label) "")
               (or (fancy-toolbar-session-name key) "（无）")
               (if (eq key fancy-toolbar-session-source) "  ← 当前" "")))))

;; ** 窗口按钮

(defun fancy-toolbar-quit ()
  "关闭当前 Emacs。"
  (interactive)
  (save-buffers-kill-emacs))

(defun fancy-toolbar-toggle-maximize ()
  "最大化或还原当前 Emacs 窗口。"
  (interactive)
  (toggle-frame-maximized))

(defun fancy-toolbar-minimize ()
  "最小化当前 Emacs 窗口。"
  (interactive)
  (iconify-frame))

(defvar fancy-toolbar--window-buttons
  '((min :icon "c-min.svg" :glyph "—"
         :command fancy-toolbar-minimize :help "最小化窗口")
    (max :icon "c-max.svg" :glyph "+"
         :command fancy-toolbar-toggle-maximize :help "最大化/还原窗口")
    (close :icon "c-close.svg" :glyph "×"
           :command fancy-toolbar-quit :help "关闭 Emacs"))
  "窗口按钮定义，:icon 是相对于图标目录的文件名。
图标目录由 `fancy-toolbar--icon-directory' 决定；找不到对应文件时用
:glyph 画一个描边胶囊兜底。")

(defun fancy-toolbar-add-window-buttons (&rest args)
  "添加最小化、最大化、关闭三个窗口按钮。
ARGS 支持：
  :icon-dir    图标目录，默认取 `fancy-toolbar-icon-directory'；nil 就用字形。
  :order       按钮顺序，取值 min、max、close，默认 (min max close)。
  :glyph-args  字形兜底时的渲染参数 plist，可换形状与配色（实心主题就用
               它把这三角做成实心色块）。也可以给一个函数，按按钮名
               （min / max / close）返回各自的 plist，好让三个按钮深浅不同。
图标文件缺失时，退化成用字形（—、+、×）画的徽章。"
  (let* ((icon-dir (fancy-toolbar--icon-directory (plist-get args :icon-dir)))
         (order (or (plist-get args :order) '(min max close)))
         (glyph-args (or (plist-get args :glyph-args)
                         (list :shape 'capsule
                               :stroke "#888888"
                               :fill fancy-toolbar-background
                               :text-color fancy-toolbar-outline-text-color
                               :stroke-width 2
                               :padding 6))))
    (dolist (key order)
      (let ((spec (alist-get key fancy-toolbar--window-buttons)))
        (when spec
          (let* ((icon (plist-get spec :icon))
                 (file (and icon-dir (expand-file-name icon icon-dir)))
                 (glyph (plist-get spec :glyph))
                 (command (plist-get spec :command))
                 (help (plist-get spec :help)))
            (if (and file (file-exists-p file))
                (fancy-toolbar-define key nil
                                      :file file
                                      :command command
                                      :help help)
              (apply #'fancy-toolbar-define key glyph
                     (append (list :command command :help help)
                             (if (functionp glyph-args)
                                 (funcall glyph-args key)
                               glyph-args))))))))))

;; ** Emacs 图标
;;   三种样式，都围着「安装目录里的那张图」或「包自己画」转：
;;     icon          纯图标，按徽章高度缩放
;;     icon-version  图标横向拉成胶囊，右边接版本号
;;     drawn         包自绘描边胶囊（可带版本号）
;;   图标只在启动时探几个固定路径，结果缓存，不再重复找。

(defcustom fancy-toolbar-emacs-icon-style 'icon-version
  "Emacs 按钮的样式。

  icon          只用 Emacs 安装目录里的图标，缩放到徽章高度。
  icon-version  图标 + 版本号：把图标外面那个圆横向拉成胶囊，右边空
                一格接版本号（如 31.1），字色与图标里的 E 一样是白的。
  drawn         不用图标，包自绘描边胶囊，默认带版本号（\"Emacs 31.1\"）。

读不到安装目录里的图标时，前两种自动退回 `drawn'；`drawn' 也能直接选。
这三样只管圆角/胶囊那类形状；实心三套（slant-right / slant-left / arrow）
另有第四种外观——按主题轮廓画色块再嵌压平的图标，此时只有 `drawn' 有意义
（退回纯文字），其余取值一律走色块，见 `fancy-toolbar--emacs-block-image'。
样式在 `fancy-toolbar-add-emacs-button' 调用时生效，改完要重新调它
（或 `fancy-toolbar-default-setup'）才看得到。"
  :type '(choice (const :tag "图标" icon)
                 (const :tag "图标 + 版本号" icon-version)
                 (const :tag "包自绘" drawn))
  :group 'fancy-toolbar)

(defcustom fancy-toolbar-emacs-icon-file nil
  "Emacs 图标的 SVG 文件；nil 表示按
`fancy-toolbar--emacs-icon-candidates' 从安装目录里找。"
  :type '(choice (const :tag "从安装目录找" nil) file)
  :group 'fancy-toolbar)

(defcustom fancy-toolbar-emacs-icon-font-size 15
  "图标后面那个版本号的字号（像素），默认比全局字号小一号。
16 像素高的胶囊配 16 号字会顶到上下边，15 号留一点余量。"
  :type 'integer
  :group 'fancy-toolbar)

(defcustom fancy-toolbar-emacs-drawn-version t
  "非 nil 时 `drawn' 样式的徽章里也带版本号（形如 \"Emacs 31.1\"）。"
  :type 'boolean
  :group 'fancy-toolbar)

(defcustom fancy-toolbar-emacs-icon-fallback-color "#7d55c7"
  "解析不出图标主色时，用它做胶囊底色。
正常情况用图标自己那个圆的渐变，这个值只在遇到结构不同的 SVG 时兜底。"
  :type 'color
  :group 'fancy-toolbar)

(defun fancy-toolbar--emacs-icon-candidates ()
  "按优先级列出可能的 Emacs 图标 SVG，均已展开为绝对路径。

只探固定几个位置，不做目录扫描：安装布局（`invocation-directory' 旁边
的 share/icons）、`data-directory' 对应的安装布局与源码树布局，以及
系统共享图标目录。"
  (delete-dups
   (delq nil
         (list (and (boundp 'invocation-directory) invocation-directory
                    (expand-file-name
                     "../share/icons/hicolor/scalable/apps/emacs.svg"
                     invocation-directory))
               (and (boundp 'data-directory) data-directory
                    (expand-file-name
                     "../../../icons/hicolor/scalable/apps/emacs.svg"
                     data-directory))
               (and (boundp 'data-directory) data-directory
                    (expand-file-name
                     "images/icons/hicolor/scalable/apps/emacs.svg"
                     data-directory))
               "/usr/share/icons/hicolor/scalable/apps/emacs.svg"
               "/usr/local/share/icons/hicolor/scalable/apps/emacs.svg"))))

(defvar fancy-toolbar--emacs-icon-file-cache 'unset
  "自动探测得到的图标路径缓存；`unset' 表示还没找过。")

(defvar fancy-toolbar--emacs-block-cache nil
  "实心主题 Emacs 徽章的图片缓存：(KEY . IMAGE)。
外形只由色块颜色、形状与左右邻居决定，没必要每次刷新都重读一遍 SVG。")

(defun fancy-toolbar--emacs-icon-file ()
  "返回可用的 Emacs 图标 SVG（绝对路径），找不到时返回 nil。

`fancy-toolbar-emacs-icon-file' 非空就以它为准（不存在则返回 nil，不再
去猜别的）；否则自动探测。探测只跑一次——几个 `file-exists-p' 的量级，
结果缓存在 `fancy-toolbar--emacs-icon-file-cache' 里，不打目录、不起子
进程，所以不会拖慢启动。想重探（比如刚改了变量）调
`fancy-toolbar-refresh-emacs-icon'。"
  (if fancy-toolbar-emacs-icon-file
      (let ((file (expand-file-name fancy-toolbar-emacs-icon-file)))
        (and (file-readable-p file) file))
    (if (not (eq fancy-toolbar--emacs-icon-file-cache 'unset))
        fancy-toolbar--emacs-icon-file-cache
      (setq fancy-toolbar--emacs-icon-file-cache
            (cl-find-if (lambda (candidate)
                          (and (file-readable-p candidate) candidate))
                        (fancy-toolbar--emacs-icon-candidates))))))

;;;###autoload
(defun fancy-toolbar-refresh-emacs-icon ()
  "丢掉图标路径缓存并重探一次，返回新路径（可能为 nil）。"
  (interactive)
  (setq fancy-toolbar--emacs-icon-file-cache 'unset
        fancy-toolbar--emacs-block-cache nil)
  (let ((file (fancy-toolbar--emacs-icon-file)))
    (when (called-interactively-p 'interactive)
      (message "Emacs 图标：%s" (or file "没找到，使用自绘样式")))
    file))

(defun fancy-toolbar-emacs-version ()
  "用于徽章的 Emacs 版本号，例如 /opt/emacs-31.1 上的 \"31.1\"。
`emacs-version' 可能带构建后缀（.50、-rc1、-snapshot 之类），这里只留
主次版本，太长会把徽章撑开。"
  (or (and (string-match "\\`[0-9]+\\(?:\\.[0-9]+\\)?" emacs-version)
           (match-string 0 emacs-version))
      emacs-version))

;; *** 内联 SVG
;;   把图标塞进更大的画布，同时沿用图标自己的 viewBox、渐变和描边——
;;   这样「胶囊」和图标是同一套坐标，交界处颜色连续、没有接缝。

(defun fancy-toolbar--svg-parts (file)
  "把 FILE 拆成 (ATTRS . INNER)：ATTRS 是最外层 <svg> 的属性串，
INNER 是里面的全部内容。不是 SVG 或没有根标签时返回 nil。"
  (when (file-readable-p file)
    (with-temp-buffer
      (let ((coding-system-for-read 'utf-8))
        (insert-file-contents file))
      (let ((text (buffer-string)))
        (setq text (replace-regexp-in-string
                    "\\`[ \t\n]*<\\?xml[^>]*\\?>" "" text))
        (setq text (replace-regexp-in-string "<!DOCTYPE[^>]*>" "" text))
        (when (string-match "<svg\\b[^>]*>" text)
          (let ((attrs (match-string 0 text))
                (start (match-end 0)))
            (when (string-match "</svg\\s-*>[ \t\n]*\\'" text)
              (cons attrs (substring text start (match-beginning 0))))))))))

(defun fancy-toolbar--svg-attr (attrs name)
  "从属性串 ATTRS 里取 NAME 的值；没有时返回 nil。"
  (when (string-match (format "\\b%s=\"\\([^\"]+\\)\"" (regexp-quote name))
                      attrs)
    (match-string 1 attrs)))

(defun fancy-toolbar--svg-namespaces (attrs)
  "把原 SVG 根属性里的 xmlns 声明整段搬出来。
图标内部有 `xlink:href'、rdf/dc 元数据，漏掉任何一个命名空间声明，
librsvg 都会拒收整份文档——表现出来的就是按钮整块不显示。"
  (let ((pos 0)
        out)
    (while (string-match "xmlns\\(?::[A-Za-z0-9_.-]+\\)?=\"[^\"]*\"" attrs pos)
      (push (match-string 0 attrs) out)
      (setq pos (match-end 0)))
    (setq out (nreverse out))
    ;; 默认命名空间和 xlink 无论如何都要有：前者决定元素算不算 SVG，
    ;; 后者给渐变里的 xlink:href 用。
    (unless (cl-some (lambda (decl) (string-prefix-p "xmlns=" decl)) out)
      (push "xmlns=\"http://www.w3.org/2000/svg\"" out))
    (unless (cl-some (lambda (decl) (string-prefix-p "xmlns:xlink=" decl)) out)
      (push "xmlns:xlink=\"http://www.w3.org/1999/xlink\"" out))
    (concat " " (mapconcat #'identity out " "))))

(defun fancy-toolbar--svg-viewbox (attrs)
  "解析 ATTRS 的 viewBox，返回 (X Y W H)；没有 viewBox 时用 width/height 兜底。"
  (let ((box (fancy-toolbar--svg-attr attrs "viewBox")))
    (if box
        (let ((numbers (mapcar #'string-to-number (split-string box "[ ,]+" t))))
          (when (= (length numbers) 4) numbers))
      (let ((width (fancy-toolbar--svg-attr attrs "width"))
            (height (fancy-toolbar--svg-attr attrs "height")))
        (when (and width height)
          (list 0 0 (string-to-number width) (string-to-number height)))))))

(defun fancy-toolbar--svg-body-paint (inner)
  "在 INNER 里找图标主体（那个大圆）的形状。
返回 plist（:fill \"url(#…)\" :stroke \"url(#…)\" :stroke-width 13.3 :d \"m …\"）。

判据是「同一个元素同时带 fill:url(#…) 和 stroke:url(#…)」：官方图标里
只有最外层那个圆满足，装饰件要么是纯色，要么只带填充。找不到就返回 nil，
调用方用 `fancy-toolbar-emacs-icon-fallback-color' 兜底。"
  (let ((pos 0)
        found)
    (while (and (not found)
                (string-match "<\\(?:path\\|circle\\|ellipse\\|rect\\)\\b[^>]*>"
                              inner pos))
      ;; 先记下这段的结束位置：下面还要在 tag 上反复 string-match，
      ;; 那会覆盖 match data，等到循环末尾再取就不是这里的位置了。
      (let* ((end (match-end 0))
             (tag (match-string 0 inner))
             (style (and (string-match "style=\"\\([^\"]*\\)\"" tag)
                         (match-string 1 tag)))
             (fill (cond ((and style
                               (string-match "fill:\\(url(#[^)]+)\\)" style))
                          (match-string 1 style))
                         ((string-match "fill=\"\\(url(#[^)]+)\\)\"" tag)
                          (match-string 1 tag))))
             (stroke (cond ((and style
                                 (string-match "stroke:\\(url(#[^)]+)\\)" style))
                            (match-string 1 style))
                           ((string-match "stroke=\"\\(url(#[^)]+)\\)\"" tag)
                            (match-string 1 tag))))
             (width (cond ((and style
                                (string-match "stroke-width:\\([0-9.]+\\)" style))
                           (string-to-number (match-string 1 style)))
                          ((string-match "stroke-width=\"\\([0-9.]+\\)\"" tag)
                           (string-to-number (match-string 1 tag)))))
             (d (and (string-match " d=\"\\([^\"]*\\)\"" tag)
                     (match-string 1 tag))))
        (when (and fill stroke)
          (setq found (list :fill fill :stroke stroke
                            :stroke-width width :d d)))
        (setq pos end)))
    found))

(defun fancy-toolbar--path-tokens (d)
  "把路径字符串 D 切成命令字母与数字的序列。"
  (let ((pos 0)
        out)
    (while (string-match "\\([A-Za-z]\\)\\|\\(-?[0-9]*\\.?[0-9]+\\)" d pos)
      (push (match-string 0 d) out)
      (setq pos (match-end 0)))
    (nreverse out)))

(defun fancy-toolbar--path-bbox (d)
  "估算路径 D 的包围盒，返回 (X0 Y0 X1 Y1)；解析不了时返回 nil。

只认 M/L/C/Z（大写绝对值、小写相对值），官方图标的圆就是「m + 一串 c」。
三次曲线每段采样 16 个点，所以量到的是曲线本身的边界，而不是控制点的
外包框——把圆对齐到它自己的轮廓，胶囊的左端才正好是那个圆。"
  (let ((tokens (fancy-toolbar--path-tokens d))
        (i 0)
        (cmd nil)
        (x 0.0)
        (y 0.0)
        (x0 nil)
        (y0 nil)
        (x1 nil)
        (y1 nil))
    (when tokens
      (cl-labels ((num (k) (string-to-number (or (nth k tokens) "0")))
                  (track (px py)
                         (setq x0 (if x0 (min x0 px) px)
                               y0 (if y0 (min y0 py) py)
                               x1 (if x1 (max x1 px) px)
                               y1 (if y1 (max y1 py) py))))
        (while (< i (length tokens))
          (let ((token (nth i tokens)))
            (cond
             ((string-match-p "\\`[A-Za-z]" token)
              (setq cmd token
                    i (1+ i)))
             ((null cmd) (setq i (1+ i)))
             ((memq (aref cmd 0) '(?M ?m))
              (let ((px (num i))
                    (py (num (1+ i))))
                (if (eq (aref cmd 0) ?m)
                    (setq x (+ x px) y (+ y py))
                  (setq x px y py))
                (track x y)
                (setq i (+ i 2))
                ;; moveto 后面跟着的坐标对按 lineto 处理
                (setq cmd (if (eq (aref cmd 0) ?m) "l" "L"))))
             ((memq (aref cmd 0) '(?L ?l))
              (let ((px (num i))
                    (py (num (1+ i))))
                (if (eq (aref cmd 0) ?l)
                    (setq x (+ x px) y (+ y py))
                  (setq x px y py))
                (track x y)
                (setq i (+ i 2))))
             ((memq (aref cmd 0) '(?C ?c))
              (let* ((rel (eq (aref cmd 0) ?c))
                     (raw (list (num i) (num (1+ i)) (num (+ i 2))
                                (num (+ i 3)) (num (+ i 4)) (num (+ i 5))))
                     (c1x (if rel (+ x (nth 0 raw)) (nth 0 raw)))
                     (c1y (if rel (+ y (nth 1 raw)) (nth 1 raw)))
                     (c2x (if rel (+ x (nth 2 raw)) (nth 2 raw)))
                     (c2y (if rel (+ y (nth 3 raw)) (nth 3 raw)))
                     (ex (if rel (+ x (nth 4 raw)) (nth 4 raw)))
                     (ey (if rel (+ y (nth 5 raw)) (nth 5 raw))))
                (dotimes (step 16)
                  (let* ((s (/ (float (1+ step)) 16.0))
                         (m (- 1.0 s))
                         (a (* m m m))
                         (b (* 3 m m s))
                         (c (* 3 m s s))
                         (e (* s s s)))
                    (track (+ (* a x) (* b c1x) (* c c2x) (* e ex))
                           (+ (* a y) (* b c1y) (* c c2y) (* e ey)))))
                (setq x ex
                      y ey
                      i (+ i 6))))
             ((memq (aref cmd 0) '(?Z ?z))
              (setq i (1+ i)))
             (t (setq i (1+ i))))))
        (and x0 (list x0 y0 x1 y1))))))

(defun fancy-toolbar--svg-canvas (x y w h color)
  "铺满整块画布的矩形，用来给圆角之外的角落垫底色。
X Y W H 是画布在用户坐标里的范围，COLOR 为 nil 时不画、四角保持透明。
`fancy-toolbar-image' 那条路也是这么做的（先铺 `:background' 再画形状），
两边的角看起来才一致：都是「工具栏的底色」，而不是图像本身的透明黑。"
  (and color
       (format (concat "<rect x=\"%s\" y=\"%s\" width=\"%s\" height=\"%s\""
                       " fill=\"%s\"/>")
               x y w h color)))

(defun fancy-toolbar--emacs-icon-image (file version &optional background)
  "把 FILE 里的 Emacs 图标渲成 image。
VERSION 为 nil 时是纯图标（按徽章高度缩放）；否则把图标外面那个圆横向
拉成胶囊、右边接 VERSION。FILE 解析不了时返回 nil。
BACKGROUND 是整块画布的底色，默认 `fancy-toolbar-background'；nil 表示
不铺底、四个角留透明。

两种样式都走「数据 SVG + 显式宽高」这一条路：直接 `create-image' 一个
SVG 文件时，Emacs 会拿 `image-scaling-factor' 再缩一次，名义上 16 像素
的图标会被放大成一倍半，和旁边徽章对不齐。

胶囊不是另画一块同色的底，而是让图标的那个圆自己拉长：把图标内容原样
内联进一张更宽的 SVG，再在图标底下画一个圆角矩形——用的还是图标自己的
渐变和描边，位置按圆的路径包围盒对齐，于是圆的左半就是胶囊的左端。"
  (let* ((parts (fancy-toolbar--svg-parts file))
         (viewbox (and parts (fancy-toolbar--svg-viewbox (car parts)))))
    (when (and viewbox
               (> (nth 2 viewbox) 0)
               (> (nth 3 viewbox) 0))
      (let* ((background (if (eq background 'transparent)
                             nil
                           (or background fancy-toolbar-background)))
             (height fancy-toolbar-height)
             (inner (cdr parts))
             (opens (concat "<svg" (fancy-toolbar--svg-namespaces (car parts))))
             (x0 (float (nth 0 viewbox)))
             (y0 (float (nth 1 viewbox)))
             (vw (float (nth 2 viewbox)))
             (vh (float (nth 3 viewbox))))
        (if (null version)
            ;; 纯图标：原样沿用图标的 viewBox，等比缩到徽章高度
            (let ((xml (concat opens
                               " width=\"" (number-to-string height) "\""
                               " height=\"" (number-to-string height) "\""
                               " viewBox=\""
                               (format "%s %s %s %s" x0 y0 vw vh)
                               "\">"
                               (or (fancy-toolbar--svg-canvas
                                    x0 y0 vw vh background)
                                   "")
                               inner "</svg>")))
              (create-image xml 'svg t :ascent 'center
                            :width height :height height))
          (let* ((paint (fancy-toolbar--svg-body-paint inner))
                 (sw (float (or (plist-get paint :stroke-width) (/ vh 80.0))))
                 ;; 主体那个圆的包围盒（路径本身，不含描边）；解析不出来
                 ;; 就退回 viewBox，虽然会露出一圈圆的描边，但不至于画歪。
                 (bbox (or (and (plist-get paint :d)
                                (fancy-toolbar--path-bbox (plist-get paint :d)))
                           (list x0 y0 (+ x0 vw) (+ y0 vh))))
                 (bx0 (float (nth 0 bbox)))
                 (by0 (float (nth 1 bbox)))
                 (bx1 (float (nth 2 bbox)))
                 (by1 (float (nth 3 bbox)))
                 ;; 画布从圆的最外沿（路径 ± 半个描边）算起
                 (left (- bx0 (/ sw 2.0)))
                 (top (- by0 (/ sw 2.0)))
                 (right (+ bx1 (/ sw 2.0)))
                 (icon-height (+ (- by1 by0) sw))
                 (unit (/ icon-height (float height))) ; 一个像素多少用户单位
                 (size (float fancy-toolbar-emacs-icon-font-size))
                 (gap 4.0)
                 (trail 3.0)
                 (icon-width (/ (- right left) unit))
                 (text-width
                  (float (funcall (or fancy-toolbar-width-function
                                      #'fancy-toolbar-string-width)
                                  version (max 1 (round size)))))
                 (width (round (+ icon-width gap text-width trail)))
                 (units (* width unit))
                 (capsule
                  (format (concat "<rect x=\"%s\" y=\"%s\""
                                  " width=\"%s\" height=\"%s\""
                                  " rx=\"%s\" ry=\"%s\" fill=\"%s\"%s/>")
                          bx0 by0
                          (- units (- bx0 left))
                          (- by1 by0)
                          (/ (- by1 by0) 2.0) (/ (- by1 by0) 2.0)
                          (or (plist-get paint :fill)
                              fancy-toolbar-emacs-icon-fallback-color)
                          (if (plist-get paint :stroke)
                              (format " stroke=\"%s\" stroke-width=\"%s\""
                                      (plist-get paint :stroke) sw)
                            "")))
                 ;; 白色与图标里的 E 同色；基线用徽章统一的 0.36 比例
                 (label
                  (format (concat "<text x=\"%s\" y=\"%s\" fill=\"#FFFFFF\""
                                  " font-size=\"%s\" font-weight=\"%s\""
                                  " text-anchor=\"start\">%s</text>")
                          (+ right (* gap unit))
                          (+ by0 (/ (- by1 by0) 2.0)
                             (* size unit fancy-toolbar-baseline-ratio))
                          (* size unit)
                          fancy-toolbar-font-weight
                          (xml-escape-string version)))
                 (xml (concat opens
                              " width=\"" (number-to-string width) "\""
                              " height=\"" (number-to-string height) "\""
                              " viewBox=\""
                              (format "%s %s %s %s" left top units icon-height)
                              "\">"
                              (or (fancy-toolbar--svg-canvas
                                   left top units icon-height background)
                                  "")
                              capsule inner label "</svg>")))
            (create-image xml 'svg t :ascent 'center
                          :width width :height height)))))))

(defun fancy-toolbar-emacs-icon-image (&optional style file background)
  "按 STYLE 生成 Emacs 按钮的 image；用不上图标时返回 nil。
STYLE 默认 `fancy-toolbar-emacs-icon-style'，FILE 默认从安装目录找。
BACKGROUND 是整块画布的底色，默认 `fancy-toolbar-background'；传
`transparent' 就不铺底，四个角留透明。
`drawn' 或者找不到、解析不了图标时返回 nil，由调用方画自绘徽章。"
  (let ((style (or style fancy-toolbar-emacs-icon-style))
        (file (or file (fancy-toolbar--emacs-icon-file))))
    (when (and file (not (eq style 'drawn)) (file-readable-p file))
      (cond
       ((eq style 'icon)
        (fancy-toolbar--emacs-icon-image file nil background))
       ((eq style 'icon-version)
        (fancy-toolbar--emacs-icon-image file (fancy-toolbar-emacs-version)
                                         background))))))

;; *** 实心主题的 Emacs 徽章
;;   实心主题要的是「一整块颜色」，所以不走胶囊那条路：把色块按主题的
;;   轮廓画出来（左直角贴窗口，右边斜切或收尖），再让图标自己也换成
;;   同一个颜色——图标里那个圆就和色块融成一体，只剩白色的 E 浮在
;;   色块上，跟 mixed 的胶囊是一个路子。
;;
;;   为什么非得压成一个颜色？因为接缝是两块各画一半的：下一块要用
;;   「本块的颜色」去补自己那半个三角，而这个颜色只能是一个纯色。
;;   图标原本的渐变在竖直方向上从浅紫到品红，补出来的三角必然对不上，
;;   会在接缝处露出一条色差。压平之后两边是同一个色值，严丝合缝。

(defun fancy-toolbar--svg-flatten (inner color)
  "把 INNER 里图标主体的渐变填充换成纯色 COLOR，并去掉外发光。
INNER 是图标 SVG 的内部内容；解析不出主体时原样返回。"
  (let ((paint (fancy-toolbar--svg-body-paint inner)))
    (when paint
      (dolist (url (delq nil (list (plist-get paint :fill)
                                   (plist-get paint :stroke))))
        (setq inner (replace-regexp-in-string
                     (regexp-quote url) color inner t t))))
    ;; 图标底下那层带模糊滤镜的投影：色块是平涂的，它会变成一圈脏边
    (replace-regexp-in-string "<path\\b[^>]*filter:url([^>]*>" "" inner)))

(defun fancy-toolbar--block-outline (shape width height join-right &optional angle)
  "算出实心色块的轮廓，返回 (POINTS . CORNER)，都按像素计。
左边缘永远是竖直线（这块贴在窗口左沿），右侧按 SHAPE 收口：
slant-right 是「/」、slant-left 是「\\」、chevron 是「>」。
JOIN-RIGHT 非空表示右边还有同族色块要拼，此时斜边只画接缝那半个，
另半个留给下一块补；CORNER 就是需要涂成下一块颜色的那个三角（没有
邻居时为 nil）。ANGLE 是倾角（度），nil 时取形状的默认角度——和
`fancy-toolbar-image' 用的是同一套量法，两边必须一致，否则 Emacs 徽章
的斜边会和紧跟着的那块对不上。"
  (let* ((spec (list :h height :angle (or angle (fancy-toolbar--default-angle shape))))
         (slant (fancy-toolbar--slant-width spec))
         (half (/ slant 2.0))
         (tip (fancy-toolbar--chevron-tip spec))
         (mid (/ height 2.0))
         (w (float width)))
    (pcase shape
      ('slant-right
       (if join-right
           (cons (list (cons 0 0) (cons w 0) (cons w mid)
                       (cons (- w half) height) (cons 0 height))
                 (list (cons (- w half) height) (cons w height) (cons w mid)))
         (cons (list (cons 0 0) (cons w 0) (cons (- w slant) height)
                     (cons 0 height))
               nil)))
      ('slant-left
       (if join-right
           (cons (list (cons 0 0) (cons (- w half) 0) (cons w mid)
                       (cons w height) (cons 0 height))
                 (list (cons (- w half) 0) (cons w 0) (cons w mid)))
         (cons (list (cons 0 0) (cons (- w slant) 0) (cons w height)
                     (cons 0 height))
               nil)))
      (_
       (if join-right
           (cons (list (cons 0 0) (cons w 0) (cons w height) (cons 0 height))
                 nil)
         (cons (list (cons 0 0) (cons (- w tip) 0) (cons w mid)
                     (cons (- w tip) height) (cons 0 height))
               nil))))))

(defconst fancy-toolbar--emacs-block-trail 5.0
  "实心主题的 Emacs 徽章右侧至少多留的几像素，免得版本号压到斜边上。
默认 30° 的斜切在 16 像素高的工具栏上要留 4.62 像素，5 像素有余量；
角度调大时按实际跨度再放宽（见 `fancy-toolbar--emacs-block-image'）。")

(defun fancy-toolbar--emacs-block-image (color shape &optional background angle)
  "生成实心主题的 Emacs 徽章：一块实心色块，左边嵌图标，右边接版本号。
COLOR 是色块颜色（邻居补切角时用的也是它）；SHAPE 取 slant-right /
slant-left / chevron；BACKGROUND 是画布底色，默认 `fancy-toolbar-background'；
ANGLE 是倾角（度），nil 表示用形状的默认角度。
读不到图标文件时返回 nil，调用方退回纯文字徽章。

左右邻居的信息从渲染核心的动态变量里取：右边还有同族色块时，右边只
画接缝那半个斜边，另半个三角涂成下一块的颜色。"
  (let* ((file (fancy-toolbar--emacs-icon-file))
         (angle (or angle (fancy-toolbar--default-angle shape)))
         (parts (and file (fancy-toolbar--svg-parts file)))
         (viewbox (and parts (fancy-toolbar--svg-viewbox (car parts)))))
    (when (and viewbox (> (nth 2 viewbox) 0) (> (nth 3 viewbox) 0))
      (let* ((background (if (eq background 'transparent)
                             nil
                           (or background fancy-toolbar-background)))
             (height fancy-toolbar-height)
             (version (fancy-toolbar-emacs-version))
             (join-right fancy-toolbar--render-join-right)
             (key (list color shape angle version join-right background height)))
        (if (equal (car fancy-toolbar--emacs-block-cache) key)
            (cdr fancy-toolbar--emacs-block-cache)
          (let* ((inner (fancy-toolbar--svg-flatten (cdr parts) color))
                 (opens (concat "<svg"
                                (fancy-toolbar--svg-namespaces (car parts))))
                 (x0 (float (nth 0 viewbox)))
                 (y0 (float (nth 1 viewbox)))
                 (vw (float (nth 2 viewbox)))
                 (vh (float (nth 3 viewbox)))
                 (paint (fancy-toolbar--svg-body-paint (cdr parts)))
                 (sw (float (or (plist-get paint :stroke-width) (/ vh 80.0))))
                 ;; 主体那个圆的包围盒：色块的高度就按它算，这样图标正好
                 ;; 撑满徽章，和 mixed 的胶囊一样高。
                 (bbox (or (and (plist-get paint :d)
                                (fancy-toolbar--path-bbox (plist-get paint :d)))
                           (list x0 y0 (+ x0 vw) (+ y0 vh))))
                 (bx0 (float (nth 0 bbox)))
                 (by0 (float (nth 1 bbox)))
                 (bx1 (float (nth 2 bbox)))
                 (by1 (float (nth 3 bbox)))
                 (left (- bx0 (/ sw 2.0)))
                 (top (- by0 (/ sw 2.0)))
                 (right (+ bx1 (/ sw 2.0)))
                 (icon-height (+ (- by1 by0) sw))
                 (unit (/ icon-height (float height))) ; 一个像素多少用户单位
                 (size (float fancy-toolbar-emacs-icon-font-size))
                 (gap 4.0)
                 (icon-width (/ (- right left) unit))
                 (text-width
                  (float (funcall (or fancy-toolbar-width-function
                                      #'fancy-toolbar-string-width)
                                  version (max 1 (round size)))))
                 (width (round (+ icon-width gap text-width
                                  ;; 角度越大斜边伸得越远，版本号也要跟着让
                                  (max fancy-toolbar--emacs-block-trail
                                       (/ (fancy-toolbar--slant-width
                                           (list :h height :angle angle))
                                          2.0)))))
                 (units (* width unit))
                 (outline (fancy-toolbar--block-outline
                           shape width height join-right angle))
                 (px-x (lambda (px) (+ left (* px unit))))
                 (px-y (lambda (py) (+ top (* py unit))))
                 (polygon
                  (lambda (points fill)
                    (format "<polygon points=\"%s\" fill=\"%s\"/>"
                            (mapconcat (lambda (point)
                                         (format "%s,%s"
                                                 (funcall px-x (car point))
                                                 (funcall px-y (cdr point))))
                                       points " ")
                            fill)))
                 (label
                  (format (concat "<text x=\"%s\" y=\"%s\" fill=\"%s\""
                                  " font-size=\"%s\" font-weight=\"%s\""
                                  " text-anchor=\"start\">%s</text>")
                          (+ right (* gap unit))
                          (+ by0 (/ (- by1 by0) 2.0)
                             (* size unit fancy-toolbar-baseline-ratio))
                          (or fancy-toolbar-text-color "#FFFFFF")
                          (* size unit)
                          fancy-toolbar-font-weight
                          (xml-escape-string version)))
                 (xml (concat opens
                              " width=\"" (number-to-string width) "\""
                              " height=\"" (number-to-string height) "\""
                              " viewBox=\""
                              (format "%s %s %s %s" left top units icon-height)
                              "\">"
                              (or (fancy-toolbar--svg-canvas
                                   left top units icon-height background)
                                  "")
                              (if (cdr outline)
                                  (funcall polygon (cdr outline) join-right)
                                "")
                              (funcall polygon (car outline) color)
                              inner label "</svg>"))
                 (image (create-image xml 'svg t :ascent 'center
                                      :width width :height height)))
            (setq fancy-toolbar--emacs-block-cache (cons key image))
            image))))))

;;;###autoload
(defun fancy-toolbar-show-version ()
  "在回显区显示当前 Emacs 版本。"
  (interactive)
  (message "Emacs %s" emacs-version))
(defun fancy-toolbar-add-emacs-button (&rest args)
  "添加 Emacs 按钮，点击显示 `emacs-version'。

样式取 :style，缺省用 `fancy-toolbar-emacs-icon-style'；用图标的那两种
在找不到图标时自动退回自绘，不会留一个空白按钮。

ARGS：
  :style    icon / icon-version / drawn，见 `fancy-toolbar-emacs-icon-style'。
  :key      工具栏里的键，默认 `emacs-button'。
  :file     指定图标 SVG，覆盖 `fancy-toolbar-emacs-icon-file'。
  :background 画布底色，默认 `fancy-toolbar-background'；给 `transparent'
            就让圆角之外透出底下的东西（一般用不着）。
  :version  自绘样式是否带版本号，默认 `fancy-toolbar-emacs-drawn-version'。"
  (let* ((style (or (plist-get args :style) fancy-toolbar-emacs-icon-style))
         (key (or (plist-get args :key) 'emacs-button))
         (version (fancy-toolbar-emacs-version))
         (show-version (if (plist-member args :version)
                           (plist-get args :version)
                         fancy-toolbar-emacs-drawn-version))
         (label (if show-version (format "Emacs %s" version) "Emacs"))
         (image (fancy-toolbar-emacs-icon-image
                 style (plist-get args :file) (plist-get args :background))))
    (if image
        (fancy-toolbar-define key nil
                              :image image
                              :command #'fancy-toolbar-show-version
                              :help (format "显示 Emacs 版本（当前 %s）" version))
      (fancy-toolbar-define key label
                            :shape 'capsule
                            :stroke "#855CD6"
                            :fill fancy-toolbar-background
                            :text-color fancy-toolbar-outline-text-color
                            :stroke-width 2
                            :command #'fancy-toolbar-show-version
                            :help (format "显示 Emacs 版本（当前 %s）" version)))))

;; ** 占位块

(defun fancy-toolbar-spacer (&optional width)
  "生成一个宽 WIDTH 的透明占位图片，用于在徽章之间拉开间距。"
  (let* ((width (or width 10))
         (svg (svg-create width 1)))
    (svg-rectangle svg 0 0 width 1 :fill fancy-toolbar-background)
    (svg-image svg :ascent 'center :width width :height 1)))

(defun fancy-toolbar-add-spacer (&optional key width)
  "在工具栏上插入一个透明占位块，KEY 默认为 `spacer'。
WIDTH 是像素宽度，默认 10。"
  (fancy-toolbar-define (or key 'spacer) nil
                        :image (fancy-toolbar-spacer width)
                        :help ""))

;; * GTK 外观：工具栏零内距
;;   GTK3 构建下工具栏是一个真的 `GtkToolbar'，每个徽章外面套着
;;   `GtkToolButton'。这些控件的内距、边框、relief、底色全部由 GTK
;;   主题的 CSS 决定，Emacs 只是把图片塞进去，之后就不管了。
;;
;;   Emacs 侧只有三个旋钮，而且都管不到按钮内距：
;;     `tool-bar-button-margin' —— GTK 端口会先减掉默认值 4 再取 0
;;        （gtkutil.c：小于 4 的一律等于 0），所以设成 0 没有额外效果；
;;     `tool-bar-button-relief' —— gtkutil.c 根本不读它，它只影响非 GTK
;;        端口，以及初始帧高度的估算；
;;     `tool-bar-border' —— 画的是工具栏与文本区之间那条分隔线，
;;        不是按钮自己的边框。
;;
;;   所以「徽章贴死工具栏边缘」只能落在 GTK 用户样式表上。elisp 没有
;;   设置 GTK CSS 的接口，能做的是把那段规则写进 gtk.css 并保持幂等。
;;   GTK 只在进程启动时读一次这个文件，写完必须重启 Emacs。

(defcustom fancy-toolbar-gtk-css-file
  (expand-file-name "~/.config/gtk-3.0/gtk.css")
  "GTK3 的用户样式表路径。
`fancy-toolbar-gtk-css-install' 只在这一个文件里增删自己那段带标记的
规则，其余内容（你自己写的规则、@import）原样保留。"
  :type 'file
  :group 'fancy-toolbar)

(defcustom fancy-toolbar-gtk-css-selector "window#Emacs"
  "生成规则时用来选中 Emacs 主窗口的选择器。
`window#Emacs' 匹配 GTK 给主窗口设的 CSS id（一般就是程序名）。
如果你用 `emacs --name foo' 启动，或者改过 `x-resource-name'，
这里要跟着改；选择器对不上时不会报错，只是规则不生效。"
  :type 'string
  :group 'fancy-toolbar)

(defcustom fancy-toolbar-gtk-css-manage nil
  "非 nil 时加载本包就把零内距规则同步进 `fancy-toolbar-gtk-css-file'。
必须在 require 之前设，否则本包已经加载完，什么也不会发生：

  (setq fancy-toolbar-gtk-css-manage t)
  (require \\='fancy-toolbar)

默认 nil，因为往用户家目录里的 dotfile 写东西应当由使用者点头。
无论怎么设置，同步之后都要重启 Emacs 才生效。"
  :type 'boolean
  :group 'fancy-toolbar)

(defconst fancy-toolbar--gtk-css-begin
  "/* ===== fancy-toolbar gtk-css begin：自动生成，勿手改 ===== */"
  "生成块的起始标记，`fancy-toolbar-gtk-css-install' 靠它做幂等替换。")

(defconst fancy-toolbar--gtk-css-end
  "/* ===== fancy-toolbar gtk-css end ===== */"
  "生成块的结束标记。")

(defun fancy-toolbar--gtk-css-text ()
  "生成零内距规则，选择器取自 `fancy-toolbar-gtk-css-selector'。
`min-width'/`min-height' 显式清零，是因为不少主题（Adwaita 等）会给
按钮设 24 像素的最小尺寸，光去 padding 压不回 16 像素的徽章高度。"
  (let ((sel fancy-toolbar-gtk-css-selector))
    (concat
     "/* 工具栏容器：去掉内距、外距、边框与底色，压到最小高度 */\n"
     sel " toolbar {\n"
     "  padding: 0;\n"
     "  margin: 0;\n"
     "  border: none;\n"
     "  background: transparent;\n"
     "  box-shadow: none;\n"
     "  min-width: 0;\n"
     "  min-height: 0;\n"
     "}\n\n"
     "/* 工具项及其内部的所有子控件 */\n"
     sel " toolbar toolitem,\n"
     sel " toolbar toolitem * {\n"
     "  padding: 0;\n"
     "  margin: 0;\n"
     "  border: none;\n"
     "  min-width: 0;\n"
     "  min-height: 0;\n"
     "}\n\n"
     "/* 按钮：不画边框、不画底色、不留阴影，SVG 直接贴上去 */\n"
     sel " toolbar toolbutton,\n"
     sel " toolbar toolbutton * {\n"
     "  padding: 0;\n"
     "  margin: 0;\n"
     "  border: none;\n"
     "  background: transparent;\n"
     "  box-shadow: none;\n"
     "  min-width: 0;\n"
     "  min-height: 0;\n"
     "}\n")))

(defun fancy-toolbar--gtk-css-strip (text)
  "从 TEXT 里删掉本包生成的整块，返回剩下的内容。
只有起始标记没有结束标记时报错，宁可不动也不猜着截断——
那可能把你写在后面的规则一起吞掉。"
  (let ((beg (string-match (regexp-quote fancy-toolbar--gtk-css-begin) text)))
    (if (null beg)
        text
      (let ((end (string-match (regexp-quote fancy-toolbar--gtk-css-end)
                               text (match-end 0))))
        (unless end
          (error "gtk.css 里有起始标记却找不到结束标记，先手工修好再试"))
        (concat (substring text 0 beg) (substring text (match-end 0)))))))

(defun fancy-toolbar--gtk-css-read (file)
  "读 FILE，不存在就当空串。"
  (if (file-readable-p file)
      (with-temp-buffer
        (let ((coding-system-for-read 'utf-8))
          (insert-file-contents file))
        (buffer-string))
    ""))

(defun fancy-toolbar--gtk-css-write (file text)
  "把 TEXT 写进 FILE，首次改写前留一份备份。"
  (make-directory (file-name-directory file) t)
  (let ((bak (concat file ".fancy-toolbar-bak")))
    (when (and (file-readable-p file) (not (file-exists-p bak)))
      (copy-file file bak t 'silent)))
  (let ((coding-system-for-write 'utf-8-unix)
        (make-backup-files nil)
        (require-final-newline nil))
    (with-temp-buffer
      (insert text)
      (write-region (point-min) (point-max) file nil 'silent))))

(defun fancy-toolbar-gtk-p ()
  "当前 Emacs 是不是 GTK3 构建（gtk 或 pgtk 都算）。
非 GTK 构建下 gtk.css 与本包这套规则完全没有关系。"
  (and (fboundp 'x-toolkit)
       (eq (x-toolkit) 'gtk)
       (memq window-system '(x pgtk))))

(defun fancy-toolbar-gtk-css-installed-p (&optional file)
  "FILE（默认 `fancy-toolbar-gtk-css-file'）里是否有本包生成的规则。"
  (let* ((file (expand-file-name (or file fancy-toolbar-gtk-css-file)))
         (text (fancy-toolbar--gtk-css-read file)))
    (and (string-match-p (regexp-quote fancy-toolbar--gtk-css-begin) text)
         (string-match-p (regexp-quote fancy-toolbar--gtk-css-end) text)
         t)))

;;;###autoload
(defun fancy-toolbar-gtk-css-install (&optional file)
  "把零内距规则写进 GTK3 用户样式表，返回 t 表示这次真的改了文件。
FILE 默认 `fancy-toolbar-gtk-css-file'。已有的同名块原地替换，其余
内容一律保留；内容本来就一致时不写文件，所以反复调用是安全的。

GTK 只在进程启动时读一次 gtk.css，改完要重启 Emacs 才生效。"
  (interactive)
  (let* ((file (expand-file-name (or file fancy-toolbar-gtk-css-file)))
         (old (fancy-toolbar--gtk-css-read file))
         (base (string-trim-right (fancy-toolbar--gtk-css-strip old)
                                  "[ \t\n]+"))
         (new (concat base
                      (if (string-empty-p base) "" "\n\n")
                      fancy-toolbar--gtk-css-begin "\n"
                      (fancy-toolbar--gtk-css-text)
                      fancy-toolbar--gtk-css-end "\n")))
    (unless (equal old new)
      (fancy-toolbar--gtk-css-write file new)
      t)))

;;;###autoload
(defun fancy-toolbar-gtk-css-remove (&optional file)
  "从 GTK3 用户样式表里撤掉本包生成的规则，返回 t 表示改了文件。
FILE 默认 `fancy-toolbar-gtk-css-file'。其余内容不受影响。"
  (interactive)
  (let* ((file (expand-file-name (or file fancy-toolbar-gtk-css-file)))
         (old (fancy-toolbar--gtk-css-read file))
         (new (string-trim-right (fancy-toolbar--gtk-css-strip old)
                                 "[ \t\n]+")))
    (unless (equal old new)
      (fancy-toolbar--gtk-css-write file (if (string-empty-p new) "" (concat new "\n")))
      t)))

;;;###autoload
(defun fancy-toolbar-gtk-report ()
  "把 GTK 工具栏的实际状况打到回显区，用来排查「为什么还有边距」。"
  (interactive)
  (let* ((file (expand-file-name fancy-toolbar-gtk-css-file))
         (installed (fancy-toolbar-gtk-css-installed-p file))
         (mtime (and (file-exists-p file)
                     (file-attribute-modification-time (file-attributes file))))
         (effective (and mtime before-init-time
                         (time-less-p mtime before-init-time))))
    (message "GTK 构建：%s；工具栏：%s"
             (if (fancy-toolbar-gtk-p) "是" "不是，gtk.css 与本包规则都不起作用")
             (if (fancy-toolbar-gtk-p) "GtkToolbar，内距由主题 CSS 决定" "非 GTK"))
    (message "样式表：%s（%s）" file
             (if installed "已含 fancy-toolbar 规则" "没有 fancy-toolbar 规则"))
    (message "本次会话：%s"
             (cond ((not installed)
                    "规则还没写进去，先 M-x fancy-toolbar-gtk-css-install")
                   (effective "启动时就已读到，规则生效中")
                   (t "文件是启动之后才改的，重启 Emacs 才生效")))
    (message "另：`tool-bar-button-margin' 在 GTK 上小于 4 都等于 0，`tool-bar-button-relief' 没人读，`tool-bar-border' 只画工具栏下面那条线。")))

(when fancy-toolbar-gtk-css-manage
  ;; 写不进样式表不该连累整个包加载
  (condition-case err
      (when (fancy-toolbar-gtk-css-install)
        (message "fancy-toolbar: GTK 样式已更新，重启 Emacs 后生效"))
    (error (message "fancy-toolbar: GTK 样式没装上：%S" err))))

;; * 主题
;;   一套主题 = 一个「把徽章摆好」的函数 + 一个显示名。加载本包时按
;;   `fancy-toolbar-theme' 装上其中一套；运行中换用 `fancy-toolbar-load-theme'。
;;
;;   四套内置主题的差别只在形状与配色上，徽章的**顺序与位置**完全一样：
;;   左边 Emacs → 会话名 → 标签页 → 缓冲区名，右边链式时钟 → 三个窗口按钮。
;;
;;   slant-right  实心右斜平行四边形（默认），分隔线「/」
;;   mixed        混合圆角矩形
;;   slant-left   实心左斜平行四边形，分隔线「\」
;;   arrow        实心箭头，spaceline 风格
;;
;;   三套「实心」主题：整块实底 + 白字，配色由 `fancy-toolbar-solid-colors'
;;   决定（Emacs 紫、缓冲区/日期绿、星期橙、时间蓝、窗口按钮灰）。它们的形状都是「矩形 +
;;   两侧三角」：接缝那侧的三角用邻居的颜色，自己收口那侧用画布底色，
;;   于是整组连成一条色带、行尾是一条干净的斜边，中间不漏工具栏底色。
;;   斜边的角度由 `fancy-toolbar-slant-angle' / `fancy-toolbar-arrow-angle'
;;   决定，也可以用 `fancy-toolbar-load-theme' 的 :angle 一次换掉。

;; ** 版面尺寸

(defcustom fancy-toolbar-default-gap 238
  "默认布局中两组徽章之间的推挤间距（像素）。
这段空白把右边的时钟与窗口按钮推到工具栏末端。原来的值是按宽窗口
调的，换屏幕宽度后可以调小或调大。"
  :type 'integer
  :group 'fancy-toolbar)

(defcustom fancy-toolbar-default-buffer-width 218
  "默认布局中缓冲区名徽章的固定宽度（像素）。
固定宽度可以避免切换缓冲区时后面的徽章跟着左右跳。"
  :type 'integer
  :group 'fancy-toolbar)

(defcustom fancy-toolbar-default-session-width 218
  "默认布局中会话名徽章的固定宽度（像素）。
固定宽度可以避免切换会话时后面的徽章跟着左右跳。箭头形状的尖端与斜切
的留白都算在这 218 里面，所以文字可用宽度比缓冲区徽章略窄一点。"
  :type 'integer
  :group 'fancy-toolbar)

(defcustom fancy-toolbar-default-tab-width 218
  "默认布局中标签页徽章的固定宽度（像素），箭头尖端占其中一部分。"
  :type 'integer
  :group 'fancy-toolbar)

;; ** 主题表

(defvar fancy-toolbar-themes nil
  "已注册的主题表：键为符号，值为 plist。
  :name         显示名（给 `fancy-toolbar-list-themes' 看）。
  :description  一句话说明。
  :setup        布置函数，接收与 `fancy-toolbar-default-setup' 相同的参数。")

(defun fancy-toolbar-register-theme (name &rest args)
  "注册（或替换）名为 NAME 的主题。ARGS 见 `fancy-toolbar-themes'。
想自定义主题就先抄一份内置的布置函数，改完注册进来：

  (fancy-toolbar-register-theme \\='mine
    :name \"我的主题\"
    :description \"绿底圆角 + 橙色时钟\"
    :setup (lambda (&rest _) (fancy-toolbar-add-buffer)))

返回 NAME。"
  (declare (indent 1))
  ;; 追加而不是 `alist-get' 式前插：注册顺序就是 `fancy-toolbar-list-themes'
  ;; 与补全表的顺序，内置主题按「默认 → 其它」的顺序注册。
  (let ((cell (assq name fancy-toolbar-themes)))
    (if cell
        (setcdr cell args)
      (setq fancy-toolbar-themes
            (append fancy-toolbar-themes (list (cons name args))))))
  name)

(defun fancy-toolbar-theme-names ()
  "所有已注册主题的名字（按注册顺序）。"
  (mapcar #'car fancy-toolbar-themes))

;;;###autoload
(defun fancy-toolbar-list-themes ()
  "在回显区列出所有主题的名字与说明。"
  (interactive)
  (message "%s"
           (mapconcat (lambda (entry)
                        (let ((args (cdr entry)))
                          (format "%-12s %s%s"
                                  (car entry)
                                  (or (plist-get args :name) "")
                                  (if (plist-get args :description)
                                      (concat " —— " (plist-get args :description))
                                    ""))))
                      fancy-toolbar-themes "\n")))

(defun fancy-toolbar--theme-setup (theme)
  "取 THEME 的布置函数；没注册就报错并列出可用的。"
  (let ((entry (alist-get theme fancy-toolbar-themes)))
    (unless entry
      (error "未注册的主题：%S（可用：%S）" theme (fancy-toolbar-theme-names)))
    (plist-get entry :setup)))

;; ** 内置主题

;; *** 混合圆角矩形 mixed

(defun fancy-toolbar--setup-mixed (&rest args)
  "混合圆角矩形主题：Emacs 图标胶囊、圆角实心、右箭头、
描边胶囊时钟、描边胶囊窗口按钮。"
  (let* ((icon-dir (plist-get args :icon-dir))
         (emacs-style (plist-get args :emacs-style))
         (gap (or (plist-get args :gap) fancy-toolbar-default-gap))
         (session-width (or (plist-get args :session-width)
                            fancy-toolbar-default-session-width))
         (buffer-width (or (plist-get args :buffer-width)
                           fancy-toolbar-default-buffer-width))
         (tab-width (or (plist-get args :tab-width)
                        fancy-toolbar-default-tab-width))
         (emacs-button (if (plist-member args :emacs-button)
                           (plist-get args :emacs-button)
                         t))
         ;; 会话名徽章：显式给了 :session-source nil 才不插，否则用全局默认。
         ;; 取不到名字时徽章自己会隐藏（predicate），不会留一个空块。
         (session-source (if (plist-member args :session-source)
                             (plist-get args :session-source)
                           fancy-toolbar-session-source))
         (enable (if (plist-member args :enable)
                     (plist-get args :enable)
                   t)))
    (when emacs-button
      (fancy-toolbar-add-emacs-button :style emacs-style))
    (when session-source
      (fancy-toolbar-add-session :source session-source
                                 :shape 'arrow
                                 :fill "#2196f3"
                                 :width session-width))
    (fancy-toolbar-add-tab :shape 'arrow
                           :fill "#2196f3"
                           :width tab-width)
    (fancy-toolbar-add-buffer :shape 'rounded
                              :fill "#4caf50"
                              :width buffer-width)
    (fancy-toolbar-add-spacer 'gap-push gap)
    (fancy-toolbar-add-clock-chain)
    (fancy-toolbar-add-spacer 'gap-min 20)
    (fancy-toolbar-add-window-buttons :icon-dir icon-dir
                                      :order '(min max close))
    (when enable
      (fancy-toolbar-mode 1))
    fancy-toolbar-widgets))

;; *** 实心家族 slant-right / slant-left / arrow

(defun fancy-toolbar--solid-color (key args)
  "取实心主题里 KEY 这一项的颜色：ARGS 优先，其次 `fancy-toolbar-solid-colors'。"
  (or (plist-get args key) (alist-get key fancy-toolbar-solid-colors)))

(defun fancy-toolbar--setup-solid (shape &rest args)
  "实心家族共用的版面：形状统一为 SHAPE，整块实底 + 白字。
Emacs 徽章是一块带图标的紫色实底（左侧直角贴满工具栏左端）；后面
每块都靠左右邻居的颜色把接缝那半个三角补上，于是整行连成一条；
占位块照旧，把工具栏分成「左组 / 时钟 / 窗口按钮」三段。

ARGS 除 `fancy-toolbar-default-setup' 认的那几个，还可以按
`fancy-toolbar-solid-colors' 的键单独换色（:emacs、:session、:tab、:buffer、
:date、:weekday、:time、:control、:control-min、:control-max、
:control-close），另外认一个 :angle —— 整条色带共用的倾角（度）。
缺省时每块按形状自己的默认角度画（见 `fancy-toolbar-slant-angle' 与
`fancy-toolbar-arrow-angle'）；给了 :angle 就一律用它，Emacs 色块、
时钟三段、窗口按钮全都跟着走，接缝才对得上。"
  (let* ((color (lambda (key) (fancy-toolbar--solid-color key args)))
         (icon-dir (plist-get args :icon-dir))
         (gap (or (plist-get args :gap) fancy-toolbar-default-gap))
         (session-width (or (plist-get args :session-width)
                            fancy-toolbar-default-session-width))
         (buffer-width (or (plist-get args :buffer-width)
                           fancy-toolbar-default-buffer-width))
         (tab-width (or (plist-get args :tab-width)
                        fancy-toolbar-default-tab-width))
         (text-color (or (plist-get args :text-color) fancy-toolbar-text-color))
         (emacs-color (funcall color 'emacs))
         (version (fancy-toolbar-emacs-version))
         (emacs-style (or (plist-get args :emacs-style)
                          fancy-toolbar-emacs-icon-style))
         (emacs-button (if (plist-member args :emacs-button)
                           (plist-get args :emacs-button)
                         t))
         (session-source (if (plist-member args :session-source)
                             (plist-get args :session-source)
                           fancy-toolbar-session-source))
         (enable (if (plist-member args :enable)
                     (plist-get args :enable)
                   t))
         ;; 倾角对整块实心色带必须统一：Emacs 色块、链式时钟的每一段、
         ;; 三个窗口按钮都按它画斜边，各画各的就会在接缝处对不上。
         (angle (plist-get args :angle))
         (angle-args (when (plist-member args :angle) (list :angle angle)))
         (shades '((min . control-min) (max . control-max) (close . control-close))))
    (when emacs-button
      ;; 图标徽章：色块由包自己画，所以 :shape 也在，邻居据此知道要拼。
      ;; :surface 是给邻居看的——它要拿这个颜色补自己那半个三角。
      (let ((image (unless (eq emacs-style 'drawn)
                     (lambda () (fancy-toolbar--emacs-block-image
                                 emacs-color shape nil angle)))))
        (if image
            ;; 色块的形状与角度都记在参数里：形状给邻居看（要不要拼）、
            ;; 角度给读参数的人看（图片本身已经把角度画进去了）。
            (apply #'fancy-toolbar-define 'emacs-button nil
                   (append (list :shape shape
                                 :surface emacs-color
                                 :image image
                                 :command #'fancy-toolbar-show-version
                                 :help (format "显示 Emacs 版本（当前 %s）" version))
                           angle-args))
          ;; 读不到图标就退回纯文字，颜色与形状照旧
          (apply #'fancy-toolbar-define 'emacs-button
                 (format "Emacs %s" version)
                 (append (list :shape shape
                               :fill emacs-color
                               :text-color text-color
                               :command #'fancy-toolbar-show-version
                               :help (format "显示 Emacs 版本（当前 %s）" version))
                         angle-args)))))
    (when session-source
      (apply #'fancy-toolbar-add-session
             (append (list :source session-source
                           :shape shape
                           :fill (funcall color 'session)
                           :text-color text-color
                           :width session-width)
                     angle-args)))
    (apply #'fancy-toolbar-add-tab
           (append (list :shape shape
                         :fill (funcall color 'tab)
                         :text-color text-color
                         :width tab-width)
                   angle-args))
    (apply #'fancy-toolbar-add-buffer
           (append (list :shape shape
                         :fill (funcall color 'buffer)
                         :text-color text-color
                         :width buffer-width)
                   angle-args))
    (fancy-toolbar-add-spacer 'gap-push gap)
    (apply #'fancy-toolbar-add-clock-chain
           (append (list :shape shape
                         :color-key :fill
                         :gap 0  ; 无缝：靠切角拼接，不画虚线
                         :colors (list (funcall color 'date)
                                       (funcall color 'weekday)
                                       (funcall color 'time)))
                   angle-args))
    (fancy-toolbar-add-spacer 'gap-min 20)
    (fancy-toolbar-add-window-buttons
     :icon-dir icon-dir
     :order '(min max close)
     ;; 三个按钮挨在一起，同一种灰就看不出边界：按 min → close 由浅到深
     :glyph-args (lambda (key)
                   (append (list :shape shape
                                 :fill (funcall color
                                                (or (alist-get key shades) 'control))
                                 :text-color text-color
                                 :padding 6)
                           angle-args)))
    (when enable
      (fancy-toolbar-mode 1))
    fancy-toolbar-widgets))

(defun fancy-toolbar--setup-slant-right (&rest args)
  "右斜平行四边形主题：分隔线是「/」。"
  (apply #'fancy-toolbar--setup-solid 'slant-right args))

(defun fancy-toolbar--setup-slant-left (&rest args)
  "左斜平行四边形主题：分隔线是「\\」。"
  (apply #'fancy-toolbar--setup-solid 'slant-left args))

(defun fancy-toolbar--setup-arrow (&rest args)
  "箭头主题：spaceline 风格的「>」尖接凹口。"
  (apply #'fancy-toolbar--setup-solid 'chevron args))

;; ** 装上主题

(defun fancy-toolbar-default-setup (&rest args)
  "按 `fancy-toolbar-theme' 布置工具栏，并开启 `fancy-toolbar-mode'。
从左到右依次是：Emacs 徽章 → 会话名 → 标签页 → 缓冲区名 → 推挤空白 →
链式时钟 → 小空白 → 最小化、最大化、关闭。

ARGS 里可给：
  :theme         临时换一套主题（默认取 `fancy-toolbar-theme'）。
  :icon-dir      窗口按钮的图标目录，默认 `fancy-toolbar-icon-directory'。
  :emacs-style   Emacs 按钮样式（mixed 走胶囊；实心主题给 `drawn' 就退回
                 纯文字徽章，其余取值一律用图标色块）。
  :session-source 会话名取哪来：`fancy-toolbar-session-sources' 的键或一个
                 返回字符串的函数，默认 `fancy-toolbar-session-source'；
                 显式给 nil 就不插这块徽章。
  :gap           两组徽章之间的间距。
  :session-width 会话名徽章的固定宽度，默认 `fancy-toolbar-default-session-width'。
  :buffer-width  缓冲区名徽章的固定宽度，默认 `fancy-toolbar-default-buffer-width'。
  :tab-width     标签页徽章的固定宽度，默认 `fancy-toolbar-default-tab-width'。
  :emacs-button  nil 表示不要 Emacs 徽章。
  :enable        nil 表示只注册徽章，不打开 `fancy-toolbar-mode'。
  :angle         实心主题的倾角（度），量法与 `fancy-toolbar-image' 一致：
                 斜边与竖直方向的夹角（锐角）。斜切默认 30°、箭头
                 默认 45°，都给这一项就统一换掉：

                   (fancy-toolbar-load-theme \\='slant-right :angle 40)

注册顺序就是显示顺序，所以调用顺序从最左的徽章开始写。
重复调用只会替换同名徽章，不会产生重复项（换主题请用
`fancy-toolbar-load-theme'，它会先清干净）。"
  (let ((theme (or (plist-get args :theme) fancy-toolbar-theme)))
    (apply (fancy-toolbar--theme-setup theme)
           (fancy-toolbar--plist-delete args '(:theme)))))

;;;###autoload
(defun fancy-toolbar-load-theme (&optional theme &rest args)
  "换上 THEME 主题并立刻重排工具栏。
THEME 默认取当前 `fancy-toolbar-theme'；ARGS 原样交给该主题的布置函数
（例如 `(fancy-toolbar-load-theme \\='arrow :buffer \"#2e7d32\")'）。

与 `fancy-toolbar-default-setup' 的区别是先清空徽章表与工具栏，所以旧主题
里那些这一套没有的徽章不会残留。"
  (interactive
   (list (intern (completing-read "主题（TAB 看全部）："
                                  (fancy-toolbar-theme-names) nil t))))
  (let ((theme (if (stringp theme) (intern theme)
                 (or theme fancy-toolbar-theme))))
    (fancy-toolbar--theme-setup theme)   ; 先校验，别再往下白干
    (setq fancy-toolbar-theme theme
          fancy-toolbar-widgets nil)
    (when (boundp 'tool-bar-map)
      (setq tool-bar-map (make-sparse-keymap)))
    (apply #'fancy-toolbar-default-setup (append (list :theme theme) args))
    (when fancy-toolbar-mode
      (fancy-toolbar-apply t))
    (force-mode-line-update t)
    fancy-toolbar-widgets))

;; ** 注册内置主题

(fancy-toolbar-register-theme 'slant-right
  :name "右斜平行四边形"
  :description "默认：整块实心，分隔线「/」，左邻颜色补切角"
  :setup #'fancy-toolbar--setup-slant-right)

(fancy-toolbar-register-theme 'mixed
  :name "混合圆角矩形"
  :description "Emacs 图标胶囊 + 圆角实心 + 描边胶囊 + 右箭头"
  :setup #'fancy-toolbar--setup-mixed)

(fancy-toolbar-register-theme 'slant-left
  :name "左斜平行四边形"
  :description "整块实心，分隔线「\\」，左邻颜色补切角"
  :setup #'fancy-toolbar--setup-slant-left)

(fancy-toolbar-register-theme 'arrow
  :name "箭头（spaceline 风）"
  :description "整块实心，「>」尖接凹口，连成一条箭头链"
  :setup #'fancy-toolbar--setup-arrow)

;; * 加载即生效
;;   想让本包只提供工具、不接管工具栏，在 require 之前设
;;   `fancy-toolbar-auto-setup' 为 nil。

(defcustom fancy-toolbar-auto-setup t
  "非 nil 时加载本包立即执行 `fancy-toolbar-default-setup'。
想自己拼工具栏，就在 require 之前把这项设为 nil，再手动调
`fancy-toolbar-add-*' 或 `fancy-toolbar-define'。"
  :type 'boolean
  :group 'fancy-toolbar)

(when fancy-toolbar-auto-setup
  ;; 主题装不上（比如主题名拼错、图标目录不可读）不该连累整个包加载
  (condition-case err
      (fancy-toolbar-default-setup)
    (error (message "fancy-toolbar: 默认主题 %s 没有装上：%S"
                    fancy-toolbar-theme err))))

;; * 提供

(provide 'fancy-toolbar)

;;; fancy-toolbar.el ends here
