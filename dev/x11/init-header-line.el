;;; -*- lexical-binding: t; -*-
;; 复现用：只加载 fancy-header-line，其余保持 -Q
(add-to-list 'load-path "/home/chxp/workagent/workbuddy-space/emacs/fancy-toolbar/")
(setq fancy-toolbar-auto-setup nil)
(setq fancy-toolbar-background "#FAFAFA")
(require 'fancy-header-line)
(fancy-header-line-mode 1)
(setq-default mode-line-format '("%b"))
