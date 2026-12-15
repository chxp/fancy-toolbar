;;; init-theme.el --- 按 FANCY_THEME 环境变量装主题，用于 GUI 截图  -*- lexical-binding: t; -*-
;; 用法：FANCY_THEME=arrow ./dev/x11/harness.sh dev/x11/init-theme.el arrow
;; 注意：这里加载的是**仓库里的** fancy-toolbar.el，不是 ~/syncthing 里那份，
;; 这样截图看到的就是当前改动的效果。

(add-to-list 'load-path
             (expand-file-name "../.."
                               (file-name-directory
                                (or load-file-name buffer-file-name))))
(setq fancy-toolbar-gtk-css-manage t)
(setq fancy-toolbar-background "#FAFAFA")
;; 832 宽的窗口装不下默认的 238 像素推挤间距，右边的窗口按钮会被挤没，
;; 截图时收窄一点，好让三段都能看见。
(setq fancy-toolbar-default-gap
      (string-to-number (or (getenv "FANCY_GAP") "120")))
;; 会话名与缓冲区名都是 218 宽，加上默认推挤间距后 832 的默认帧放不下右边那组，
;; 所以截图时把帧加宽（FANCY_WIDTH=130 列 ≈ 1330 像素），交图脚本按
;; harness 打印的真实几何去裁。
(when (getenv "FANCY_WIDTH")
  (ignore-errors
    (set-frame-size (selected-frame) (string-to-number (getenv "FANCY_WIDTH")) 24)))
(setq fancy-toolbar-theme (intern (or (getenv "FANCY_THEME") "slant-right")))
;; 倾角：FANCY_ANGLE=30 就是把两套形状的默认角度都换成 30°（角度要在
;; require 之前设，这样默认版面一开始就按它画）。
(when (getenv "FANCY_ANGLE")
  (setq fancy-toolbar-slant-angle (string-to-number (getenv "FANCY_ANGLE"))
        fancy-toolbar-arrow-angle (string-to-number (getenv "FANCY_ANGLE"))))
;; 会话名：截图环境里没有 easysession，用一个假来源顶上（FANCY_SESSION=work），
;; 便于看它在 Emacs 徽章和标签页之间占多宽、和邻居拼得怎么样。
(when (getenv "FANCY_SESSION")
  (let ((name (getenv "FANCY_SESSION")))
    (setq fancy-toolbar-session-source (lambda () name))))
(require 'fancy-toolbar)
(setq-default mode-line-format '("%b"))
(message "theme = %s" fancy-toolbar-theme)

;; 想连带标签页徽章一起看，就 FANCY_TABS=2（batch 下只有一个标签页，
;; 那个徽章的 predicate 会把它藏起来，看不到接缝）。
(when (getenv "FANCY_TABS")
  (tab-bar-mode 1)
  (dotimes (_ (1- (string-to-number (getenv "FANCY_TABS"))))
    (tab-bar-new-tab))
  ;; 徽章是按 predicate 装上的，加完标签页要重排一次才看得见
  (fancy-toolbar-apply t))
