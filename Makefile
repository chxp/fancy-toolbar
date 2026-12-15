# fancy-toolbar 开发用快捷键；安装后不需要它。
#   make compile   字节编译 fancy-toolbar.el（零警告才算过）
#   make test      跑 ERT 单元测试
#   make preview   重新生成 images/ 下的预览图（需要 Inkscape 与 ImageMagick）
#   make clean     清掉编译产物

EMACS ?= emacs
BATCH  = $(EMACS) -Q --batch

.PHONY: all compile test preview live clean

all: compile test

compile:
	$(BATCH) -L . -f batch-byte-compile fancy-toolbar.el
	@rm -f fancy-toolbar.elc

test:
	$(BATCH) -L . -l test/fancy-toolbar-test.el -f ert-run-tests-batch-and-exit

preview:
	EMACS=$(EMACS) sh dev/build-preview.sh

live:
	sh dev/build-live.sh

clean:
	rm -f *.elc test/*.elc
