;;; init-default.el --- 用户真实路径 + 默认布局，用于 GUI 截图  -*- lexical-binding: t; -*-
(add-to-list 'load-path (expand-file-name "~/syncthing/emacs/packages"))
(setq fancy-toolbar-gtk-css-manage t)
(setq fancy-toolbar-background "#FAFAFA")
(require 'fancy-toolbar)
(setq-default mode-line-format '("%b"))
