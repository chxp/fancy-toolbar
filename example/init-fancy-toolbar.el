;;; init-fancy-toolbar.el --- fancy-toolbar 配置示例  -*- lexical-binding: t; -*-

;; 这份文件按「从零配置到各种自定义」的顺序列了一遍常用写法，
;; 大部分都用注释掉了，按需要打开某一段即可。
;;
;; 用法：把下面的路径改成本机目录，然后
;;   (load-file "/path/to/fancy-toolbar/example/init-fancy-toolbar.el")

(add-to-list 'load-path "/path/to/fancy-toolbar")   ; 改成本机路径

;; ** 第一种：什么都不配
;; require 时就按默认主题（slant-right：实心右斜平行四边形）把整条工具栏
;; 布置好，并自动开启 `fancy-toolbar-mode'：
;;   Emacs 按钮 → 会话名 → 标签页 → 缓冲区名 → 推挤空白 → 链式时钟
;;   → 小空白 → 最小化 / 最大化 / 关闭

(require 'fancy-toolbar)

;; ** 用 use-package 写（等价）
;;
;; 主题用变量 `fancy-toolbar-theme' 指定，要在 require 之前设；
;; 不要在 :config 里再调 `fancy-toolbar-load-theme'——加载时已经建好了。
;;
;; (use-package fancy-toolbar
;;   :load-path "/path/to/fancy-toolbar"
;;   :init
;;   (setq fancy-toolbar-theme 'slant-right)
;;   (setq fancy-toolbar-session-prefix "ES: "))

;; ** 第二种：先调风格，再加载
;; 想换字号、底色、间距、图标目录，都在 require 之前设。

;; (setq fancy-toolbar-height 18          ; 默认 16，调高一点字上下更松
;;       fancy-toolbar-font-size 16        ; 默认 16
;;       fancy-toolbar-clock-font-size 15  ; 时钟字号，默认就比全局小一号
;;       fancy-toolbar-background "#FAFAFA" ; 画布底色，与工具栏底色一致最好
;;       fancy-toolbar-default-gap 238     ; 两组徽章之间的推挤间距
;;       fancy-toolbar-icon-directory nil  ; nil = 窗口按钮自绘字形，不读图标
;;       fancy-toolbar-emacs-icon-style 'icon-version ; Emacs 按钮：图标 + 版本号
;;       fancy-toolbar-refresh-interval 20)
;; (require 'fancy-toolbar)

;; ** 换主题
;; 内置四套，版面完全一样，只是形状与配色不同：
;;   slant-right  实心右斜平行四边形（默认），分隔线「/」
;;   mixed        混合圆角矩形：Emacs 图标胶囊 + 圆角实心 + 描边胶囊 + 右箭头
;;   slant-left   实心左斜平行四边形，分隔线「\」
;;   arrow        实心箭头（spaceline 风），左边凹口接前一块的尖
;;
;; 加载前设变量：
;; (setq fancy-toolbar-theme 'arrow)
;; (require 'fancy-toolbar)
;;
;; 已经加载了就运行中换，会先清空旧徽章再重排：
;; (fancy-toolbar-load-theme 'mixed)
;; (fancy-toolbar-load-theme 'arrow :buffer "#2e7d32")  ; 顺手给缓冲区名换个色
;; (fancy-toolbar-load-theme 'arrow :angle 35)          ; 换个倾角
;; (fancy-toolbar-load-theme 'arrow :gap 120)           ; 换个推挤间距
;; M-x fancy-toolbar-list-themes                        ; 看有哪些主题

;; ** 斜边角度
;; 量法是「斜边与竖直方向的夹角」（锐角），跨度 = 高度 × tan(角度)。
;; (setq fancy-toolbar-slant-angle 40)   ; 斜切，默认 30°
;; (setq fancy-toolbar-arrow-angle 30)   ; 箭头，默认 45°（尖角 90°）

;; ** 改实心主题的配色
;; (setq fancy-toolbar-solid-colors
;;       '((emacs . "#855CD6") (session . "#2196f3") (tab . "#2196f3")
;;         (buffer . "#4caf50")
;;         (date . "#4caf50") (weekday . "#ff9800") (time . "#2196f3")
;;         (control . "#8a8a8a")
;;         (control-min . "#a3a3a3") (control-max . "#8a8a8a")
;;         (control-close . "#6b6b6b")))

;; ** 自定义主题
;; 抄一套内置布置函数改完注册进来，之后 `fancy-toolbar-theme' 就能用这个名字。
;; (fancy-toolbar-register-theme 'mine
;;   :name "我的主题"
;;   :description "橙色箭头 + 只有缓冲区名和时钟"
;;   :setup (lambda (&rest args)
;;            (fancy-toolbar-add-buffer :shape 'chevron :fill "#e65100")
;;            (fancy-toolbar-add-clock-chain :shape 'chevron
;;                                           :color-key :fill :gap 0)
;;            (fancy-toolbar-add-window-buttons
;;             :glyph-args (list :shape 'chevron :fill "#616161"
;;                               :text-color "#FFFFFF" :padding 6))
;;            (when (if (plist-member args :enable)
;;                      (plist-get args :enable)
;;                    t)
;;              (fancy-toolbar-mode 1))))
;; (setq fancy-toolbar-theme 'mine)

;; ** Emacs 按钮的三种样式
;; 图标从 Emacs 安装目录里找，找不到会自动退回包自绘，不会留空白按钮。
;; (setq fancy-toolbar-emacs-icon-style 'icon)   ; 纯图标
;; (setq fancy-toolbar-emacs-icon-style 'drawn)  ; 不用图标，画紫色描边胶囊
;; (setq fancy-toolbar-emacs-drawn-version nil)  ; 自绘时连版本号也去掉
;; (setq fancy-toolbar-emacs-icon-file "~/icons/emacs.svg")  ; 指定图标文件
;; (require 'fancy-toolbar)

;; ** 窗口按钮想换成图标
;; 默认三个按钮是字形（—、+、×）；指了目录才去找 c-min / c-max / c-close。
;; (setq fancy-toolbar-icon-directory "~/my-icons")
;; (require 'fancy-toolbar)

;; ** 会话名徽章（Emacs 徽章和标签页之间）
;; 默认取 easysession 的会话名；来源是一张表，换一个变量就行。
;; 外观四套主题一致：蓝色 #2196f3、固定 218 像素宽。
;;
;; (setq fancy-toolbar-session-source 'activities)   ; 换成 activities 活动名
;; (setq fancy-toolbar-session-source 'workspace)    ; 换成 tab-bar 标签页名
;; (setq fancy-toolbar-session-source nil)           ; 不要这块徽章
;; (setq fancy-toolbar-session-prefix "ES: ")        ; 显示成「ES: work」
;;
;; 自定义内容：给个返回字符串（或 nil）的函数即可，nil / "" 自动隐藏。
;; (fancy-toolbar-add-session :source (lambda () (system-name)))
;;
;; 注册成命名来源，之后还能被 :session-source 选中：
;; (fancy-toolbar-register-session-source
;;  'host "主机名" (lambda () (system-name)))
;; (setq fancy-toolbar-session-source 'host)
;;
;; 查看各来源当前取到的名字：M-x fancy-toolbar-list-session-sources

;; ** 完全自己搭
;; 关掉自动布局，按需要拼；注册顺序就是从左到右的显示顺序。
;; (setq fancy-toolbar-auto-setup nil)
;; (require 'fancy-toolbar)
;;
;; (fancy-toolbar-add-emacs-button :style 'icon-version)
;; (fancy-toolbar-add-session :width 218)
;; (fancy-toolbar-add-tab :width 218)
;; (fancy-toolbar-add-buffer :width 218)
;; (fancy-toolbar-add-spacer 'gap-push 238)
;; (fancy-toolbar-add-clock-chain)
;; (fancy-toolbar-add-spacer 'gap-min 20)
;; (fancy-toolbar-add-window-buttons :order '(min max close))
;; (fancy-toolbar-mode 1)

;; ** GTK 工具栏零内距（只对 GTK3 构建有意义）
;; 把清零内距的 CSS 写进用户 gtk.css，重启 Emacs 后生效。
;; (setq fancy-toolbar-gtk-css-manage t)   ; 要在 require 之前设
;; (require 'fancy-toolbar)
;; 或者手动 M-x fancy-toolbar-gtk-css-install / fancy-toolbar-gtk-css-remove

(provide 'init-fancy-toolbar)
;;; init-fancy-toolbar.el ends here
