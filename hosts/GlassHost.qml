import QtQuick
import qs.Commons
import "../../denon.bar/panels" as Kit

// The panel host from the denon.bar plugin, used when that plugin is
// installed: the card attaches to the rail like the other bar panels and
// closes when another icon is hovered. Same API as StockHost.qml.
Kit.PopupPanel {
  id: host
  property var accents: null
  readonly property Item slot: slotItem
  function commitHover(owner) { return Kit.PanelMotion.commitHover(owner) }

  // An icon low on the rail gets a card standing on the bottom frame (like
  // the clock's) instead of one pushed up a neck's height above it.
  shape: {
    if (!attached || !anchorItem || !anchorWindow) return "card"
    var cy = anchorItem.mapToItem(anchorWindow.contentItem, 0, 0).y + anchorItem.height / 2
    return cy + contentHeight / 2 > screenH - frameInset - neck ? "corner" : "card"
  }

  owner: accents
  open: accents ? accents.opened : false
  focusTarget: accents ? accents.keyboardItem : null
  contentWidth: host.fittedContentWidth(Style.space(340))
  contentHeight: host.fittedContentHeight(accents ? accents.contentImplicitHeight : 0, Style.space(620))

  Item { id: slotItem; anchors.fill: parent }
}
