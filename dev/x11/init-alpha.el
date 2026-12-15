;;; init-alpha.el --- 检查 SVG 透明角落在真实显示里是否被压成黑色  -*- lexical-binding: t; -*-
(add-to-list 'load-path "/home/chxp/workagent/workbuddy-space/emacs/fancy-toolbar/")
(setq fancy-toolbar-auto-setup nil)
(require 'fancy-header-line)
(set-face-attribute 'header-line nil :background "#00CC00" :foreground "#000000")
(fancy-header-line-mode 1)
(setq-default mode-line-format '("%b"))
