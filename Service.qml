import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import "Model.js" as Model

// Background state for the Android panel: polls `adb devices -l`, loads the
// selected phone's model and battery while it is ready, and probes optional
// capabilities (scrcpy, tailscale, v4l2loopback, USB tether support). Owned by
// Panel.qml as a child Item — not registered in shell.json.
Item {
  id: root

  property var settings: ({})
  property string preferredSerial: ""

  readonly property int refreshIntervalSec: intSetting("refreshIntervalSec", 5, 2, 60)

  property bool adbMissing: false
  property var deviceList: []
  property string serial: ""
  property string deviceState: ""
  property string deviceModel: ""
  property int battery: -1
  property bool charging: false
  property bool connected: serial !== "" && deviceState === "device"

  property bool scrcpyAvailable: false
  property bool tailscaleAvailable: false
  property bool v4l2Loaded: false
  property string v4l2Device: ""
  property string v4l2Label: ""
  property var v4l2Devices: []
  readonly property bool v4l2Available: v4l2Loaded && v4l2Device !== ""
  property bool tetherSupported: false
  property string usbFunctions: ""
  readonly property bool tetherOn: Model.tetherActive(usbFunctions)

  property bool probingCaps: false
  property bool paused: false

  // Phone camera capability for the scrcpy virtual webcam.
  property bool cameraProbed: false
  property int cameraSdk: 0
  property int cameraCount: -1
  readonly property bool cameraAvailable: cameraProbed ? (cameraSdk >= 31 && cameraCount > 0) : true
  readonly property string cameraIssue: !cameraProbed ? "" : (cameraSdk < 31 ? "android" : (cameraCount <= 0 ? "none" : ""))

  // Endpoint serial -> canonical hardware id (ro.serialno), probed for every
  // ready endpoint so USB / Wi-Fi / Tailscale aliases merge into one device.
  property var identityCache: ({})
  property var identityQueue: []

  // LAN wireless-debugging services from `adb mdns services`.
  property var mdnsServices: []
  property bool mdnsProbed: false

  // Collector output kept on the root so onExited can read it reliably even if
  // the stream-finish callback runs after exit.
  property string _devicesOut: ""

  function setting(name, fallback) {
    var value = settings ? settings[name] : undefined
    return value === undefined || value === null ? fallback : value
  }

  function intSetting(name, fallback, min, max) {
    var n = parseInt(String(setting(name, fallback)), 10)
    if (!isFinite(n)) n = fallback
    if (n < min) n = min
    if (n > max) n = max
    return n
  }

  function refresh() {
    if (paused) return
    if (!whichAdb.running) whichAdb.running = true
  }

  function refreshAll() {
    if (paused) return
    refresh()
    if (connected) {
      loadModel(true)
      loadBattery()
      probeTether()
      loadCameraInfo()
    }
    probeCapabilities()
    probeLoopback()
    probeMdns()
  }

  function stop() {
    var procs = [whichAdb, devicesProc, identityProc, modelProc, batteryProc, cameraProc, tetherProbe, tetherFns,
      scrcpyWhich, tailscaleWhich, loopbackProc, mdnsProc]
    for (var i = 0; i < procs.length; i++) {
      try { procs[i].running = false } catch (e) {}
    }
    pollTimer.running = false
  }

  function pause() {
    if (paused) return
    paused = true
    stop()
  }

  function resume() {
    if (!paused) return
    paused = false
    pollTimer.running = true
    refreshAll()
  }

  Component.onCompleted: {
    refresh()
    probeCapabilities()
    probeLoopback()
  }

  Timer {
    id: pollTimer
    interval: root.refreshIntervalSec * 1000
    repeat: true
    running: true
    onTriggered: root.refresh()
  }

  // ---- adb devices ----------------------------------------------------------

  Process {
    id: whichAdb
    command: ["which", "adb"]
    stdout: StdioCollector { waitForEnd: true }
    stderr: StdioCollector { waitForEnd: true }
    onExited: function(code) {
      root.adbMissing = code !== 0
      if (code !== 0) {
        root._applyMissing()
        return
      }
      if (!devicesProc.running) devicesProc.running = true
    }
  }

  Process {
    id: devicesProc
    command: ["adb", "devices", "-l"]
    stdout: StdioCollector {
      id: devicesOut
      waitForEnd: true
      onStreamFinished: root._devicesOut = String(text || "")
    }
    stderr: StdioCollector { waitForEnd: true }
    onExited: function(code) {
      if (code !== 0) {
        root.adbMissing = true
        root._applyMissing()
        return
      }
      root.adbMissing = false
      var text = String(devicesOut.text || root._devicesOut || "")
      root._devicesOut = ""
      root._applyList(Model.devices(text))
    }
  }

  function _applyMissing() {
    if (serial !== "" || deviceList.length > 0) {
      deviceList = []
      serial = ""
      deviceState = ""
      deviceModel = ""
      battery = -1
      charging = false
      tetherSupported = false
      usbFunctions = ""
    }
  }

  function _applyList(list) {
    root.deviceList = list
    probeIdentities(list)
    var pick = Model.pickDevice(list, root.preferredSerial, root.serial)
    var nextSerial = pick ? pick.serial : ""
    var nextState = pick ? pick.state : ""
    var prev = root.serial
    var prevState = root.deviceState
    root.serial = nextSerial
    root.deviceState = nextState
    if (nextSerial !== prev) {
      root.deviceModel = ""
      root.battery = -1
      root.charging = false
      root.tetherSupported = false
      root.usbFunctions = ""
      root.cameraProbed = false
      root.cameraSdk = 0
      root.cameraCount = -1
      if (nextState === "device") {
        loadModel(true)
        loadBattery()
        probeTether()
        loadCameraInfo()
      }
    } else if (nextState === "device") {
      if (prevState !== "device" || root.deviceModel === "") loadModel(true)
      if (root.battery < 0) loadBattery()
      if (root.usbFunctions === "" && !tetherProbe.running && !tetherFns.running) probeTether()
    }
  }

  // ---- LAN mDNS discovery ---------------------------------------------------

  function probeMdns() {
    if (root.adbMissing || mdnsProc.running) return
    mdnsProc.running = true
  }

  Process {
    id: mdnsProc
    command: ["adb", "mdns", "services"]
    stdout: StdioCollector { id: mdnsOut; waitForEnd: true }
    stderr: StdioCollector { waitForEnd: true }
    onExited: function(code) {
      root.mdnsProbed = true
      root.mdnsServices = code === 0 ? Model.mdnsServices(mdnsOut.text) : []
    }
  }

  // ---- physical identity ----------------------------------------------------

  function probeIdentities(list) {
    var present = {}
    var q = []
    for (var i = 0; i < list.length; i++) {
      var d = list[i]
      if (!d || d.state !== "device") continue
      present[d.serial] = true
      if (!root.identityCache[d.serial] && root.identityQueue.indexOf(d.serial) < 0) q.push(d.serial)
    }
    // Drop cached ids for endpoints that are no longer ready so a later
    // reconnect re-verifies the physical device (IP addresses can be reused).
    var changed = false
    var next = {}
    for (var k in root.identityCache) {
      if (present[k]) next[k] = root.identityCache[k]
      else changed = true
    }
    if (changed) root.identityCache = next
    if (q.length > 0) {
      root.identityQueue = root.identityQueue.concat(q)
      pumpIdentity()
    }
  }

  function pumpIdentity() {
    if (identityProc.running) return
    var q = root.identityQueue.slice()
    while (q.length > 0) {
      var ep = q.shift()
      root.identityQueue = q
      var ready = false
      var list = root.deviceList || []
      for (var i = 0; i < list.length; i++)
        if (list[i] && list[i].serial === ep && list[i].state === "device") ready = true
      if (!ready || root.identityCache[ep]) continue
      identityProc.endpoint = ep
      identityProc.command = ["adb", "-s", ep, "shell", "getprop", "ro.serialno"]
      identityProc.running = true
      return
    }
  }

  Process {
    id: identityProc
    property string endpoint: ""
    command: endpoint !== "" ? ["adb", "-s", endpoint, "shell", "getprop", "ro.serialno"] : []
    stdout: StdioCollector { id: identityOut; waitForEnd: true }
    stderr: StdioCollector { waitForEnd: true }
    onExited: function(code) {
      var ep = identityProc.endpoint
      var id = code === 0 ? String(identityOut.text || "").trim() : ""
      if (id === "" || id.length > 80 || /[\s\u0000-\u001f]/.test(id)) id = ep
      if (ep !== "") {
        var next = Object.assign({}, root.identityCache)
        next[ep] = id
        root.identityCache = next
      }
      Qt.callLater(root.pumpIdentity)
    }
  }

  // ---- phone details --------------------------------------------------------

  function loadModel(force) {
    if (!connected || modelProc.running) return
    if (!force && deviceModel !== "") return
    modelProc.running = true
  }

  Process {
    id: modelProc
    command: root.connected ? ["adb", "-s", root.serial, "shell", "getprop", "ro.product.model"] : []
    stdout: StdioCollector { id: modelOut; waitForEnd: true }
    stderr: StdioCollector { waitForEnd: true }
    onExited: function(code) {
      if (code !== 0 || !root.connected) return
      var text = String(modelOut.text || "").trim()
      if (text !== "") root.deviceModel = Model.clean(text, 40)
    }
  }

  function loadBattery() {
    if (!connected || batteryProc.running) return
    batteryProc.running = true
  }

  Process {
    id: batteryProc
    command: root.connected ? ["adb", "-s", root.serial, "shell", "dumpsys", "battery"] : []
    stdout: StdioCollector { id: batteryOut; waitForEnd: true }
    stderr: StdioCollector { waitForEnd: true }
    onExited: function(code) {
      if (code !== 0 || !root.connected) return
      var text = String(batteryOut.text || "")
      if (text === "") return
      var info = Model.batteryInfo(text)
      if (info.level >= 0) {
        root.battery = info.level
        root.charging = info.charging
      }
    }
  }

  function loadCameraInfo() {
    if (!connected || cameraProc.running) return
    cameraProc.running = true
  }

  Process {
    id: cameraProc
    command: root.connected ? ["adb", "-s", root.serial, "shell", "sh", "-c", Model.shQuote(Model.CAMERA_PROBE)] : []
    stdout: StdioCollector { id: cameraOut; waitForEnd: true }
    stderr: StdioCollector { waitForEnd: true }
    onExited: function(code) {
      if (code !== 0 || !root.connected) return
      var info = Model.parseCameraProbe(cameraOut.text)
      root.cameraSdk = info.sdk
      root.cameraCount = info.cameras
      root.cameraProbed = true
    }
  }

  // ---- tether support -------------------------------------------------------

  function probeTether() {
    if (!connected) { tetherSupported = false; usbFunctions = ""; return }
    if (tetherProbe.running) return
    tetherProbe.running = true
  }

  Process {
    id: tetherProbe
    command: root.connected ? ["adb", "-s", root.serial, "shell", "svc", "usb"] : []
    stdout: StdioCollector { id: tetherOut; waitForEnd: true }
    stderr: StdioCollector { waitForEnd: true }
    onExited: function(code) {
      var text = String(tetherOut.text || "")
      if (code !== 0 || !root.connected) return
      var supported = Model.supportsUsbTether(text)
      root.tetherSupported = supported
      if (supported) root.refreshTetherState()
      else root.usbFunctions = ""
    }
  }

  function refreshTetherState() {
    if (!connected || !tetherSupported || tetherFns.running) return
    tetherFns.running = true
  }

  Process {
    id: tetherFns
    command: root.connected ? ["adb", "-s", root.serial, "shell", "svc", "usb", "getFunctions"] : []
    stdout: StdioCollector { id: tetherFnsOut; waitForEnd: true }
    stderr: StdioCollector { waitForEnd: true }
    onExited: function(code) {
      if (code !== 0 || !root.connected) return
      var text = String(tetherFnsOut.text || "")
      if (text !== "") root.usbFunctions = Model.usbFunctions(text)
    }
  }

  // ---- capability probes ----------------------------------------------------

  function probeCapabilities() {
    if (!scrcpyWhich.running) scrcpyWhich.running = true
    if (!tailscaleWhich.running) tailscaleWhich.running = true
    root.probingCaps = scrcpyWhich.running || tailscaleWhich.running
  }

  Process {
    id: scrcpyWhich
    command: ["which", "scrcpy"]
    stdout: StdioCollector { waitForEnd: true }
    stderr: StdioCollector { waitForEnd: true }
    onExited: function(code) {
      root.scrcpyAvailable = code === 0
      root.probingCaps = scrcpyWhich.running || tailscaleWhich.running
    }
  }

  Process {
    id: tailscaleWhich
    command: ["which", "tailscale"]
    stdout: StdioCollector { waitForEnd: true }
    stderr: StdioCollector { waitForEnd: true }
    onExited: function(code) {
      root.tailscaleAvailable = code === 0
      root.probingCaps = scrcpyWhich.running || tailscaleWhich.running
    }
  }

  // ---- v4l2loopback ---------------------------------------------------------

  function probeLoopback() {
    if (loopbackProc.running) return
    loopbackProc.running = true
  }

  Process {
    id: loopbackProc
    command: ["sh", "-c", Model.LOOPBACK_PROBE]
    stdout: StdioCollector { id: loopbackOut; waitForEnd: true }
    stderr: StdioCollector { waitForEnd: true }
    onExited: function(code) {
      var p = Model.parseLoopback(String(loopbackOut.text || ""))
      root.v4l2Loaded = p.loaded
      root.v4l2Device = p.device
      root.v4l2Label = p.label
    }
  }
}
