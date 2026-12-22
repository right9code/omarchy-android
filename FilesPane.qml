import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

// Files tab: search, sort/hidden/folder actions, breadcrumbs, free space,
// the file rows and the transfer footer.
Column {
  id: pane
  property var app
  width: parent ? parent.width : 0
  spacing: Style.space(8)

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  function focusSearch() {
    searchField.forceActiveFocus()
    searchField.selectAll()
  }

  function revealFile(i) {
    var item = fileRepeater.itemAt(i)
    if (item) pane.app.ensureVisible(item)
  }

  // ---- search ----
  Item {
    width: parent.width
    implicitHeight: searchField.implicitHeight

    TextField {
      id: searchField
      anchors.fill: parent
      leftPadding: Style.space(28)
      rightPadding: Style.space(26)
      text: pane.app.search
      placeholderText: strings.t("files.search")
      foreground: pane.app.foreground
      font.family: pane.app.fontFamily
      font.pixelSize: Style.font.body
      verticalPadding: Style.space(6)
      onTextEdited: pane.app.search = text
      Keys.onEscapePressed: function(event) {
        if (searchField.text !== "") pane.app.search = ""
        else pane.app.close()
        event.accepted = true
      }
    }

    Text {
      textFormat: Text.PlainText
      text: "󰍉"
      anchors.left: parent.left
      anchors.leftMargin: Style.space(9)
      anchors.verticalCenter: parent.verticalCenter
      color: pane.app.muted
      font.family: pane.app.fontFamily
      font.pixelSize: Style.font.title
    }

    Rectangle {
      visible: pane.app.search === ""
      anchors.right: parent.right
      anchors.rightMargin: Style.space(8)
      anchors.verticalCenter: parent.verticalCenter
      width: hintText.implicitWidth + Style.space(8)
      height: Style.space(16)
      radius: Style.space(3)
      color: "transparent"
      border.width: Math.max(1, Style.normalBorderWidth)
      border.color: Util.alpha(pane.app.foreground, 0.18)

      Text {
        id: hintText
        textFormat: Text.PlainText
        text: "/"
        anchors.centerIn: parent
        color: pane.app.muted
        font.family: pane.app.fontFamily
        font.pixelSize: Style.font.caption
      }
    }
  }

  // ---- toolbar ----
  RowLayout {
    width: parent.width
    spacing: Style.space(4)

    AppButton {
      Layout.fillWidth: true
      small: true
      iconText: "󰒺"
      text: strings.t("sort." + pane.app.sortMode)
      foregroundOverride: pane.app.foreground
      onClicked: pane.app.cycleSort()
    }
    AppButton {
      Layout.fillWidth: true
      small: true
      iconText: pane.app.showHidden ? "󰈉" : "󰈈"
      text: strings.t("files.hidden")
      tone: pane.app.showHidden ? "selected" : "normal"
      foregroundOverride: pane.app.foreground
      onClicked: pane.app.showHidden = !pane.app.showHidden
    }
    AppButton {
      small: true
      text: "󰇚"
      tooltipText: strings.t("files.pull_folder")
      foregroundOverride: pane.app.foreground
      horizontalPadding: Style.space(7)
      onClicked: pane.app.pullFolder()
    }
    AppButton {
      small: true
      text: "󰉋"
      tooltipText: strings.t("files.new_folder")
      foregroundOverride: pane.app.foreground
      horizontalPadding: Style.space(7)
      onClicked: pane.app.beginNewFolder()
    }
    AppButton {
      small: true
      text: "󰝰"
      tooltipText: strings.t("files.downloads")
      foregroundOverride: pane.app.foreground
      horizontalPadding: Style.space(7)
      onClicked: pane.app.openDownloads()
    }
  }

  // ---- breadcrumbs + free space ----
  RowLayout {
    width: parent.width
    spacing: Style.space(6)

    Flow {
      Layout.fillWidth: true
      spacing: Style.space(1)

      Repeater {
        model: pane.app.crumbList
        delegate: Row {
          spacing: Style.space(1)
          Text {
            visible: index > 0
            textFormat: Text.PlainText
            text: "›"
            color: pane.app.muted
            font.family: pane.app.fontFamily
            font.pixelSize: Style.font.bodySmall
            anchors.verticalCenter: parent.verticalCenter
          }
          AppButton {
            small: true
            tone: modelData.path === pane.app.path ? "selected" : "ghost"
            text: Model.clean(modelData.name, 28)
            foregroundOverride: pane.app.foreground
            horizontalPadding: Style.space(5)
            verticalPadding: Style.space(2)
            onClicked: pane.app.navigate(modelData.path)
          }
        }
      }
    }

    Text {
      textFormat: Text.PlainText
      visible: pane.app.freeSpace !== ""
      text: strings.t("files.space").arg(pane.app.freeSpace)
      color: pane.app.muted
      font.family: pane.app.fontFamily
      font.pixelSize: Style.font.caption
      Layout.alignment: Qt.AlignVCenter
    }
  }

  // ---- rows ----
  Column {
    width: parent.width
    spacing: Style.space(2)

    Repeater {
      id: fileRepeater
      model: pane.app.shownEntries
      delegate: FileRow {
        required property var modelData
        required property int index
        entry: modelData
        rowIndex: index
        app: pane.app
        onHoveredChanged: { /* hover does not steal the keyboard cursor */ }
      }
    }
  }

  Text {
    width: parent.width
    visible: pane.app.connected && pane.app.shownEntries.length === 0 && !pane.app.listing
    textFormat: Text.PlainText
    text: pane.app.search !== "" ? strings.t("files.no_match") : strings.t("files.empty")
    color: pane.app.muted
    font.family: pane.app.fontFamily
    font.pixelSize: Style.font.bodySmall
    horizontalAlignment: Text.AlignHCenter
    topPadding: Style.space(8)
    bottomPadding: Style.space(8)
  }

  PanelSeparator { width: parent.width; foreground: pane.app.foreground; strength: 0.10 }

  FilesFooter { app: pane.app }
}
