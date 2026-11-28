# GNUmakefile - mppic: the program and its tests.
#
# `make` builds mppic under both size models, build/O2/mppic and
# build/OC/mppic. `make test` builds each unit test, test/<Name>Test.Mod,
# under both, runs it and compares its output with test/<Name>Test.expected
# and its standard error with test/<Name>Test.errors (empty if there is no
# such file); then it runs the case tests, test/cases/, with each mppic
# (tools/runcases). None of it needs groff or ConTeXt. `make clean`
# removes build/.
#
# `make corpus-syntax` runs the syntax-only pass (tools/syntaxpass) over
# the GPL corpus, read in place from groff's trees: pic.ms and the
# pictures in groff's pic test scripts. It checks that mppic reports no
# error that groff 1.25's pic does not. It is skipped, with a message,
# where groff or the corpus is missing.
#
# `make oracle` (tools/oracle) compares the geometry dump made from groff
# 1.25's drawing (tools/groffdump) with mppic's (--dump), within a
# tolerance (tools/dumpcmp), for each case with a .dump and for each
# picture of the corpus, which must match unless it is listed in
# tools/corpus-pending (decision 30). It is skipped where groff is missing.
#
# `make mpost` runs MetaPost on each case's plain MetaPost, test/cases/
# *.mp (tools/mpostcheck), and checks that it runs without error. It is
# skipped where there is no mpost.
#
# `make context` typesets each case's MetaFun, test/cases/*.mf, with
# ConTeXt (tools/contextcheck), and checks that it typesets without
# error. `make images` (tools/imagecheck) draws each image test,
# test/images/<name>.pic, with ConTeXt and with mpost, and compares the
# images with the PNGs committed beside it, within a tolerance. Both are
# skipped where ConTeXt (and for images mpost, pdftoppm and magick) is
# missing. CONTEXT names ConTeXt's context.
#
# The libraries mppic uses (Ropes, ArgParser) are found in $(POCLIBDIR),
# ~/.local/lib/poc by default, where their own makefiles install them;
# tools/checklibs checks that they are there, for both models, and were
# built by this poc.
#
# `make install` installs the mppic built under $(MODEL), -OC by default,
# in $(BINDIR), its manual page in $(MANDIR)/man1, and its documentation
# (the user's guide, the dialect notes and the licence) in $(DOCDIR),
# under $(PREFIX), ~/.local by default, or $(DESTDIR)$(PREFIX) for a
# package; `make uninstall` removes them.

POC ?= poc
POCLIBDIR ?= $(HOME)/.local/lib/poc
BUILD := build
# -trap-heap-exhausted: a NEW that finds no memory stops mppic with
# "heap exhausted" (trap 11), not a NIL pointer met later. It applies to
# the NEWs poc compiles here, not to those in installed libraries.
POCFLAGS ?= -trap-heap-exhausted

PREFIX ?= $(HOME)/.local
BINDIR ?= $(PREFIX)/bin
MANDIR ?= $(PREFIX)/share/man
DOCDIR ?= $(PREFIX)/share/doc/mppic
MODEL ?= OC
DOCS := LICENSE docs/user/mppic.md docs/dialect-notes.md

# groff 1.25.0, the oracle, and the GPL corpus, read in place
GROFF_PREFIX ?= /usr/local/sw/versions/groff/1.25.0
GROFF_SRC ?= /usr/local/sw/src/doctools/roff/groff/groff-1.25.0
GPIC := $(GROFF_PREFIX)/bin/pic
CORPUS := $(wildcard $(GROFF_PREFIX)/share/doc/groff-1.25.0/pic.ms \
  $(GROFF_SRC)/src/preproc/pic/tests/*.sh)
LIBS := ropes argparser

# An installed library on POC_LIBRARY_PATH would be taken in place of the
# one in $(POCLIBDIR).
unexport POC_LIBRARY_PATH

MODELS := O2 OC
SRCS := $(wildcard src/*.Mod)
TESTS := $(patsubst test/%.Mod,%,$(wildcard test/*Test.Mod))
CASES := $(wildcard test/cases/*)

.PHONY: all test test-o2 test-oc corpus-syntax oracle mpost context images \
  install uninstall clean FORCE
.SECONDEXPANSION:

all: $(MODELS:%=$(BUILD)/%/mppic)

# what poc -version says, rewritten only when it changes, so that what is
# built depends on the compiler
POC_STAMP := $(BUILD)/poc-version

$(POC_STAMP): FORCE
	@mkdir -p $(BUILD)
	@$(POC) -version > $@.new
	@if cmp -s $@.new $@; then rm -f $@.new; else mv $@.new $@; fi

# the libraries, checked again whenever poc changes
LIBS_STAMP := $(BUILD)/libs-checked

$(LIBS_STAMP): $(POC_STAMP) tools/checklibs
	tools/checklibs $(POC) $(POCLIBDIR) $(LIBS)
	touch $@

$(BUILD)/%/mppic: $(SRCS) $(LIBS_STAMP)
	mkdir -p $(BUILD)/$*
	$(POC) -$* $(POCFLAGS) -library-path $(POCLIBDIR) -import-path src \
	  -output-dir $(BUILD)/$* -o $@ src/mppic.Mod

test: test-o2 test-oc

test-o2: $(TESTS:%=$(BUILD)/O2/test/%.passed) $(BUILD)/O2/cases.passed
test-oc: $(TESTS:%=$(BUILD)/OC/test/%.passed) $(BUILD)/OC/cases.passed

# $* is <model>/test/<Test>. A test is built from the sources, in its own
# directory.
$(BUILD)/%.passed: $(SRCS) test/$$(notdir $$*).Mod test/$$(notdir $$*).expected \
  $$(wildcard test/$$(notdir $$*).errors) $(LIBS_STAMP)
	mkdir -p $(BUILD)/$(dir $*)
	$(POC) -$(firstword $(subst /, ,$*)) $(POCFLAGS) -library-path $(POCLIBDIR) \
	  -import-path src -import-path test -output-dir $(BUILD)/$(dir $*) \
	  -o $(BUILD)/$* test/$(notdir $*).Mod
	cd $(BUILD)/$(dir $*) && ./$(notdir $*) > $(notdir $*).out 2> $(notdir $*).err
	diff -u test/$(notdir $*).expected $(BUILD)/$*.out
	diff -u $(or $(wildcard test/$(notdir $*).errors),/dev/null) $(BUILD)/$*.err
	touch $@

$(BUILD)/%/cases.passed: $(BUILD)/%/mppic $(CASES) tools/runcases
	tools/runcases $(BUILD)/$*/mppic $(BUILD)/$*/cases
	touch $@

corpus-syntax: $(BUILD)/O2/mppic
ifeq ($(and $(wildcard $(GPIC)),$(CORPUS)),)
	@echo "corpus-syntax: skipped: no groff 1.25.0 pic or no corpus"
else
	tools/syntaxpass $(BUILD)/O2/mppic $(GPIC) $(BUILD)/corpus-syntax $(CORPUS)
endif

GROFF := $(GROFF_PREFIX)/bin/groff

oracle: $(BUILD)/O2/mppic
ifeq ($(and $(wildcard $(GPIC)),$(wildcard $(GROFF))),)
	@echo "oracle: skipped: no groff 1.25.0"
else
	tools/oracle $(BUILD)/O2/mppic $(GPIC) $(GROFF) $(BUILD)/oracle test/cases tools/corpus-pending $(CORPUS)
endif

MPOST ?= mpost
MPFILES := $(wildcard test/cases/*.mp)

mpost:
ifeq ($(shell command -v $(MPOST)),)
	@echo "mpost: skipped: no $(MPOST)"
else
	tools/mpostcheck $(MPOST) $(BUILD)/mpost $(MPFILES)
endif

CONTEXT ?= context
MFFILES := $(wildcard test/cases/*.mf)

context: $(BUILD)/O2/mppic
ifeq ($(shell command -v $(CONTEXT)),)
	@echo "context: skipped: no $(CONTEXT)"
else
	tools/contextcheck $(CONTEXT) $(BUILD)/context $(MFFILES)
endif

images: $(BUILD)/O2/mppic
ifeq ($(and $(shell command -v $(CONTEXT)),$(shell command -v $(MPOST)),$(shell command -v pdftoppm),$(shell command -v magick)),)
	@echo "images: skipped: no $(CONTEXT), $(MPOST), pdftoppm or magick"
else
	tools/imagecheck $(BUILD)/O2/mppic $(CONTEXT) $(MPOST) $(BUILD)/images test/images
endif

install: $(BUILD)/$(MODEL)/mppic
	install -d $(DESTDIR)$(BINDIR) $(DESTDIR)$(MANDIR)/man1 $(DESTDIR)$(DOCDIR)
	install -m 755 $(BUILD)/$(MODEL)/mppic $(DESTDIR)$(BINDIR)/mppic
	install -m 644 docs/user/mppic.1 $(DESTDIR)$(MANDIR)/man1/mppic.1
	install -m 644 $(DOCS) $(DESTDIR)$(DOCDIR)

uninstall:
	rm -f $(DESTDIR)$(BINDIR)/mppic $(DESTDIR)$(MANDIR)/man1/mppic.1 \
	  $(addprefix $(DESTDIR)$(DOCDIR)/,$(notdir $(DOCS)))
	-rmdir $(DESTDIR)$(DOCDIR)

clean:
	rm -rf $(BUILD)
