import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons

// Inline callout used for warnings, errors and the unauthorized/offline hints.
Rectangle {
  id: root

  property var app: null
  property string text: ""
  property string tone: "warning" // warning | urgent | info
  property string iconText: tone === "urgent" ? "󰀪" : tone === "info" ? "󰋼" : "󰀪"

  readonly property color _toneColor: tone === "urgent" ? (app ? app.urgentColor : Commons.Color.urgent)
    : tone === "info" ? Commons.Color.accent : Commons.Color.warning
  readonly property color _foreground: app ? app.foreground : Commons.Color.foreground
  readonly property string _fontFamily: app ? app.fontFamily : Style.font.family

  implicitHeight: content.implicitHeight + Style.space(16)
  radius: Style.cornerRadius
  color: Util.alpha(_toneColor, tone === "urgent" ? 0.09 : tone === "info" ? 0.08 : 0.07)
  border.width: Math.max(1, Style.normalBorderWidth)
  border.color: Util.alpha(_toneColor, tone === "urgent" ? 0.36 : tone === "info" ? 0.28 : 0.30)

  RowLayout {
    id: content
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.verticalCenter: parent.verticalCenter
    anchors.leftMargin: Style.space(10)
    anchors.rightMargin: Style.space(10)
    spacing: Style.space(8)

    Text {
      textFormat: Text.PlainText
      text: root.iconText
      color: root._toneColor
      font.family: root._fontFamily
      font.pixelSize: Style.font.body
      Layout.alignment: Qt.AlignTop
    }

    Text {
      Layout.fillWidth: true
      textFormat: Text.PlainText
      text: root.text
      color: root._foreground
      font.family: root._fontFamily
      font.pixelSize: Style.font.bodySmall
      wrapMode: Text.WordWrap
      lineHeight: 1.15
    }
  }
}
