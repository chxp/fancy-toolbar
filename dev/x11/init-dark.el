;;; -*- lexical-binding: t; -*-
(add-to-list 'load-path "/home/chxp/workagent/workbuddy-space/emacs/fancy-toolbar/")
(setq fancy-toolbar-icon-directory "~/syncthing/emacs/packages/icons")
(setq fancy-toolbar-auto-setup nil)
(require 'fancy-header-line)
;; 模拟 calm-forest 之类的深色主题
(set-face-attribute 'header-line nil :background "#1F2421" :foreground "#DCE1DE")
(set-face-attribute 'default nil :background "#1F2421" :foreground "#DCE1DE")
(fancy-header-line-mode 1)
(setq-default mode-line-format '("%b"))
(fancy-header-line-invalidate)
