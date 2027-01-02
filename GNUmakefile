# GNUmakefile - podoc: the program and its tests.
#
# `make` builds podoc under both size models, build/O2/podoc and
# build/OC/podoc. `make test` builds each unit test, test/<Name>Test.Mod,
# under both, runs it and compares its output with test/<Name>Test.expected
# and its standard error with test/<Name>Test.errors (empty if there is no
# such file); then it runs the case tests, test/cases/, with each podoc
# (tools/runcases), and the markdown writer's round trip on the cases
# test/roundtrip.txt names (tools/roundtrip). None of it needs pandoc.
# PDF through poroff is tested with stand-ins for its commands, and
# with the real ones in $(POROFF), ~/.local/poroff/bin if it is there,
# over the cases' ms (tools/runporoff). mm is tested with the same and
# with groff (tools/runmm).
#
# Do not run the tests with `make -j`: a model's unit tests are all built
# in one directory, build/<model>/test, so two at once write the same
# modules' .ll and .o files, and clang fails ("redefinition of global").
# The two models have directories of their own, so `make test-o2` and
# `make test-oc` may run at the same time, once build/poc-version is made.
# `make -j` of podoc itself is safe.
#
# `make install` installs the podoc built under $(MODEL), -OC by default
# (32-bit INTEGER, 64-bit LONGINT), with tools/subs2yaml, in $(BINDIR),
# and the user documentation, the templates' licence and the example
# template statement.mom in $(DOCDIR),
# under $(PREFIX), ~/.local by default, or $(DESTDIR)$(PREFIX) for a
# package; `make uninstall` removes them. `make clean` removes build/.
#
# A release (AGENTS.md, "Making a release"): `make set-version NEW=x.y.z`
# writes the version into src/PdOptions.Mod and dates NEWS.md's
# "(unreleased)" section; `make dist` writes
# $(BUILD)/dist/podoc-<version>.tar.gz, HEAD's tracked files with
# COMMIT, and SHA256SUMS, its sum; `make distcheck` makes it, then
# builds, tests, installs and uninstalls it unpacked; `make dist-sign`
# signs SHA256SUMS with gpg (GPG_KEY names a key other than the
# default) as SHA256SUMS.asc.
#
# The libraries podoc uses (ArgParser, Ropes, pounicode) are found in
# $(POCLIBDIR), ~/.local/lib/poc by default, where their own makefiles
# install them. It does not follow PREFIX.

POC ?= poc
PREFIX ?= $(HOME)/.local
POCLIBDIR ?= $(HOME)/.local/lib/poc
BINDIR ?= $(PREFIX)/bin
DOCDIR ?= $(PREFIX)/share/doc/podoc
MODEL ?= OC
BUILD := build
# Since poc 0.16.0 a NEW that finds no memory always stops podoc with
# "heap exhausted" (trap 11), so -trap-heap-exhausted is gone.
POCFLAGS ?=

# An installed library on POC_LIBRARY_PATH would be taken in place of the
# one in $(POCLIBDIR).
unexport POC_LIBRARY_PATH

MODELS := O2 OC
SRCS := $(wildcard src/*.Mod)
TESTS := $(patsubst test/%.Mod,%,$(wildcard test/*Test.Mod))
CASES := $(wildcard test/cases/*)
IMAGES := $(shell find test/images test/images-expected -type f)
MERMAID := $(shell find test/mermaid test/mermaid-expected -type f)
PIC := $(shell find test/pic test/pic-expected -type f)
EQ := $(shell find test/eq test/eq-expected -type f)
XREF := $(wildcard test/xref/*)
FONTS := $(shell find test/fonts test/fonts-expected -type f)
LOUT := $(shell find test/lout test/lout-expected -type f) $(wildcard test/cases/*.lout)
PORO := $(shell find test/poroff test/poroff-expected -type f) $(wildcard test/cases/*.ms)
# poroff's commands, for the cases' ms through poroff (tools/runporoff):
# where poroff's make install puts them by default, if they are there
POROFF ?= $(wildcard $(HOME)/.local/poroff/bin)

.PHONY: all test test-o2 test-oc compare install uninstall clean FORCE \
  set-version dist distcheck dist-sign
.SECONDEXPANSION:

all: $(MODELS:%=$(BUILD)/%/podoc)

# what poc -version says, rewritten only when it changes, so that what is
# built depends on the compiler
POC_STAMP := $(BUILD)/poc-version

$(POC_STAMP): FORCE
	@mkdir -p $(BUILD)
	@$(POC) -version > $@.new
	@if cmp -s $@.new $@; then rm -f $@.new; else mv $@.new $@; fi

$(BUILD)/%/podoc: $(SRCS) $(POC_STAMP)
	mkdir -p $(BUILD)/$*
	$(POC) -$* $(POCFLAGS) -library-path $(POCLIBDIR) -import-path src \
	  -output-dir $(BUILD)/$* -o $@ src/podoc.Mod

test: test-o2 test-oc

# pandoc and podoc side by side (tools/compare), where pandoc is installed
COMPARE_FORMATS ?= json html ms context markdown plain
compare: $(BUILD)/OC/podoc
	tools/compare $(BUILD)/OC/podoc $(BUILD)/compare $(COMPARE_FORMATS)

test-o2: $(TESTS:%=$(BUILD)/O2/test/%.passed) $(BUILD)/O2/cases.passed \
  $(BUILD)/O2/roundtrip.passed $(BUILD)/O2/images.passed \
  $(BUILD)/O2/mermaid.passed $(BUILD)/O2/pic.passed $(BUILD)/O2/eq.passed \
  $(BUILD)/O2/fonts.passed $(BUILD)/O2/xref.passed \
  $(BUILD)/O2/lout.passed $(BUILD)/O2/poroff.passed \
  $(BUILD)/O2/mm.passed
test-oc: $(TESTS:%=$(BUILD)/OC/test/%.passed) $(BUILD)/OC/cases.passed \
  $(BUILD)/OC/roundtrip.passed $(BUILD)/OC/images.passed \
  $(BUILD)/OC/mermaid.passed $(BUILD)/OC/pic.passed $(BUILD)/OC/eq.passed \
  $(BUILD)/OC/fonts.passed $(BUILD)/OC/xref.passed \
  $(BUILD)/OC/lout.passed $(BUILD)/OC/poroff.passed \
  $(BUILD)/OC/mm.passed

# $* is <model>/test/<Test>. A test is built from the sources, in its own
# directory.
$(BUILD)/%.passed: $(SRCS) test/$$(notdir $$*).Mod test/$$(notdir $$*).expected \
  $$(wildcard test/$$(notdir $$*).errors) $(wildcard test/templates/* test/templates/data/templates/*) \
  $(POC_STAMP)
	mkdir -p $(BUILD)/$(dir $*)
	$(POC) -$(firstword $(subst /, ,$*)) $(POCFLAGS) -library-path $(POCLIBDIR) \
	  -import-path src -import-path test -output-dir $(BUILD)/$(dir $*) \
	  -o $(BUILD)/$* test/$(notdir $*).Mod
	cd $(BUILD)/$(dir $*) && ./$(notdir $*) > $(notdir $*).out 2> $(notdir $*).err
	diff -u test/$(notdir $*).expected $(BUILD)/$*.out
	diff -u $(or $(wildcard test/$(notdir $*).errors),/dev/null) $(BUILD)/$*.err
	touch $@

$(BUILD)/%/cases.passed: $(BUILD)/%/podoc $(CASES) tools/runcases
	tools/runcases $(BUILD)/$*/podoc $(BUILD)/$*/cases
	touch $@

# images: --extract-media and ms's PDFs (tools/runimages)
$(BUILD)/%/images.passed: $(BUILD)/%/podoc $(IMAGES) tools/runimages
	tools/runimages $(BUILD)/$*/podoc $(BUILD)/$*/images
	touch $@

# mermaid diagrams drawn with a stand-in pomermaid, and by the real one
# for poroff where both are there (tools/runmermaid)
$(BUILD)/%/mermaid.passed: $(BUILD)/%/podoc $(MERMAID) tools/runmermaid
	tools/runmermaid $(BUILD)/$*/podoc $(BUILD)/$*/mermaid $(POROFF)
	touch $@

# pic diagrams, given with -F mppic (tools/runpic)
$(BUILD)/%/pic.passed: $(BUILD)/%/podoc $(PIC) tools/runpic
	tools/runpic $(BUILD)/$*/podoc $(BUILD)/$*/pic
	touch $@

# eq blocks drawn by polout, given with -F polout-eq (tools/runeq)
$(BUILD)/%/eq.passed: $(BUILD)/%/podoc $(EQ) tools/runeq
	tools/runeq $(BUILD)/$*/podoc $(BUILD)/$*/eq
	touch $@

# cross-references, given with -F podoc-xref, in PDFs made with the real
# ConTeXt where it is installed (tools/runxref)
$(BUILD)/%/xref.passed: $(BUILD)/%/podoc $(XREF) tools/runxref
	tools/runxref $(BUILD)/$*/podoc $(BUILD)/$*/xref
	touch $@

# Lout's fonts, mainfont and monofont, with stand-in fonts (tools/runfonts)
$(BUILD)/%/fonts.passed: $(BUILD)/%/podoc $(FONTS) tools/runfonts
	tools/runfonts $(BUILD)/$*/podoc $(BUILD)/$*/fonts
	touch $@

# PDF through polout, with a stand-in polout, and with the real one
# where it is installed (tools/runlout)
$(BUILD)/%/lout.passed: $(BUILD)/%/podoc $(LOUT) tools/runlout
	tools/runlout $(BUILD)/$*/podoc $(BUILD)/$*/lout
	touch $@

# PDF through poroff, with stand-ins for its commands, and with the real
# ones in POROFF where they are there (tools/runporoff)
$(BUILD)/%/poroff.passed: $(BUILD)/%/podoc $(PORO) tools/runporoff
	tools/runporoff $(BUILD)/$*/podoc $(BUILD)/$*/poroff $(POROFF)
	touch $@

# mm set by the real troffs, those in POROFF and groff, where they are
# there (tools/runmm)
$(BUILD)/%/mm.passed: $(BUILD)/%/podoc $(wildcard test/mm/*) tools/runmm
	tools/runmm $(BUILD)/$*/podoc $(BUILD)/$*/mm $(POROFF)
	touch $@

# the markdown writer's round trip (tools/roundtrip)
$(BUILD)/%/roundtrip.passed: $(BUILD)/%/podoc $(CASES) test/roundtrip.txt tools/roundtrip
	tools/roundtrip $(BUILD)/$*/podoc $(BUILD)/$*/roundtrip
	touch $@

install: $(BUILD)/$(MODEL)/podoc
	install -d $(DESTDIR)$(BINDIR) $(DESTDIR)$(DOCDIR)
	install -m 755 $(BUILD)/$(MODEL)/podoc $(DESTDIR)$(BINDIR)/podoc
	install -m 755 tools/subs2yaml $(DESTDIR)$(BINDIR)/subs2yaml
	install -m 644 README.md LICENSE docs/user/podoc.md \
	  docs/user/differences.md $(DESTDIR)$(DOCDIR)
	install -m 644 data/templates/README $(DESTDIR)$(DOCDIR)/templates-LICENSE
	install -d $(DESTDIR)$(DOCDIR)/examples
	install -m 644 data/examples/statement.mom $(DESTDIR)$(DOCDIR)/examples

uninstall:
	rm -f $(DESTDIR)$(BINDIR)/podoc $(DESTDIR)$(BINDIR)/subs2yaml
	rm -f $(DESTDIR)$(DOCDIR)/README.md $(DESTDIR)$(DOCDIR)/LICENSE \
	  $(DESTDIR)$(DOCDIR)/podoc.md $(DESTDIR)$(DOCDIR)/differences.md \
	  $(DESTDIR)$(DOCDIR)/templates-LICENSE
	rm -f $(DESTDIR)$(DOCDIR)/examples/statement.mom
	-rmdir $(DESTDIR)$(DOCDIR)/examples
	-rmdir $(DESTDIR)$(DOCDIR)

clean:
	rm -rf $(BUILD)

# A release (AGENTS.md, "Making a release"), on the model of polout's.
# The version is podoc's, in PdOptions.Version. A release's tarball is
# made from HEAD, never the working tree, so that it is what the tag
# names; SHA256SUMS holds its sum, and make dist-sign signs that.
VERSION := $(shell sed -n 's/^ *Version *= *"\([^"]*\)";.*/\1/p' src/PdOptions.Mod)
DIST_NAME := podoc-$(VERSION)
DIST_DIR := $(BUILD)/dist
DIST_TARBALL := $(DIST_DIR)/$(DIST_NAME).tar.gz
DISTCHECK_DIR := $(BUILD)/distcheck
# GNU coreutils' format, which FreeBSD's sha256sum and NetBSD's cksum -a
# sha256 also check; a release is made on a machine that has sha256sum
SHA256 ?= sha256sum

# make set-version NEW=x.y.z: the version podoc --version says, and
# NEWS.md's section headed "(unreleased)", with today's date, or DATE's
DATE ?= $(shell date +%Y-%m-%d)
set-version:
	@case '$(NEW)' in [0-9]*.[0-9]*.[0-9]*) ;; *) echo "set-version: give NEW=x.y.z"; exit 1 ;; esac
	sed -i.bak 's/^\( *Version *= *\)"[^"]*";/\1"$(NEW)";/' src/PdOptions.Mod
	sed -i.bak 's/^## .*(unreleased)$$/## $(NEW) ($(DATE))/' NEWS.md
	rm -f src/PdOptions.Mod.bak NEWS.md.bak
	@grep -n 'Version = "$(NEW)";' src/PdOptions.Mod

dist:
	@git diff --quiet HEAD -- || { echo "dist: the tracked files differ from HEAD; commit first"; exit 1; }
	@[ -n '$(VERSION)' ] || { echo "dist: no Version in src/PdOptions.Mod"; exit 1; }
	@git show HEAD:NEWS.md 2>/dev/null | grep -Eq '^## $(subst .,\.,$(VERSION)) \([0-9]{4}-[0-9]{2}-[0-9]{2}\)' || \
	  { echo "dist: HEAD's NEWS.md has no section \"## $(VERSION) (yyyy-mm-dd)\""; exit 1; }
	@if t=$$(git rev-parse -q --verify 'refs/tags/v$(VERSION)^{commit}'); then \
	  [ "$$t" = "$$(git rev-parse HEAD)" ] || { echo "dist: v$(VERSION) is tagged on another commit"; exit 1; }; \
	fi
	rm -rf $(DIST_DIR)
	mkdir -p $(DIST_DIR)
	@# straight from git, with git's modes and the commit's time, so that
	@# the same commit gives the same tarball (git 2.40's virtual files)
	git -c tar.umask=022 archive --prefix=$(DIST_NAME)/ \
	  --add-virtual-file=$(DIST_NAME)/COMMIT:"$$(git rev-parse HEAD)" HEAD \
	  | gzip -9n > $(DIST_TARBALL)
	cd $(DIST_DIR) && $(SHA256) $(DIST_NAME).tar.gz > SHA256SUMS
	@cat $(DIST_DIR)/SHA256SUMS

# Unpacked in $(DISTCHECK_DIR), the tarball must build and pass make
# test, install into a staging directory where podoc --version says the
# version, and uninstall from it leaving no file.
distcheck: dist
	rm -rf $(DISTCHECK_DIR)
	mkdir -p $(DISTCHECK_DIR)/stage
	gzip -dc $(DIST_TARBALL) | tar -xf - -C $(DISTCHECK_DIR)
	cd $(DISTCHECK_DIR)/$(DIST_NAME) && $(MAKE) --no-print-directory test
	cd $(DISTCHECK_DIR)/$(DIST_NAME) && $(MAKE) --no-print-directory install \
	  PREFIX=/usr/local DESTDIR=$(CURDIR)/$(DISTCHECK_DIR)/stage >/dev/null
	$(DISTCHECK_DIR)/stage/usr/local/bin/podoc --version | grep -x 'podoc $(VERSION)'
	cd $(DISTCHECK_DIR)/$(DIST_NAME) && $(MAKE) --no-print-directory uninstall \
	  PREFIX=/usr/local DESTDIR=$(CURDIR)/$(DISTCHECK_DIR)/stage >/dev/null
	@# uninstall removes the files it installed, and DOCDIR, not BINDIR
	@[ -z "$$(find $(DISTCHECK_DIR)/stage ! -type d)" ] || \
	  { echo "distcheck: uninstall left:"; find $(DISTCHECK_DIR)/stage ! -type d; exit 1; }
	rm -rf $(DISTCHECK_DIR)
	@echo "distcheck: $(DIST_NAME).tar.gz builds, passes its tests, installs and uninstalls"

dist-sign:
	@[ -f $(DIST_DIR)/SHA256SUMS ] || { echo "dist-sign: no $(DIST_DIR)/SHA256SUMS; make dist first"; exit 1; }
	cd $(DIST_DIR) && $(SHA256) -c SHA256SUMS
	rm -f $(DIST_DIR)/SHA256SUMS.asc
	gpg --armor --detach-sign $(if $(GPG_KEY),--local-user $(GPG_KEY)) \
	  --output $(DIST_DIR)/SHA256SUMS.asc $(DIST_DIR)/SHA256SUMS
	gpg --verify $(DIST_DIR)/SHA256SUMS.asc $(DIST_DIR)/SHA256SUMS
