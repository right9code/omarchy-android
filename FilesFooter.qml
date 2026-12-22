import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

// Bottom of the Files tab: transfer progress, selection actions, upload with
// the file picker, and the current command.
Column {
  id: pane
  property var app
  width: parent ? parent.width : 0
  spacing: Style.space(8)

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  // ---- transfer progress ----
  RowLayout {
    width: parent.width
    spacing: Style.space(8)
    visible: pane.app.progressTotal > 0

    Rectangle {
      Layout.fillWidth: true
      height: Style.space(4)
      radius: height / 2
      color: Util.alpha(pane.app.foreground, 0.15)
      Rectangle {
        height: parent.height
        radius: parent.radius
        color: Commons.Color.accent
        width: parent.width * (pane.app.progressTotal > 0 ? Math.min(1, pane.app.progressDone / pane.app.progressTotal) : 0)
        Behavior on width { NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic } }
      }
    }
    Text {
      textFormat: Text.PlainText
      text: pane.app.progressDone + "/" + pane.app.progressTotal
      color: pane.app.muted
      font.family: pane.app.fontFamily
      font.pixelSize: Style.font.bodySmall
    }
  }

  // ---- inline file prompt (new folder / rename) ----
  RowLayout {
    width: parent.width
    spacing: Style.space(6)
    visible: pane.app.filePrompt !== ""

    TextField {
      id: promptField
      Layout.fillWidth: true
      text: pane.app.filePromptDraft
      placeholderText: pane.app.filePrompt === "newfolder" ? strings.t("files.folder_name") : strings.t("files.rename_hint")
      foreground: pane.app.foreground
      font.family: pane.app.fontFamily
      font.pixelSize: Style.font.bodySmall
      verticalPadding: Style.space(5)
      onTextEdited: pane.app.filePromptDraft = text
      onAccepted: pane.app.commitFilePrompt()
    }
    AppButton {
      small: true
      tone: "accent"
      text: pane.app.filePrompt === "newfolder" ? strings.t("files.create") : strings.t("files.save")
      enabled: String(pane.app.filePromptDraft).trim() !== ""
      onClicked: pane.app.commitFilePrompt()
    }
    AppButton {
      small: true
      text: strings.t("action.cancel")
      foregroundOverride: pane.app.foreground
      onClicked: pane.app.cancelFilePrompt()
    }
  }

  // ---- delete confirmation ----
  RowLayout {
    width: parent.width
    spacing: Style.space(6)
    visible: pane.app.deleteConfirm

    Text {
      Layout.fillWidth: true
      textFormat: Text.PlainText
      text: strings.t("files.delete_confirm").arg(pane.app.selectedCount)
      color: pane.app.foreground
      font.family: pane.app.fontFamily
      font.pixelSize: Style.font.bodySmall
      wrapMode: Text.WordWrap
    }
    AppButton {
      small: true
      tone: "urgent"
      text: strings.t("files.delete")
      onClicked: pane.app.commitDelete()
    }
    AppButton {
      small: true
      text: strings.t("action.cancel")
      foregroundOverride: pane.app.foreground
      onClicked: pane.app.cancelFilePrompt()
    }
  }

  Connections {
    target: pane.app
    function onFilePromptChanged() {
      if (pane.app.filePrompt !== "") {
        Qt.callLater(function() {
          promptField.forceActiveFocus()
          promptField.selectAll()
        })
      }
    }
  }

  // ---- selection ----
  Flow {
    width: parent.width
    spacing: Style.space(4)
    visible: pane.app.selectedCount > 0

    Text {
      textFormat: Text.PlainText
      text: strings.t("files.selected").arg(pane.app.selectedCount)
      color: pane.app.foreground
      font.family: pane.app.fontFamily
      font.pixelSize: Style.font.bodySmall
      height: Style.space(24)
      verticalAlignment: Text.AlignVCenter
    }
    AppButton {
      small: true
      text: strings.t("files.select_all")
      foregroundOverride: pane.app.foreground
      onClicked: pane.app.selectAll()
    }
    AppButton {
      small: true
      iconText: "󰇚"
      text: strings.t("files.download_selected")
      foregroundOverride: pane.app.foreground
      onClicked: pane.app.downloadSelected()
    }
    AppButton {
      small: true
      visible: pane.app.selectedCount === 1
      text: strings.t("files.rename")
      foregroundOverride: pane.app.foreground
      onClicked: pane.app.beginRename()
    }
    AppButton {
      small: true
      tone: "urgent"
      text: strings.t("files.delete")
      onClicked: pane.app.beginDelete()
    }
    AppButton {
      small: true
      text: strings.t("files.clear")
      foregroundOverride: pane.app.foreground
      onClicked: pane.app.clearSelection()
    }
  }

  // ---- upload ----
  RowLayout {
    width: parent.width
    spacing: Style.space(6)

    AppButton {
      small: true
      iconText: "󰩍"
      text: strings.t("upload.pick")
      foregroundOverride: pane.app.foreground
      onClicked: pane.app.pickFile()
    }

    Text {
      Layout.fillWidth: true
      textFormat: Text.PlainText
      text: pane.app.pickedFile !== "" ? Model.clean(Model.baseName(pane.app.pickedFile), 40) : strings.t("upload.none")
      color: pane.app.pickedFile !== "" ? pane.app.dim : pane.app.muted
      font.family: pane.app.fontFamily
      font.pixelSize: Style.font.bodySmall
      elide: Text.ElideMiddle
    }

    AppButton {
      small: true
      tone: "accent"
      text: strings.t("upload.action")
      enabled: pane.app.pickedFile !== "" && pane.app.connected
      onClicked: pane.app.upload()
    }
  }

  // ---- current command ----
  RowLayout {
    width: parent.width
    spacing: Style.space(6)
    visible: pane.app.busy

    Text {
      textFormat: Text.PlainText
      text: "󰔄"
      color: Commons.Color.accent
      font.family: pane.app.fontFamily
      font.pixelSize: Style.font.bodySmall
      RotationAnimation on rotation {
        from: 0; to: 360; duration: Style.duration(900); loops: Animation.Infinite
        running: pane.app.busy && !Style.reduceMotion
      }
    }
    Text {
      Layout.fillWidth: true
      textFormat: Text.PlainText
      text: pane.app.busyLabel !== "" ? pane.app.busyLabel : "…"
      color: pane.app.muted
      font.family: pane.app.fontFamily
      font.pixelSize: Style.font.bodySmall
      elide: Text.ElideRight
    }
    AppButton {
      visible: pane.app.transferBusy
      small: true
      text: strings.t("action.cancel")
      foregroundOverride: pane.app.foreground
      onClicked: pane.app.cancelTransfer()
    }
  }
}
