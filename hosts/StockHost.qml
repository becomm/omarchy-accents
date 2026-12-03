import QtQuick
import qs.Ui
import qs.Commons

// Omarchy's stock popup card. The widget reparents its content into `slot`.
KeyboardPanel {
  id: host
  property var accents: null
  readonly property Item slot: slotItem
  function commitHover(owner) { return false }

  owner: accents
  open: accents ? accents.opened : false
  focusTarget: accents ? accents.keyboardItem : null
  contentWidth: host.fittedContentWidth(Style.space(340))
  contentHeight: host.fittedContentHeight(accents ? accents.contentImplicitHeight : 0, Style.space(620))

  Item { id: slotItem; anchors.fill: parent }
}
