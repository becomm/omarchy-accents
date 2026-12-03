# Omarchy Accents — fcitx5 module
# Needs: a C++20 compiler, make, pkgconf, the fcitx5 headers (Arch: fcitx5), jq.
PREFIX   ?= /usr
LIBDIR   ?= $(PREFIX)/lib/fcitx5
DATADIR  ?= $(PREFIX)/share/omarchy-accents
ADDONDIR ?= $(PREFIX)/share/fcitx5/addon
BUILD    ?= build
# Language tables to install: "all", or codes such as "fr es de".
LANGS    ?= all
LANG_FILES := $(if $(filter all,$(LANGS)),$(wildcard languages/*.conf),$(patsubst %,languages/%.conf,$(LANGS)))

CXXFLAGS ?= -O2 -Wall -Wextra
CXXFLAGS += -std=c++20 -fPIC -fvisibility=hidden -DOMARCHY_ACCENTS_DATADIR='"$(DATADIR)"' $(shell pkg-config --cflags Fcitx5Core Fcitx5Utils)
LDLIBS  += $(shell pkg-config --libs Fcitx5Core Fcitx5Utils)

$(BUILD)/libomarchyaccents.so: engine/accents.cpp
	@mkdir -p "$(BUILD)"
	$(CXX) $(CXXFLAGS) -shared -o "$@" $< $(LDFLAGS) $(LDLIBS)

all: $(BUILD)/libomarchyaccents.so

install: all
	install -Dm755 "$(BUILD)/libomarchyaccents.so" "$(DESTDIR)$(LIBDIR)/libomarchyaccents.so"
	install -d "$(DESTDIR)$(ADDONDIR)"
	sed 's|@LIBRARY@|$(LIBDIR)/libomarchyaccents|' engine/omarchyaccents.conf.in > "$(DESTDIR)$(ADDONDIR)/omarchyaccents.conf"
	install -d "$(DESTDIR)$(DATADIR)/languages"
	install -m644 $(LANG_FILES) "$(DESTDIR)$(DATADIR)/languages/"

uninstall:
	rm -f "$(DESTDIR)$(LIBDIR)/libomarchyaccents.so" "$(DESTDIR)$(ADDONDIR)/omarchyaccents.conf"
	rm -rf "$(DESTDIR)$(DATADIR)"

clean:
	rm -rf "$(BUILD)"

.PHONY: all install uninstall clean
.DEFAULT_GOAL := all

# Omarchy shell plugin (per user). The shell does not follow symlinks for
# change detection, so the plugin is copied. A plugin folder that is a git
# checkout (from `omarchy plugin add`) is left alone: update that one with
# `omarchy plugin update`. Nothing that is already there is deleted: an older or
# changed copy of this plugin is moved to a hidden backup next to it, and a
# folder that is not this plugin is refused (see copy-plugin.sh).
PLUGIN_ID := $(shell jq -r .id manifest.json)
PLUGIN_DIR ?= $(HOME)/.config/omarchy/plugins/$(PLUGIN_ID)

install-plugin:
	@test -n "$(PLUGIN_ID)" || { echo "jq is needed to read manifest.json" >&2; exit 1; }
	@bash copy-plugin.sh "$(PLUGIN_DIR)"

.PHONY: install-plugin
