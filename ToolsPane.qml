import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

// Tools tab: lock, USB tethering, sending text/URLs, APK install, and a
// runtime requirements summary.
Column {
  id: pane
  property var app
  property string sendDraft: ""
  property bool sendEnter: false
  width: parent ? parent.width : 0
  spacing: Style.space(8)

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  component Hint: Text {
    width: parent ? parent.width : 0
    textFormat: Text.PlainText
    color: pane.app.muted
    font.family: pane.app.fontFamily
    font.pixelSize: Style.font.bodySmall
    wrapMode: Text.WordWrap
    lineHeight: 1.15
  }

  component CapChip: Rectangle {
    id: chip
    property string label: ""
    property bool available: false

    width: chipRow.implicitWidth + Style.space(14)
    height: chipRow.implicitHeight + Style.space(8)
    radius: Style.cornerRadius
    color: Style.normalFillFor(pane.app.foreground, Commons.Color.accent)
    border.width: Math.max(1, Style.normalBorderWidth)
    border.color: Util.alpha(pane.app.foreground, 0.18)

    Row {
      id: chipRow
      anchors.centerIn: parent
      spacing: Style.space(5)

      Text {
        textFormat: Text.PlainText
        text: chip.label
        color: pane.app.dim
        font.family: pane.app.fontFamily
        font.pixelSize: Style.font.caption
      }
      Text {
        textFormat: Text.PlainText
        text: chip.available ? "󰄬" : "󰅖"
        color: chip.available ? Commons.Color.accent : pane.app.muted
        font.family: pane.app.fontFamily
        font.pixelSize: Style.font.bodySmall
      }
    }
  }

  function submitSend() {
    if (pane.app.sendToPhone(pane.sendDraft, pane.sendEnter)) pane.sendDraft = ""
  }

  // ---- device ---------------------------------------------------------------
  PanelSectionHeader {
    width: parent.width
    text: strings.t("tools.device")
    foreground: pane.app.foreground
    fontFamily: pane.app.fontFamily
  }

  RowLayout {
    width: parent.width
    spacing: Style.space(8)

    AppButton {
      Layout.fillWidth: true
      iconText: "󰌾"
      text: strings.t("action.lock")
      foregroundOverride: pane.app.foreground
      enabled: pane.app.connected
      onClicked: pane.app.lockScreen()
    }
    AppButton {
      visible: pane.app.tetherSupported
      Layout.fillWidth: true
      iconText: "󰕓"
      text: pane.app.tetherOn ? strings.t("tools.tether_stop") : strings.t("tools.tether")
      tone: pane.app.tetherOn ? "selected" : "normal"
      foregroundOverride: pane.app.foreground
      enabled: pane.app.connected
      onClicked: pane.app.toggleTether()
    }
  }

  RowLayout {
    width: parent.width
    spacing: Style.space(8)
    visible: pane.app.otgDeviceSerial() !== ""

    AppButton {
      Layout.fillWidth: true
      iconText: "󰌌"
      text: strings.t("action.otg")
      tone: pane.app.sessionMode === "otg" ? "selected" : "normal"
      foregroundOverride: pane.app.foreground
      onClicked: pane.app.toggleOtg()
    }
  }

  Hint { text: strings.t("tools.lock_hint") }

  Hint {
    visible: pane.app.otgDeviceSerial() !== ""
    text: strings.t("tools.otg_hint")
  }

  RowLayout {
    width: parent.width
    spacing: Style.space(8)

    AppButton {
      Layout.fillWidth: true
      iconText: "󰐥"
      text: strings.t("action.pause_plugin")
      foregroundOverride: pane.app.foreground
      onClicked: pane.app.pausePlugin()
    }
  }

  PanelSeparator { width: parent.width; foreground: pane.app.foreground; strength: 0.10 }

  // ---- send to phone --------------------------------------------------------
  PanelSectionHeader {
    width: parent.width
    text: strings.t("tools.send_title")
    foreground: pane.app.foreground
    fontFamily: pane.app.fontFamily
  }

  RowLayout {
    width: parent.width
    spacing: Style.space(6)

    TextField {
      id: sendField
      Layout.fillWidth: true
      text: pane.sendDraft
      placeholderText: strings.t("tools.send_placeholder")
      foreground: pane.app.foreground
      font.family: pane.app.fontFamily
      font.pixelSize: Style.font.body
      verticalPadding: Style.space(6)
      enabled: pane.app.connected
      onTextEdited: pane.sendDraft = text
      onAccepted: pane.submitSend()
    }
    AppButton {
      tone: "accent"
      iconText: "󰒊"
      text: strings.t("action.send")
      enabled: pane.app.connected && String(pane.sendDraft).trim() !== ""
      onClicked: pane.submitSend()
    }
  }

  RowLayout {
    width: parent.width
    spacing: Style.space(6)

    AppButton {
      small: true
      tone: pane.sendEnter ? "selected" : "normal"
      text: strings.t("tools.send_enter")
      foregroundOverride: pane.app.foreground
      enabled: pane.app.connected
      onClicked: pane.sendEnter = !pane.sendEnter
    }
  }

  Hint { text: strings.t("tools.send_hint") }

  PanelSeparator { width: parent.width; foreground: pane.app.foreground; strength: 0.10 }

  // ---- taildrop -------------------------------------------------------------
  PanelSeparator { width: parent.width; foreground: pane.app.foreground; strength: 0.10 }

  PanelSectionHeader {
    width: parent.width
    text: strings.t("tools.taildrop_title")
    foreground: pane.app.foreground
    fontFamily: pane.app.fontFamily
  }

  AppButton {
    iconText: "󰕥"
    text: strings.t("tools.taildrop_action")
    foregroundOverride: pane.app.foreground
    enabled: pane.app.tailscaleAvailable && pane.app.taildropPeerName() !== "" && pane.app.connected
    onClicked: pane.app.pickTaildrop()
  }

  RowLayout {
    width: parent.width
    spacing: Style.space(6)
    visible: pane.app.taildropPeers.length > 1

    Text {
      textFormat: Text.PlainText
      text: strings.t("tools.taildrop_target")
      color: pane.app.muted
      font.family: pane.app.fontFamily
      font.pixelSize: Style.font.caption
    }
    Flow {
      Layout.fillWidth: true
      spacing: Style.space(4)
      Repeater {
        model: pane.app.taildropPeers
        delegate: AppButton {
          required property var modelData
          small: true
          text: Model.clean(modelData.name, 18)
          tone: pane.app.taildropPeerName() === modelData.target ? "selected" : "normal"
          foregroundOverride: pane.app.foreground
          horizontalPadding: Style.space(6)
          onClicked: pane.app.taildropPeerOverride = modelData.target
        }
      }
    }
  }

  Hint { text: strings.t("tools.taildrop_hint") }

  // ---- apps -----------------------------------------------------------------
  PanelSectionHeader {
    width: parent.width
    text: strings.t("tools.apps")
    foreground: pane.app.foreground
    fontFamily: pane.app.fontFamily
  }

  AppButton {
    iconText: "󰏖"
    text: strings.t("tools.install_apk")
    foregroundOverride: pane.app.foreground
    enabled: pane.app.connected
    onClicked: pane.app.pickApk()
  }

  Hint { text: strings.t("tools.install_apk_hint") }

  PanelSeparator { width: parent.width; foreground: pane.app.foreground; strength: 0.10 }

  // ---- requirements ---------------------------------------------------------
  PanelSectionHeader {
    width: parent.width
    text: strings.t("tools.requirements")
    foreground: pane.app.foreground
    fontFamily: pane.app.fontFamily
  }

  Flow {
    width: parent.width
    spacing: Style.space(6)

    CapChip { label: "adb"; available: !pane.app.adbMissing }
    CapChip { label: "scrcpy"; available: pane.app.scrcpyAvailable }
    CapChip { label: "tailscale"; available: pane.app.tailscaleAvailable }
    CapChip { label: "v4l2loopback"; available: pane.app.webcamLoaded }
  }

  RowLayout {
    width: parent.width
    spacing: Style.space(6)

    Text {
      textFormat: Text.PlainText
      text: strings.t("tools.footer_version")
      color: pane.app.muted
      font.family: pane.app.fontFamily
      font.pixelSize: Style.font.caption
    }
    Item { Layout.fillWidth: true }
    Text {
      textFormat: Text.PlainText
      text: strings.t("tools.footer_refresh").arg(pane.app.refreshIntervalSec)
      color: pane.app.muted
      font.family: pane.app.fontFamily
      font.pixelSize: Style.font.caption
    }
  }
}
