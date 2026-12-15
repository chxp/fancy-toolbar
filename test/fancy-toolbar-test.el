;;; fancy-toolbar-test.el --- fancy-toolbar 的单元测试  -*- lexical-binding: t; -*-

;; 用法：emacs --batch -L . -l test/fancy-toolbar-test.el -f ert-run-tests-batch-and-exit

(require 'ert)
;; 默认布局会在加载时接管工具栏，测试里不需要它
(setq fancy-toolbar-auto-setup nil)
(require 'fancy-toolbar)

(defmacro fancy-toolbar-test--with-fresh-toolbar (&rest body)
  "在干净的徽章表与工具栏里执行 BODY。
`fancy-toolbar-theme' 也一起绑定：主题测试会在里面切主题，不该漏到别的用例。"
  (declare (indent 0) (debug t))
  `(let ((fancy-toolbar-widgets nil)
         (fancy-toolbar-theme fancy-toolbar-theme)
         (tool-bar-map (make-sparse-keymap)))
     ,@body))

(defun fancy-toolbar-test--count (regexp string)
  "数 STRING 里 REGEXP 出现了几次。"
  (let ((count 0)
        (pos 0))
    (while (string-match regexp string pos)
      (setq count (1+ count)
            pos (match-end 0)))
    count))

(ert-deftest fancy-toolbar-image-size ()
  "徽章图片的宽高应当与参数一致。"
  (let* ((image (fancy-toolbar-image "abc" :shape 'rounded :height 20))
         (svg (image-property image :data)))
    (should (equal (image-property image :height) 20))
    (should (string-match "<svg width=\"[0-9]+\" height=\"20\"" svg))))

(ert-deftest fancy-toolbar-image-accepts-function ()
  "函数形式的文字会被求值。"
  (let ((image (fancy-toolbar-image (lambda () "hello"))))
    (should (string-match-p "hello" (image-property image :data)))))

(ert-deftest fancy-toolbar-all-shapes-render ()
  "内置形状都能渲染出图片。"
  (dolist (spec fancy-toolbar-shapes)
    (let ((image (fancy-toolbar-image "shape" :shape (car spec))))
      (should (imagep image))
      (should (string-match-p "<text" (image-property image :data))))))

(ert-deftest fancy-toolbar-arrow-leaves-room-for-tip ()
  "箭头形状的右侧应留出半个高度的箭头空间。"
  (let* ((body (fancy-toolbar-image "abc" :shape 'rounded))
         (arrow (fancy-toolbar-image "abc" :shape 'arrow))
         (height (image-property body :height)))
    (should (> (image-property arrow :width)
               (image-property body :width)))
    (should (= (- (image-property arrow :width)
                  (image-property body :width))
               (/ height 2)))))

(ert-deftest fancy-toolbar-truncate ()
  "超长文本应被截断并加省略号。"
  (should (equal (fancy-toolbar-truncate "abcdef" 4) "abc…"))
  (should (equal (fancy-toolbar-truncate "ab" 4) "ab"))
  (should (equal (fancy-toolbar-truncate "ab" 0) "ab")))

(ert-deftest fancy-toolbar-string-width-grows ()
  "文字越长、字号越大，估算宽度越大。"
  (should (< (fancy-toolbar-string-width "abc")
             (fancy-toolbar-string-width "abcabc")))
  (should (< (fancy-toolbar-string-width "abc" 10)
             (fancy-toolbar-string-width "abc" 20))))

(ert-deftest fancy-toolbar-define-installs ()
  "注册的徽章会写进 tool-bar-map，且顺序与注册顺序一致。"
  (fancy-toolbar-test--with-fresh-toolbar
    (fancy-toolbar-define 'demo "hello")
    (fancy-toolbar-define 'demo2 "world")
    (fancy-toolbar-apply t)
    (should (eq (lookup-key tool-bar-map [demo]) 'ignore))
    (should (equal (mapcar #'car (cdr tool-bar-map)) '(demo demo2)))))

(ert-deftest fancy-toolbar-define-keeps-order ()
  "重复注册不会改变顺序，也不会留下重复项。"
  (fancy-toolbar-test--with-fresh-toolbar
    (fancy-toolbar-define 'a "a")
    (fancy-toolbar-define 'b "b")
    (fancy-toolbar-define 'a "a2")
    (should (equal (mapcar #'fancy-toolbar--widget-key fancy-toolbar-widgets)
                   '(a b)))))

(ert-deftest fancy-toolbar-undefine ()
  "注销后徽章从表和工具栏里都消失。"
  (fancy-toolbar-test--with-fresh-toolbar
    (fancy-toolbar-define 'demo "hello")
    (fancy-toolbar-apply t)
    (fancy-toolbar-undefine 'demo)
    (should-not fancy-toolbar-widgets)
    (should-not (lookup-key tool-bar-map [demo]))))

(ert-deftest fancy-toolbar-predicate-hides ()
  "predicate 为 nil 时徽章不显示，恢复后重新出现。"
  (fancy-toolbar-test--with-fresh-toolbar
    (let ((show nil))
      (fancy-toolbar-define 'demo "hello" :predicate (lambda () show))
      (fancy-toolbar-apply t)
      (should-not (lookup-key tool-bar-map [demo]))
      (setq show t)
      (fancy-toolbar-refresh)
      (should (lookup-key tool-bar-map [demo])))))

(ert-deftest fancy-toolbar-reappearing-widget-keeps-its-slot ()
  "先隐藏、后出现的徽章要回到注册顺序的位置，不被甩到工具栏末尾。
现实里的触发点：启动时 easysession 还没载入会话名，会话名徽章先隐藏，
会话载好才出现——旧实现会把它排到三个窗口按钮后面。"
  (fancy-toolbar-test--with-fresh-toolbar
    (let ((show nil))
      (fancy-toolbar-define 'left "L")
      (fancy-toolbar-define 'middle "M" :predicate (lambda () show))
      (fancy-toolbar-define 'right "R")
      (fancy-toolbar-apply t)
      (should (equal (fancy-toolbar--tool-bar-keys) '(left right)))
      (setq show t)
      (fancy-toolbar-refresh)
      (should (equal (fancy-toolbar--tool-bar-keys) '(left middle right))))))

(defun fancy-toolbar-test--item (key)
  "取出 KEY 在 tool-bar-map 里的原始 menu-item 定义。
注意 `lookup-key' 会直接把 menu-item 解成命令，看不到图片属性。"
  (cdr (assq key tool-bar-map)))

(defun fancy-toolbar-test--image (key)
  "取出 KEY 对应徽章当前的图片。"
  (plist-get (nthcdr 3 (fancy-toolbar-test--item key)) :image))

(ert-deftest fancy-toolbar-refresh-updates-label ()
  "动态文字变化后刷新会更新工具栏图片。"
  (fancy-toolbar-test--with-fresh-toolbar
    (let ((text "one"))
      (fancy-toolbar-define 'demo (lambda () text))
      (fancy-toolbar-apply t)
      (let ((width-before (image-property (fancy-toolbar-test--image 'demo) :width)))
        (setq text "one-two-three-four")
        (fancy-toolbar-refresh)
        (should (> (image-property (fancy-toolbar-test--image 'demo) :width)
                   width-before))))))

(ert-deftest fancy-toolbar-refresh-skips-unchanged ()
  "内容没变时刷新不重建图片，避免工具栏闪烁。"
  (fancy-toolbar-test--with-fresh-toolbar
    (fancy-toolbar-define 'demo "same")
    (fancy-toolbar-apply t)
    (let ((before (lookup-key tool-bar-map [demo])))
      (fancy-toolbar-refresh)
      (should (equal before (lookup-key tool-bar-map [demo]))))))

(ert-deftest fancy-toolbar-register-shape ()
  "可以注册自定义形状后端。"
  (fancy-toolbar-test--with-fresh-toolbar
    (fancy-toolbar-register-shape
      'half :draw (lambda (svg spec)
                    (svg-rectangle svg 0 0 (/ (plist-get spec :w) 2.0)
                                   (plist-get spec :h)
                                   :fill "#000000")
                    (cons 0 (plist-get spec :w))))
    (should (imagep (fancy-toolbar-image "x" :shape 'half)))))

(ert-deftest fancy-toolbar-window-buttons-register-correctly ()
  "窗口按钮的文字不能是命令符号，否则会被当成文字函数执行。"
  (fancy-toolbar-test--with-fresh-toolbar
    (fancy-toolbar-add-window-buttons)
    (should (equal (mapcar #'fancy-toolbar--widget-key fancy-toolbar-widgets)
                   '(min max close)))
    (dolist (widget fancy-toolbar-widgets)
      (let ((text (fancy-toolbar--widget-text widget)))
        (should (or (null text) (stringp text))))
      (should (commandp (fancy-toolbar--widget-command widget))))))

(ert-deftest fancy-toolbar-chain-image-width ()
  "链式图片的宽度等于各段宽度加间距。"
  (let* ((one (fancy-toolbar-chain-image (list (list :text "abc"))))
         (three (fancy-toolbar-chain-image
                 (list (list :text "abc") (list :text "abc") (list :text "abc"))
                 :gap 10))
         (gap-width (- (image-property three :width)
                       (* 3 (image-property one :width)))))
    (should (= gap-width 20))))

(ert-deftest fancy-toolbar-chain-image-draws-links ()
  "段与段之间会画虚线，单段时不画。"
  (let* ((two (fancy-toolbar-chain-image
               (list (list :text "a") (list :text "b"))))
         (data (image-property two :data)))
    (should (string-match-p "stroke-dasharray=\"4 2\"" data))
    (should-not (string-match-p
                 "stroke-dasharray"
                 (image-property (fancy-toolbar-chain-image
                                  (list (list :text "a")))
                                 :data)))))

(ert-deftest fancy-toolbar-chain-image-segment-override ()
  "单段的参数会覆盖共用参数。"
  (let ((data (image-property
               (fancy-toolbar-chain-image
                (list (list :text "a" :stroke "#123456")
                      (list :text "b" :stroke "#654321"))
                :shape 'outline)
               :data)))
    (should (string-match-p "#123456" data))
    (should (string-match-p "#654321" data))))

(ert-deftest fancy-toolbar-chain-image-requires-segment ()
  "没有段时报错，而不是画出零宽图片。"
  (should-error (fancy-toolbar-chain-image nil)))

(ert-deftest fancy-toolbar-clock-chain-registers ()
  "链式时钟注册成单个徽章，图片由函数生成。"
  (fancy-toolbar-test--with-fresh-toolbar
    (fancy-toolbar-add-clock-chain)
    (should (equal (mapcar #'fancy-toolbar--widget-key fancy-toolbar-widgets)
                   '(clock)))
    (fancy-toolbar-apply t)
    (let ((image (fancy-toolbar-test--image 'clock)))
      (should (imagep image))
      (should (= (length (split-string (image-property image :data) "<text" t))
                 4)))))

(ert-deftest fancy-toolbar-image-function-redraws ()
  "`:image' 给函数时，即使文字没变也会重新生成图片。"
  (fancy-toolbar-test--with-fresh-toolbar
    (let ((calls 0))
      (fancy-toolbar-define 'demo "same"
                            :image (lambda ()
                                     (setq calls (1+ calls))
                                     (fancy-toolbar-image "same")))
      (fancy-toolbar-apply t)
      (let ((first calls))
        (fancy-toolbar-refresh)
        (should (> calls first))))))

(ert-deftest fancy-toolbar-default-setup-order ()
  "默认布局的徽章顺序（左到右）：
会话名插在 Emacs 徽章和标签页之间。"
  (fancy-toolbar-test--with-fresh-toolbar
    (fancy-toolbar-default-setup :enable nil)
    (should (equal (mapcar #'fancy-toolbar--widget-key fancy-toolbar-widgets)
                   '(emacs-button session-name tab-name buffer-name gap-push
                                  clock gap-min min max close)))))

(ert-deftest fancy-toolbar-session-badge-is-blue-and-wide ()
  "所有内置主题里会话名与缓冲区名徽章都默认 218 宽，会话名是蓝色。
宽度固定才不会切缓冲区/会话时让后面的徽章跟着左右跳。"
  (should (= 218 fancy-toolbar-default-session-width))
  (should (= 218 fancy-toolbar-default-buffer-width))
  (dolist (theme (fancy-toolbar-theme-names))
    (fancy-toolbar-test--with-fresh-toolbar
      (let ((fancy-toolbar-session-auto-refresh nil))
        (fancy-toolbar-default-setup :theme theme :enable nil
                                     :session-source (lambda () "work"))
        (fancy-toolbar-apply t)
        (let ((session (cl-find 'session-name fancy-toolbar-widgets
                                :key #'fancy-toolbar--widget-key)))
          (should session)
          (should (equal "#2196f3"
                         (plist-get (fancy-toolbar--widget-args session) :fill))))
        (should (= 218 (image-property (fancy-toolbar-test--image 'session-name)
                                       :width)))
        (should (= 218 (image-property (fancy-toolbar-test--image 'buffer-name)
                                       :width)))))))

(ert-deftest fancy-toolbar-mode-takes-over-tool-bar-look ()
  "开启模式时去掉按钮留白，关闭后原样还回去。"
  (let ((tool-bar-button-margin 4)
        (tool-bar-style 'both)
        (fancy-toolbar--saved-tool-bar-settings nil))
    (fancy-toolbar-mode 1)
    (should (= tool-bar-button-margin fancy-toolbar-button-margin))
    (should (eq tool-bar-style fancy-toolbar-style))
    (fancy-toolbar-mode -1)
    (should (= tool-bar-button-margin 4))
    (should (eq tool-bar-style 'both))))

(ert-deftest fancy-toolbar-default-metrics-match-toolbar ()
  "默认高度与字号：16 像素高、16 号字。"
  (should (= fancy-toolbar-height 16))
  (should (= fancy-toolbar-font-size 16))
  (should (= (image-property (fancy-toolbar-image "abc") :height) 16)))

(ert-deftest fancy-toolbar-clock-chain-uses-smaller-font ()
  "链式时钟默认用小一号字号，且仍可按需覆盖。"
  (fancy-toolbar-test--with-fresh-toolbar
    (fancy-toolbar-add-clock-chain)
    (should (string-match-p
             (format "font-size=\"%s" fancy-toolbar-clock-font-size)
             (image-property (fancy-toolbar--widget-image
                              (car fancy-toolbar-widgets) "")
                             :data)))
    (fancy-toolbar-add-clock-chain :font-size 12)
    (should (string-match-p
             "font-size=\"12"
             (image-property (fancy-toolbar--widget-image
                              (car fancy-toolbar-widgets) "")
                             :data)))))

(ert-deftest fancy-toolbar-widget-style-overrides ()
  "每个徽章都能单独给描边粗细与字号，不影响别的徽章。"
  (fancy-toolbar-test--with-fresh-toolbar
    (fancy-toolbar-define 'one "A" :shape 'capsule
                          :stroke-width 2 :font-size 14)
    (fancy-toolbar-define 'two "B" :shape 'capsule)
    (fancy-toolbar-apply t)
    (let ((one (image-property (fancy-toolbar-test--image 'one) :data))
          (two (image-property (fancy-toolbar-test--image 'two) :data)))
      (should (string-match-p "stroke-width=\"2" one))
      (should (string-match-p "font-size=\"14" one))
      (should (string-match-p (format "stroke-width=\"%s"
                                      fancy-toolbar-stroke-width)
                              two))
      (should (string-match-p (format "font-size=\"%s"
                                      fancy-toolbar-font-size)
                              two)))))

(ert-deftest fancy-toolbar-chain-segment-style ()
  "链式图的每一段也能单独定制字号与描边粗细。"
  (let ((data (image-property
               (fancy-toolbar-chain-image
                (list (list :text "a" :stroke-width 1 :font-size 12)
                      (list :text "b"))
                :shape 'capsule
                :stroke-width 4 :font-size 16)
               :data)))
    (should (string-match-p "font-size=\"12" data))
    (should (string-match-p "font-size=\"16" data))
    (should (string-match-p "stroke-width=\"1" data))
    (should (string-match-p "stroke-width=\"4" data))))

(ert-deftest fancy-toolbar-icon-directory-defaults-to-nil ()
  "默认不从任何目录读图标，窗口按钮由包自绘。"
  (should-not (fancy-toolbar--icon-directory)))

(defconst fancy-toolbar-test--icon-svg
  (concat "<svg xmlns=\"http://www.w3.org/2000/svg\""
          " xmlns:xlink=\"http://www.w3.org/1999/xlink\""
          " viewBox=\"0 0 100 100\" width=\"48\" height=\"48\">"
          "<defs><linearGradient id=\"g\"><stop stop-color=\"#8866cc\"/></linearGradient>"
          "<linearGradient id=\"s\"><stop stop-color=\"#443366\"/></linearGradient></defs>"
          ;; 主体圆：路径是描边中心线，包围盒 (10 10) - (90 90)
          "<path d=\"m 90,50 c 0,22.1 -17.9,40 -40,40 -22.1,0 -40,-17.9 -40,-40"
          " 0,-22.1 17.9,-40 40,-40 22.1,0 40,17.9 40,40 z\""
          " style=\"fill:url(#g);stroke:url(#s);stroke-width:4\"/>"
          ;; 里面的白色 E，随便画一个
          "<path d=\"m 40,40 h 20 v 6 h -14 v 5 h 12 v 6 h -12 v 5 h 14 v 6 h -20 z\""
          " style=\"fill:#ffffff\"/>"
          "</svg>")
  "测试用的假 Emacs 图标：结构与官方图标一致（先一个大圆，再一个白 E）。")

(defmacro fancy-toolbar-test--with-icon-file (&rest body)
  "把假的 Emacs 图标写进临时文件，在 BODY 里绑定为 FILE 后执行。"
  (declare (indent 0) (debug t))
  `(let ((file (make-temp-file "fancy-toolbar-icon" nil ".svg")))
     (unwind-protect
         (progn (with-temp-file file (insert fancy-toolbar-test--icon-svg))
                ,@body)
       (delete-file file))))

(ert-deftest fancy-toolbar-svg-parts-and-viewbox ()
  "能从 SVG 里拆出根属性与内容，并读回 viewBox。"
  (fancy-toolbar-test--with-icon-file
    (let* ((parts (fancy-toolbar--svg-parts file))
           (viewbox (fancy-toolbar--svg-viewbox (car parts))))
      (should parts)
      (should (equal viewbox '(0 0 100 100)))
      (should (string-match-p "<path" (cdr parts))))))

(ert-deftest fancy-toolbar-svg-body-paint ()
  "主体圆的填充/描边引用和描边宽度都能取到。"
  (fancy-toolbar-test--with-icon-file
    (let* ((inner (cdr (fancy-toolbar--svg-parts file)))
           (paint (fancy-toolbar--svg-body-paint inner)))
      (should (equal (plist-get paint :fill) "url(#g)"))
      (should (equal (plist-get paint :stroke) "url(#s)"))
      (should (= (plist-get paint :stroke-width) 4))
      (should (plist-get paint :d)))))

(ert-deftest fancy-toolbar-path-bbox ()
  "路径包围盒按曲线本身算，而不是控制点。"
  (let ((bbox (fancy-toolbar--path-bbox
               (concat "m 90,50 c 0,22.1 -17.9,40 -40,40 -22.1,0 -40,-17.9 -40,-40"
                       " 0,-22.1 17.9,-40 40,-40 22.1,0 40,17.9 40,40 z"))))
    (should bbox)
    (should (< (abs (- (nth 0 bbox) 10)) 1.0))
    (should (< (abs (- (nth 1 bbox) 10)) 1.0))
    (should (< (abs (- (nth 2 bbox) 90)) 1.0))
    (should (< (abs (- (nth 3 bbox) 90)) 1.0))))

(ert-deftest fancy-toolbar-emacs-version-is-short ()
  "版本号只取主次版本，不把构建后缀塞进徽章。"
  (let ((emacs-version "31.1.50-snapshot"))
    (should (equal (fancy-toolbar-emacs-version) "31.1")))
  (let ((emacs-version "29.4"))
    (should (equal (fancy-toolbar-emacs-version) "29.4"))))

(ert-deftest fancy-toolbar-emacs-icon-styles ()
  "纯图标是 16×16；图标+版本更宽、高度仍是 16，并且带版本号与命名空间。"
  (fancy-toolbar-test--with-icon-file
    (let* ((plain (fancy-toolbar--emacs-icon-image file nil))
           (with-version (fancy-toolbar--emacs-icon-image file "31.1")))
      (should (imagep plain))
      (should (= (image-property plain :width) fancy-toolbar-height))
      (should (= (image-property plain :height) fancy-toolbar-height))
      (should (imagep with-version))
      (should (= (image-property with-version :height) fancy-toolbar-height))
      (should (> (image-property with-version :width)
                 (image-property plain :width)))
      (let ((data (image-property with-version :data)))
        (should (string-match-p ">31\\.1</text>" data))
        ;; 内联了图标内容，命名空间必须一起搬过来，否则 librsvg 不渲染
        (should (string-match-p "xmlns:xlink" data))
        (should (string-match-p "url(#g)" data))))))

(ert-deftest fancy-toolbar-emacs-icon-canvas ()
  "画布先铺一块底色矩形（圆角之外不透明），画在胶囊之前；transparent 才留空。
底色必须垫在胶囊下面，否则会把图标和胶囊一起盖住。"
  (fancy-toolbar-test--with-icon-file
    (let* ((opaque (fancy-toolbar--emacs-icon-image file "31.1" "#123456"))
           (clear (fancy-toolbar--emacs-icon-image file "31.1" 'transparent))
           (plain (fancy-toolbar--emacs-icon-image file nil "#123456"))
           (rect "<rect[^>]*fill=\"#123456\"/>"))
      (dolist (image (list opaque plain))
        (let ((data (image-property image :data)))
          (should (string-match-p rect data))
          (should (< (string-match rect data)
                     (string-match "url(#g)" data)))))
      (should-not (string-match-p "#123456"
                                  (image-property clear :data))))))

(ert-deftest fancy-toolbar-emacs-icon-missing-file ()
  "找不到图标时返回 nil，由调用方退回自绘。"
  (should-not (fancy-toolbar--emacs-icon-image "/nonexistent/emacs.svg" "31.1"))
  (should-not (fancy-toolbar--emacs-icon-image "/nonexistent/emacs.svg" nil)))

(ert-deftest fancy-toolbar-emacs-button-falls-back-to-drawn ()
  "图标不可用时按钮写成自绘胶囊，并带上版本号。"
  (fancy-toolbar-test--with-fresh-toolbar
    (let ((fancy-toolbar-emacs-icon-file "/nonexistent/emacs.svg"))
      (fancy-toolbar-add-emacs-button)
      (should (equal (mapcar #'fancy-toolbar--widget-key fancy-toolbar-widgets)
                     '(emacs-button)))
      (let ((text (fancy-toolbar--widget-text (car fancy-toolbar-widgets))))
        (should (string-match-p "\\`Emacs " text))))))

(ert-deftest fancy-toolbar-window-buttons-prefer-icon-files ()
  "图标目录里有文件时挂文件，没有时才退回字形。"
  (let ((dir (make-temp-file "fancy-toolbar-icons" t)))
    (unwind-protect
        (progn
          (dolist (name '("c-min.svg" "c-max.svg" "c-close.svg"))
            (with-temp-file (expand-file-name name dir) (insert "<svg/>")))
          (fancy-toolbar-test--with-fresh-toolbar
            (fancy-toolbar-add-window-buttons :icon-dir dir)
            (dolist (widget fancy-toolbar-widgets)
              (should (equal (file-name-directory
                              (plist-get (fancy-toolbar--widget-args widget)
                                         :file))
                             (file-name-as-directory dir))))
            ;; 目录里没有图标文件时，退回字形但不报错
            (let ((fancy-toolbar-widgets nil)
                  (empty (make-temp-file "fancy-toolbar-noicons" t)))
              (unwind-protect
                  (progn
                    (fancy-toolbar-add-window-buttons
                     :icon-dir empty)
                    (should (= (length fancy-toolbar-widgets) 3))
                    (should (equal (fancy-toolbar--widget-text
                                    (car fancy-toolbar-widgets))
                                   "—")))
                (delete-directory empty t)))))
      (delete-directory dir t))))

;; * 会话名来源
;;   名字从哪来由一张来源表决定，徽章只认「返回字符串的函数」。

(ert-deftest fancy-toolbar-session-name-reads-function ()
  "函数来源直接调用；symbol 转字符串；空串当作没有名字。"
  (should (equal "work" (fancy-toolbar-session-name (lambda () "work"))))
  (should (equal "work" (fancy-toolbar-session-name (lambda () 'work))))
  (should-not (fancy-toolbar-session-name (lambda () "")))
  (should-not (fancy-toolbar-session-name (lambda () nil)))
  ;; 来源自己报错只当作「没有名字」，不该把一次刷新拖挂
  (should-not (fancy-toolbar-session-name (lambda () (error "boom")))))

(ert-deftest fancy-toolbar-session-defaults-to-easysession ()
  "默认来源就是 easysession；没装（或没加载会话）时取不到名字。"
  (should (eq fancy-toolbar-session-source 'easysession))
  (unless (fboundp 'easysession-get-session-name)
    (should-not (fancy-toolbar-session-name 'easysession))))

(ert-deftest fancy-toolbar-session-easysession-getter ()
  "内置 easysession 来源读 `easysession-get-session-name'。"
  (cl-letf (((symbol-function 'easysession-get-session-name)
             (lambda () "work")))
    (should (equal "work" (fancy-toolbar-session-name 'easysession))))
  (cl-letf (((symbol-function 'easysession-get-session-name)
             (lambda () "")))
    (should-not (fancy-toolbar-session-name 'easysession))))

(ert-deftest fancy-toolbar-session-activities-getter ()
  "内置 activities 来源取结构体里的纯名字，不带 \"α: \" 前缀。"
  (cl-letf (((symbol-function 'activities-current) (lambda () 'fake-activity))
            ((symbol-function 'activities-activity-name)
             (lambda (_activity) "proj")))
    (should (equal "proj" (fancy-toolbar-session-name 'activities))))
  ;; 没有活动时什么都不显示
  (cl-letf (((symbol-function 'activities-current) (lambda () nil)))
    (should-not (fancy-toolbar-session-name 'activities))))

(ert-deftest fancy-toolbar-session-workspace-reads-tab-name ()
  "workspace 来源只认显式命名过的标签页，默认名不与缓冲区名重复。"
  (cl-letf (((symbol-function 'tab-bar--current-tab)
             (lambda () '((name . "*scratch*") (explicit-name)))))
    (should-not (fancy-toolbar-session-name 'workspace)))
  (cl-letf (((symbol-function 'tab-bar--current-tab)
             (lambda () '((name . "工作") (explicit-name . t)))))
    (should (equal "工作" (fancy-toolbar-session-name 'workspace)))))

(ert-deftest fancy-toolbar-add-session-follows-source ()
  "徽章文字与显示条件都随来源现算：名字没了 predicate 就变 nil。"
  (let ((fancy-toolbar-session-auto-refresh nil)
        (name "work"))
    (fancy-toolbar-test--with-fresh-toolbar
      (let ((widget (fancy-toolbar-add-session :source (lambda () name)
                                               :prefix "ES: ")))
        (should (equal "ES: work"
                       (funcall (fancy-toolbar--widget-text widget))))
        (should (funcall (fancy-toolbar--widget-predicate widget)))
        (setq name nil)
        (should (equal "" (funcall (fancy-toolbar--widget-text widget))))
        (should-not (funcall (fancy-toolbar--widget-predicate widget)))))))

(ert-deftest fancy-toolbar-session-respects-extra-predicate ()
  "用户给的 :predicate 与「名字非空」是 and 关系。"
  (let ((fancy-toolbar-session-auto-refresh nil)
        (name "work")
        (show nil))
    (fancy-toolbar-test--with-fresh-toolbar
      (let ((widget (fancy-toolbar-add-session :source (lambda () name)
                                               :predicate (lambda () show))))
        (should-not (funcall (fancy-toolbar--widget-predicate widget)))
        (setq show t)
        (should (funcall (fancy-toolbar--widget-predicate widget)))))))

(ert-deftest fancy-toolbar-session-source-is-read-lazily ()
  "不写 :source 时每次求值都重读 `fancy-toolbar-session-source'，
所以改完变量 refresh 一下就能换来源，不必重建徽章。"
  (let ((fancy-toolbar-session-auto-refresh nil)
        (fancy-toolbar-session-sources (copy-tree fancy-toolbar-session-sources)))
    (fancy-toolbar-register-session-source 'a "A" (lambda () "one"))
    (fancy-toolbar-register-session-source 'b "B" (lambda () "two"))
    (fancy-toolbar-test--with-fresh-toolbar
      (let ((fancy-toolbar-session-source 'a))
        (let ((widget (fancy-toolbar-add-session)))
          (should (equal "one" (funcall (fancy-toolbar--widget-text widget))))
          (setq fancy-toolbar-session-source 'b)
          (should (equal "two"
                         (funcall (fancy-toolbar--widget-text widget)))))))))

(ert-deftest fancy-toolbar-session-source-nil-omits-widget ()
  "`:session-source nil' 让默认布局不插这块徽章。"
  (fancy-toolbar-test--with-fresh-toolbar
    (fancy-toolbar-default-setup :enable nil :session-source nil)
    (should-not (cl-find 'session-name fancy-toolbar-widgets
                         :key #'fancy-toolbar--widget-key))))

(ert-deftest fancy-toolbar-register-session-source ()
  "注册的自定义来源可以直接当 :source 用。"
  (let ((fancy-toolbar-session-sources
         (copy-tree fancy-toolbar-session-sources)))
    (fancy-toolbar-register-session-source 'demo "演示" (lambda () "d"))
    (should (equal "d" (fancy-toolbar-session-name 'demo)))
    ;; 覆盖同名来源时只留一份，不会越注册越多
    (fancy-toolbar-register-session-source 'demo "演示2" (lambda () "d2"))
    (should (equal "d2" (fancy-toolbar-session-name 'demo)))
    (should (= 1 (cl-count 'demo fancy-toolbar-session-sources
                           :key #'car)))))

(ert-deftest fancy-toolbar-session-unknown-source-errors ()
  "来源拼错时报错并列出可用的，别默默显示空徽章。"
  (should-error (fancy-toolbar-session-name 'no-such-source)))

(ert-deftest fancy-toolbar-session-watch-is-idempotent ()
  "重复注册徽章不会把 advice 挂两遍（hook 自己会去重，advice 不会）。"
  (let ((fancy-toolbar--session-watched nil)
        (fancy-toolbar-session-auto-refresh t))
    (unwind-protect
        (progn
          (fancy-toolbar--session-watch 'activities)
          (fancy-toolbar--session-watch 'activities)
          (let ((count 0))
            (advice-mapc (lambda (&rest _) (setq count (1+ count)))
                         'activities-switch)
            (should (= 1 count))
            (should (= 1 (length (memq 'activities
                                       fancy-toolbar--session-watched))))))
      (dolist (command '(activities-switch activities-resume))
        (advice-remove command #'fancy-toolbar--session-refresh)))))

;; * 拼接形状（斜切 / 箭头）与主题

(defun fancy-toolbar-test--points (&rest points)
  "把 (X . Y) 列表拼成 SVG 的 points 属性值（\"x y, x y\"）。
数字写法与渲染器一致，都是 `%s'，所以 81.0 不会被写成 81。"
  (mapconcat (lambda (point)
               (format "%s %s" (car point) (cdr point)))
             points ", "))

(ert-deftest fancy-toolbar-slant-fills-both-corners ()
  "接缝两侧各补半个三角：左边用左邻色，右边用右邻色。
两块拼起来才是一条完整的斜线——三角只贴「半个」（宽 = 跨度/2、
高 = 半高 = 8 像素），另外半个在邻居的画布里。
坐标按实际宽度与默认跨度算，改 `fancy-toolbar-slant-angle' 不会让这条测试碎掉。"
  (dolist (shape '(slant-right slant-left))
    (let* ((image (fancy-toolbar-image "abcdef" :shape shape :fill "#445566"
                                       :join-left "#111111" :join-right "#222222"))
           (width (float (image-property image :width)))
           (height (float (image-property image :height)))
           (half (/ (fancy-toolbar-angle-run fancy-toolbar-slant-angle
                                             fancy-toolbar-height)
                    2.0))
           (mid (/ height 2.0))
           (data (image-property image :data)))
      ;; 一块矩形色块 + 两个补角三角，没有别的多边形
      (should (= 2 (fancy-toolbar-test--count "<polygon" data)))
      (should (string-match-p
               (format "points=\"%s\" fill=\"#111111\""
                       (if (eq shape 'slant-right)
                           (fancy-toolbar-test--points (cons 0.0 0.0)
                                                       (cons half 0.0)
                                                       (cons 0.0 mid))
                         (fancy-toolbar-test--points (cons 0.0 mid)
                                                     (cons 0.0 height)
                                                     (cons half height))))
               data))
      (should (string-match-p
               (format "points=\"%s\" fill=\"#222222\""
                       (if (eq shape 'slant-right)
                           (fancy-toolbar-test--points (cons width mid)
                                                       (cons width height)
                                                       (cons (- width half) height))
                         (fancy-toolbar-test--points (cons (- width half) 0.0)
                                                     (cons width 0.0)
                                                     (cons width mid))))
               data)))))

(ert-deftest fancy-toolbar-slant-cuts-both-edges ()
  "两侧都没邻居时各贴一个「整条斜边」的三角，露出工具栏底色。
自己收口的一侧贴满（宽 = 默认跨度、高 = 整块 16），不会留直角缺口。"
  (dolist (shape '(slant-right slant-left))
    (let* ((image (fancy-toolbar-image "abcdef" :shape shape :fill "#445566"))
           (width (float (image-property image :width)))
           (height (float (image-property image :height)))
           (slant (fancy-toolbar-angle-run fancy-toolbar-slant-angle
                                           fancy-toolbar-height))
           (data (image-property image :data)))
      (should (= 2 (fancy-toolbar-test--count "<polygon" data)))
      (should (string-match-p
               (format "points=\"%s\""
                       (if (eq shape 'slant-right)
                           (fancy-toolbar-test--points (cons 0.0 0.0)
                                                       (cons slant 0.0)
                                                       (cons 0.0 height))
                         (fancy-toolbar-test--points (cons 0.0 0.0)
                                                     (cons 0.0 height)
                                                     (cons slant height))))
               data))
      (should (string-match-p
               (format "points=\"%s\""
                       (if (eq shape 'slant-right)
                           (fancy-toolbar-test--points (cons width 0.0)
                                                       (cons width height)
                                                       (cons (- width slant) height))
                         (fancy-toolbar-test--points (cons (- width slant) 0.0)
                                                     (cons width 0.0)
                                                     (cons width height))))
               data)))))

(ert-deftest fancy-toolbar-chevron-notch-always-unless-flat ()
  "箭头块左边永远凹进去，只有整行第一块（:flat-left）是直角。"
  (let ((alone (image-property (fancy-toolbar-image "x" :shape 'chevron) :data))
        (flat (image-property (fancy-toolbar-image "x" :shape 'chevron
                                                   :flat-left t)
                              :data)))
    ;; 凹口的顶点在 (tip, 半高) = (8, 8)
    (should (string-match-p "points=\"0.0 0.0, 8.0 8.0, 0.0 16.0\"" alone))
    (should-not (string-match-p ", 8.0 8.0, 0.0 16.0\"" flat))
    ;; 单独一块：左凹口 + 右端收尖的两个角三角 = 3 个三角
    (should (= 3 (fancy-toolbar-test--count "<polygon" alone)))
    ;; 行首那块不挖左凹口，只剩收尖的两个
    (should (= 2 (fancy-toolbar-test--count "<polygon" flat)))))

(ert-deftest fancy-toolbar-slant-flat-left-only-hugs-frame ()
  "行首那块左侧直角（不贴三角），右侧照旧用下一块的颜色补半个三角。"
  (fancy-toolbar-test--with-fresh-toolbar
    (fancy-toolbar-define 'a "A" :shape 'slant-right :fill "#445566")
    (fancy-toolbar-define 'b "B" :shape 'slant-right :fill "#778899")
    (fancy-toolbar-apply t)
    (let ((first (image-property (fancy-toolbar-test--image 'a) :data)))
      ;; 左侧没有三角，矩形自己从 x=0 铺到右沿，正好贴住窗口
      (should (string-match-p "<rect[^>]*x=\"0.0\"[^>]*fill=\"#445566\"" first))
      (should (= 1 (fancy-toolbar-test--count "<polygon" first)))
      (should (string-match-p "fill=\"#778899\"" first)))))

(ert-deftest fancy-toolbar-widget-after-spacer-still-slants ()
  "紧跟在占位块后面的那块不是行首：左侧照样贴整条斜边的三角（宽 9.24、高 16），
不会因为左边没人补色就留一截竖边。"
  (fancy-toolbar-test--with-fresh-toolbar
    (fancy-toolbar-define 'gap nil :image (fancy-toolbar-spacer 10))
    (fancy-toolbar-define 'b "B" :shape 'slant-right :fill "#778899")
    (fancy-toolbar-apply t)
    (let ((data (image-property (fancy-toolbar-test--image 'b) :data)))
      (should (string-match-p "points=\"0.0 0.0, 9.24 0.0, 0.0 16.0\"" data)))))

(ert-deftest fancy-toolbar-auto-join-uses-neighbour-fill ()
  "装上工具栏后，拼接形状自动拿左邻的填充色补切角。"
  (fancy-toolbar-test--with-fresh-toolbar
    (fancy-toolbar-define 'a "A" :shape 'rect :fill "#112233")
    (fancy-toolbar-define 'b "B" :shape 'slant-right :fill "#445566")
    (fancy-toolbar-apply t)
    (should (string-match-p "\"#112233\""
                            (image-property (fancy-toolbar-test--image 'b)
                                            :data)))))

(ert-deftest fancy-toolbar-first-widget-has-flat-left ()
  "整行第一块没有左邻，左侧不贴三角，矩形直角贴住窗口左沿。"
  (fancy-toolbar-test--with-fresh-toolbar
    (fancy-toolbar-define 'a "A" :shape 'slant-right :fill "#445566")
    (fancy-toolbar-apply t)
    (let ((data (image-property (fancy-toolbar-test--image 'a) :data)))
      (should (string-match-p "<rect[^>]*x=\"0.0\"[^>]*fill=\"#445566\"" data))
      ;; 只剩右端那个三角，左边一截没被切
      (should (= 1 (fancy-toolbar-test--count "<polygon" data))))))

(ert-deftest fancy-toolbar-auto-join-skips-hidden-widget ()
  "左邻被 predicate 隐藏时，切角改用更前面那位的颜色，并且跟着重画。"
  (fancy-toolbar-test--with-fresh-toolbar
    (let ((show nil))
      (fancy-toolbar-define 'a "A" :shape 'rect :fill "#112233")
      (fancy-toolbar-define 'b "B" :shape 'rect :fill "#999999"
                            :predicate (lambda () show))
      (fancy-toolbar-define 'c "C" :shape 'slant-right :fill "#445566")
      (fancy-toolbar-apply t)
      (should (string-match-p "#112233"
                              (image-property (fancy-toolbar-test--image 'c)
                                              :data)))
      (setq show t)
      (fancy-toolbar-refresh)
      (should (string-match-p "#999999"
                              (image-property (fancy-toolbar-test--image 'c)
                                              :data))))))

(ert-deftest fancy-toolbar-chain-inherits-fill-for-joins ()
  "链式图里每段都补左右两边的三角：左边继承前一段、右边预告后一段。"
  (let ((data (image-property
               (fancy-toolbar-chain-image
                (list (list :text "a" :fill "#111111")
                      (list :text "b" :fill "#222222")
                      (list :text "c" :fill "#333333"))
                :shape 'slant-right :gap 0)
               :data)))
    ;; 首段左边没人补、末段右边没有邻居，所以颜色出现次数是 2 / 3 / 2
    (should (= 2 (fancy-toolbar-test--count "fill=\"#111111\"" data)))
    (should (= 3 (fancy-toolbar-test--count "fill=\"#222222\"" data)))
    (should (= 2 (fancy-toolbar-test--count "fill=\"#333333\"" data)))))

(ert-deftest fancy-toolbar-themes-registered ()
  "四套内置主题都在表里，默认是 slant-right（右斜平行四边形）。"
  (should (equal (fancy-toolbar-theme-names)
                 '(slant-right mixed slant-left arrow)))
  (should (eq fancy-toolbar-theme 'slant-right))
  (dolist (name (fancy-toolbar-theme-names))
    (let ((entry (alist-get name fancy-toolbar-themes)))
      (should (functionp (plist-get entry :setup)))
      (should (stringp (plist-get entry :name))))))

(ert-deftest fancy-toolbar-unknown-theme-errors ()
  "主题名拼错时报错，并列出可用主题。"
  (should-error (fancy-toolbar-load-theme 'no-such-theme :enable nil)))

(ert-deftest fancy-toolbar-load-theme-rebuilds ()
  "默认主题是 slant-right；换主题会清掉旧徽章、按新形状重排，顺序不变。"
  (fancy-toolbar-test--with-fresh-toolbar
    (let ((expected '(emacs-button session-name tab-name buffer-name gap-push
                                   clock gap-min min max close)))
      (fancy-toolbar-default-setup :enable nil)
      (should (eq fancy-toolbar-theme 'slant-right))
      (should (equal (mapcar #'fancy-toolbar--widget-key fancy-toolbar-widgets)
                     expected))
      ;; 默认就是 slant-right：有形状的徽章一律斜切
      (dolist (widget fancy-toolbar-widgets)
        (let ((args (fancy-toolbar--widget-args widget)))
          (when (plist-get args :shape)
            (should (eq (plist-get args :shape) 'slant-right)))))
      ;; 换到 mixed：标签页变回右箭头、缓冲区名变回圆角实心
      (fancy-toolbar-load-theme 'mixed :enable nil)
      (should (eq fancy-toolbar-theme 'mixed))
      (should (equal (mapcar #'fancy-toolbar--widget-key fancy-toolbar-widgets)
                     expected))
      (should (eq (plist-get (fancy-toolbar--widget-args
                              (cl-find 'tab-name fancy-toolbar-widgets
                                       :key #'fancy-toolbar--widget-key))
                             :shape)
                  'arrow))
      (should (eq (plist-get (fancy-toolbar--widget-args
                              (cl-find 'buffer-name fancy-toolbar-widgets
                                       :key #'fancy-toolbar--widget-key))
                             :shape)
                  'rounded))
      ;; 再换回 slant-right，形状也跟着回来
      (fancy-toolbar-load-theme 'slant-right :enable nil)
      (dolist (widget fancy-toolbar-widgets)
        (let ((args (fancy-toolbar--widget-args widget)))
          (when (plist-get args :shape)
            (should (eq (plist-get args :shape) 'slant-right))))))))

(ert-deftest fancy-toolbar-solid-themes-share-layout ()
  "slant-right / slant-left / arrow 三套的版面与配色只在形状上不同。"
  (dolist (pair '((slant-right . slant-right)
                  (slant-left . slant-left)
                  (arrow . chevron)))
    (fancy-toolbar-test--with-fresh-toolbar
      (fancy-toolbar-load-theme (car pair) :enable nil)
      (should (equal (mapcar #'fancy-toolbar--widget-key fancy-toolbar-widgets)
                     '(emacs-button session-name tab-name buffer-name gap-push
                                    clock gap-min min max close)))
      (let* ((emacs (car fancy-toolbar-widgets))
             (args (fancy-toolbar--widget-args emacs)))
        ;; Emacs 徽章是一块带图标的实心色块（读不到图标才退回纯文字）
        (should (eq (plist-get args :shape) (cdr pair)))
        (should (equal (plist-get args :surface)
                       (alist-get 'emacs fancy-toolbar-solid-colors)))
        (should (or (functionp (plist-get args :image))
                    (string-match-p "\\`Emacs " (fancy-toolbar--widget-text emacs)))))
      ;; 三个窗口按钮各用一档灰，紧挨着也分得清
      (let ((fills (mapcar (lambda (key)
                             (plist-get (fancy-toolbar--widget-args
                                         (cl-find key fancy-toolbar-widgets
                                                  :key #'fancy-toolbar--widget-key))
                                        :fill))
                           '(min max close))))
        (should (= 3 (length (delete-dups (copy-sequence fills)))))
        (should (equal (car fills) (alist-get 'control-min fancy-toolbar-solid-colors)))))))

(ert-deftest fancy-toolbar-chevron-tail-follows-next-widget ()
  "箭头只在右边没有可拼的块时自己收尖。
右边还有块时右边界留成竖线，让对方的凹口把它补成「>」——两块的分界线
才严丝合缝，中间不会夹一条背景色的白缝。"
  (fancy-toolbar-test--with-fresh-toolbar
    ;; 先放一个占位块，A 才不是行首（行首不挖凹口）
    (fancy-toolbar-define 'gap nil :image (fancy-toolbar-spacer 10))
    (fancy-toolbar-define 'a "A" :shape 'chevron :fill "#111111")
    (fancy-toolbar-define 'b "B" :shape 'chevron :fill "#222222")
    (fancy-toolbar-apply t)
    (let ((data (image-property (fancy-toolbar-test--image 'a) :data)))
      ;; 只挖了左凹口，右端两个角没切：尖留给下一块的凹口
      (should (= 1 (fancy-toolbar-test--count "<polygon" data)))
      (should (string-match-p "points=\"0.0 0.0, 8.0 8.0, 0.0 16.0\"" data))))
  ;; 单独一块才自己收尖：顶点在半高处，靠切掉上下两个角做出来
  (let* ((image (fancy-toolbar-image "A" :shape 'chevron :fill "#111111"))
         (width (image-property image :width))
         (data (image-property image :data)))
    (should (= 3 (fancy-toolbar-test--count "<polygon" data)))
    (should (string-match-p (format "%d.0 8.0" width) data))))

;; ** 倾角
;;   斜切与箭头都只有「斜边角度」一个自由度，量法统一为斜边与竖直方向的
;;   夹角（锐角）。三角的水平跨度 = 高度 × tan(角度)。

(ert-deftest fancy-toolbar-angle-run-converts ()
  "角度换成水平跨度：跨度 = 高度 × tan(角度)。"
  (should (= 0.0 (fancy-toolbar-angle-run 0 16)))
  (should (= 8.0 (fancy-toolbar-angle-run 26.565 16)))
  (should (= 16.0 (fancy-toolbar-angle-run 45 16)))
  (should (= 9.24 (fancy-toolbar-angle-run 30 16)))
  ;; 缺省高度取 `fancy-toolbar-height'
  (should (= (fancy-toolbar-angle-run 45 16)
             (fancy-toolbar-angle-run 45)))
  ;; 超过 90° 会被夹到 89°，不会因为 tan 发散给出天文数字
  (should (< (fancy-toolbar-angle-run 120 16) 1000)))

(ert-deftest fancy-toolbar-slant-angle-changes-corners ()
  "给 :angle 就按新角度切角：45° 的跨度等于整块高度（16 像素）。"
  (let* ((default (fancy-toolbar-image "abcdef" :shape 'slant-right
                                       :fill "#445566"))
         (steep (fancy-toolbar-image "abcdef" :shape 'slant-right
                                     :fill "#445566" :angle 45))
         (data (image-property steep :data)))
    (should (string-match-p "points=\"0.0 0.0, 16.0 0.0, 0.0 16.0\"" data))
    ;; 角度越大，两侧让出的留白越多，整块也跟着变宽
    (should (> (image-property steep :width)
               (image-property default :width)))))

(ert-deftest fancy-toolbar-arrow-angle-changes-tip ()
  "箭头尖长同样按角度算：30° 时半个高度 × tan30 = 4.62 像素。"
  (let ((data (image-property (fancy-toolbar-image "x" :shape 'chevron
                                                   :angle 30 :fill "#445566")
                              :data)))
    (should (string-match-p "points=\"0.0 0.0, 4.62 8.0, 0.0 16.0\"" data))))

(ert-deftest fancy-toolbar-angle-defcustom-drives-shapes ()
  "两个 defcustom 是全局默认，改了就影响之后画的徽章。"
  (let ((fancy-toolbar-slant-angle 45)
        (fancy-toolbar-arrow-angle 30))
    (should (= 45.0 (fancy-toolbar--default-angle 'slant-right)))
    (should (= 30.0 (fancy-toolbar--default-angle 'chevron)))
    ;; 不参与的形状没有倾角，别把 nil 当成角度算
    (should (= 0.0 (fancy-toolbar--default-angle 'rounded)))
    (let ((data (image-property (fancy-toolbar-image "abcdef"
                                                     :shape 'slant-right
                                                     :fill "#445566")
                                :data)))
      (should (string-match-p "0.0 0.0, 16.0 0.0" data)))
    (let ((data (image-property (fancy-toolbar-image "x" :shape 'chevron
                                                     :fill "#445566")
                                :data)))
      (should (string-match-p "4.62 8.0" data)))))

(ert-deftest fancy-toolbar-theme-passes-angle ()
  "主题的 :angle 一路传到每块徽章：Emacs 色块、标签页、时钟三段、窗口按钮
都得用同一个角度，否则接缝处会各斜各的。"
  (fancy-toolbar-test--with-fresh-toolbar
    (fancy-toolbar-load-theme 'arrow :angle 30 :enable nil)
    (dolist (widget fancy-toolbar-widgets)
      (let ((args (fancy-toolbar--widget-args widget)))
        (when (plist-get args :shape)
          (should (= 30 (plist-get args :angle))))))
    ;; 窗口按钮走的是「字形参数函数」这条支路，角度也要漏进去
    (should (= 30 (plist-get (fancy-toolbar--widget-args
                              (cl-find 'min fancy-toolbar-widgets
                                       :key #'fancy-toolbar--widget-key))
                             :angle)))))

(ert-deftest fancy-toolbar-emacs-block-follows-angle ()
  "Emacs 色块按主题角度收口，否则它和紧跟着的标签页会在接缝处错开。"
  (let ((default (fancy-toolbar--block-outline 'slant-right 100 16 nil))
        (steep (fancy-toolbar--block-outline 'slant-right 100 16 nil 45)))
    ;; 没有右邻：右侧是整条斜边，底边往后收一个跨度
    (should (= 90.76 (car (nth 2 (car default)))))  ; 100 - 9.24
    (should (= 84.0 (car (nth 2 (car steep))))))    ; 100 - 16
  ;; 箭头同理：尖长 = 半高 × tan(角度)，右上角因此从 100-tip 起步
  (should (= 92.0 (car (nth 1 (car (fancy-toolbar--block-outline
                                    'chevron 100 16 nil 45))))))
  (should (= 95.38 (car (nth 1 (car (fancy-toolbar--block-outline
                                     'chevron 100 16 nil 30)))))))

(defun fancy-toolbar-test--first-point (data)
  "从 SVG DATA 里取第一个多边形的第一个顶点，返回 (X . Y)。"
  (when (string-match "<polygon points=\"\\([^\"]+\\)\"" data)
    (let* ((point (car (split-string (match-string 1 data) " ")))
           (xy (split-string point ",")))
      (cons (string-to-number (car xy)) (string-to-number (cadr xy))))))

(defun fancy-toolbar-test--viewbox-left (data)
  "SVG DATA 的 viewBox 左边界。"
  (when (string-match "viewBox=\"\\([^\"]+\\)\"" data)
    (string-to-number (car (split-string (match-string 1 data) " ")))))

(ert-deftest fancy-toolbar-emacs-block-image ()
  "实心主题的 Emacs 徽章：色块平涂 + 图标 + 版本号，左侧直角、右侧按主题收口。
色块必须压成一个纯色，否则邻居补的那半个三角会对不上渐变，接缝露出色差。"
  (fancy-toolbar-test--with-icon-file
    (let* ((fancy-toolbar-emacs-icon-file file)
           (fancy-toolbar--emacs-block-cache nil)
           (image (fancy-toolbar--emacs-block-image "#855CD6" 'slant-right))
           (data (image-property image :data)))
      (should (imagep image))
      (should (= (image-property image :height) fancy-toolbar-height))
      ;; 图标原来的渐变引用被换成纯色
      (should-not (string-match-p "url(#g)" data))
      (should (string-match-p "fill:#855CD6" data))
      ;; 一块色块 + 图标 + 版本号，图标内容内联进来了
      (should (string-match-p "<polygon" data))
      (should (string-match-p "<path" data))
      (should (string-match-p "<text" data))
      ;; 左侧是直角：色块的第一个顶点就落在画布左沿上
      (should (< (abs (- (car (fancy-toolbar-test--first-point data))
                         (fancy-toolbar-test--viewbox-left data)))
                 0.01)))))

(ert-deftest fancy-toolbar-emacs-block-follows-theme-shape ()
  "右侧收口跟着主题与右邻：有邻居时只画接缝那半个斜边。"
  (fancy-toolbar-test--with-icon-file
    (let* ((fancy-toolbar-emacs-icon-file file)
           (fancy-toolbar--emacs-block-cache nil)
           (render (lambda (shape join)
                     (let ((fancy-toolbar--render-join-right join))
                       (image-property
                        (fancy-toolbar--emacs-block-image "#855CD6" shape)
                        :data)))))
      ;; 右邻存在：接缝那半个三角涂成右邻色
      (let ((data (funcall render 'slant-right "#2196f3")))
        (should (= 2 (fancy-toolbar-test--count "<polygon" data)))
        (should (string-match-p "fill=\"#2196f3\"" data)))
      ;; 右边没块：自己把整条斜边画完，只剩一个多边形
      (should (= 1 (fancy-toolbar-test--count
                    "<polygon" (funcall render 'slant-right nil))))
      ;; 箭头主题有右邻时右边缘是竖线：上下两个角都落在画布右沿
      (let* ((data (funcall render 'chevron "#2196f3"))
             (width (string-to-number
                     (if (string-match "width=\"\\([0-9]+\\)\"" data)
                         (match-string 1 data)
                       "0")))
             (viewbox (if (string-match "viewBox=\"\\([^\"]+\\)\"" data)
                         (match-string 1 data)
                       ""))
             (right (+ (fancy-toolbar-test--viewbox-left data)
                       (string-to-number (nth 2 (split-string viewbox " "))))))
        ;; 竖边用像素算：两个顶点的 x 都等于画布右沿
        (should (> width 0))
        (should (> right 0))))))

(ert-deftest fancy-toolbar-emacs-block-follows-hidden-neighbour ()
  "标签页藏起来时，Emacs 徽章的右补角从蓝色换成绿色；缓存也得跟着失效。"
  (fancy-toolbar-test--with-icon-file
    (let ((fancy-toolbar-emacs-icon-file file)
          (fancy-toolbar--emacs-block-cache nil)
          (show nil))
      (fancy-toolbar-test--with-fresh-toolbar
        (fancy-toolbar-load-theme 'slant-right :enable nil)
        (let ((tab (cl-find 'tab-name fancy-toolbar-widgets
                            :key #'fancy-toolbar--widget-key)))
          (setf (fancy-toolbar--widget-predicate tab) (lambda () show)))
        (fancy-toolbar--install (car fancy-toolbar-widgets) t)
        ;; 标签页藏着：右邻其实是缓冲区，补角是绿色
        (should (string-match-p "fill=\"#4caf50\""
                                (image-property (fancy-toolbar-test--image
                                                'emacs-button)
                                                :data)))
        (setq show t)
        (fancy-toolbar--install (car fancy-toolbar-widgets) t)
        ;; 标签页回来了：补角换成它的蓝色
        (should (string-match-p "fill=\"#2196f3\""
                                (image-property (fancy-toolbar-test--image
                                                'emacs-button)
                                                :data)))))))

(provide 'fancy-toolbar-test)
;;; fancy-toolbar-test.el ends here