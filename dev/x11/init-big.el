;;; -*- lexical-binding: t; -*-
(add-to-list 'load-path "/home/chxp/workagent/workbuddy-space/emacs/fancy-toolbar/")
(setq fancy-toolbar-auto-setup nil)
(set-face-attribute 'default nil :height 180)
(require 'fancy-header-line)
(fancy-header-line-mode 1)
(setq-default mode-line-format '("%b"))
(run-with-timer 3 nil
  (lambda ()
    (with-temp-file "/home/chxp/workagent/workbuddy-space/emacs/fancy-toolbar/dev/x11/big.txt"
      (insert (format "char-height=%S scaling=%S\n" (frame-char-height) image-scaling-factor))
      (insert (format "left=%S clock=%S right=%S\n"
                      (cdr (fancy-header-line--left))
                      (cdr (fancy-header-line--clock))
                      (cdr (fancy-header-line--right))))
      (insert (format "deltas=%S\n" (fancy-header-line--align-deltas))))))
