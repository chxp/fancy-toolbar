;;; init-emacs-styles.el --- 三种 Emacs 按钮并排，用于 GUI 验证  -*- lexical-binding: t; -*-
;; 用法：dev/x11/harness.sh dev/x11/init-emacs-styles.el emacs-styles
(add-to-list 'load-path "/home/chxp/workagent/workbuddy-space/emacs/fancy-toolbar/")
(setq fancy-toolbar-auto-setup nil)
(setq fancy-toolbar-background "#FAFAFA")
(require 'fancy-toolbar)

;; 从左到右：纯图标 / 图标+版本号（默认）/ 自绘+版本号 / 自绘不带版本号
(fancy-toolbar-add-emacs-button :style 'icon :key 'e1)
(fancy-toolbar-add-spacer 'sp1 8)
(fancy-toolbar-add-emacs-button :style 'icon-version :key 'e2)
(fancy-toolbar-add-spacer 'sp2 8)
(fancy-toolbar-add-emacs-button :style 'drawn :key 'e3)
(fancy-toolbar-add-spacer 'sp3 8)
(fancy-toolbar-add-emacs-button :style 'drawn :key 'e4 :version nil)
(fancy-toolbar-add-spacer 'gap-push 120)
(fancy-toolbar-add-window-buttons)

(fancy-toolbar-mode 1)
(setq-default mode-line-format '("%b"))
