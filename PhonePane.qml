import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

// Phone tab: Candidate B — Devices | + Connect mode split with guardrails.
Column {
  id: pane
  property var app

  width: parent ? parent.width : 0
  spacing: Style.space(8)

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  function doPair() {
    var address = String(pairAddr.text || "").trim()
    var code = String(pairCode.text || "").trim()
    if (!address || !code) return
    pane.app.pairDevice(address, code)
  }

  function autofillPair() {
    var list = pane.app.mdnsPairingServices || []
    if (list.length === 0) return
    var host = pane.app.hostOf(pane.app.addr)
    var pick = list[0]
    for (var i = 0; i < list.length; i++) {
      if (host && list[i].host === host) { pick = list[i]; break }
    }
    pairAddr.text = pick.address
  }

  Connections {
    target: pane.app
    function onMdnsServicesChanged() { if (pane.app.connectTab === "pair") pane.autofillPair() }
    function onConnectTabChanged() { if (pane.app.connectTab === "pair") pane.autofillPair() }
    function onRenamingActiveChanged() {
      if (pane.app.renamingActive) {
        Qt.callLater(function() { renameField.forceActiveFocus(); renameField.selectAll() })
      }
    }
  }

  component RecoveryNotice: Column {
    id: rec
    property var app
    property string address: ""
    property bool condition: true
    width: parent ? parent.width : 0
    spacing: Style.space(3)
    visible: condition && app.connectFailRefused && app.connectFailAddr !== "" &&
      (address === "" || app.connectFailAddr === address)

    Text {
      width: parent.width
      textFormat: Text.PlainText
      text: strings.t("tailscale.port_closed").arg(Model.clean(rec.app.connectFailAddr, 50))
      color: rec.app.urgentColor
      font.family: rec.app.fontFamily
      font.pixelSize: Style.font.bodySmall
      wrapMode: Text.WordWrap
    }
    RowLayout {
      width: parent.width
      spacing: Style.space(6)

      AppButton {
        visible: rec.app.recoverySourceForAddress(rec.app.connectFailAddr) !== ""
        small: true
        text: strings.t("tailscale.enable_5555")
        foregroundOverride: rec.app.foreground
        onClicked: rec.app.recoverClosedPort(rec.app.connectFailAddr)
      }
      Text {
        Layout.fillWidth: true
        textFormat: Text.PlainText
        visible: rec.app.recoverySourceForAddress(rec.app.connectFailAddr) === ""
        text: strings.t("error.port_no_usb")
        color: rec.app.muted
        font.family: rec.app.fontFamily
        font.pixelSize: Style.font.caption
        wrapMode: Text.WordWrap
      }
    }
  }

  // ---- Devices | + Connect mode bar -----------------------------------------
  RowLayout {
    width: parent.width
    spacing: Style.space(4)

    AppButton {
      Layout.fillWidth: true
      small: true
      verticalPadding: Style.space(5)
      tone: pane.app.phoneMode === "devices" ? "selected" : "ghost"
      text: (pane.app.attachedNeedsAttention ? "! " : "● ") + strings.t("phone.mode_devices") +
        " (" + pane.app.readyDevices.length + ")"
      foregroundOverride: pane.app.attachedNeedsAttention && pane.app.phoneMode !== "devices"
        ? pane.app.urgentColor : pane.app.foreground
      horizontalPadding: Style.space(5)
      onClicked: pane.app.setPhoneMode("devices")
    }
    AppButton {
      Layout.fillWidth: true
      small: true
      verticalPadding: Style.space(5)
      tone: pane.app.phoneMode === "connect" ? "selected" : "ghost"
      text: strings.t("phone.mode_connect")
      foregroundOverride: pane.app.foreground
      horizontalPadding: Style.space(5)
      onClicked: pane.app.setPhoneMode("connect")
    }
  }

  Callout {
    width: parent.width
    visible: pane.app.adbMissing
    app: pane.app
    tone: "urgent"
    text: strings.t("devices.adb_missing")
  }

  // ================= DEVICES MODE ============================================
  Column {
    width: parent.width
    spacing: Style.space(8)
    visible: pane.app.phoneMode === "devices"

    // Needs attention (unauthorized / adb offline / other attached issue)
    Column {
      width: parent.width
      spacing: Style.space(5)
      visible: pane.app.attentionEndpoints.length > 0

      PanelSectionHeader {
        width: parent.width
        text: strings.t("phone.needs_attention")
        foreground: pane.app.urgentColor
        fontFamily: pane.app.fontFamily
      }

      Repeater {
        model: pane.app.attentionEndpoints
        delegate: Rectangle {
          required property var modelData
          width: pane.width
          height: attentionCol.implicitHeight + Style.space(12)
          radius: Style.cornerRadius
          color: Util.alpha(pane.app.urgentColor, 0.06)
          border.width: Math.max(1, Style.normalBorderWidth)
          border.color: Util.alpha(pane.app.urgentColor, 0.35)

          Column {
            id: attentionCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.leftMargin: Style.space(8)
            anchors.rightMargin: Style.space(8)
            anchors.topMargin: Style.space(6)
            spacing: Style.space(4)

            RowLayout {
              width: parent.width
              spacing: Style.space(6)
              Text {
                textFormat: Text.PlainText
                text: "!"
                color: pane.app.urgentColor
                font.family: pane.app.fontFamily
                font.pixelSize: Style.font.body
                font.bold: true
              }
              Column {
                Layout.fillWidth: true
                spacing: 0
                Text {
                  width: parent.width
                  textFormat: Text.PlainText
                  text: Model.clean(modelData.label, 38)
                  color: pane.app.foreground
                  font.family: pane.app.fontFamily
                  font.pixelSize: Style.font.body
                  elide: Text.ElideRight
                }
                Text {
                  width: parent.width
                  textFormat: Text.PlainText
                  text: modelData.state === "unauthorized"
                    ? strings.t("phone.waiting_permission")
                    : strings.t("phone.adb_offline")
                  color: pane.app.urgentColor
                  font.family: pane.app.fontFamily
                  font.pixelSize: Style.font.caption
                  elide: Text.ElideRight
                }
              }
            }
            Text {
              width: parent.width
              textFormat: Text.PlainText
              text: modelData.state === "unauthorized"
                ? strings.t("phone.waiting_hint")
                : strings.t("phone.adb_offline_hint")
              color: pane.app.muted
              font.family: pane.app.fontFamily
              font.pixelSize: Style.font.bodySmall
              wrapMode: Text.WordWrap
            }
            Flow {
              width: parent.width
              spacing: Style.space(5)
              AppButton {
                small: true
                text: strings.t("phone.check_again")
                foregroundOverride: pane.app.foreground
                onClicked: pane.app.refreshEverything()
              }
              AppButton {
                visible: !modelData.tcp && pane.app.otgDeviceSerial() !== ""
                small: true
                text: strings.t("phone.otg_keyboard")
                foregroundOverride: pane.app.foreground
                onClicked: pane.app.toggleOtg()
              }
              AppButton {
                visible: modelData.state === "offline"
                small: true
                text: strings.t("adb.restart")
                foregroundOverride: pane.app.foreground
                onClicked: pane.app.killServer()
              }
            }
          }
        }
      }
    }

    // Active phone focus card
    Column {
      width: parent.width
      spacing: Style.space(4)
      visible: pane.app.activeDeviceGroup !== null

      PanelSectionHeader {
        width: parent.width
        text: strings.t("phone.active_phone")
        foreground: pane.app.foreground
        fontFamily: pane.app.fontFamily
      }

      Rectangle {
        width: pane.width
        height: activeCol.implicitHeight + Style.space(14)
        radius: Style.cornerRadius
        color: Util.alpha(pane.app.foreground, 0.06)
        border.width: Math.max(1, Style.normalBorderWidth)
        border.color: Util.alpha(Commons.Color.accent, 0.48)

        Column {
          id: activeCol
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: parent.top
          anchors.leftMargin: Style.space(9)
          anchors.rightMargin: Style.space(9)
          anchors.topMargin: Style.space(7)
          spacing: Style.space(6)

          RowLayout {
            width: parent.width
            spacing: Style.space(7)

            Rectangle {
              width: Style.space(7)
              height: width
              radius: width / 2
              color: Commons.Color.accent
              Layout.alignment: Qt.AlignVCenter
            }

            Column {
              Layout.fillWidth: true
              spacing: 0

              RowLayout {
                width: parent.width
                spacing: Style.space(5)
                visible: !pane.app.renamingActive

                Text {
                  textFormat: Text.PlainText
                  text: pane.app.activeDeviceGroup ? pane.app.activeDeviceGroup.label : ""
                  color: pane.app.foreground
                  font.family: pane.app.fontFamily
                  font.pixelSize: Style.font.body
                  font.bold: true
                  elide: Text.ElideRight
                  Layout.fillWidth: true
                }
                AppButton {
                  small: true
                  text: "󰏫"
                  tooltipText: strings.t("devices.rename_action")
                  foregroundOverride: pane.app.muted
                  horizontalPadding: Style.space(5)
                  onClicked: pane.app.startRenameActive()
                }
                Text {
                  textFormat: Text.PlainText
                  text: strings.t("devices.active")
                  color: Commons.Color.accent
                  font.family: pane.app.fontFamily
                  font.pixelSize: Style.font.caption
                }
              }

              RowLayout {
                width: parent.width
                spacing: Style.space(4)
                visible: pane.app.renamingActive

                TextField {
                  id: renameField
                  Layout.fillWidth: true
                  text: pane.app.renameDraft
                  placeholderText: strings.t("devices.rename_placeholder")
                  foreground: pane.app.foreground
                  font.family: pane.app.fontFamily
                  font.pixelSize: Style.font.bodySmall
                  verticalPadding: Style.space(4)
                  onTextEdited: pane.app.renameDraft = text
                  onAccepted: pane.app.commitRenameActive()
                  Keys.onEscapePressed: function(event) {
                    pane.app.cancelRenameActive()
                    event.accepted = true
                  }
                }
                AppButton {
                  small: true
                  tone: "accent"
                  text: strings.t("files.save")
                  enabled: String(pane.app.renameDraft).trim() !== ""
                  onClicked: pane.app.commitRenameActive()
                }
                AppButton {
                  small: true
                  text: strings.t("action.cancel")
                  foregroundOverride: pane.app.foreground
                  onClicked: pane.app.cancelRenameActive()
                }
              }

              Text {
                width: parent.width
                textFormat: Text.PlainText
                text: {
                  var parts = [strings.t("phone.active")]
                  if (pane.app.battery >= 0) parts.push(pane.app.battery + "%")
                  var ss = pane.app.sessionSummaryForDevice(pane.app.activeDeviceId)
                  if (ss !== "") parts.push(ss)
                  return parts.join(" · ")
                }
                color: pane.app.muted
                font.family: pane.app.fontFamily
                font.pixelSize: Style.font.caption
                elide: Text.ElideRight
              }
            }

            AppButton {
              visible: Model.isTcpSerial(pane.app.serial)
              small: true
              tone: "urgent"
              text: strings.t("phone.disconnect_transport").arg(Model.transportName(pane.app.serial))
              onClicked: pane.app.disconnectDevice(pane.app.serial)
            }
          }

          Flow {
            width: parent.width
            spacing: Style.space(4)

            Text {
              textFormat: Text.PlainText
              text: strings.t("phone.route")
              color: pane.app.muted
              font.family: pane.app.fontFamily
              font.pixelSize: Style.font.caption
            }
            Repeater {
              model: pane.app.activeDeviceGroup ? pane.app.activeDeviceGroup.endpoints : []
              delegate: AppButton {
                required property var modelData
                small: true
                text: Model.transportName(modelData.serial) +
                  (modelData.state === "device" ? "" : " · " + modelData.state) +
                  (modelData.serial === pane.app.serial ? " ●" : "")
                tone: modelData.serial === pane.app.serial ? "selected" : "normal"
                enabled: modelData.state === "device"
                foregroundOverride: pane.app.foreground
                horizontalPadding: Style.space(6)
                verticalPadding: Style.space(2)
                onClicked: pane.app.useEndpoint(modelData.serial)
              }
            }
            AppButton {
              visible: !Model.isTcpSerial(pane.app.serial) &&
                pane.app.usbDevice !== "" && pane.app.tcpDevice === ""
              small: true
              tone: "ghost"
              text: strings.t("phone.enable_wireless_chip")
              foregroundOverride: pane.app.foreground
              horizontalPadding: Style.space(5)
              verticalPadding: Style.space(2)
              onClicked: pane.app.enableWireless()
            }
          }
        }
      }
    }

    // Other attached phones: read-only transport text + Use
    Column {
      width: parent.width
      spacing: Style.space(4)
      visible: pane.app.otherReadyDevices.length > 0

      PanelSectionHeader {
        width: parent.width
        text: strings.t("phone.other_attached")
        foreground: pane.app.foreground
        fontFamily: pane.app.fontFamily
      }

      Repeater {
        model: pane.app.otherReadyDevices
        delegate: RowLayout {
          required property var modelData
          width: pane.width
          spacing: Style.space(8)

          Rectangle {
            width: Style.space(7)
            height: width
            radius: width / 2
            color: pane.app.muted
          }
          Column {
            Layout.fillWidth: true
            spacing: 0
            Text {
              width: parent.width
              textFormat: Text.PlainText
              text: modelData.label
              color: pane.app.foreground
              font.family: pane.app.fontFamily
              font.pixelSize: Style.font.body
              elide: Text.ElideRight
            }
            Text {
              width: parent.width
              textFormat: Text.PlainText
              text: {
                var parts = [pane.app.deviceSummary(modelData)]
                var ss = pane.app.sessionSummaryForDevice(modelData.id)
                if (ss !== "") parts.push(ss)
                return Model.clean(parts.join(" · "), 54)
              }
              color: pane.app.muted
              font.family: pane.app.fontFamily
              font.pixelSize: Style.font.caption
              elide: Text.ElideRight
            }
          }
          AppButton {
            small: true
            text: strings.t("devices.use")
            foregroundOverride: pane.app.foreground
            onClicked: pane.app.selectDevice(modelData)
          }
        }
      }
    }

    // Saved wireless devices (software-connectable)
    Column {
      width: parent.width
      spacing: Style.space(5)
      visible: pane.app.knownWirelessDevices.length > 0

      PanelSectionHeader {
        width: parent.width
        text: strings.t("phone.saved_wireless")
        foreground: pane.app.foreground
        fontFamily: pane.app.fontFamily
      }

      Repeater {
        model: pane.app.knownWirelessDevices
        delegate: Column {
          required property var modelData
          width: pane.width
          spacing: Style.space(3)

          RowLayout {
            width: parent.width
            spacing: Style.space(8)

            Rectangle {
              width: Style.space(7)
              height: width
              radius: width / 2
              color: pane.app.muted
            }
            Column {
              Layout.fillWidth: true
              spacing: 0
              Text {
                width: parent.width
                textFormat: Text.PlainText
                text: Model.clean(modelData.label, 40)
                color: pane.app.foreground
                font.family: pane.app.fontFamily
                font.pixelSize: Style.font.body
                elide: Text.ElideRight
              }
              Text {
                width: parent.width
                textFormat: Text.PlainText
                text: pane.app.knownEndpointsText(modelData)
                color: pane.app.muted
                font.family: pane.app.fontFamily
                font.pixelSize: Style.font.caption
                elide: Text.ElideMiddle
              }
            }
            AppButton {
              small: true
              text: strings.t("devices.connect")
              foregroundOverride: pane.app.foreground
              onClicked: pane.app.connectKnown(modelData)
            }
            PanelActionButton {
              iconText: "󰅖"
              foreground: pane.app.dim
              hoverColor: pane.app.urgentColor
              fontSize: Style.font.body
              size: Style.space(24)
              tooltipText: strings.t("devices.forget")
              onClicked: pane.app.forgetDevice(modelData.id)
            }
          }

          RecoveryNotice {
            width: parent.width
            app: pane.app
            address: pane.app.connectFailAddr
            condition: pane.app.endpointErrorMatches(modelData, pane.app.connectFailAddr)
          }
        }
      }
    }

    // Empty state when nothing is ready and no wireless save exists
    Column {
      width: parent.width
      spacing: Style.space(2)
      visible: !pane.app.adbMissing && pane.app.mergedDevices.length === 0 &&
        pane.app.knownWirelessDevices.length === 0

      Text {
        width: parent.width
        textFormat: Text.PlainText
        text: strings.t("devices.none")
        color: pane.app.dim
        font.family: pane.app.fontFamily
        font.pixelSize: Style.font.bodySmall
        leftPadding: Style.space(2)
      }
      Text {
        width: parent.width
        textFormat: Text.PlainText
        text: strings.t("devices.none_hint")
        color: pane.app.muted
        font.family: pane.app.fontFamily
        font.pixelSize: Style.font.bodySmall
        wrapMode: Text.WordWrap
        leftPadding: Style.space(2)
      }
    }

    // Devices-mode footer CTA into Connect
    AppButton {
      width: parent.width
      small: true
      verticalPadding: Style.space(6)
      text: strings.t("phone.connect_cta")
      foregroundOverride: pane.app.foreground
      onClicked: pane.app.setPhoneMode("connect")
    }
  }

  // ================= CONNECT MODE ============================================
  Column {
    width: parent.width
    spacing: Style.space(8)
    visible: pane.app.phoneMode === "connect"

    // Flat transport bar (no USB fake-connect tab)
    RowLayout {
      width: parent.width
      spacing: Style.space(3)

      AppButton {
        Layout.fillWidth: true
        small: true
        tone: pane.app.connectTab === "wifi" ? "selected" : "normal"
        text: strings.t("transport.wifi")
        foregroundOverride: pane.app.foreground
        horizontalPadding: Style.space(3)
        onClicked: pane.app.setConnectTab("wifi")
      }
      AppButton {
        Layout.fillWidth: true
        small: true
        tone: pane.app.connectTab === "tailscale" ? "selected" : "normal"
        text: strings.t("transport.tailscale")
        foregroundOverride: pane.app.foreground
        horizontalPadding: Style.space(3)
        onClicked: pane.app.setConnectTab("tailscale")
      }
      AppButton {
        Layout.fillWidth: true
        small: true
        tone: pane.app.connectTab === "pair" ? "selected" : "normal"
        text: strings.t("phone.tab_pair")
        foregroundOverride: pane.app.foreground
        horizontalPadding: Style.space(3)
        onClicked: pane.app.setConnectTab("pair")
      }
      AppButton {
        Layout.fillWidth: true
        small: true
        tone: pane.app.connectTab === "usb" ? "selected" : "normal"
        text: strings.t("phone.tab_usb")
        foregroundOverride: pane.app.foreground
        horizontalPadding: Style.space(3)
        onClicked: pane.app.setConnectTab("usb")
      }
    }

    // Wi-Fi / LAN
    Column {
      width: parent.width
      spacing: Style.space(6)
      visible: pane.app.connectTab === "wifi"

      Text {
        width: parent.width
        textFormat: Text.PlainText
        visible: pane.app.mdnsProbed && pane.app.mdnsConnectServices.length === 0
        text: strings.t("wifi.discover_hint")
        color: pane.app.muted
        font.family: pane.app.fontFamily
        font.pixelSize: Style.font.bodySmall
        wrapMode: Text.WordWrap
      }

      Repeater {
        model: pane.app.mdnsConnectServices
        delegate: RowLayout {
          required property var modelData
          width: pane.width
          spacing: Style.space(6)

          Text {
            textFormat: Text.PlainText
            text: "󰖩"
            color: pane.app.foreground
            font.family: pane.app.fontFamily
            font.pixelSize: Style.font.title
            Layout.preferredWidth: Style.space(16)
            horizontalAlignment: Text.AlignHCenter
          }
          Column {
            Layout.fillWidth: true
            spacing: 0
            Text {
              width: parent.width
              textFormat: Text.PlainText
              text: Model.clean(modelData.name, 32)
              color: pane.app.foreground
              font.family: pane.app.fontFamily
              font.pixelSize: Style.font.body
              elide: Text.ElideRight
            }
            Text {
              width: parent.width
              textFormat: Text.PlainText
              text: modelData.address + (modelData.kind === "legacy" ? "" : " · TLS")
              color: pane.app.muted
              font.family: pane.app.fontFamily
              font.pixelSize: Style.font.caption
              elide: Text.ElideMiddle
            }
          }
          AppButton {
            small: true
            text: strings.t("tailscale.connect")
            foregroundOverride: pane.app.foreground
            onClicked: {
              pane.app.addr = modelData.address
              pane.app.connect()
            }
          }
        }
      }

      RowLayout {
        width: parent.width
        spacing: Style.space(6)
        TextField {
          Layout.fillWidth: true
          text: pane.app.addr
          placeholderText: strings.t("connect.placeholder")
          foreground: pane.app.foreground
          font.family: pane.app.fontFamily
          font.pixelSize: Style.font.bodySmall
          verticalPadding: Style.space(5)
          onTextEdited: pane.app.addr = text
          onAccepted: pane.app.connect()
        }
        AppButton {
          small: true
          tone: "accent"
          text: strings.t("connect.action")
          onClicked: pane.app.connect()
        }
      }
      RecoveryNotice { width: parent.width; app: pane.app; address: pane.app.connectFailAddr }
    }

    // Tailscale
    Column {
      width: parent.width
      spacing: Style.space(6)
      visible: pane.app.connectTab === "tailscale"

      Text {
        width: parent.width
        textFormat: Text.PlainText
        visible: pane.app.tsHint !== ""
        text: pane.app.tsHint
        color: pane.app.muted
        font.family: pane.app.fontFamily
        font.pixelSize: Style.font.bodySmall
        wrapMode: Text.WordWrap
      }

      Column {
        width: parent.width
        spacing: Style.space(4)
        visible: pane.app.tsPeers.length > 0

        Repeater {
          model: pane.app.tsPeers
          delegate: Column {
            required property var modelData
            width: pane.width
            spacing: Style.space(3)

            RowLayout {
              width: parent.width
              spacing: Style.space(6)

              Text {
                textFormat: Text.PlainText
                text: "󰕥"
                color: modelData.online ? pane.app.foreground : pane.app.muted
                font.family: pane.app.fontFamily
                font.pixelSize: Style.font.title
                Layout.preferredWidth: Style.space(16)
                horizontalAlignment: Text.AlignHCenter
              }
              Column {
                Layout.fillWidth: true
                spacing: 0
                Text {
                  width: parent.width
                  textFormat: Text.PlainText
                  text: Model.clean(modelData.name, 40)
                  color: modelData.online ? pane.app.foreground : pane.app.muted
                  font.family: pane.app.fontFamily
                  font.pixelSize: Style.font.body
                  elide: Text.ElideRight
                }
                Text {
                  width: parent.width
                  textFormat: Text.PlainText
                  text: modelData.online
                    ? strings.t("tailscale.peer_online") + " · " + Model.tailscaleEndpoint(modelData)
                    : (Model.relativeAgo(modelData.lastSeen) !== ""
                      ? strings.t("tailscale.peer_offline_ago").arg(Model.relativeAgo(modelData.lastSeen))
                      : strings.t("tailscale.peer_offline"))
                  color: pane.app.muted
                  font.family: pane.app.fontFamily
                  font.pixelSize: Style.font.caption
                  elide: Text.ElideRight
                }
              }
              AppButton {
                small: true
                visible: modelData.online
                text: strings.t("tailscale.edit")
                foregroundOverride: pane.app.foreground
                horizontalPadding: Style.space(5)
                onClicked: pane.app.addr = Model.tailscaleEndpoint(modelData)
              }
              AppButton {
                small: true
                enabled: modelData.online
                text: strings.t("tailscale.connect")
                foregroundOverride: pane.app.foreground
                horizontalPadding: Style.space(5)
                onClicked: {
                  pane.app.addr = Model.tailscaleEndpoint(modelData)
                  pane.app.connect()
                }
              }
            }

            RecoveryNotice {
              width: parent.width
              app: pane.app
              address: Model.tailscaleEndpoint(modelData)
            }
          }
        }
      }

      RowLayout {
        width: parent.width
        spacing: Style.space(6)
        TextField {
          Layout.fillWidth: true
          text: pane.app.addr
          placeholderText: strings.t("connect.placeholder")
          foreground: pane.app.foreground
          font.family: pane.app.fontFamily
          font.pixelSize: Style.font.bodySmall
          verticalPadding: Style.space(5)
          onTextEdited: pane.app.addr = text
          onAccepted: pane.app.connect()
        }
        AppButton {
          small: true
          tone: "accent"
          text: strings.t("connect.action")
          onClicked: pane.app.connect()
        }
      }

      Flow {
        width: parent.width
        spacing: Style.space(4)
        visible: pane.app.saved.history.length > 0

        Text {
          textFormat: Text.PlainText
          text: strings.t("phone.recent_suggestions")
          color: pane.app.muted
          font.family: pane.app.fontFamily
          font.pixelSize: Style.font.caption
        }
        Repeater {
          model: pane.app.saved.history
          delegate: AppButton {
            required property var modelData
            required property int index
            visible: index < 3
            small: true
            text: Model.clean(modelData.a, 26)
            foregroundOverride: pane.app.muted
            horizontalPadding: Style.space(5)
            verticalPadding: Style.space(2)
            onClicked: pane.app.addr = modelData.a
          }
        }
      }
      RecoveryNotice { width: parent.width; app: pane.app; address: pane.app.connectFailAddr }
    }

    // Pair (Android 11+)
    Column {
      width: parent.width
      spacing: Style.space(6)
      visible: pane.app.connectTab === "pair"

      Text {
        width: parent.width
        textFormat: Text.PlainText
        visible: pane.app.mdnsPairingServices.length > 0
        text: strings.t("phone.pair_found").arg(pane.app.mdnsPairingServices.length > 0
          ? pane.app.mdnsPairingServices[0].address : "")
        color: Commons.Color.accent
        font.family: pane.app.fontFamily
        font.pixelSize: Style.font.bodySmall
        wrapMode: Text.WordWrap
      }

      RowLayout {
        width: parent.width
        spacing: Style.space(6)

        TextField {
          id: pairAddr
          Layout.fillWidth: true
          placeholderText: strings.t("pair.address")
          foreground: pane.app.foreground
          font.family: pane.app.fontFamily
          font.pixelSize: Style.font.bodySmall
          verticalPadding: Style.space(5)
          onAccepted: pane.doPair()
        }
        TextField {
          id: pairCode
          Layout.preferredWidth: Style.space(92)
          placeholderText: strings.t("pair.code")
          foreground: pane.app.foreground
          font.family: pane.app.fontFamily
          font.pixelSize: Style.font.bodySmall
          verticalPadding: Style.space(5)
          inputMethodHints: Qt.ImhDigitsOnly
          onAccepted: pane.doPair()
        }
        AppButton {
          small: true
          text: strings.t("pair.action")
          foregroundOverride: pane.app.foreground
          enabled: String(pairAddr.text).trim() !== "" && String(pairCode.text).trim() !== ""
          onClicked: pane.doPair()
        }
      }
      Text {
        width: parent.width
        textFormat: Text.PlainText
        text: strings.t("phone.pair_auto_hint")
        color: pane.app.muted
        font.family: pane.app.fontFamily
        font.pixelSize: Style.font.caption
        wrapMode: Text.WordWrap
      }
      Text {
        width: parent.width
        textFormat: Text.PlainText
        visible: pane.app.addr === ""
        text: strings.t("wifi.discover_hint")
        color: pane.app.muted
        font.family: pane.app.fontFamily
        font.pixelSize: Style.font.caption
        wrapMode: Text.WordWrap
      }
    }

    // USB connection & saved USB devices
    Column {
      width: parent.width
      spacing: Style.space(6)
      visible: pane.app.connectTab === "usb"

      Text {
        width: parent.width
        textFormat: Text.PlainText
        text: strings.t("phone.usb_no_device")
        color: pane.app.muted
        font.family: pane.app.fontFamily
        font.pixelSize: Style.font.bodySmall
        wrapMode: Text.WordWrap
        visible: pane.app.usbEndpoints.length === 0
      }

      Repeater {
        model: pane.app.usbEndpoints
        delegate: Rectangle {
          required property var modelData
          width: pane.width
          height: usbCol.implicitHeight + Style.space(12)
          radius: Style.cornerRadius
          color: Util.alpha(pane.app.foreground, 0.03)
          border.width: Math.max(1, Style.normalBorderWidth)
          border.color: modelData.state === "device"
            ? Util.alpha(pane.app.foreground, 0.14)
            : Util.alpha(pane.app.urgentColor, 0.32)

          Column {
            id: usbCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.leftMargin: Style.space(8)
            anchors.rightMargin: Style.space(8)
            anchors.topMargin: Style.space(6)
            spacing: Style.space(4)

            RowLayout {
              width: parent.width
              spacing: Style.space(6)
              Text {
                textFormat: Text.PlainText
                text: "󰄜"
                color: modelData.state === "device" ? pane.app.foreground : pane.app.muted
                font.family: pane.app.fontFamily
                font.pixelSize: Style.font.title
              }
              Column {
                Layout.fillWidth: true
                spacing: 0
                Text {
                  width: parent.width
                  textFormat: Text.PlainText
                  text: pane.app.customNameFor(modelData.serial) ||
                    Model.clean(modelData.model || modelData.serial, 40)
                  color: pane.app.foreground
                  font.family: pane.app.fontFamily
                  font.pixelSize: Style.font.body
                  elide: Text.ElideRight
                }
                Text {
                  width: parent.width
                  textFormat: Text.PlainText
                  text: Model.clean(modelData.serial, 42) + " · " + modelData.state
                  color: modelData.state === "device" ? pane.app.muted : pane.app.urgentColor
                  font.family: pane.app.fontFamily
                  font.pixelSize: Style.font.caption
                  elide: Text.ElideRight
                }
              }
              Text {
                visible: modelData.serial === pane.app.serial
                textFormat: Text.PlainText
                text: strings.t("devices.active")
                color: Commons.Color.accent
                font.family: pane.app.fontFamily
                font.pixelSize: Style.font.caption
              }
              AppButton {
                visible: modelData.state === "device" && modelData.serial !== pane.app.serial
                small: true
                text: strings.t("devices.use")
                foregroundOverride: pane.app.foreground
                onClicked: pane.app.useEndpoint(modelData.serial)
              }
            }

            Text {
              width: parent.width
              textFormat: Text.PlainText
              visible: modelData.state === "unauthorized"
              text: strings.t("phone.waiting_hint")
              color: pane.app.muted
              font.family: pane.app.fontFamily
              font.pixelSize: Style.font.bodySmall
              wrapMode: Text.WordWrap
            }
            Text {
              width: parent.width
              textFormat: Text.PlainText
              visible: modelData.state === "offline"
              text: strings.t("phone.adb_offline_hint")
              color: pane.app.muted
              font.family: pane.app.fontFamily
              font.pixelSize: Style.font.bodySmall
              wrapMode: Text.WordWrap
            }
            Flow {
              width: parent.width
              spacing: Style.space(5)
              visible: modelData.state !== "device"
              AppButton {
                small: true
                text: strings.t("phone.check_again")
                foregroundOverride: pane.app.foreground
                onClicked: pane.app.refreshEverything()
              }
              AppButton {
                visible: pane.app.otgDeviceSerial() !== "" && modelData.state === "unauthorized"
                small: true
                text: strings.t("phone.otg_keyboard")
                foregroundOverride: pane.app.foreground
                onClicked: pane.app.toggleOtg()
              }
            }
          }
        }
      }

      Column {
        width: parent.width
        spacing: Style.space(4)
        visible: pane.app.knownUsbDevices.length > 0

        PanelSectionHeader {
          width: parent.width
          text: strings.t("phone.saved_usb")
          foreground: pane.app.foreground
          fontFamily: pane.app.fontFamily
        }
        Repeater {
          model: pane.app.knownUsbDevices
          delegate: RowLayout {
            required property var modelData
            width: pane.width
            spacing: Style.space(8)
            Text {
              textFormat: Text.PlainText
              text: "󰄜"
              color: pane.app.muted
              font.family: pane.app.fontFamily
              font.pixelSize: Style.font.title
            }
            Column {
              Layout.fillWidth: true
              spacing: 0
              Text {
                width: parent.width
                textFormat: Text.PlainText
                text: Model.clean(modelData.label, 40)
                color: pane.app.foreground
                font.family: pane.app.fontFamily
                font.pixelSize: Style.font.body
                elide: Text.ElideRight
              }
              Text {
                width: parent.width
                textFormat: Text.PlainText
                text: strings.t("phone.usb_only_plug")
                color: pane.app.muted
                font.family: pane.app.fontFamily
                font.pixelSize: Style.font.caption
              }
            }
            PanelActionButton {
              iconText: "󰅖"
              foreground: pane.app.dim
              hoverColor: pane.app.urgentColor
              fontSize: Style.font.body
              size: Style.space(24)
              tooltipText: strings.t("devices.forget")
              onClicked: pane.app.forgetDevice(modelData.id)
            }
          }
        }
      }
    }

    // Utility bar pinned inside Connect mode
    Flow {
      width: parent.width
      spacing: Style.space(5)

      AppButton {
        small: true
        tone: pane.app.usbDevice !== "" ? "accent" : "normal"
        enabled: pane.app.usbDevice !== ""
        text: strings.t("wireless.enable")
        foregroundOverride: pane.app.foreground
        onClicked: pane.app.enableWireless()
      }
      AppButton {
        small: true
        text: strings.t("adb.restart")
        foregroundOverride: pane.app.foreground
        onClicked: pane.app.killServer()
      }
      AppButton {
        small: true
        text: strings.t("action.pause_plugin")
        foregroundOverride: pane.app.foreground
        onClicked: pane.app.pausePlugin()
      }
    }
  }
}
