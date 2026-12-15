# fancy-toolbar

中文 | [English](README.en.md)

用 SVG 画 Emacs 工具栏徽章的包：**形状**和**文字**彻底分开——文字可以是字符串，也可以是每次刷新都会重新求值的函数；形状可以是圆角、胶囊，也可以是相邻两块能拼成连续色带的斜切与箭头。

默认主题是 `slant-right`（整块实心、右斜平行四边形），`require` 后立即把整条工具栏布置好并开启 `fancy-toolbar-mode`：

![默认布局：Emacs 徽章 + 会话名 + 标签页 + 缓冲区名 + 链式时钟 + 窗口按钮](images/default-layout.png)

这个包全部由 AI (DeepSeek-v4.1-flash) 完成，仅作展示。有任何想法可自己随意更改。

该包仅经过 Ubuntu 22.04/Emacs 31.1 测试。

## 为什么做这个包

这是一个临时或者说过渡包，希望以后 Emacs 能够用 `GtkHeaderBar` 重新组织界面，这比 `MenuBar`、`TitleBar` 更为灵活自由。

我主要想要一条贴在窗口最顶部、信息随状态实时更新、能够拖动窗口放大放小、支持窗口贴靠功能、类似 `GtkHeaderBar` 时的功能，Emacs 自带的三条路各缺一块：

- **`tab-bar`**：能放标签页和自己的徽章，但点空白处拖不动窗口——它拿不到窗口管理器给的移动、最大化、半屏贴靠、贴边吸附这些机会，只有标题栏和原生工具栏才有。
- **`header-line`**：挂在**窗口**上，而不是 **frame** 上。分屏后每个窗口各有一条，左右分屏时只盖住半边；而且它属于窗口内容，随窗口重绘，不是整帧的 chrome。
- **原生工具栏（`tool-bar-map`）**：唯一真正 frame 级别、由 GTK 画的条，内容可以随时间、缓冲区变化，但只提供「按钮 + 固定图片」的接口，文字不能变、形状不能拼。

`fancy-toolbar` 补的就是最后这一公里：

- **文字现算**：时钟、缓冲区名、标签页名、当前会话名，每次刷新重新求值。
- **形状与文字解耦**：同一个渲染器配不同形状后端；新增形状只要十几行。
- **支持拼接**：`slant-right` / `slant-left` / `chevron` 相邻两块会自动用邻居颜色补齐接缝，拼成一条连续的色带。
- **主题化**：一套主题 = 一个布置函数，内置四套，副标题换一行即可；也能注册自己的主题。
- **开箱即用**：内置 Emacs 按钮、会话名、标签页、缓冲区名、链式时钟、窗口三键和默认布局。

`fancy-toolbar` 的不足：

- 对象无法右对齐，只能从左到右排列，毕竟 `GtkToolBar` 不支持右对齐。
- 无法自由绘制可拖动窗口的区域，`Elisp` 无法创建 `Gtk` 对象，中间的空白其实就是空白的 `SVG` 图片。拖动窗口也只能在最右边没有内容的区域拖动窗口。

## 效果

四套内置主题（真实 GTK 工具栏截图，从上到下：`slant-right`、`mixed`、`slant-left`、`arrow`）：

![四套主题：右斜平行四边形、混合圆角矩形、左斜平行四边形、箭头](images/themes-live.png)

其他特性一览：

![六种内置形状](images/shapes.png)

![一行工具栏的效果](images/toolbar-row.png)

![时钟描边粗细与字号对比](images/clock-widths.png)

![三种 Emacs 按钮样式：纯图标、图标 + 版本号、包自绘](images/emacs-icon-styles.png)

![不同角度的斜切与箭头（slant 15/30/45°，arrow 30/45/60°）](images/angles.png)

## 安装

> **⚠️ 装好之后的第一件事：运行一次 `M-x fancy-toolbar-gtk-css-install`，然后完全重启 Emacs。**
>
> GTK 主题默认会给工具栏里的每个按钮留出内距、边框和底色，徽章图片与工具栏之间会出现一圈缝隙，看上去像浮在小按钮框里。安装本包后请首先执行一次 **`M-x fancy-toolbar-gtk-css-install`**（也可在配置里调用 `(fancy-toolbar-gtk-css-install)`），它会自动把清零内距的规则写进 `~/.config/gtk-3.0/gtk.css`，原有内容保留。这样 GTK 工具栏的徽章图片才能紧贴栏面、彼此无缝衔接。
>
> **GTK 只在启动时读取一次 `gtk.css`，所以执行完必须彻底重启 Emacs 才会生效。** 重启后工具栏会明显更紧凑、连续，美观很多。想撤销时运行 `M-x fancy-toolbar-gtk-css-remove` 并再次重启。

### 依赖

- Emacs **27.1** 及以上。
- 带 SVG 支持的图形界面（GTK / X 或 pgtk）：`(image-type-available-p 'svg)` 应返回非 `nil`。
- 只用到 Emacs 内置库（`svg`、`cl-lib`、`subr-x`、`seq`），不依赖任何第三方包。

### 方式一：`package-vc`（Emacs 29+）

```elisp
(package-vc-install "https://github.com/chxp/fancy-toolbar")
```

（把地址换成仓库实际地址。）

### 方式二：`straight.el` + `use-package`

```elisp
(use-package fancy-toolbar
  :straight (:host github :repo "chxp/fancy-toolbar")
  :init
  (setq fancy-toolbar-session-prefix "ES: "))
```

### 方式三：手动放进 `load-path`

```elisp
(add-to-list 'load-path "/path/to/fancy-toolbar")
(require 'fancy-toolbar)
```

用 `use-package` 管理本地目录：

```elisp
(use-package fancy-toolbar
  :load-path "/path/to/fancy-toolbar"
  :init
  (setq fancy-toolbar-theme 'slant-right)       ; 在 require 之前设，见下
  (setq fancy-toolbar-session-prefix "ES: "))
```

> **提示**：主题（`fancy-toolbar-theme`）和会话名前缀这类变量要放在 `:init`（或 `:config` 之外的加载前位置），不要在 `:config` 里再调 `fancy-toolbar-load-theme`——`require` 时已经按这些变量建好了徽章，再调一次只是白重建。
>
> 用 `:custom` 也可以，但 Emacs 31 自带的 `use-package`（2.4.x）会把 `:custom` 的值当作**表达式**求值，符号必须写成 `'slant-right`，否则会报 `void-variable: slant-right`，并且半路失败连包都不加载：
>
> ```elisp
> (use-package fancy-toolbar
>   :load-path "/path/to/fancy-toolbar"
>   :custom
>   (fancy-toolbar-session-prefix "ES: ")
>   (fancy-toolbar-theme 'slant-right))
> ```

### 加载即生效

`(require 'fancy-toolbar)` 会立刻按 `fancy-toolbar-theme`（默认 `slant-right`）调用 `fancy-toolbar-default-setup`，并开启 `fancy-toolbar-mode`。不想被接管就提前关掉：

```elisp
(setq fancy-toolbar-auto-setup nil)
(require 'fancy-toolbar)
```

想换默认主题，在 `require` 之前设 `fancy-toolbar-theme`：

```elisp
(setq fancy-toolbar-theme 'arrow)
(require 'fancy-toolbar)
```

运行中换主题、或者传参数：

```elisp
(fancy-toolbar-load-theme 'mixed)              ; 换主题（先清空旧徽章再重排）
(fancy-toolbar-load-theme 'arrow :buffer "#2e7d32") ; 顺手换缓冲区名的颜色
(fancy-toolbar-load-theme 'arrow :angle 35)    ; 统一换倾角
M-x fancy-toolbar-list-themes                   ; 看有哪些主题
```

> **重点提醒**：装好包后先运行 **`M-x fancy-toolbar-gtk-css-install`**，再完全重启 Emacs，去掉 GTK 工具栏按钮的内距。少了这一步，徽章图片和工具栏之间会留有缝隙，效果大打折扣；做完后徽章才能贴紧工具栏、连成整条色带（详见「GTK 工具栏零内距」）。

## 快速上手：默认布局

从左到右依次是：

```
Emacs 按钮 → 会话名 → 标签页 → 缓冲区名 → 推挤空白 → 链式时钟 → 小空白 → 最小化 / 最大化 / 关闭
```

加载时执行的内容等价于：

```elisp
(fancy-toolbar-default-setup)
;; 展开后就是（注册顺序 = 从左到右）：
(fancy-toolbar-add-emacs-button)           ; 图标 + 版本号，点击显示 emacs-version
(fancy-toolbar-add-session :width 218)     ; 当前会话名（默认 easysession）
(fancy-toolbar-add-tab :width 218)         ; 当前标签页名，多标签页时才出现
(fancy-toolbar-add-buffer :width 218)      ; 当前缓冲区名
(fancy-toolbar-add-spacer 'gap-push 238)   ; 把右半组推到末端
(fancy-toolbar-add-clock-chain)            ; 日期 — 星期 — 时间
(fancy-toolbar-add-spacer 'gap-min 20)
(fancy-toolbar-add-window-buttons :order '(min max close))
(fancy-toolbar-mode 1)
```

尺寸默认值：

| 项目 | 默认值 | 对应变量 |
| --- | --- | --- |
| 徽章高度 / 字号 | 16 px / 16 px | `fancy-toolbar-height` / `fancy-toolbar-font-size` |
| 时钟字号 | 15 px | `fancy-toolbar-clock-font-size` |
| 两组徽章间距 | 238 px | `fancy-toolbar-default-gap` |
| 会话名 / 标签页 / 缓冲区名宽度 | 218 px | `fancy-toolbar-default-session-width` / `-tab-width` / `-buffer-width` |
| 动态刷新间隔 | 20 秒 | `fancy-toolbar-refresh-interval` |

`fancy-toolbar-default-setup` 接受的参数（`fancy-toolbar-load-theme` 与自定义主题的 `:setup` 也一样）：

| 参数 | 说明 |
| --- | --- |
| `:theme` | 临时指定主题，默认 `fancy-toolbar-theme` |
| `:enable` | `nil` 表示只注册徽章，不打开 `fancy-toolbar-mode` |
| `:icon-dir` | 窗口按钮图标目录，默认 `fancy-toolbar-icon-directory` |
| `:emacs-style` | Emacs 按钮样式；实心主题给 `drawn` 就是纯文字徽章 |
| `:session-source` | 会话名来源（键或函数），`nil` 表示不插这块 |
| `:gap` | 两组徽章的推挤间距 |
| `:session-width` / `:buffer-width` / `:tab-width` | 三块固定宽度 |
| `:emacs-button` | `nil` 表示不要 Emacs 徽章 |
| `:angle` | 实心主题整条色带统一的倾角（度） |
| `:emacs` `:session` `:tab` `:buffer` `:date` `:weekday` `:time` `:control` `:control-min` `:control-max` `:control-close` | 实心主题单项换色（也认 `:text-color`） |

```elisp
;; 只注册、先不接管（比如打算在后面自己补几个徽章）
(fancy-toolbar-default-setup :enable nil)
(fancy-toolbar-mode 1)

;; 临时换主题 / 不要会话名 / 换图标目录
(fancy-toolbar-default-setup :theme 'mixed)
(fancy-toolbar-default-setup :session-source nil)
(fancy-toolbar-default-setup :icon-dir "~/some/icons")
(fancy-toolbar-default-setup :emacs-style 'drawn)
```

## 主题

一套主题就是一个「把徽章摆好」的函数，注册在 `fancy-toolbar-themes` 表里。内置四套，**版面完全相同**（顺序与位置都一样），差别只在形状与配色：

| 主题 | 中文名 | 长什么样 |
| --- | --- | --- |
| `slant-right`（默认） | 右斜平行四边形 | 整块实心，每块两侧都斜，分隔线是「/」；Emacs 徽章是一块嵌了图标的紫色色块 |
| `mixed` | 混合圆角矩形 | Emacs 图标胶囊、圆角实心缓冲区名、描边胶囊时钟、右箭头标签页 |
| `slant-left` | 左斜平行四边形 | 整块实心，每块两侧都斜，分隔线是「\」 |
| `arrow` | 箭头（spaceline 风） | 整块实心，「>」尖接凹口，连成一条箭头链 |

真实 GTK 工具栏里的样子见上面的「效果」图。

### 实心主题的配色

`slant-right` / `slant-left` / `arrow` 是实心家族：整块实底 + 白字，配色由 `fancy-toolbar-solid-colors` 决定：

```elisp
(setq fancy-toolbar-solid-colors
      '((emacs . "#855CD6") (session . "#2196f3") (tab . "#2196f3")
        (buffer . "#4caf50")
        (date . "#4caf50") (weekday . "#ff9800") (time . "#2196f3")
        (control . "#8a8a8a")
        (control-min . "#a3a3a3") (control-max . "#8a8a8a")
        (control-close . "#6b6b6b")))
```

各键含义：`emacs` Emacs 色块、`session` 会话名、`tab` 标签页、`buffer` 缓冲区名、`date`/`weekday`/`time` 时钟三段、`control` 窗口按钮底色，`control-min`/`control-max`/`control-close` 是三个按钮各自的灰度（缺省回退到 `control`）。

会话名与标签页默认都是 `#2196f3`：单标签页时标签页徽章本来就隐藏，多标签页时两块蓝相邻接缝也看不出来；想让它们分开，给其中一块单独换色即可：

```elisp
(fancy-toolbar-load-theme 'slant-right :tab "#1976d2")
```

单项换色也可以直接给 `fancy-toolbar-load-theme` / `fancy-toolbar-default-setup` 传同名键（`mixed` 主题不读这些键）。

### 斜边角度

斜切与箭头只有「斜边有多斜」这一个自由度，用角度描述，量法是**斜边与竖直方向的夹角**（锐角，0 < 角度 < 90）：

```
跨度（水平像素）= 徽章高度 × tan(角度)
16 像素高时：  0° → 0     30° → 9.24（默认）     45° → 16
```

![不同角度的斜切与箭头](images/angles.png)

默认值：斜切 `fancy-toolbar-slant-angle` = **30°**，箭头 `fancy-toolbar-arrow-angle` = **45°**（尖端张角 2 × 45° = 90°）。

```elisp
;; 改全局默认（在 require 之前设，之后的徽章都按新角度画）
(setq fancy-toolbar-slant-angle 40)
(setq fancy-toolbar-arrow-angle 30)

;; 只改一块徽章
(fancy-toolbar-image "工作" :shape 'chevron :angle 30)

;; 只改一套主题：:angle 会发给整条色带（Emacs 色块、时钟三段、窗口按钮），接缝才对得上
(fancy-toolbar-load-theme 'slant-right :angle 40)
```

自己画形状时需要跨度，用 `(fancy-toolbar-angle-run 30 16)` → `9.24`，不必手算 `tan`。

### 自定义主题

注册一个主题就是注册一个 `:setup` 函数，它接收与 `fancy-toolbar-default-setup` 相同的参数；至少认 `:enable`（`nil` 表示只注册、不打开模式），否则 `fancy-toolbar-load-theme` 没法拿它做预览。

```elisp
(fancy-toolbar-register-theme 'mine
  :name "我的主题"
  :description "橙色箭头 + 只有缓冲区名和时钟"
  :setup (lambda (&rest args)
           (fancy-toolbar-add-buffer :shape 'chevron :fill "#e65100")
           (fancy-toolbar-add-clock-chain :shape 'chevron
                                          :color-key :fill :gap 0)
           (fancy-toolbar-add-window-buttons
            :glyph-args (list :shape 'chevron :fill "#616161"
                              :text-color "#FFFFFF" :padding 6))
           (when (if (plist-member args :enable)
                     (plist-get args :enable)
                   t)
             (fancy-toolbar-mode 1))))

(setq fancy-toolbar-theme 'mine)
;; 或运行中切过去
(fancy-toolbar-load-theme 'mine)
```

### 内置形状

| 名称 | 长相 | 特点 |
| --- | --- | --- |
| `rounded` | 实心圆角矩形 | 最常用，适合缓冲区名 |
| `outline` | 描边圆角矩形 | 浅底 + 深字 |
| `capsule` | 描边胶囊（双圆边） | 两端半圆，适合时间 |
| `arrow` | 左圆角 + 右箭头 | 适合标签页 |
| `slant-right` | 实心右斜平行四边形 | 两侧都斜，分隔线「/」，可与其他块拼接 |
| `slant-left` | 实心左斜平行四边形 | 两侧都斜，分隔线「\」，`slant-right` 的镜像 |
| `chevron` | 实心箭头（spaceline 风） | 左凹口 + 右尖，连成箭头链 |
| `rect` | 直角块 | 像状态条，也用于占位块 |
| `tab` | 上圆角下直角 | 像文件夹标签 |

拼接形状（`slant-right`、`slant-left`、`chevron`）的左右接缝颜色由渲染核心按工具栏上**实际可见的邻居**自动注入，不需要手填：

- 有邻居时，接缝那侧补齐邻居颜色的半个三角，两块接起来是一条完整斜边；
- 没有可拼的邻居（行尾、旁边是占位块或图标徽章）时，自己把斜边收干净；
- 整行最左那块自动置 `:flat-left`，左侧贴直角，贴住窗口左沿。

单独调用 `fancy-toolbar-image` 画一个拼接形状时，不给 `:join-left` / `:join-right` 就是「两侧都斜、三角留白」的独立样子。

### 自定义形状

形状后端做两件事：画背景，返回「文字可写区域」。

```elisp
(fancy-toolbar-register-shape
  'wedge
  :draw (lambda (svg spec)
          (let* ((w (plist-get spec :w))
                 (h (plist-get spec :h))
                 (slant (* 0.4 h))
                 (fill (plist-get spec :fill))
                 (join (plist-get spec :join-left)))
            ;; 左边留给左邻（有的话）
            (when join
              (svg-polygon svg (list (cons 0 0) (cons slant 0) (cons 0 h))
                           :fill join))
            (svg-polygon svg (list (cons slant 0) (cons w 0)
                                   (cons w h) (cons 0 h))
                         :fill fill)
            ;; 文字可用区域：(左边界 . 宽度)
            (cons (/ slant 2.0) (- w slant))))
  :defaults (lambda () (list :fill "#009688" :text-color "#FFFFFF")))
```

`spec` 里常用的键：

| 键 | 含义 |
| --- | --- |
| `:w` / `:h` | 徽章宽高（像素） |
| `:fill` / `:stroke` / `:stroke-width` / `:text-color` / `:background` | 颜色与线宽 |
| `:angle` | 解析好的倾角（度） |
| `:join-left` | 左邻颜色；`nil` 表示没有左邻 |
| `:join-right` | 右邻颜色；非 `nil` 表示右边还有块要接 |
| `:flat-left` | 非 `nil` 表示整行第一块，左侧贴住窗口 |
| `:dx` | 渲染链式图时该段在整张图里的横向偏移 |

- 想让形状参与拼接，注册时加 `:join t`，并读取 `:join-left` / `:join-right` / `:flat-left`。
- `:pad-left` / `:pad-right` 表示形状之外的额外留白，可给数字或接收 `spec` 的函数。
- 斜边长度用 `(fancy-toolbar-angle-run ANGLE HEIGHT)`、`(fancy-toolbar--slant-width spec)` 或 `(fancy-toolbar--chevron-tip spec)` 计算，换高度、换角度都不用改代码。
- 形状表 `fancy-toolbar-shapes` 里的 `:angle` 写变量名（如 `fancy-toolbar-slant-angle`）可让 defcustom 立刻生效；`:defaults` 缺省时用 `fancy-toolbar-fill` / `fancy-toolbar-text-color` 等全局默认。

## 徽章详解

### Emacs 按钮

左上角那块徽章，三种样式由 `fancy-toolbar-emacs-icon-style` 控制（默认 `icon-version`）：

| 取值 | 长什么样 | 图标来源 |
| --- | --- | --- |
| `icon` | 原版 Emacs 图标，等比缩到徽章高度 | Emacs 安装目录里的 `emacs.svg` |
| `icon-version`（默认） | 图标外圆横向拉成胶囊，右侧接版本号（如 `31.1`） | 同上 |
| `drawn` | 不用图标，包自绘紫色描边胶囊，写成 `Emacs 31.1` | 不读任何文件 |

![三种 Emacs 按钮样式](images/emacs-icon-styles.png)

- 在实心主题（`slant-right` / `slant-left` / `arrow`）里还有**第四种外观**：包按主题轮廓画一块色块，把图标压成一个颜色后嵌进去，只剩白色的 E 浮在紫底上；此时 `:emacs-style` 只分两路：`drawn` 退回纯文字徽章，其余取值都走色块。
- 图标查找只探几个固定位置（`invocation-directory` 旁的 `share/icons`、`data-directory` 对应的安装布局与源码树布局、`/usr/share/icons/...`、`/usr/local/share/icons/...`），结果缓存；读不到就自动退回 `drawn`，不会留空白按钮。
- 想指定自己的图：`(setq fancy-toolbar-emacs-icon-file "/path/to/emacs.svg")`；改了变量想重探：`M-x fancy-toolbar-refresh-emacs-icon`。
- 画布底色默认 `fancy-toolbar-background`（`#FAFAFA`），每张徽章图都先铺这块底色再画形状，所以圆角外不会是透明像素（部分 GTK 主题下透明像素会变黑）。想透出底下就用 `(fancy-toolbar-add-emacs-button :background 'transparent)`。

```elisp
(setq fancy-toolbar-emacs-icon-style 'drawn)   ; 完全不依赖安装目录
(setq fancy-toolbar-emacs-icon-style 'icon)    ; 只要图标，不要版本号
(setq fancy-toolbar-emacs-drawn-version nil)   ; 自绘时不要版本号
```

点击徽章执行 `fancy-toolbar-show-version`（回显区显示完整 `emacs-version`）。相关接口：`fancy-toolbar-emacs-version`、`fancy-toolbar-emacs-icon-image`、`fancy-toolbar-refresh-emacs-icon`、`fancy-toolbar-show-version`、`fancy-toolbar-add-emacs-button`。

### 会话名徽章

Emacs 徽章右边那块「你现在在哪个会话里」的徽章，默认取 easysession 的会话名；所有主题里默认都是蓝色 `#2196f3`、固定 218 像素宽（`fancy-toolbar-default-session-width`），切会话时后面的徽章不会左右跳。

名字来源是一张表 `fancy-toolbar-session-sources`：

| 来源 | 取什么 | 什么时候显示 |
| --- | --- | --- |
| `easysession`（默认） | `(easysession-get-session-name)` | 加载过会话才有名字 |
| `activities` | 当前 activity 的名字（不带 `α: ` 前缀） | 当前 frame 有活动时 |
| `workspace` | tab-bar 当前标签页名 | 标签页被 `tab-bar-rename-tab` 显式命名过才显示 |

```elisp
(setq fancy-toolbar-session-source 'activities)  ; 换来源
(setq fancy-toolbar-session-source 'workspace)   ; 换成 tab-bar 标签页名
(setq fancy-toolbar-session-source nil)          ; 不要这块徽章
(setq fancy-toolbar-session-prefix "ES: ")       ; 显示成「ES: work」
```

**自定义内容有三档**，从轻到重：

```elisp
;; 1. 直接给一个返回字符串的函数；返回 nil 或 "" 时徽章自动隐藏
(fancy-toolbar-add-session :source (lambda () (system-name)))

;; 2. 注册成命名来源：之后能反复用，也能被 fancy-toolbar-session-source 选中
(fancy-toolbar-register-session-source
 'host "主机名" (lambda () (system-name)))
(setq fancy-toolbar-session-source 'host)

;; 3. 连外观一起换：参数同 fancy-toolbar-define（:shape :fill :width :min-width ...）
(fancy-toolbar-add-session :source 'easysession
                           :shape 'rounded :fill "#00695c" :min-width 120)
```

其他约定：

- **不主动 `require` 任何第三方包**：getter 里先看 `fboundp`，没装或还没加载就当作「没有名字」，徽章隐藏，不会留空块。
- **自动刷新**：来源表里登记的 `:hooks` / `:advice` 会在切换会话、切换活动后重画一次，由 `fancy-toolbar-session-auto-refresh`（默认 `t`）控制；关掉则等 `fancy-toolbar-refresh-interval` 的定时刷新。
- 运行中改 `fancy-toolbar-session-source` 后调 `(fancy-toolbar-refresh)` 即可生效（徽章每次求值都重读这个变量）。想让**新**来源也享受「切一下就重画」，再跑一次 `fancy-toolbar-default-setup` 或 `fancy-toolbar-load-theme`（刷新回调是按建徽章时的来源挂的）。
- 查看当前各来源取到了什么：`M-x fancy-toolbar-list-session-sources`。
- 注册自定义来源时可以带 `:hooks`（hook 变量列表）与 `:advice`（命令列表），含义见 `fancy-toolbar-session-sources` 的 docstring。

### 标签页与缓冲区名

```elisp
(fancy-toolbar-add-tab :width 218)     ; 默认形状 arrow、蓝色 #2196f3；仅多标签页时显示
(fancy-toolbar-add-buffer :width 218)  ; 默认形状 rounded、绿色 #4caf50
```

- 标签页徽章默认宽度 160（默认布局传 218），文字取 `tab-bar-tabs` 当前标签页的 `name`，只有超过一个标签页时显示（`predicate`）。
- 缓冲区名徽章默认最小宽度 140（默认布局传 218），文字实时取 `(buffer-name)`。
- 两者都接受 `fancy-toolbar-image` 的所有渲染参数覆盖，比如 `(fancy-toolbar-add-buffer :shape 'slant-right :fill "#2e7d32")`。

### 时钟

两种形式二选一，都使用键 `clock`（后注册的覆盖前者）：

```elisp
(fancy-toolbar-add-clock)        ; 单块描边胶囊，格式 "%Y-%m-%d %a %H:%M"
(fancy-toolbar-add-clock-chain)  ; 默认布局用的：日期 / 星期 / 时间三段，中间虚线相连
```

![时钟描边粗细与字号对比](images/clock-widths.png)

可调项：

| 变量 | 默认值 | 说明 |
| --- | --- | --- |
| `fancy-toolbar-clock-formats` | `'("%Y-%m-%d" "%a" "%H:%M")` | 链式时钟三段格式 |
| `fancy-toolbar-clock-colors` | `'("#4caf50" "#ff9800" "#2196f3")` | 链式时钟三段描边色（实心主题用 `:color-key :fill` 换用途） |
| `fancy-toolbar-clock-font-size` | 15 | 时钟字号（单块与链式都认） |
| `fancy-toolbar-chain-gap` | 12 | 段间距；`0` 为无缝拼接 |
| `fancy-toolbar-chain-link-color` | `"#888888"` | 段间虚线颜色 |
| `fancy-toolbar-chain-link-width` | 2 | 虚线粗细 |
| `fancy-toolbar-chain-link-dash` | `"4 2"` | 虚线样式（字符串，`nil` 为实线） |

```elisp
(fancy-toolbar-add-clock-chain :shape 'capsule :gap 6 :link-width 1
                               :formats '("%m-%d" "%a" "%H:%M"))
(fancy-toolbar-add-clock-chain :color-key :fill       ; 实心主题里的默认用法
                               :gap 0 :shape 'slant-right
                               :colors '("#4caf50" "#ff9800" "#2196f3"))
```

`fancy-toolbar-clock-segments` 可单取三段文字：`(fancy-toolbar-clock-segments)`。

### 窗口按钮与占位块

```elisp
(fancy-toolbar-add-window-buttons)                       ; 默认 min max close
(fancy-toolbar-add-window-buttons :order '(close max min))
(fancy-toolbar-add-window-buttons :icon-dir "~/my-icons") ; 用图标代替字形
```

- 三个按钮默认用字形画成描边胶囊：最小化「—」、最大化「+」、关闭「×」，不读任何文件。
- 指了 `:icon-dir`（或全局 `fancy-toolbar-icon-directory`）后，会在目录里找 `c-min.svg`、`c-max.svg`、`c-close.svg`（PNG 也行）；缺哪个文件，那个按钮退回字形，不报错。
- `:glyph-args` 控制字形兜底时的外观，可传 plist，也可传按按钮名（`min`/`max`/`close`）返回 plist 的函数；实心主题就是用它把按钮也画成实心色块。
- 按钮动作：`fancy-toolbar-minimize`、`fancy-toolbar-toggle-maximize`、`fancy-toolbar-quit`（都可 `M-x` 调用）。

占位块是透明（画布底色）的间隔：

```elisp
(fancy-toolbar-add-spacer 'gap-push 238)  ; 把右半组推到末端
(fancy-toolbar-add-spacer 'gap-min 20)    ; 时钟与窗口按钮之间的小间距
(fancy-toolbar-spacer 20)                 ; 只要一张占位图片
```

### 字号、描边与文字度量

全局默认值都在 `fancy-toolbar-` 自定义组里：`height`（16）、`font-size`（16）、`font-family`（`nil`）、`font-weight`（`"bold"`）、`padding`（6）、`radius`（8）、`stroke-width`（4）、`background`（`"#FAFAFA"`）、`fill`（`"#4caf50"`）、`stroke`（`"#4caf50"`）、`text-color`（`"#FFFFFF"`）、`outline-text-color`（`"#333333"`）、`max-chars`（18）、`baseline-ratio`（0.36）、`ascii-width-ratio`（0.62）、`wide-width-ratio`（1.0）、`width-function`（`nil`）。

**每个徽章都能单独覆盖** `:stroke-width`、`:font-size` 等渲染参数：

```elisp
(fancy-toolbar-define 'my-badge "加班中"
                      :shape 'capsule :stroke-width 2 :font-size 14)
(fancy-toolbar-add-buffer :font-size 14)         ; 缓冲区名小一号
(fancy-toolbar-add-clock-chain :stroke-width 2)  ; 只把时钟边框调细
```

链式图支持逐段覆盖，段里的键优先于共用参数：

```elisp
(fancy-toolbar-chain-image
 '((:text "2026-12-02" :stroke "#4caf50" :font-size 13)
   (:text "Wed"        :stroke "#ff9800")
   (:text "21:41"      :stroke "#2196f3" :stroke-width 2))
 :shape 'capsule :font-size 15)
```

注意默认布局在 `require` 时执行，重跑 `fancy-toolbar-default-setup` 会把 `clock`、`tab-name` 等重新注册回默认参数；单独调过的徽章要放在它之后，或者改全局默认值（在 `require` 之前设）。

文字宽度默认按「西文 0.62 em、全角 1.0 em」估算；要精确测量就设 `fancy-toolbar-width-function` 为接收 `(STRING FONT-SIZE)` 返回像素宽的函数，或者直接给 `:width` / `:min-width` 固定宽度。

### GTK 工具栏零内距（装好后先做这一步）

GTK3 构建下工具栏是一个真正的 `GtkToolbar`，每个徽章外套着 `GtkToolButton`，其中的内距、边框、底色由 GTK 主题 CSS 决定，`tool-bar-button-margin` / `tool-bar-border` 管不到按钮内距。**不处理这一步，徽章图片和栏面之间会有缝，影响整体观感**——装好后请首先运行 **`M-x fancy-toolbar-gtk-css-install`** 并重启 Emacs。本包可以把清零内距的规则写进 GTK 用户样式表：

```elisp
(setq fancy-toolbar-gtk-css-manage t)   ; 必须在 require 之前设
(require 'fancy-toolbar)
```

或者运行时手动：

```
M-x fancy-toolbar-gtk-css-install     ; 写入 / 替换本包的规则块（其余内容保留）
M-x fancy-toolbar-gtk-css-remove      ; 撤掉本包的规则块
(fancy-toolbar-gtk-css-installed-p)   ; 检查有没有（elisp）
M-x fancy-toolbar-gtk-report          ; 报告 GTK 环境与样式表状态
```

- 目标文件默认 `~/.config/gtk-3.0/gtk.css`（`fancy-toolbar-gtk-css-file`）。
- 选择器默认 `window#Emacs`（`fancy-toolbar-gtk-css-selector`）；用 `emacs --name foo` 启动时要相应改。
- 规则带起止标记，重复写入是幂等的；首次改写前会在旁边留一份 `.fancy-toolbar-bak` 备份。
- **GTK 只在进程启动时读一次 `gtk.css`，写完必须重启 Emacs 才生效。**

## 配置项一览

| 变量 | 默认值 | 说明 |
| --- | --- | --- |
| `fancy-toolbar-theme` | `slant-right` | 加载时使用的主题 |
| `fancy-toolbar-auto-setup` | `t` | 加载时是否自动布置并开启模式 |
| `fancy-toolbar-height` | 16 | 徽章高度（像素） |
| `fancy-toolbar-font-size` | 16 | 文字字号（像素） |
| `fancy-toolbar-font-family` | `nil` | 字体族，`nil` 交给渲染器 |
| `fancy-toolbar-font-weight` | `"bold"` | 字重 |
| `fancy-toolbar-padding` | 6 | 文字左右留白 |
| `fancy-toolbar-radius` | 8 | 圆角半径 |
| `fancy-toolbar-baseline-ratio` | 0.36 | 文字基线下移比例 |
| `fancy-toolbar-max-chars` | 18 | 最多显示字符数 |
| `fancy-toolbar-ascii-width-ratio` | 0.62 | 西文字宽 / 字号 |
| `fancy-toolbar-wide-width-ratio` | 1.0 | 全角字宽 / 字号 |
| `fancy-toolbar-width-function` | `nil` | 自定义宽度测量函数 |
| `fancy-toolbar-background` | `"#FAFAFA"` | 画布底色 |
| `fancy-toolbar-fill` | `"#4caf50"` | 实心形状默认填充色 |
| `fancy-toolbar-stroke` | `"#4caf50"` | 描边形状默认描边色 |
| `fancy-toolbar-stroke-width` | 4 | 描边宽度 |
| `fancy-toolbar-text-color` | `"#FFFFFF"` | 实心形状默认字色 |
| `fancy-toolbar-outline-text-color` | `"#333333"` | 描边形状默认字色 |
| `fancy-toolbar-slant-angle` | 30 | 斜切倾角（度） |
| `fancy-toolbar-arrow-angle` | 45 | 箭头倾角（度） |
| `fancy-toolbar-solid-colors` | 见上 | 实心主题配色表 |
| `fancy-toolbar-chain-gap` | 12 | 链式徽章段间距 |
| `fancy-toolbar-chain-link-color` | `"#888888"` | 链式虚线颜色 |
| `fancy-toolbar-chain-link-width` | 2 | 链式虚线粗细 |
| `fancy-toolbar-chain-link-dash` | `"4 2"` | 链式虚线样式 |
| `fancy-toolbar-clock-formats` | `'("%Y-%m-%d" "%a" "%H:%M")` | 时钟三段格式 |
| `fancy-toolbar-clock-colors` | `'("#4caf50" "#ff9800" "#2196f3")` | 时钟三段颜色 |
| `fancy-toolbar-clock-font-size` | 15 | 时钟字号 |
| `fancy-toolbar-icon-directory` | `nil` | 窗口按钮图标目录，`nil` 用字形 |
| `fancy-toolbar-emacs-icon-style` | `icon-version` | Emacs 按钮样式：`icon` / `icon-version` / `drawn` |
| `fancy-toolbar-emacs-icon-file` | `nil` | 指定 Emacs 图标文件 |
| `fancy-toolbar-emacs-icon-font-size` | 15 | 版本号字号 |
| `fancy-toolbar-emacs-drawn-version` | `t` | 自绘样式是否带版本号 |
| `fancy-toolbar-emacs-icon-fallback-color` | `"#7d55c7"` | 解析不出主色时的兜底色 |
| `fancy-toolbar-session-source` | `easysession` | 会话名来源 |
| `fancy-toolbar-session-prefix` | `""` | 会话名前缀 |
| `fancy-toolbar-session-auto-refresh` | `t` | 会话/活动切换后自动重画 |
| `fancy-toolbar-default-gap` | 238 | 两组徽章间距 |
| `fancy-toolbar-default-session-width` | 218 | 会话名固定宽度 |
| `fancy-toolbar-default-buffer-width` | 218 | 缓冲区名固定宽度 |
| `fancy-toolbar-default-tab-width` | 218 | 标签页固定宽度 |
| `fancy-toolbar-refresh-interval` | 20 | 定时刷新间隔（秒） |
| `fancy-toolbar-reset-on-mode-change` | `t` | 切 major mode 时清空并重建 `tool-bar-map` |
| `fancy-toolbar-button-margin` | 0 | 写入 `tool-bar-button-margin` |
| `fancy-toolbar-style` | `image` | 写入 `tool-bar-style` |
| `fancy-toolbar-gtk-css-file` | `~/.config/gtk-3.0/gtk.css` | GTK 样式表路径 |
| `fancy-toolbar-gtk-css-selector` | `"window#Emacs"` | GTK 规则选择器 |
| `fancy-toolbar-gtk-css-manage` | `nil` | 加载时自动同步 GTK 规则 |

其他公开变量：`fancy-toolbar-widgets`（当前注册的徽章列表，注册顺序 = 从左到右）、`fancy-toolbar-shapes`（形状表）、`fancy-toolbar-themes`（主题表）、`fancy-toolbar-session-sources`（会话名来源表）、`fancy-toolbar-mode`（全局模式开关）。

## API 参考

### 渲染

#### `(fancy-toolbar-image TEXT &rest ARGS)`

把 `TEXT`（字符串，或返回字符串的函数）渲染成 `image` 对象。`ARGS` 未给出时取对应的 `fancy-toolbar-` 变量默认值：

| 参数 | 默认值 | 说明 |
| --- | --- | --- |
| `:shape` | `rounded` | 形状名，见「内置形状」 |
| `:height` | 16 | 徽章高度（像素） |
| `:font-size` | 16 | 字号（像素） |
| `:font-family` | `nil` | 字体族 |
| `:font-weight` | `"bold"` | 字重 |
| `:padding` | 6 | 文字左右留白 |
| `:radius` | 8 | 圆角半径 |
| `:fill` | `"#4caf50"` | 填充色 |
| `:stroke` | `"#4caf50"` | 描边色 |
| `:stroke-width` | 4 | 描边宽度 |
| `:text-color` | `"#FFFFFF"` | 文字颜色 |
| `:background` | `"#FAFAFA"` | 画布底色 |
| `:max-chars` | 18 | 最多显示字符数，超出加省略号 |
| `:min-width` | `nil` | 最小宽度 |
| `:width` | `nil` | 固定总宽度，给出后不再按文字自适应 |
| `:align` | `center` | `center` 或 `left` |
| `:angle` | 形状自带 | 倾角（度），只对拼接形状有意义 |
| `:join-left` | `nil` | 左邻徽章颜色，用于补左半个三角 |
| `:join-right` | `nil` | 右邻徽章颜色，用于补右半个三角 |
| `:flat-left` | `nil` | 非 `nil` 表示行首，左侧不贴三角、贴住窗口 |

后三个平时由渲染核心按工具栏实际顺序注入；单独画图时不给就是「两侧都斜、三角留白」。

#### `(fancy-toolbar-item TEXT &rest ARGS)`

生成一个可直接 `define-key` 的 `menu-item`，参数同 `fancy-toolbar-image`，另认 `:command`、`:help`。适合用在 `tab-bar-format`、自定义 keymap 里。

```elisp
(define-key some-map [badge]
  (fancy-toolbar-item "hello" :shape 'arrow :fill "#2196f3"))
```

#### `(fancy-toolbar-chain-image SEGMENTS &rest ARGS)`

把多段徽章画进同一张图，段与段之间（`gap > 0` 时）用虚线相连。`SEGMENTS` 每段是 plist：`:text` 为本段文字，其余键覆盖共用参数。

共用参数同 `fancy-toolbar-image`，另外多认：

| 参数 | 默认值 | 说明 |
| --- | --- | --- |
| `:gap` | 12 | 段间距；`0` 为无缝拼接 |
| `:link-color` | `"#888888"` | 虚线颜色 |
| `:link-width` | 2 | 虚线粗细 |
| `:link-dash` | `"4 2"` | 虚线样式（字符串；`nil` 为实线） |

```elisp
(fancy-toolbar-chain-image
 '((:text "2026-12-02" :stroke "#4caf50")
   (:text "Wed"        :stroke "#ff9800")
   (:text "19:20"      :stroke "#2196f3"))
 :shape 'capsule)
```

拼接形状在链里会自动把前一段的填充色注入后一段的 `:join-left`、后一段的填充色注入前一段的 `:join-right`，所以 `:gap 0` 时是一条连续色带；链首/链尾的邻居颜色取自外层（工具栏上下文）。

#### 其它渲染工具

| 函数 | 作用 |
| --- | --- |
| `(fancy-toolbar-spacer &optional WIDTH)` | 生成透明（画布底色）占位图片，默认 10 像素宽 |
| `(fancy-toolbar-angle-run ANGLE &optional HEIGHT)` | 角度换算水平跨度：`高度 × tan(角度)`，保留两位小数，夹在 0–89° |
| `(fancy-toolbar-truncate STRING MAX-CHARS)` | 按字符数截断并加省略号 |
| `(fancy-toolbar-string-width STRING &optional FONT-SIZE)` | 估算文字像素宽度 |

### 徽章管理

#### `(fancy-toolbar-define KEY TEXT &rest ARGS)`

注册或更新一个工具栏徽章。`KEY` 是唯一符号；`TEXT` 为字符串或返回字符串的函数。`ARGS` 是 `fancy-toolbar-image` 的渲染参数，另认：

| 参数 | 说明 |
| --- | --- |
| `:command` | 点击执行的命令，默认 `ignore` |
| `:help` | 悬停提示，字符串或函数 |
| `:predicate` | 返回非 `nil` 才显示，用于按条件隐藏徽章 |
| `:image` | 直接给定 `image` 对象或返回 `image` 的函数（跳过 SVG 文字渲染） |
| `:file` | 直接给定 SVG/PNG 图标文件（窗口按钮一类图标） |
| `:surface` | 这块徽章的「表面颜色」，供邻居补三角用（`:image` / `:file` 时有意义） |
| `:shape` | 即使自带 `:image` 也声明形状名，告诉邻居它参与拼接 |

同名键重复注册是**原地替换**，不改变它在工具栏上的位置；返回新建的徽章记录。

```elisp
(fancy-toolbar-define 'org-badge "ORG"
                      :shape 'tab
                      :fill "#ff9800"
                      :predicate (lambda () (derived-mode-p 'org-mode)))
```

#### 其它管理接口

| 函数 / 命令 | 作用 |
| --- | --- |
| `(fancy-toolbar-undefine KEY)` | 注销 KEY 对应的徽章并移除 |
| `(fancy-toolbar-apply &optional RESET)` | 把已注册徽章按顺序写入 `tool-bar-map`；`RESET` 非空时先清空 `tool-bar-map`（`M-x` 可用前缀参数） |
| `(fancy-toolbar-refresh &optional FORCE)` | 重新渲染；内容没变就跳过，`FORCE` 非空强制重绘 |
| `fancy-toolbar-mode` | 全局 minor mode：接管工具栏、定时刷新、挂状态变化 hook |

### 预设徽章

| 函数 | 作用 |
| --- | --- |
| `(fancy-toolbar-add-emacs-button &rest ARGS)` | Emacs 按钮；认 `:style` `:key` `:file` `:background` `:version` |
| `(fancy-toolbar-add-session &rest ARGS)` | 会话名徽章；认 `:source` `:prefix` `:predicate`，其余同 `fancy-toolbar-define` |
| `(fancy-toolbar-add-tab &rest ARGS)` | 标签页名徽章（默认键 `tab-name`） |
| `(fancy-toolbar-add-buffer &rest ARGS)` | 缓冲区名徽章（默认键 `buffer-name`） |
| `(fancy-toolbar-add-clock &rest ARGS)` | 单块时钟（键 `clock`），认 `:format` 等 |
| `(fancy-toolbar-add-clock-chain &rest ARGS)` | 三段链式时钟（键 `clock`），认 `:colors` `:color-key` `:formats` `:gap` `:shape` `:font-size` 等 |
| `(fancy-toolbar-clock-segments &optional FORMATS TIME)` | 返回三段文字列表 |
| `(fancy-toolbar-add-window-buttons &rest ARGS)` | 窗口三键；认 `:icon-dir` `:order` `:glyph-args` |
| `(fancy-toolbar-add-spacer &optional KEY WIDTH)` | 占位块，`KEY` 默认 `spacer`，`WIDTH` 默认 10 |

### 会话名来源

| 函数 | 作用 |
| --- | --- |
| `(fancy-toolbar-session-name &optional SOURCE)` | 取某来源当前的名字；没有名字返回 `nil` |
| `(fancy-toolbar-session-source-getter SOURCE)` | 把来源（键或函数）解析成取名函数 |
| `(fancy-toolbar-register-session-source KEY LABEL GETTER &rest ARGS)` | 注册/更新命名来源，`ARGS` 可给 `:hooks` `:advice` |
| `M-x fancy-toolbar-list-session-sources` | 列出所有来源与当前取到的名字 |

### 主题与布局

| 函数 | 作用 |
| --- | --- |
| `(fancy-toolbar-default-setup &rest ARGS)` | 按 `fancy-toolbar-theme` 布置工具栏并开启模式 |
| `(fancy-toolbar-load-theme &optional THEME &rest ARGS)` | 换主题：清空旧徽章再重排，`ARGS` 传给主题 |
| `(fancy-toolbar-register-theme NAME &rest ARGS)` | 注册/替换主题，`ARGS` 为 `:name` `:description` `:setup` |
| `(fancy-toolbar-theme-names)` | 所有已注册主题名（按注册顺序） |
| `M-x fancy-toolbar-list-themes` | 回显区列出所有主题 |

### Emacs 图标相关

| 函数 | 作用 |
| --- | --- |
| `(fancy-toolbar-emacs-version)` | 只留主次版本的版本号（`31.1.50` → `31.1`） |
| `(fancy-toolbar-emacs-icon-image &optional STYLE FILE BACKGROUND)` | 按样式取图标按钮的 image；用不上图标时返回 `nil` |
| `(fancy-toolbar-refresh-emacs-icon)` | 丢掉图标路径缓存并重探（`M-x` 可用） |
| `(fancy-toolbar-show-version)` | 回显区显示完整 `emacs-version`（`M-x` 可用） |

### 窗口操作

| 命令 | 作用 |
| --- | --- |
| `fancy-toolbar-minimize` | 最小化当前 Emacs 窗口（`iconify-frame`） |
| `fancy-toolbar-toggle-maximize` | 最大化 / 还原窗口（`toggle-frame-maximized`） |
| `fancy-toolbar-quit` | 关闭当前 Emacs（`save-buffers-kill-emacs`） |

### GTK 样式表

| 函数 | 作用 |
| --- | --- |
| `(fancy-toolbar-gtk-p)` | 当前是否 GTK3 构建（gtk / pgtk） |
| `(fancy-toolbar-gtk-css-installed-p &optional FILE)` | 样式表里是否有本包的规则块 |
| `(fancy-toolbar-gtk-css-install &optional FILE)` | 写入 / 替换规则块（已有内容保留） |
| `(fancy-toolbar-gtk-css-remove &optional FILE)` | 撤掉规则块 |
| `M-x fancy-toolbar-gtk-report` | 报告 GTK 环境、样式表路径与生效状态 |

### 所有 `M-x` 命令

`fancy-toolbar-mode`、`fancy-toolbar-load-theme`、`fancy-toolbar-list-themes`、`fancy-toolbar-apply`、`fancy-toolbar-refresh`、`fancy-toolbar-show-version`、`fancy-toolbar-refresh-emacs-icon`、`fancy-toolbar-list-session-sources`、`fancy-toolbar-gtk-css-install`、`fancy-toolbar-gtk-css-remove`、`fancy-toolbar-gtk-report`、`fancy-toolbar-minimize`、`fancy-toolbar-toggle-maximize`、`fancy-toolbar-quit`。

## 只想要图片

不用工具栏，也可以把 `fancy-toolbar-image` / `fancy-toolbar-item` 用在别处：

```elisp
;; 插进任意 buffer
(insert-image (fancy-toolbar-image "hello" :shape 'chevron))

;; 用在 tab-bar 上
(add-to-list 'tab-bar-format
             (lambda ()
               (propertize " "
                           'display
                           (fancy-toolbar-image
                            (lambda () (format-time-string "%H:%M"))
                            :shape 'capsule :stroke "#2196f3"))))

;; 用在自定义 keymap 里
(define-key some-map [badge]
  (fancy-toolbar-item "hello" :shape 'arrow :fill "#2196f3"))
```

## 相关包：`fancy-header-line`

`fancy-header-line` 是一个独立包，把同一套徽章渲染搬到 `header-line` 上：形状、配色、字号、链式时钟全部复用，整行由 Emacs 自己画，可以按 `:align-to` 做「左组 + 居中时钟 + 右组」的三段定位，也能在空白处按住拖动窗口（X11 下转成 `_NET_WM_MOVERESIZE`，和拖标题栏一样能解最大化、半屏贴靠、贴边吸附）。

```elisp
(require 'fancy-header-line)
(fancy-header-line-mode 1)
```

![header-line 版：左边三个徽章，中间链式时钟，右边窗口按钮](images/header-line.png)

深色主题下画布跟随 `header-line` 面，描边徽章的文字色自动取对比色：

![深色主题下的同一行](images/header-line-dark.png)

| 可调项 | 默认值 | 说明 |
| --- | --- | --- |
| `fancy-header-line-window` | `first` | 哪个窗口装一条：`first` / `selected` / `all` |
| `fancy-header-line-ignore-buffers` | `nil` | 这些缓冲区保持自己的 header-line |
| `fancy-header-line-drag` | `t` | 空白处能否拖窗口 |
| `fancy-header-line-drag-method` | `wm` | `wm` 交给窗口管理器，`emacs` 用 elisp 搬窗口 |
| `fancy-header-line-gap` | 0 | 相邻徽章间距 |
| `fancy-header-line-right-margin` | 0 | 右组离右边缘的距离 |
| `fancy-header-line-tab-width` / `-buffer-width` | `nil` | 固定宽度，`nil` 按文字自适应 |
| `fancy-header-line-background` | `nil` | 画布底色，`nil` 跟随 `header-line` 面 |
| `fancy-header-line-refresh-interval` | 0.3 | 空闲核对间隔（秒） |
| `fancy-header-line-format-function` | `fancy-header-line-default-format` | 换整行版面 |

排查与自检：`M-x fancy-header-line-describe` 打印左/中/右三组实际像素宽度与拖动方式；`M-x fancy-header-line-doctor` 把版本、`window-system`、底色、各窗口的 `header-line-format` 参数、三组宽度列在一个缓冲区里逐行兜错。

自写 `fancy-header-line-format-function` 时注意：`:align-to` 的偏移要写成 `(100)` 才是绝对像素，裸数字 `100` 会被当成 100 个字符宽；同理 `(space :width (30))` 才是 30 像素。

分屏后只有一条（`fancy-header-line-window` 取 `first` 时在每帧左上角窗口显示，`selected` 跟随光标，`all` 每窗一条）。它始终是**窗口级**的：左右分屏只覆盖半边，侧窗存在时从侧窗右边才开始——这是 header-line 的结构限制，不是本包的实现问题。

## 已知取舍

- 文字宽度默认是**估算**的（西文 0.62 em、全角 1.0 em）。想精确可设 `fancy-toolbar-width-function`，或用 `:width` 固定宽度。
- 文字只有粗略的上下居中（`fancy-toolbar-baseline-ratio`），不同字体的视觉重心可能差一两个像素。
- 默认 16 像素高配 16 号字，是靠「字贴着边框」换最大字号：西文降部（y、g）和 CJK 字形的上下缘可能各被切掉半个像素左右。想要绝对不切，就把 `fancy-toolbar-height` 调到 18 以上，或像时钟那样用 15 号字（`fancy-toolbar-clock-font-size`）。
- 开了 `fancy-toolbar-reset-on-mode-change`（默认 `t`）时，切 major mode 会清空并重建 `tool-bar-map`，其它包插入的工具栏按钮会被清掉；不想要这个行为就把它设成 `nil`。
- 实心主题的 Emacs 徽章把图标**压成一个颜色**再用，所以看不到图标原本的渐变；想要渐变就切回 `mixed` 主题，或用 `(fancy-toolbar-load-theme 'arrow :emacs-style 'drawn)` 换成纯文字徽章。
- `mixed` 主题里的会话名是右箭头，紧跟在 Emacs 胶囊后面；胶囊不参与拼接，所以它左端凹口留的是底色。嫌这个缺口碍眼，就把会话名换成 `:shape 'rounded`。
- 每张图的画布都先铺一层 `fancy-toolbar-background`（默认 `#FAFAFA`），而 GTK 主题的工具栏底色可能是 `#F5F5F5` 之类。想让切角、圆角外缘与工具栏严丝合缝，就把它设成工具栏的真实底色。
- 斜切／箭头的左右两侧都靠邻居补色，所以别在两块之间塞透明徽章再指望它们拼起来；要分组就用 `fancy-toolbar-add-spacer`，它本来就是设计好的断开点。
- 倾角调大，斜边占的水平空间也变大（跨度 = 高度 × tan 角度）：45° 时两侧各让出 8 像素，60° 以上箭头会变成长尖、文字区被挤窄，通常 20°–45° 之间最好看。
- 窗口按钮给了 `:icon-dir`（真图标）就退出拼接：图标颜色不在参数里，拼接逻辑一律当作「断开」处理。
- 主题切换（`fancy-toolbar-load-theme`）会清空旧徽章；如果你在默认布局之外还注册过自己的徽章，需要自己重新注册（或者把它们写进主题的 `:setup`）。

## 开发与测试

```sh
# 字节编译（要求零警告）
make compile
# 或
emacs -Q --batch -L . -f batch-byte-compile fancy-toolbar.el

# ERT 单元测试
make test
# 或
emacs -Q --batch -L . -l test/fancy-toolbar-test.el -f ert-run-tests-batch-and-exit
```

需要带 SVG 支持的 Emacs（建议 31.x）；部分系统自带的旧版本没开 SVG，会以 `void-function imagep` 这类形式失败，看起来像几何坏了。

预览图与真实截图（仅开发用）：

```sh
make preview   # 重新生成 images/ 下的形状、主题、角度等预览图（需要 Inkscape 与 ImageMagick）
make live      # 在 Xvfb + KWin 里真开 Emacs 截四套主题的工具栏（需要 Xvfb、kwin_x11 等）
```

仓库结构：

| 路径 | 内容 |
| --- | --- |
| `fancy-toolbar.el` | 包本体（单文件） |
| `test/fancy-toolbar-test.el` | ERT 测试 |
| `example/init-fancy-toolbar.el` | 带注释的配置示例 |
| `images/` | README 用到的效果图 |
| `dev/` | 预览图与 GUI 截图脚本（仅开发用） |
| `Makefile` | 编译、测试、出图入口 |
| `LICENSE` | GPL-3.0 |

## 许可

GPL-3.0-or-later，见 [LICENSE](LICENSE)。
