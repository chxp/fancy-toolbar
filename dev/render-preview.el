;;; render-preview.el --- 生成形状预览图，仅用于开发检查  -*- lexical-binding: t; -*-

;; 用法：emacs --batch -l dev/render-preview.el
;; 产物：dev/out/*.svg，再由 dev/build-preview.sh 转成 images/ 下的 PNG

(add-to-list 'load-path
             (expand-file-name ".." (file-name-directory
                                     (or load-file-name buffer-file-name))))
(setq fancy-toolbar-auto-setup nil)
(require 'fancy-toolbar)

(defvar render-preview-dir
  (expand-file-name "out" (file-name-directory
                           (or load-file-name buffer-file-name))))

(defun render-preview--dump (name text &rest args)
  "把 TEXT 用 ARGS 渲染成 SVG，写入 out/NAME.svg。"
  (render-preview--dump-image name (apply #'fancy-toolbar-image text args)))

(defun render-preview--dump-image (name image)
  "把 IMAGE 的 SVG 数据写入 out/NAME.svg。"
  (with-temp-file (expand-file-name (concat name ".svg") render-preview-dir)
    (insert (image-property image :data))))

(defun render-preview--theme-row (theme gap)
  "把 THEME 的一整行按徽章拆成若干 SVG，写成 theme-THEME-KEY.svg。
不走工具栏，直接读 `fancy-toolbar-widgets'：`fancy-toolbar--widget-image'
会把左邻/右邻颜色一起算进去，所以拼出来的图就是工具栏上的真实样子。
GAP 是推挤间距（预览图别用默认的 238，太宽了）。"
  (let ((fancy-toolbar-widgets nil)
        (fancy-toolbar-theme theme)
        (fancy-toolbar-default-gap gap)
        ;; 预览环境没有 easysession：给会话名徽章一个假名字，
        ;; 否则它按 predicate 藏起来，主题行里就看不到这块。
        (fancy-toolbar-session-source (lambda () "work")))
    (fancy-toolbar-load-theme theme :enable nil)
    ;; 先把所有 predicate 清掉再渲染：邻居是「谁」要在渲染**之前**定下来。
    ;; 边渲染边清的话，排在前面的徽章会看不到后面那位（batch 里只有一个
    ;; 标签页，标签页徽章本来该藏起来），补出来的切角颜色就错了。
    (dolist (widget fancy-toolbar-widgets)
      (setf (fancy-toolbar--widget-predicate widget) nil))
    (dolist (widget fancy-toolbar-widgets)
      (let ((key (fancy-toolbar--widget-key widget)))
        ;; 两段文字换成固定值，免得预览图里出现机器名、时间之类的东西。
        (pcase key
          ('tab-name (setf (fancy-toolbar--widget-text widget) "工作"))
          ('buffer-name (setf (fancy-toolbar--widget-text widget)
                              "fancy-toolbar.el")))
        (let* ((label (fancy-toolbar--resolve-text
                       (fancy-toolbar--widget-text widget)))
               ;; 占位块的真实图片只有 1 像素高，拼图时换成同宽的底色条
               (image (if (memq key '(gap-push gap-min))
                          (fancy-toolbar-image ""
                                               :shape 'rect
                                               :width (if (eq key 'gap-push)
                                                          gap 20)
                                               :fill fancy-toolbar-background)
                        (fancy-toolbar--widget-image widget label))))
          (render-preview--dump-image (format "theme-%s-%s" theme key)
                                      image))))))

(defun render-preview-all ()
  "生成全部预览 SVG。"
  (make-directory render-preview-dir t)
  ;; 六种内置形状
  (render-preview--dump "01-rounded" "Fancy 工具栏" :shape 'rounded :fill "#4caf50")
  (render-preview--dump "02-outline" "Fancy 工具栏" :shape 'outline :stroke "#2196f3")
  (render-preview--dump "03-capsule" "Fancy 工具栏" :shape 'capsule :stroke "#ff9800")
  (render-preview--dump "04-arrow" "Fancy 工具栏" :shape 'arrow :fill "#2196f3")
  (render-preview--dump "05-rect" "Fancy 工具栏" :shape 'rect :fill "#795548")
  (render-preview--dump "06-tab" "Fancy 工具栏" :shape 'tab :fill "#9c27b0")
  ;; 三块「拼接」形状：单独画时两侧都斜、三角留白，正是占位块旁边的样子
  (render-preview--dump "07-slant-right" "Fancy 工具栏"
                        :shape 'slant-right :fill "#4caf50")
  (render-preview--dump "08-slant-left" "Fancy 工具栏"
                        :shape 'slant-left :fill "#4caf50")
  (render-preview--dump "09-chevron" "Fancy 箭头"
                        :shape 'chevron :fill "#2196f3")
  ;; 逼真一点的工具栏排布
  (render-preview--dump "row-1" "fancy-toolbar.el" :shape 'rounded :fill "#4caf50"
                        :min-width 140)
  (render-preview--dump "row-2" "工作" :shape 'arrow :fill "#2196f3" :min-width 90)
  (render-preview--dump "row-3" "2026-12-02 Wed 19:20" :shape 'capsule :stroke "#2196f3" :max-chars 40)
  (render-preview--dump "row-4" "—" :shape 'capsule :stroke "#888888"
                        :fill fancy-toolbar-background
                        :text-color fancy-toolbar-outline-text-color
                        :stroke-width 2 :padding 6)
  (render-preview--dump "row-5" "×" :shape 'capsule :stroke "#888888"
                        :fill fancy-toolbar-background
                        :text-color fancy-toolbar-outline-text-color
                        :stroke-width 2 :padding 6)
  ;; 链式时钟：日期—星期—时间
  (render-preview--dump-image
   "row-chain"
   (fancy-toolbar-chain-image
    (cl-loop for text in '("2026-12-02" "Wed" "19:20")
             for color in fancy-toolbar-clock-colors
             collect (list :text text :stroke color))
    :shape 'capsule :font-size fancy-toolbar-clock-font-size))
  ;; 时钟描边粗细与字号对比：同一段文字，四种组合
  (cl-loop for (name . args) in
           '(("clock-w4f16" :stroke-width 4 :font-size 16)
             ("clock-w4f15" :stroke-width 4 :font-size 15)
             ("clock-w3f15" :stroke-width 3 :font-size 15)
             ("clock-w2f15" :stroke-width 2 :font-size 15))
           do (render-preview--dump-image
               name
               (apply #'fancy-toolbar-chain-image
                      (cl-loop for text in '("2026-12-02" "Wed" "19:20")
                               for color in fancy-toolbar-clock-colors
                               collect (list :text text :stroke color))
                      :shape 'capsule args)))
  ;; 默认布局里被推挤的两段空白
  (render-preview--dump-image "row-gap-min" (fancy-toolbar-spacer 20))
  (render-preview--dump-image "row-gap-push" (fancy-toolbar-spacer 40))
  ;; 默认布局里的会话名、缓冲区名与标签页（会话名与缓冲区名同宽）
  (render-preview--dump "row-session" "work" :shape 'arrow
                        :fill "#2196f3" :width fancy-toolbar-default-session-width)
  (render-preview--dump "row-buffer" "fancy-toolbar.el" :shape 'rounded
                        :fill "#4caf50" :width fancy-toolbar-default-buffer-width)
  (render-preview--dump "row-tab" "工作" :shape 'arrow
                        :fill "#2196f3" :width fancy-toolbar-default-tab-width)
  ;; 窗口按钮的字形兜底（不设图标目录时的默认外观）
  (dolist (spec '((min . "—") (max . "+") (close . "×")))
    (render-preview--dump-image
     (format "row-%s" (car spec))
     (fancy-toolbar-image (cdr spec)
                          :shape 'capsule :stroke "#888888"
                          :fill fancy-toolbar-background
                          :text-color fancy-toolbar-outline-text-color
                          :stroke-width 2 :padding 6)))
  ;; Emacs 按钮的三种样式；读不到安装目录里的图标时前两种为 nil，跳过
  (dolist (style '(icon icon-version))
    (let ((image (fancy-toolbar-emacs-icon-image style)))
      (when image
        (render-preview--dump-image (format "emacs-%s" (if (eq style 'icon) "1-icon" "2-icon-version"))
                                    image))))
  (render-preview--dump "emacs-3-drawn"
                        (format "Emacs %s" (fancy-toolbar-emacs-version))
                        :shape 'capsule :stroke "#855CD6"
                        :fill fancy-toolbar-background
                        :text-color fancy-toolbar-outline-text-color
                        :stroke-width 2)
  ;; 倾角对照：斜切与箭头各三档，三块拼在一起，顺便看接缝对不对得上
  (dolist (spec '(("angle-slant-15" slant-right 15)
                  ("angle-slant-30" slant-right 30)
                  ("angle-slant-45" slant-right 45)
                  ("angle-arrow-30" chevron 30)
                  ("angle-arrow-45" chevron 45)
                  ("angle-arrow-60" chevron 60)))
    (render-preview--dump-image
     (nth 0 spec)
     (apply #'fancy-toolbar-chain-image
            (list (cl-loop for text in '("2026-12-13" "Thu" "20:05")
                           for color in '("#4caf50" "#ff9800" "#2196f3")
                           collect (list :text text :fill color))
                  :shape (nth 1 spec) :angle (nth 2 spec) :gap 0))))
  ;; 四套主题各一条完整工具栏（Emacs → 标签页 → 缓冲区 → 时钟 → 按钮）
  (dolist (theme '(mixed slant-right slant-left arrow))
    (render-preview--theme-row theme 60)))

(render-preview-all)
