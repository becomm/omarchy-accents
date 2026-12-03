# Omarchy Accents

Type your language's accents on a QWERTY keyboard, in every app on
[Omarchy](https://omarchy.org). Keep your US layout and type é, ñ, ß, ø or ț:
**hold the accent key (Right Alt, for example), tap a letter, tap it again to
cycle, let go to type it.**

![Demo: holding Right Alt and tapping E cycles é, è, ê, ë, then typing "Café crème brûlée"](docs/demo.gif)

| Hold Right Alt and tap | You get (French) |
|---|---|
| E, E again, again... | é → è → ê → ë |
| A | à → â → æ |
| C | ç |
| Shift + E | É → È → Ê → Ë |
| `,` and `.` | « and » with their non-breaking spaces |

## Features

<img src="preview.png" alt="The Accents bar panel: on/off switch, language picker and the French shortcut cheat sheet" width="50%" align="right">

- **Works everywhere**: Chrome and Electron apps, GTK, Qt, terminals. The
  character is handed to the app by fcitx5, the input method Omarchy already
  runs, so there are no fake keystrokes and no keyboard-layout tricks.
- **Preview while you cycle**: the character shows underlined and is typed
  when you release the accent key. In the few apps that cannot show a preview
  (mostly old X11 ones), fcitx5 shows it in a small popup next to the caret
  instead. Either way nothing is typed until you let go, so cycling never
  deletes text.
- **19 languages**, one plain-text table each. Add or change your own.
- **Bar widget**: on/off switch, language picker and a cheat sheet of every
  shortcut. It uses the colors and font of your current Omarchy theme, and is
  in English or French, following the Omarchy language.
- **Your choice of accent key**: Right Alt, Right Ctrl, Menu or Right Super.
  If the key already has a shortcut, the installer says what it would replace
  and asks first.
- **Optional `denon.bar` (Rounded Floating Bar) support**: the panel takes on its
  look when that plugin is installed. It is not needed.
- **No root needed**: everything installs under your home folder, and
  uninstalling takes it all out again.

## Dependencies

All of these are part of a stock Omarchy install, except possibly the compiler.

| | Needed | Arch package |
|---|---|---|
| Run | Omarchy 4 or later (Hyprland, omarchy-shell with plugins) | — |
| Run | fcitx5, running (Omarchy starts it as `omarchy-fcitx5.service`) | `fcitx5` |
| Run | fcitx5 modules for GTK and Qt apps | `fcitx5-gtk`, `fcitx5-qt` |
| Run and build | jq | `jq` |
| Build | C++20 compiler, make, pkg-config | `gcc`, `make`, `pkgconf` (all in `base-devel`) |
| Build | fcitx5 headers (shipped in the same package on Arch) | `fcitx5` |
| Optional | gum, for nicer installer prompts | `gum` |

The installer checks for these and offers to install what is missing:
`sudo pacman -S --needed gcc make pkgconf jq fcitx5`.

## Install

```sh
omarchy plugin add https://github.com/becomm/omarchy-accents --enable
~/.config/omarchy/plugins/io.github.becomm.accents/install.sh
```

Or from a clone: `git clone https://github.com/becomm/omarchy-accents && cd omarchy-accents && ./install.sh`.

The installer asks before it changes anything:

1. whether to install missing packages with pacman, or skip;
2. which key to hold for accents. There is no default: you pick one. If that
   key is already used (a Hyprland shortcut such as Omarchy's Right Alt
   dictation push-to-talk, a bar plugin hotkey, or another AltGr key), the
   installer lists what it would replace and asks before taking it;
3. which languages to install, and which one to type with. Pick "None for now"
   to leave accents off until you choose a language in the bar panel.

For scripts, `./install.sh --yes --key ralt` asks nothing and uses the defaults
for the rest. The choices are also flags: `--install-packages`,
`--key ralt|rctrl|menu|rwin|keep|none`, `--replace`, `--languages fr,es,de`,
`--language fr`. See `./install.sh --help`.

<details>
<summary>What the installer writes</summary>

- `~/.local/lib/fcitx5/libomarchyaccents.so` and
  `~/.local/share/fcitx5/addon/omarchyaccents.conf`: the engine, built on your machine.
- `~/.local/bin/omarchy-accents` and `omarchy-accents-setup`: the commands.
- `~/.local/share/omarchy-accents/languages/`: the language tables.
- `~/.config/omarchy-accents/config`: your settings.
- `~/.config/omarchy/plugins/io.github.becomm.accents/`: the bar widget. With
  `omarchy plugin add` this is the clone itself and the installer leaves it
  alone. From your own clone, the installer copies the widget there; a folder
  that is already there is never deleted: an older version, or a copy you
  changed, is moved to a hidden backup next to it,
  `.io.github.becomm.accents.bak.<date>`. If you changed the current version,
  the installer asks first (it does not ask with `--yes` or without a
  terminal). A folder that is not this plugin is left alone.
- One marked block at the end of `~/.config/hypr/input.lua` that adds the XKB
  option for the accent key (`lv3:ralt_switch` for Right Alt) to your keyboard
  options. The file is backed up first, once per run and under a new name
  each time (`input.lua.bak.<time>.<random>`). If your keyboard options already have
  an `lv3:` (AltGr) option, it is kept, unless you choose another key and
  confirm (or pass `--replace`); the block then takes its place, and
  uninstalling gives it back.

It then restarts fcitx5 with `omarchy-restart-xcompose`.
</details>

**Right Alt and dictation.** Omarchy binds Right Alt to dictation push-to-talk.
With Right Alt as the accent key that binding no longer fires; Alt + Space
still toggles dictation. Pick another accent key if you want to keep it.

## Usage

Pick a language in the bar panel (keyboard icon). Until you do, your keyboard
works as usual. Then hold the accent key and tap a letter; add Shift for
capitals. Right-click the bar icon to turn accents on or off.

```sh
omarchy-accents status           # language, on/off, every shortcut
omarchy-accents languages        # installed languages
omarchy-accents language es      # switch language ("none" for no language)
omarchy-accents enable | disable | toggle
omarchy-accents setup --key menu # change the accent key
```

## Configuration

- **Settings** are in `~/.config/omarchy-accents/config` (`language`, `enabled`).
  The engine rereads it the next time you press the accent key.
- **Your own tables**: put `<code>.conf` in `~/.config/omarchy-accents/languages/`.
  It appears in the picker, and replaces the built-in table with the same code.

  ```ini
  @name = Français
  e = é è ê ë        # key = first second third ...
  comma = «     # keys are X keysym names;   is a non-breaking space
  ```

  A lowercase letter also gives its capitals with Shift. See
  [`languages/fr.conf`](languages/fr.conf) for the full format.
- **Keyboard layouts**: made for layouts without their own accent layer, such
  as US. On a layout where AltGr + a key already types a symbol (AltGr + E is €
  on German), that key keeps typing its symbol.

## Supported languages

| Code | Language | Letters |
|---|---|---|
| cs | Čeština | á č ď é ě í ň ó ř š ť ú ů ý ž |
| cy | Cymraeg | â ê î ô û ŵ ŷ |
| da | Dansk | å æ é ø |
| de | Deutsch | ä ö ü ß |
| eo | Esperanto | ĉ ĝ ĥ ĵ ŝ ŭ |
| es | Español | á é í ñ ó ú ü |
| fi | Suomi | ä å ö |
| fr | Français | à â æ ç é è ê ë ï î ô œ ù û ü ÿ |
| hu | Magyar | á é í ö ó ő ü ú ű |
| is | Íslenska | á æ ð é í ó ö þ ú ý |
| it | Italiano | à è é ì ò ó ù |
| mi | Māori | ā ē ī ō ū |
| nl | Nederlands | é ë ï ó ö ü |
| no | Norsk | å æ â é è ê ø ó ò ô |
| pl | Polski | ą ć ę ł ń ó ś ż ź |
| pt | Português | ã á à â ç é ê í õ ó ô ú ü |
| ro | Română | ă â î ș ț |
| sv | Svenska | ä å é ö |
| tr | Türkçe | â ç ğ ı î ö ş ü û |

Most tables also have quotation marks, dashes and currency signs.

## Update

```sh
omarchy plugin update io.github.becomm.accents
~/.config/omarchy/plugins/io.github.becomm.accents/install.sh --yes
```

## Uninstall

```sh
~/.config/omarchy/plugins/io.github.becomm.accents/install.sh --uninstall
omarchy plugin remove io.github.becomm.accents
```

This removes the engine, the commands, the language tables and the block in
`~/.config/hypr/input.lua`, and restarts fcitx5. Your settings stay in
`~/.config/omarchy-accents`; add `--purge` to remove them too.

## License

[MIT](LICENSE)
