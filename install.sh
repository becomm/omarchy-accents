#!/bin/bash
# Installs Omarchy Accents for the current user. Nothing is written outside
# your home folder, and root is only asked for if you choose to install missing
# packages with pacman.
#
#   - builds the fcitx5 module into ~/.local/lib/fcitx5
#   - installs the omarchy-accents command and the language tables
#   - installs and enables the bar widget (unless `omarchy plugin add` already did)
#   - sets the accent key you choose and restarts fcitx5
#
# A bar widget folder that is already there is never deleted. An older version,
# or a copy you changed, is kept as a hidden backup next to it before the new
# one goes in: ~/.config/omarchy/plugins/.<plugin id>.bak.<date>. If you
# changed the current version, you are asked first (not with --yes, or without
# a terminal).
#
# Usage: ./install.sh [options]        (from a clone, or from the plugin folder)
#
#   -y, --yes               Ask nothing; use the defaults below (also used when
#                           there is no terminal to ask on). The accent key has
#                           no default: give --key, unless one is already set up
#   --install-packages      Install missing packages with sudo pacman
#   --no-install-packages   Never install packages; stop if one is missing (default)
#   --key KEY               Accent key: ralt (Right Alt), rctrl (Right Ctrl), menu,
#                           rwin (Right Super), keep (leave an AltGr option you
#                           already have), none (do not touch Hyprland)
#   --replace               Let --key take the place of an AltGr (lv3) option
#                           you already have
#   --languages LIST        Language tables to install: all (default) or codes
#                           separated by commas, e.g. fr,es,de
#   --language CODE         Language to switch on now; none leaves the keyboard
#                           as it is until you pick one in the bar panel
#                           (default: keep your current choice)
#   --uninstall [--purge]   Remove everything again; --purge also deletes your
#                           settings in ~/.config/omarchy-accents
#   -h, --help              Show this help

set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"

PREFIX="$HOME/.local"
DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
LIBDIR="$PREFIX/lib/fcitx5"
DATADIR="$DATA_HOME/omarchy-accents"
ADDONDIR="$DATA_HOME/fcitx5/addon"
SETTINGS="$CONFIG_HOME/omarchy-accents"
PLUGINS_DIR="$HOME/.config/omarchy/plugins" # where the Omarchy shell looks

say() { printf '%s\n' "$*"; }
die() { printf 'install.sh: %s\n' "$*" >&2; exit 1; }

assume_yes=0 uninstall=0 purge=0
opt_packages="" opt_key="" opt_languages="" opt_language="" opt_replace=0
while (($# > 0)); do
  case "$1" in
    -y | --yes) assume_yes=1 ;;
    --install-packages) opt_packages=install ;;
    --no-install-packages) opt_packages=skip ;;
    --key) opt_key="${2:-}"; shift ;;
    --key=*) opt_key="${1#*=}" ;;
    --languages) opt_languages="${2:-}"; shift ;;
    --languages=*) opt_languages="${1#*=}" ;;
    --language) opt_language="${2:-}"; shift ;;
    --language=*) opt_language="${1#*=}" ;;
    --replace) opt_replace=1 ;;
    --uninstall) uninstall=1 ;;
    --purge) purge=1 ;;
    -h | --help) sed -n '2,/^$/s/^# \{0,1\}//p' "$0"; exit 0 ;;
    *) die "unknown option: $1 (see --help)" ;;
  esac
  shift || die "missing value for the last option"
done

interactive=0
if ((!assume_yes)) && [[ -t 0 && -t 1 ]]; then interactive=1; fi
have() { command -v "$1" >/dev/null 2>&1; }
manifest_version() { # manifest.json -> its "version", read without jq like the id below
  sed -n 's/^[[:space:]]*"version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$1" 2>/dev/null | head -n1
}

# The plugin id comes from the manifest; read it without jq if jq is missing.
PLUGIN_ID=$(sed -n 's/^[[:space:]]*"id"[[:space:]]*:[[:space:]]*"\([A-Za-z0-9._-]*\)".*/\1/p' manifest.json | head -n1)
[[ -n $PLUGIN_ID ]] || die "could not read the plugin id from manifest.json"
PLUGIN_DIR="$PLUGINS_DIR/$PLUGIN_ID"
in_plugin_dir=0
[[ $(readlink -f "$PWD") == "$(readlink -f "$PLUGIN_DIR" 2>/dev/null || echo none)" ]] && in_plugin_dir=1

restart_fcitx5() {
  if have omarchy-restart-xcompose; then
    omarchy-restart-xcompose >/dev/null 2>&1 || true
  elif pgrep -u "$UID" -x fcitx5 >/dev/null; then
    fcitx5 -r -d >/dev/null 2>&1 || true
  fi
}

# --- Uninstall -----------------------------------------------------------------
if ((uninstall)); then
  setup=bin/omarchy-accents-setup
  [[ -x $setup ]] || setup="$PREFIX/bin/omarchy-accents-setup"
  key_block_left=0
  if [[ -x $setup ]] && ! "$setup" --remove; then key_block_left=1; fi
  rm -f "$LIBDIR/libomarchyaccents.so" "$ADDONDIR/omarchyaccents.conf" \
    "$PREFIX/bin/omarchy-accents" "$PREFIX/bin/omarchy-accents-setup"
  rm -rf "$DATADIR" "${XDG_CACHE_HOME:-$HOME/.cache}/omarchy-accents"
  rmdir "$LIBDIR" "$ADDONDIR" 2>/dev/null || true # only if we left them empty
  restart_fcitx5
  say "✓ Accent engine, command and language tables removed"

  if [[ ! -e $PLUGIN_DIR ]]; then
    :
  elif ((in_plugin_dir)); then
    say "! Remove the bar widget (this folder) with: omarchy plugin remove $PLUGIN_ID"
  elif have omarchy && omarchy plugin remove "$PLUGIN_ID" --yes >/dev/null 2>&1; then
    say "✓ Bar widget removed"
  else
    say "! Remove the bar widget with: omarchy plugin remove $PLUGIN_ID"
  fi

  if ((purge)); then
    rm -rf "$SETTINGS"
    say "✓ Settings removed ($SETTINGS)"
  elif [[ -d $SETTINGS ]]; then
    say "  Your settings stay in $SETTINGS (remove them with --uninstall --purge)."
  fi
  say "  Backups of input.lua made by the setup stay in $CONFIG_HOME/hypr (input.lua.bak.*)."
  backups=("$PLUGINS_DIR/.$PLUGIN_ID.bak."*)
  if [[ -e ${backups[0]} ]]; then
    say "  Backups of the bar widget stay in $PLUGINS_DIR (.$PLUGIN_ID.bak.*)."
  fi
  if ((key_block_left)); then
    say "! The accent key block is still in $CONFIG_HOME/hypr/input.lua (see above)."
    say "  Remove it by hand: it starts and ends with an omarchy-accents marker line."
    exit 1
  fi
  exit 0
fi

# --- Prompts ---------------------------------------------------------------------
# choose_one <default-index> <header> <option>...  -> prints the chosen index
choose_one() {
  local default=$1 header=$2 i reply
  shift 2
  if have gum; then
    reply=$(gum choose --header="$header" --selected="${*:default+1:1}" -- "$@") || exit 130
    for ((i = 1; i <= $#; i++)); do [[ ${!i} == "$reply" ]] && { echo $((i - 1)); return; }; done
    echo "$default"
    return
  fi
  say "$header" >&2
  for ((i = 1; i <= $#; i++)); do printf '  %d) %s\n' "$i" "${!i}" >&2; done
  read -r -p "Choice [$((default + 1))]: " reply || exit 130
  [[ $reply =~ ^[0-9]+$ ]] && ((reply >= 1 && reply <= $#)) && { echo $((reply - 1)); return; }
  echo "$default"
}

# choose_required <header> <option>...  -> prints the chosen index; no default
choose_required() {
  local header=$1 i reply
  shift
  if have gum; then
    reply=$(gum choose --header="$header" -- "$@") || exit 130
    for ((i = 1; i <= $#; i++)); do [[ ${!i} == "$reply" ]] && { echo $((i - 1)); return; }; done
    exit 130
  fi
  say "$header" >&2
  for ((i = 1; i <= $#; i++)); do printf '  %d) %s\n' "$i" "${!i}" >&2; done
  while true; do
    read -r -p "Choice (1-$#): " reply || exit 130
    [[ $reply =~ ^[0-9]+$ ]] && ((reply >= 1 && reply <= $#)) && { echo $((reply - 1)); return; }
    say "Please type a number from 1 to $#." >&2
  done
}

confirm() { # question -> 0 for yes; the default is no
  local reply
  if have gum; then
    local status=0
    gum confirm --default=false "$1" || status=$?
    ((status != 130)) || exit 130 # Ctrl-C stops the installer, as at the other prompts
    return "$status"
  fi
  read -r -p "$1 [y/N] " reply || exit 130
  [[ $reply =~ ^[Yy] ]]
}

# --- Dependencies ----------------------------------------------------------------
[[ $OSTYPE == linux* ]] || die "Omarchy Accents is for Omarchy (Linux)."
if ! have omarchy || ! have omarchy-shell; then
  say "! Omarchy's commands (omarchy, omarchy-shell) were not found. The accent engine"
  say "  works on any fcitx5 + Hyprland desktop; the bar widget needs Omarchy 4 or later."
fi

missing_pkgs=()
need() { # command package
  have "$1" || [[ " ${missing_pkgs[*]} " == *" $2 "* ]] || missing_pkgs+=("$2")
}
need g++ gcc
need make make
need pkg-config pkgconf
need jq jq
need fcitx5 fcitx5
if have pkg-config && have fcitx5 && ! pkg-config --exists Fcitx5Core Fcitx5Utils; then
  die "fcitx5 is installed but its headers (Fcitx5Core.pc) are not. On Arch they are part of the fcitx5 package; reinstall it."
fi

if ((${#missing_pkgs[@]})); then
  install_cmd="sudo pacman -S --needed ${missing_pkgs[*]}"
  say "Missing packages: ${missing_pkgs[*]}"
  if [[ -z $opt_packages ]] && ((interactive)); then
    have pacman || die "pacman not found. Install these yourself, then run install.sh again: ${missing_pkgs[*]}"
    case $(choose_one 0 "Install them now?" "Install with pacman ($install_cmd)" "Skip: I will install them myself") in
      0) opt_packages=install ;;
      *) opt_packages=skip ;;
    esac
  fi
  if [[ $opt_packages == install ]]; then
    have pacman || die "pacman not found. Install these yourself: ${missing_pkgs[*]}"
    sudo pacman -S --needed -- "${missing_pkgs[@]}" || die "package installation failed"
  else
    die "nothing was installed. Install the packages, then run install.sh again:
  $install_cmd"
  fi
fi

if ! systemctl --user is-active --quiet omarchy-fcitx5.service 2>/dev/null && ! pgrep -u "$UID" -x fcitx5 >/dev/null; then
  say "! fcitx5 is not running. Omarchy starts it at login (omarchy-fcitx5.service);"
  say "  accents will work once it runs: systemctl --user enable --now omarchy-fcitx5.service"
fi

# --- Choices ---------------------------------------------------------------------
mapfile -t all_codes < <(for f in languages/*.conf; do basename "$f" .conf; done)
lang_name() { sed -n 's/^@name[[:space:]]*=[[:space:]]*//p' "languages/$1.conf" | head -n1; }
valid_code() { [[ $1 =~ ^[A-Za-z0-9_-]+$ && -f languages/$1.conf ]]; }

# Accent key: a required choice. An AltGr (lv3) option you already have is only
# replaced if you say so.
current_opts=$(hyprctl getoption input:kb_options 2>/dev/null | sed -n 's/^str: //p' | head -n1 || true)
foreign_lv3="" own_key=""
input_lua="$CONFIG_HOME/hypr/input.lua"
own_opt=$(sed -n '/^-- >>> omarchy-accents >>>/,/^-- <<< omarchy-accents <<</s/^  local mine = "\(lv3:[a-z_]*\)"$/\1/p' "$input_lua" 2>/dev/null | head -n1 || true)
IFS=, read -ra opts_list <<<"$current_opts"
for o in "${opts_list[@]}"; do [[ $o == lv3:* && $o != "$own_opt" ]] && foreign_lv3=$o; done
case "$own_opt" in lv3:ralt_switch) own_key=ralt ;; lv3:switch) own_key=rctrl ;; lv3:menu_switch) own_key=menu ;; lv3:rwin_switch) own_key=rwin ;; esac
replace=$opt_replace
key=$opt_key
key_conflicts() { bash bin/omarchy-accents-setup --conflicts "$1" 2>/dev/null || true; }
if [[ -z $key ]] && ((interactive)); then
  keys=(ralt rctrl menu rwin) labels=("Right Alt" "Right Ctrl" "Menu key" "Right Super")
  for i in "${!keys[@]}"; do [[ ${keys[i]} == "$own_key" ]] && labels[i]+=" (current)"; done
  if [[ -n $foreign_lv3 ]]; then keys+=(keep); labels+=("Keep my current AltGr key ($foreign_lv3)"); fi
  keys+=(none) labels+=("None: do not change my keyboard options")
  while true; do
    key=${keys[$(choose_required "Which key do you want to hold to type accents?" "${labels[@]}")]}
    [[ $key == keep || $key == none ]] && break
    clashes=$(key_conflicts "$key")
    [[ -z $clashes ]] && break
    say "" >&2
    say "! This key is already in use. Choosing it replaces:" >&2
    while IFS= read -r line; do say "    - $line" >&2; done <<<"$clashes"
    if confirm "Use it anyway?"; then
      [[ $clashes == *"Your current AltGr key"* ]] && replace=1
      break
    fi
  done
elif [[ -z $key ]]; then
  # No terminal: only reuse a key that is already set up.
  [[ -n $own_opt || -n $foreign_lv3 ]] || die "choose the accent key with --key ralt|rctrl|menu|rwin|none (there is no default)."
fi
case "${key:=}" in "" | ralt | rctrl | menu | rwin | keep | none) ;; *) die "unknown --key: $key" ;; esac

# Language tables to install.
langs=()
if [[ -z $opt_languages ]] && ((interactive)); then
  if [[ $(choose_one 0 "Which languages do you want in the picker?" "All ${#all_codes[@]} languages" "Let me choose") == 1 ]]; then
    if have gum; then
      labels=()
      for c in "${all_codes[@]}"; do labels+=("$c  $(lang_name "$c")"); done
      picked=$(gum choose --no-limit --height=20 --header="Mark the languages you want, then press Enter (none marked: all)" -- "${labels[@]}") || exit 130
      mapfile -t langs < <(awk 'NF { print $1 }' <<<"$picked")
    else
      for c in "${all_codes[@]}"; do printf '  %s  %s\n' "$c" "$(lang_name "$c")"; done
      read -r -p "Codes, separated by spaces (empty: all): " reply || exit 130
      read -ra langs <<<"${reply//,/ }"
    fi
  fi
elif [[ -n $opt_languages && $opt_languages != all ]]; then
  IFS=', ' read -ra langs <<<"$opt_languages"
fi
((${#langs[@]})) || langs=("${all_codes[@]}")
for c in "${langs[@]}"; do valid_code "$c" || die "unknown language: $c (available: ${all_codes[*]})"; done

# Language to switch on. Default: what is already chosen, or none.
current_language=$(sed -n 's/^[[:space:]]*language[[:space:]]*=[[:space:]]*//p' "$SETTINGS/config" 2>/dev/null | tail -n1 || true)
language=$opt_language
if [[ -z $language ]]; then
  if ((interactive)) && [[ -z $current_language ]]; then
    labels=("None for now: I will pick one in the bar panel")
    for c in "${langs[@]}"; do labels+=("$c  $(lang_name "$c")"); done
    i=$(choose_one 0 "Which language do you want to type now?" "${labels[@]}")
    if ((i > 0)); then language=${langs[i - 1]}; fi
  fi
fi
if [[ -n $language && $language != none ]]; then
  [[ " ${langs[*]} " == *" $language "* ]] || die "--language $language is not among the languages to install (${langs[*]})"
fi

if ((interactive)); then
  say ""
  say "About to install:"
  say "  engine      $LIBDIR/libomarchyaccents.so"
  say "  command     $PREFIX/bin/omarchy-accents"
  say "  languages   ${langs[*]}"
  say "  typing now  ${language:-${current_language:-none (pick one in the bar panel)}}"
  say "  accent key  ${key:-keep the current one}"
  say "  bar widget  $PLUGIN_DIR"
  if have gum; then
    gum confirm "Install?" || { say "Nothing was installed."; exit 0; }
  else
    read -r -p "Install? [Y/n] " reply || exit 130
    [[ ${reply:-y} =~ ^[Yy] ]] || { say "Nothing was installed."; exit 0; }
  fi
fi

# --- Install ---------------------------------------------------------------------
say "Building the accent engine..."
build_dir="${XDG_CACHE_HOME:-$HOME/.cache}/omarchy-accents/build" # not in the plugin folder: the shell watches it
make_args=(PREFIX="$PREFIX" LIBDIR="$LIBDIR" DATADIR="$DATADIR" ADDONDIR="$ADDONDIR" BUILD="$build_dir" LANGS="${langs[*]}")
rm -rf "$build_dir"
make "${make_args[@]}" >/dev/null
rm -rf "$DATADIR/languages" # ours; your own tables live in $SETTINGS/languages
make install "${make_args[@]}" >/dev/null
rm -rf "$build_dir"
install -Dm755 bin/omarchy-accents "$PREFIX/bin/omarchy-accents"
install -Dm755 bin/omarchy-accents-setup "$PREFIX/bin/omarchy-accents-setup"
say "✓ Engine installed in $PREFIX"

if have omarchy; then
  if ((in_plugin_dir)); then
    :
  elif [[ -e $PLUGIN_DIR/.git ]]; then
    say "  Bar widget: $PLUGIN_DIR is a git checkout; update it with: omarchy plugin update $PLUGIN_ID"
  else
    # A copy that is already there is never deleted: copy-plugin.sh moves it to
    # a backup next to it. An older version is simply upgraded that way; a copy
    # of this same version with different files has your own changes, so ask
    # before replacing it.
    copy_widget=1
    if [[ $(bash copy-plugin.sh --status "$PLUGIN_DIR") == changed ]] &&
      [[ $(manifest_version "$PLUGIN_DIR/manifest.json") == "$(manifest_version manifest.json)" ]] &&
      ((interactive)); then
      say "! The bar widget in $PLUGIN_DIR has changes of your own."
      say "  Replacing it keeps your copy as a hidden backup next to it."
      confirm "Replace it?" || copy_widget=0
    fi
    if ((!copy_widget)); then
      say "  Bar widget left as it is"
    elif bash copy-plugin.sh "$PLUGIN_DIR" | sed 's/^/  /'; then
      omarchy-shell shell rescanPlugins >/dev/null 2>&1 || true
      sleep 1
    else
      say "! Bar widget not installed (see above); the accent engine works without it."
    fi
  fi
  if omarchy plugin list 2>/dev/null | grep -q "^$PLUGIN_ID .*enabled"; then
    say "✓ Bar widget enabled"
  elif omarchy plugin enable "$PLUGIN_ID" >/dev/null 2>&1; then
    say "✓ Bar widget enabled"
  else
    say "! Enable the bar widget with: omarchy plugin enable $PLUGIN_ID"
  fi
fi

case ":$PATH:" in *":$PREFIX/bin:"*) ;; *) say "! Add $PREFIX/bin to your PATH: the bar widget and you call omarchy-accents from there." ;; esac

if [[ $language == none ]]; then
  "$PREFIX/bin/omarchy-accents" language none
elif [[ -n $language ]]; then
  "$PREFIX/bin/omarchy-accents" language "$language"
elif [[ -n $current_language && " ${langs[*]} " != *" $current_language "* && ! -f $SETTINGS/languages/$current_language.conf ]]; then
  say "! Your language ($current_language) is not among the installed ones; pick one in the bar panel."
fi

setup_args=()
[[ -n $key ]] && setup_args+=(--key "$key")
((replace)) && setup_args+=(--replace)
"$PREFIX/bin/omarchy-accents-setup" "${setup_args[@]}"

say ""
say "Hold the accent key and tap a letter (in French: e → é è ê ë). Shortcuts: omarchy-accents status"
