# Save Christmas! - build and install
#   make              build bin/xmas_arcade
#   make install      install for the current user (~/.local), with a menu entry
#   make uninstall    remove it again
#   make run          build and run with all doors open (for testing)
#   make dist         release tarball in dist/ (bundles the Ada runtime)
#   make reset        delete YOUR saved progress, high score and settings

PREFIX  ?= $(HOME)/.local
BINDIR   = $(PREFIX)/bin
APPDIR   = $(PREFIX)/share/applications
ICONDIR  = $(PREFIX)/share/icons/hicolor/256x256/apps

VERSION ?= $(shell git describe --tags --always --dirty 2>/dev/null || echo dev)
DIST     = xmas-arcade-$(VERSION)-linux-x86_64
# Ada libraries most systems lack (GTK 3 and PulseAudio are expected)
BUNDLE   = libgtkada libgnat- libgnarl-

.PHONY: all install uninstall run dist reset clean

all:
	gprbuild -p -P xmas_arcade.gpr -j0

install: all
	install -d $(BINDIR) $(APPDIR) $(ICONDIR)
	install -m 755 bin/xmas_arcade $(BINDIR)/xmas_arcade
	bin/xmas_arcade --write-icon $(ICONDIR)/xmas-arcade.png
	sed 's|@BINDIR@|$(BINDIR)|' xmas-arcade.desktop.in > $(APPDIR)/xmas-arcade.desktop
	-update-desktop-database $(APPDIR) 2>/dev/null
	-gtk-update-icon-cache -f -t $(PREFIX)/share/icons/hicolor 2>/dev/null
	@echo "Installed. Look for 'Save Christmas!' in your applications menu."

uninstall:
	rm -f $(BINDIR)/xmas_arcade $(APPDIR)/xmas-arcade.desktop $(ICONDIR)/xmas-arcade.png
	-update-desktop-database $(APPDIR) 2>/dev/null

run: all
	bin/xmas_arcade --all

# Release tarball: the game, its launcher, the bundled Ada libraries,
# an installer for the applications menu, the icon and the docs.
dist: all
	install -d dist/$(DIST)/lib
	install -m 755 bin/xmas_arcade dist/$(DIST)/xmas_arcade.bin
	for l in $(BUNDLE); do \
	  install -m 644 $$(ldd bin/xmas_arcade | awk -v l=$$l 'index($$1,l)==1 {print $$3}') \
	    dist/$(DIST)/lib/; \
	done
	install -m 755 dist-files/xmas-arcade dist-files/install.sh dist/$(DIST)/
	install -m 644 dist-files/THIRD-PARTY.txt README.md LICENSE dist/$(DIST)/
	bin/xmas_arcade --write-icon dist/$(DIST)/xmas-arcade.png
	tar -C dist -czf dist/$(DIST).tar.gz $(DIST)
	@echo "Created dist/$(DIST).tar.gz"

# Wipe this computer's saved progress, high score and settings, e.g. to
# see the game exactly as a new player will.
reset:
	rm -f $(HOME)/.xmas_arcade_calendar $(HOME)/.xmas_arcade_hiscore \
	      $(HOME)/.xmas_arcade_settings
	@echo "Progress, high score and settings removed."

clean:
	gprclean -P xmas_arcade.gpr -q
