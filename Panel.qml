import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Omarchy Accents bar widget: a keyboard glyph in the bar (dimmed while the
// accent shortcuts are off) that opens a panel with an on/off switch, the
// language picker and the shortcut cheat sheet. Typing itself is done by the
// Omarchy Accents fcitx5 module; this widget only reads and writes its
// settings through the `omarchy-accents` command.
Panel {
  id: root
  moduleName: "io.github.becomm.accents"
  ipcTarget: "io.github.becomm.accents"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  readonly property color fg: Commons.Color.popups.text
  readonly property color dim: Qt.rgba(fg.r, fg.g, fg.b, 0.6)
  readonly property color hair: Qt.rgba(fg.r, fg.g, fg.b, 0.14)
  readonly property color accent: Commons.Color.accent

  property bool installed: true
  property bool enabled_: true
  property string language: ""
  property string languageName: ""
  // The accent key chosen at setup, in the shell's language where translated.
  property string accentKeyId: "ralt"
  property string accentKeyName: "Right Alt"
  readonly property string accentKey: strings.t("key." + accentKeyId, accentKeyName)
  property var languages: []
  property var keys: []
  readonly property bool hasLanguage: installed && language !== "" && keys.length > 0

  // Key names in the language files, shown the way they appear on a US keyboard.
  readonly property var keyLabels: ({
    "apostrophe": "'", "quotedbl": "Shift '", "dollar": "Shift 4", "comma": ",",
    "period": ".", "minus": "-", "equal": "=", "slash": "/", "semicolon": ";",
    "question": "Shift /", "exclam": "Shift 1", "grave": "`", "asciitilde": "Shift `",
    "bracketleft": "[", "bracketright": "]", "less": "Shift ,", "greater": "Shift ."
  })
  function keyLabel(k) {
    if (keyLabels[k] !== undefined) return keyLabels[k]
    return k.length === 1 ? k.toUpperCase() : k
  }
  // Keys with the same cycle share a row (O and 0, ' and 4, ...).
  readonly property var rows: {
    var out = [], seen = {}
    for (var i = 0; i < keys.length; i++) {
      var k = keys[i], sig = JSON.stringify(k.cycle)
      if (seen[sig] !== undefined) out[seen[sig]].keys.push(k.key)
      else { seen[sig] = out.length; out.push({ keys: [k.key], cycle: k.cycle }) }
    }
    return out
  }

  function cycleText(c) {
    return c.map(function(s) { return s.replace(/ /g, "⍽") }).join("  ")
  }

  function refresh() { statusProc.running = true }
  function run(args) {
    runProc.command = ["omarchy-accents"].concat(args)
    runProc.running = true
  }

  Process {
    id: statusProc
    command: ["omarchy-accents", "status", "--json"]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          var s = JSON.parse(text)
          root.installed = true
          root.enabled_ = s.enabled === true
          root.language = String(s.language || "")
          root.languageName = String(s.name || s.language || "")
          root.accentKeyId = /^[a-z]{1,12}$/.test(String(s.accentKeyId)) ? String(s.accentKeyId) : "ralt"
          root.accentKeyName = String(s.accentKey || "Right Alt").slice(0, 40)
          root.languages = Array.isArray(s.languages) ? s.languages.slice(0, 50) : []
          root.keys = Array.isArray(s.keys) ? s.keys.slice(0, 80) : []
        } catch (e) {
          root.installed = false
        }
      }
    }
    onExited: function(code) { if (code !== 0) root.installed = false }
  }

  Process {
    id: runProc
    onExited: root.refresh()
  }

  // The settings file can also change from the command line.
  FileView {
    path: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/omarchy-accents/config"
    watchChanges: true
    printErrors: false
    onFileChanged: root.refresh()
  }

  Component.onCompleted: refresh()
  onOpenedChanged: if (opened) refresh()

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "󰌌"
    opacity: root.enabled_ && root.hasLanguage ? 1 : 0.45
    tooltipText: !root.installed ? strings.t("tooltip.missing", "Accents: engine not installed")
      : root.language === "" ? strings.t("tooltip.none", "Accents: choose a language")
      : root.enabled_ ? strings.t("tooltip.on", "Accents: %1 · hold %2").arg(root.languageName).arg(root.accentKey)
      : strings.t("tooltip.off", "Accents: off")
    onPressed: function(b) {
      if (b === Qt.RightButton) root.run(["toggle"])
      else if (!(root.popup && root.popup.commitHover(root))) root.toggle()
    }
  }

  // The popup host is Omarchy's stock card, or the rail-attached host from
  // the denon.bar plugin when that is installed, so the panel looks and
  // behaves like the other bar panels (hover another icon to switch). The
  // content is reparented into whichever loads (hosts/*.qml). If that host
  // does not load (a different denon.bar), the stock card is used.
  readonly property string pluginDir: decodeURIComponent(Qt.resolvedUrl(".").toString().replace(/^(file|qs):\/\//, "")).replace(/\/$/, "")
  property bool hostChosen: false
  property bool useGlassHost: false
  readonly property var popup: hostLoader.item
  readonly property Item keyboardItem: keyCatcher
  readonly property real contentImplicitHeight: column.implicitHeight
  FileView {
    path: root.pluginDir + "/../denon.bar/panels/PopupPanel.qml"
    printErrors: false
    onLoaded: { root.useGlassHost = true; root.hostChosen = true }
    onLoadFailed: root.hostChosen = true
  }
  function loadHost() {
    hostLoader.setSource(useGlassHost ? "hosts/GlassHost.qml" : "hosts/StockHost.qml",
                         { accents: root, anchorItem: button, bar: root.bar })
  }
  onHostChosenChanged: loadHost()
  Loader {
    id: hostLoader
    onStatusChanged: if (status === Loader.Error && root.useGlassHost) { root.useGlassHost = false; root.loadHost() }
  }
  Item { id: parking; visible: false; width: Style.space(340); height: Style.space(620) }

  component Plain: Text {
    textFormat: Text.PlainText
    color: root.fg
    font.family: Style.font.family
  }

  PanelKeyCatcher {
    id: keyCatcher
    parent: root.popup ? root.popup.slot : parking
    anchors.fill: parent
    onCloseRequested: root.close()
    onTabRequested: function(direction) { root.switchPanel(direction) }
    blocked: languagePicker.popupOpen
    onTextKey: function(t) { if (t === " ") root.run(["toggle"]) }

    Flickable {
      anchors.fill: parent
      contentWidth: width
      contentHeight: column.implicitHeight
      clip: true
      boundsBehavior: Flickable.StopAtBounds
      interactive: contentHeight > height

      Column {
        id: column
        width: parent.width
        spacing: Style.space(14)

        PanelHero {
          width: parent.width
          title: strings.t("title", "Accents")
          meta: !root.installed ? strings.t("meta.missing", "Engine not installed: run install.sh from the plugin folder")
            : root.language === "" ? strings.t("meta.none", "No language chosen")
            : root.enabled_ ? strings.t("meta.on", "Hold %1, tap a key").arg(root.accentKey)
            : strings.t("meta.off", "Off")
          foreground: root.fg
          iconComponent: Component {
            Plain { text: "󰌌"; font.pixelSize: Style.font.display; opacity: root.enabled_ ? 1 : 0.5 }
          }
          trailingControl: Component {
            ToggleSwitch {
              checked: root.enabled_
              interactive: root.installed
              onToggled: root.run([root.enabled_ ? "disable" : "enable"])
            }
          }
        }

        // Language picker. Nothing is chosen on a fresh install, so the
        // keyboard behaves as usual until the user picks a language; the
        // choice is saved in ~/.config/omarchy-accents/config.
        SearchableDropdown {
          id: languagePicker
          width: parent.width
          showLabel: false
          visible: root.installed
          value: root.language
          triggerLabel: root.language === "" ? strings.t("language.choose", "Choose a language") : root.languageName
          placeholderText: strings.t("language.search", "Search languages")
          options: root.languages.map(function(l) { return { value: l.code, label: l.name } })
            .sort(function(a, b) { return a.label.localeCompare(b.label) })
          onChanged: function(v) { if (v && v !== root.language) root.run(["language", v]) }
        }

        Plain {
          visible: root.installed && root.language === ""
          width: parent.width
          wrapMode: Text.WordWrap
          text: strings.t("language.none", "Choose a language to type its accents with %1. Until then, your keyboard works as usual.").arg(root.accentKey)
          color: root.dim
          font.pixelSize: Style.space(12)
        }

        Rectangle { visible: root.hasLanguage; width: parent.width; height: 1; color: root.hair }

        Plain {
          visible: root.hasLanguage
          text: strings.t("sheet.title", "%1 shortcuts").arg(root.languageName)
          color: root.dim
          font.pixelSize: Style.space(12)
        }

        // Cheat sheet: accent key + key → its cycle.
        Column {
          visible: root.hasLanguage
          width: parent.width
          spacing: Style.space(6)
          Repeater {
            model: root.rows
            Item {
              id: row
              required property var modelData
              width: parent.width
              height: Style.space(24)
              Row {
                id: caps
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.space(4)
                Repeater {
                  model: row.modelData.keys
                  Rectangle {
                    required property var modelData
                    width: Math.max(Style.space(28), capText.implicitWidth + Style.space(12))
                    height: Style.space(22)
                    radius: Style.cornerRadius > 0 ? Style.space(5) : 0
                    color: "transparent"
                    border.color: root.hair
                    Plain {
                      id: capText
                      anchors.centerIn: parent
                      text: root.keyLabel(modelData)
                      font.pixelSize: Style.space(12)
                      font.weight: Font.Medium
                    }
                  }
                }
              }
              Plain {
                x: Style.space(118)
                width: parent.width - x
                anchors.verticalCenter: parent.verticalCenter
                elide: Text.ElideRight
                text: root.cycleText(modelData.cycle)
                font.pixelSize: Style.space(15)
              }
            }
          }
        }

        Plain {
          visible: root.hasLanguage
          width: parent.width
          wrapMode: Text.WordWrap
          text: strings.t("sheet.hint", "Add Shift for capitals. Release %1 to type the character. ⍽ is a non-breaking space.").arg(root.accentKey)
          color: root.dim
          font.pixelSize: Style.space(11)
        }
      }
    }
  }
}
