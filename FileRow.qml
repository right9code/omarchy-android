import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

// One row of the file list: select checkbox, kind icon, name, size and the
// open/download action. The panel's keyboard cursor highlights the row.
Rectangle {
  id: row
  property var app
  required property var entry
  required property int rowIndex
  readonly property bool selected: !!app.selected[entry.name]
  readonly property bool current: app.fileIndex === rowIndex && app.effectiveTab === "files"
  readonly property bool hovered: rowMouse.containsMouse

  width: parent ? parent.width : 0
  height: Style.space(34)
  radius: Style.cornerRadius
  color: current ? Style.selectionFillFor(app.foreground, Commons.Color.accent)
    : hovered ? Style.hoverFillFor(app.foreground, Commons.Color.accent) : "transparent"
  border.width: current ? Math.max(1, Style.normalBorderWidth) : 0
  border.color: Util.alpha(app.foreground, 0.14)
  Behavior on color { ColorAnimation { duration: Style.duration(80) } }

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  MouseArea {
    id: rowMouse
    anchors.fill: parent
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton
    onClicked: row.app.openEntry(row.entry)
  }

  RowLayout {
    anchors.fill: parent
    anchors.leftMargin: Style.space(6)
    anchors.rightMargin: Style.space(2)
    spacing: Style.space(8)

    Text {
      textFormat: Text.PlainText
      text: row.selected ? "󰄲" : "󰄱"
      color: row.selected ? Commons.Color.accent : app.muted
      font.family: app.fontFamily
      font.pixelSize: Style.font.subtitle
      Layout.preferredWidth: Style.space(16)
      horizontalAlignment: Text.AlignHCenter
      MouseArea {
        anchors.fill: parent
        anchors.margins: -Style.space(6)
        onClicked: function(mouse) {
          mouse.accepted = true
          row.app.toggleSelect(row.entry)
        }
      }
    }

    Text {
      textFormat: Text.PlainText
      text: row.entry.kind === "dir" ? "󰉋" : row.entry.kind === "link" ? "󰌷" : row.entry.name.toLowerCase().slice(-4) === ".apk" ? "󰏖" : "󰧮"
      color: row.entry.kind === "dir" ? app.foreground : app.dim
      font.family: app.fontFamily
      font.pixelSize: Style.font.title
      Layout.preferredWidth: Style.space(16)
      horizontalAlignment: Text.AlignHCenter
    }

    Text {
      Layout.fillWidth: true
      textFormat: Text.PlainText
      text: Model.clean(row.entry.name, 90)
      color: app.foreground
      font.family: app.fontFamily
      font.pixelSize: Style.font.body
      elide: Text.ElideRight
    }

    Text {
      textFormat: Text.PlainText
      visible: row.entry.kind !== "dir"
      text: Model.humanSize(row.entry.size)
      color: app.muted
      font.family: app.fontFamily
      font.pixelSize: Style.font.bodySmall
    }

    PanelActionButton {
      iconText: row.entry.kind === "dir" ? "󰅂" : "󰇚"
      foreground: app.dim
      fontSize: Style.font.subtitle
      size: Style.space(24)
      tooltipText: row.entry.kind === "dir" ? strings.t("files.open") : strings.t("files.download")
      onClicked: {
        if (row.entry.kind === "dir") row.app.openEntry(row.entry)
        else row.app.download(row.entry)
      }
    }
  }
}
