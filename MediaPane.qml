import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

// Media tab: screen mirror / screen-off / audio routing (one mutually
// exclusive scrcpy session at a time) and the virtual webcam.
Column {
  id: pane
  property var app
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

  // ---- mirror / screen-off --------------------------------------------------
  PanelSectionHeader {
    width: parent.width
    text: strings.t("media.section_mirror")
    foreground: pane.app.foreground
    fontFamily: pane.app.fontFamily
  }

  RowLayout {
    width: parent.width
    spacing: Style.space(8)

    AppButton {
      Layout.fillWidth: true
      iconText: "󱇽"
      text: pane.app.sessionMode === "mirror" ? strings.t("media.stop_mirror") : strings.t("media.mirror")
      tone: pane.app.sessionMode === "mirror" ? "accent" : "normal"
      foregroundOverride: pane.app.foreground
      enabled: pane.app.connected
      onClicked: pane.app.toggleMirror()
    }
    AppButton {
      Layout.fillWidth: true
      iconText: "󱇽"
      text: pane.app.sessionMode === "screenoff" ? strings.t("media.stop_screen_off") : strings.t("media.screen_off")
      tone: pane.app.sessionMode === "screenoff" ? "selected" : "normal"
      foregroundOverride: pane.app.foreground
      enabled: pane.app.connected
      onClicked: pane.app.toggleScreenOff()
    }
  }

  Hint { text: strings.t("media.mirror_hint") }

  RowLayout {
    width: parent.width
    spacing: Style.space(6)

    Text {
      textFormat: Text.PlainText
      text: strings.t("media.quality")
      color: pane.app.muted
      font.family: pane.app.fontFamily
      font.pixelSize: Style.font.caption
    }
    AppButton {
      small: true
      text: strings.t("media.quality_auto")
      tone: pane.app.mirrorPreset === "auto" ? "selected" : "normal"
      foregroundOverride: pane.app.foreground
      onClicked: pane.app.mirrorPreset = "auto"
    }
    AppButton {
      small: true
      text: strings.t("media.quality_low")
      tone: pane.app.mirrorPreset === "low" ? "selected" : "normal"
      foregroundOverride: pane.app.foreground
      onClicked: pane.app.mirrorPreset = "low"
    }
  }

  PanelSeparator { width: parent.width; foreground: pane.app.foreground; strength: 0.10 }

  // ---- recording ----
  PanelSectionHeader {
    width: parent.width
    text: strings.t("media.section_record")
    foreground: pane.app.foreground
    fontFamily: pane.app.fontFamily
  }

  AppButton {
    iconText: "󰻂"
    text: pane.app.sessionMode === "record" ? strings.t("media.stop_record") : strings.t("media.record")
    tone: pane.app.sessionMode === "record" ? "selected" : "normal"
    foregroundOverride: pane.app.foreground
    enabled: pane.app.connected
    onClicked: pane.app.toggleRecord()
  }

  Hint { text: strings.t("media.record_hint") }

  PanelSeparator { width: parent.width; foreground: pane.app.foreground; strength: 0.10 }

  // ---- audio ----------------------------------------------------------------
  PanelSectionHeader {
    width: parent.width
    text: strings.t("media.section_audio")
    foreground: pane.app.foreground
    fontFamily: pane.app.fontFamily
  }

  AppButton {
    iconText: "󰓃"
    text: pane.app.sessionMode === "audio" ? strings.t("media.audio_stop") : strings.t("media.audio")
    tone: pane.app.sessionMode === "audio" ? "selected" : "normal"
    foregroundOverride: pane.app.foreground
    enabled: pane.app.connected
    onClicked: pane.app.toggleAudio()
  }

  Hint { text: strings.t("media.audio_hint") }

  RowLayout {
    width: parent.width
    spacing: Style.space(6)

    AppButton {
      small: true
      tone: pane.app.audioKeepPhone ? "selected" : "normal"
      text: strings.t("media.keep_phone_audio")
      foregroundOverride: pane.app.foreground
      enabled: pane.app.sessionMode !== "audio"
      onClicked: pane.app.audioKeepPhone = !pane.app.audioKeepPhone
    }
  }

  PanelSeparator { width: parent.width; foreground: pane.app.foreground; strength: 0.10 }

  // ---- webcam ---------------------------------------------------------------
  PanelSectionHeader {
    width: parent.width
    text: strings.t("media.section_webcam")
    foreground: pane.app.foreground
    fontFamily: pane.app.fontFamily
  }

  Callout {
    width: parent.width
    visible: !pane.app.webcamLoaded
    app: pane.app
    tone: "warning"
    text: strings.t("webcam.warn_load")
  }

  AppButton {
    visible: !pane.app.webcamLoaded
    iconText: "󰄀"
    text: pane.app.webcamSetupBusy ? strings.t("webcam.setup_busy") : strings.t("webcam.setup_action")
    tone: "accent"
    foregroundOverride: pane.app.foreground
    enabled: !pane.app.webcamSetupBusy
    onClicked: pane.app.setupWebcamModule()
  }

  Hint {
    visible: !pane.app.webcamLoaded
    text: strings.t("webcam.setup_hint")
  }

  Callout {
    width: parent.width
    visible: pane.app.webcamLoaded && !pane.app.webcamAvailable
    app: pane.app
    tone: "warning"
    text: strings.t("webcam.warn_no_device")
  }

  Callout {
    width: parent.width
    visible: pane.app.cameraIssue === "none"
    app: pane.app
    tone: "warning"
    text: strings.t("webcam.no_camera")
  }

  Callout {
    width: parent.width
    visible: pane.app.cameraIssue === "android"
    app: pane.app
    tone: "warning"
    text: strings.t("webcam.android_old")
  }

  Text {
    width: parent.width
    textFormat: Text.PlainText
    text: pane.app.webcamActive
      ? strings.t("webcam.active").arg(pane.app.webcamDisplayDevice).arg(pane.app.webcamDisplayLabel)
      : pane.app.webcamAvailable ? strings.t("webcam.stopped") : strings.t("webcam.unavailable")
    color: pane.app.webcamActive ? Commons.Color.accent : pane.app.dim
    font.family: pane.app.fontFamily
    font.pixelSize: Style.font.bodySmall
    wrapMode: Text.WordWrap
    leftPadding: Style.space(2)
    rightPadding: Style.space(2)
  }

  RowLayout {
    width: parent.width
    spacing: Style.space(8)

    AppButton {
      Layout.fillWidth: true
      tone: "accent"
      iconText: "󰄀"
      text: pane.app.webcamActive ? strings.t("webcam.stop") : strings.t("webcam.start")
      enabled: pane.app.webcamAvailable && pane.app.connected && pane.app.cameraAvailable
      onClicked: pane.app.toggleWebcam()
    }
    AppButton {
      visible: pane.app.webcamActive
      small: true
      iconText: "󰖟"
      text: pane.app.webcamFacing === "back" ? strings.t("webcam.switch_to_front") : strings.t("webcam.switch_to_back")
      foregroundOverride: pane.app.foreground
      onClicked: pane.app.switchWebcamFacing()
    }
    AppButton {
      iconText: pane.app.torchActive ? "󰉁" : ""
      text: pane.app.torchActive ? strings.t("webcam.torch_on") : strings.t("webcam.torch")
      tone: pane.app.torchActive ? "selected" : "normal"
      tooltipText: strings.t("webcam.torch_hint")
      foregroundOverride: pane.app.foreground
      enabled: pane.app.connected && pane.app.cameraAvailable
      onClicked: pane.app.toggleTorch()
    }
  }

  RowLayout {
    width: parent.width
    spacing: Style.space(8)

    Column {
      Layout.fillWidth: true
      spacing: Style.space(3)

      Text {
        textFormat: Text.PlainText
        text: strings.t("webcam.facing")
        color: pane.app.muted
        font.family: pane.app.fontFamily
        font.pixelSize: Style.font.caption
      }
      RowLayout {
        width: parent.width
        spacing: Style.space(4)
        AppButton {
          Layout.fillWidth: true
          small: true
          text: strings.t("webcam.back")
          tone: pane.app.webcamFacing === "back" ? "selected" : "normal"
          foregroundOverride: pane.app.foreground
          enabled: !pane.app.webcamActive && pane.app.webcamAvailable
          onClicked: pane.app.webcamFacing = "back"
        }
        AppButton {
          Layout.fillWidth: true
          small: true
          text: strings.t("webcam.front")
          tone: pane.app.webcamFacing === "front" ? "selected" : "normal"
          foregroundOverride: pane.app.foreground
          enabled: !pane.app.webcamActive && pane.app.webcamAvailable
          onClicked: pane.app.webcamFacing = "front"
        }
      }
    }

    Column {
      Layout.fillWidth: true
      spacing: Style.space(3)

      Text {
        textFormat: Text.PlainText
        text: strings.t("webcam.quality")
        color: pane.app.muted
        font.family: pane.app.fontFamily
        font.pixelSize: Style.font.caption
      }
      RowLayout {
        width: parent.width
        spacing: Style.space(4)
        AppButton {
          Layout.fillWidth: true
          small: true
          text: strings.t("webcam.sharp")
          tone: pane.app.webcamPreset === "sharp" ? "selected" : "normal"
          foregroundOverride: pane.app.foreground
          enabled: !pane.app.webcamActive && pane.app.webcamAvailable
          onClicked: pane.app.webcamPreset = "sharp"
        }
        AppButton {
          Layout.fillWidth: true
          small: true
          text: strings.t("webcam.saver")
          tone: pane.app.webcamPreset === "saver" ? "selected" : "normal"
          foregroundOverride: pane.app.foreground
          enabled: !pane.app.webcamActive && pane.app.webcamAvailable
          onClicked: pane.app.webcamPreset = "saver"
        }
      }
    }
  }

  Column {
    width: parent.width
    spacing: Style.space(4)
    visible: pane.app.webcamDevices.length > 1

    Text {
      textFormat: Text.PlainText
      text: strings.t("webcam.sink")
      color: pane.app.muted
      font.family: pane.app.fontFamily
      font.pixelSize: Style.font.caption
    }
    Flow {
      width: parent.width
      spacing: Style.space(4)
      Repeater {
        model: pane.app.webcamDevices
        delegate: AppButton {
          required property var modelData
          small: true
          text: modelData.device + " · " + Model.clean(modelData.label, 18)
          tone: pane.app.webcamDisplayDevice === modelData.device ? "selected" : "normal"
          foregroundOverride: pane.app.foreground
          enabled: !pane.app.webcamActive
          onClicked: pane.app.webcamSinkDevice = modelData.device
        }
      }
    }
  }

  RowLayout {
    width: parent.width
    spacing: Style.space(8)

    Text {
      textFormat: Text.PlainText
      text: strings.t("webcam.orientation")
      color: pane.app.muted
      font.family: pane.app.fontFamily
      font.pixelSize: Style.font.caption
    }
    Repeater {
      model: ["0", "90", "180", "270"]
      delegate: AppButton {
        required property var modelData
        small: true
        text: modelData + "°"
        tone: pane.app.webcamOrientation === modelData ? "selected" : "normal"
        foregroundOverride: pane.app.foreground
        enabled: !pane.app.webcamActive && pane.app.webcamAvailable
        horizontalPadding: Style.space(6)
        onClicked: pane.app.webcamOrientation = modelData
      }
    }
  }

  Hint {
    text: pane.app.webcamActive
      ? strings.t("webcam.hint_running").arg(pane.app.webcamDisplayDevice).arg(pane.app.webcamDisplayLabel)
      : strings.t("webcam.hint").arg(pane.app.webcamDisplayLabel).arg(pane.app.webcamDisplayDevice)
  }
}
