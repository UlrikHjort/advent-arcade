# Save Christmas! - build and install
#   make              build bin/xmas_arcade
#   make install      install for the current user (~/.local), with a menu entry
#   make uninstall    remove it again
#   make run          build and run with all doors open (for testing)

PREFIX  ?= $(HOME)/.local
BINDIR   = $(PREFIX)/bin
APPDIR   = $(PREFIX)/share/applications
ICONDIR  = $(PREFIX)/share/icons/hicolor/256x256/apps

.PHONY: all install uninstall run clean

all:
	gprbuild -P xmas_arcade.gpr -j0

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

clean:
	gprclean -P xmas_arcade.gpr -q
