import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

// Android bar widget: one panel for connection, files, media and device
// tools over adb / scrcpy, reached over USB, Wi-Fi or Tailscale.
//
// Everything is argv-based (no shell for adb/scrcpy), text from the phone is
// only ever shown as plain text, and saved state lives inline in this
// widget's shell.json entry.
Panel {
  id: root
  moduleName: "right9code.android"
  ipcTarget: "right9code.android"

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  readonly property string home: Quickshell.env("HOME") || ""
  readonly property color foreground: bar ? bar.foreground : Commons.Color.foreground
  readonly property color urgentColor: bar ? bar.urgent : Commons.Color.urgent
  readonly property color accentColor: Commons.Color.accent
  readonly property color dim: Qt.darker(foreground, 1.45)
  readonly property color muted: Qt.darker(foreground, 1.75)
  readonly property string fontFamily: bar ? bar.fontFamily : Style.font.family
  readonly property string downloads: home + "/Downloads"

  // ---- background service ---------------------------------------------------
  Service {
    id: backend
    settings: root.settings
    preferredSerial: root.preferredSerial
  }

  property string preferredSerial: ""
  readonly property bool connected: backend.connected
  readonly property string serial: backend.serial
  readonly property string deviceState: backend.deviceState
  readonly property bool adbMissing: backend.adbMissing
  readonly property var deviceList: backend.deviceList
  readonly property string deviceModel: backend.deviceModel
  readonly property int battery: backend.battery
  readonly property bool charging: backend.charging
  readonly property bool scrcpyAvailable: backend.scrcpyAvailable
  readonly property bool tailscaleAvailable: backend.tailscaleAvailable
  readonly property bool webcamLoaded: backend.v4l2Loaded
  readonly property bool webcamAvailable: backend.v4l2Available
  readonly property bool cameraProbed: backend.cameraProbed
  readonly property bool cameraAvailable: backend.cameraAvailable
  readonly property string cameraIssue: backend.cameraIssue
  readonly property bool paused: backend.paused
  readonly property var webcamDevices: backend.v4l2Devices || []
  property string webcamSinkDevice: ""
  readonly property string webcamDisplayDevice: {
    var list = webcamDevices
    if (webcamSinkDevice !== "") {
      for (var i = 0; i < list.length; i++) if (list[i].device === webcamSinkDevice) return webcamSinkDevice
    }
    if (list.length > 0) return list[0].device
    return backend.v4l2Device || "/dev/video2"
  }
  readonly property string webcamDisplayLabel: {
    var list = webcamDevices
    var dev = webcamDisplayDevice
    for (var i = 0; i < list.length; i++) if (list[i].device === dev) return list[i].label
    return backend.v4l2Label || "PhoneWebcam"
  }
  readonly property bool tetherSupported: backend.tetherSupported
  readonly property bool tetherOn: backend.tetherOn
  readonly property int refreshIntervalSec: backend.refreshIntervalSec
  readonly property var mdnsServices: backend.mdnsServices || []
  readonly property bool mdnsProbed: backend.mdnsProbed
  readonly property var mdnsConnectServices: {
    var out = []
    var list = backend.mdnsServices || []
    for (var i = 0; i < list.length; i++)
      if (list[i].kind === "connect" || list[i].kind === "legacy") out.push(list[i])
    return out
  }
  readonly property var mdnsPairingServices: {
    var out = []
    var list = backend.mdnsServices || []
    for (var i = 0; i < list.length; i++)
      if (list[i].kind === "pairing") out.push(list[i])
    return out
  }

  readonly property string usbDevice: {
    for (var i = 0; i < deviceList.length; i++)
      if (deviceList[i].state === "device" && !Model.isTcpSerial(deviceList[i].serial)) return deviceList[i].serial
    return ""
  }
  readonly property string tcpDevice: {
    for (var i = 0; i < deviceList.length; i++)
      if (deviceList[i].state === "device" && Model.isTcpSerial(deviceList[i].serial)) return deviceList[i].serial
    return ""
  }

  // ---- inline saved state ---------------------------------------------------
  property var saved: Model.emptyState()
  property bool savedLoaded: false

  readonly property var identityCache: backend.identityCache || ({})

  function deviceIdFor(s) {
    if (!s) return ""
    if (identityCache[s]) return identityCache[s]
    if (saved.endpointIndex && saved.endpointIndex[s]) return saved.endpointIndex[s]
    return s
  }

  function customNameFor(s) {
    if (!s) return ""
    var id = deviceIdFor(s)
    var rec = saved.devices && saved.devices[id]
    if (rec && rec.customName) return rec.customName
    if (saved.names) return saved.names[id] || saved.names[s] || ""
    return ""
  }

  function folderFor(s) {
    if (!s) return ""
    var id = deviceIdFor(s)
    var rec = saved.devices && saved.devices[id]
    if (rec && rec.lastFolder) return rec.lastFolder
    if (saved.folders) return saved.folders[id] || saved.folders[s] || ""
    return ""
  }

  readonly property string customName: serial ? customNameFor(serial) : ""
  readonly property string displayName: customName || Model.clean(deviceModel || serial, 40) || "Android"
  readonly property string activeDeviceId: serial ? deviceIdFor(serial) : ""

  function loadSaved() {
    if (savedLoaded) return
    // Wait until the shell has handed this widget its saved settings.
    if (!root.settings || (Object.keys(root.settings).length === 0 && root.settings.state === undefined)) return
    savedLoaded = true
    var legacy = setting("state", "")
    var hasInline = Array.isArray(root.settings.history) || (root.settings.last && typeof root.settings.last === "object") ||
      (root.settings.folders && typeof root.settings.folders === "object") ||
      (root.settings.names && typeof root.settings.names === "object") ||
      (root.settings.devices && typeof root.settings.devices === "object") ||
      (root.settings.endpointIndex && typeof root.settings.endpointIndex === "object") ||
      typeof root.settings.lastActiveDeviceId === "string"
    saved = Model.stateFromSettings(root.settings, legacy)
    // Restore the last active device's preferred endpoint as the first pick.
    if (root.preferredSerial === "" && saved.lastActiveDeviceId) {
      var rec = saved.devices[saved.lastActiveDeviceId]
      var eps = rec && rec.endpoints ? rec.endpoints : {}
      var ep = ""
      if (rec && rec.preferredTransport && eps[rec.preferredTransport]) ep = eps[rec.preferredTransport]
      if (!ep) ep = eps.usb || eps.wifi || eps.tailscale || ""
      if (!ep) ep = saved.lastActiveDeviceId
      root.preferredSerial = ep
    }
    if (!hasInline) persistSaved()
    syncIdentities()
  }

  function persistSaved() {
    var entry = { id: root.moduleName }
    for (var key in root.settings) {
      if (key === "id" || key === "state") continue
      entry[key] = root.settings[key]
    }
    entry.history = saved.history
    entry.last = saved.last
    entry.folders = saved.folders
    entry.names = saved.names
    entry.devices = saved.devices
    entry.endpointIndex = saved.endpointIndex
    entry.lastActiveDeviceId = saved.lastActiveDeviceId
    root.settings = entry
    if (root.bar && root.bar.shell && typeof root.bar.shell.updateEntryInline === "function")
      root.bar.shell.updateEntryInline(root.moduleName, entry)
  }

  function updateSaved(patch) {
    var next = Object.assign({}, saved)
    for (var k in patch) next[k] = patch[k]
    saved = next
    persistSaved()
  }

  // Merge freshly probed endpoint identities into saved device records.
  function syncIdentities() {
    if (!savedLoaded) return
    var cache = backend.identityCache || ({})
    var list = backend.deviceList || []
    var devices = Object.assign({}, saved.devices || ({}))
    var endpointIndex = Object.assign({}, saved.endpointIndex || ({}))
    var names = Object.assign({}, saved.names || ({}))
    var folders = Object.assign({}, saved.folders || ({}))
    var changed = false
    for (var i = 0; i < list.length; i++) {
      var d = list[i]
      if (!d || d.state !== "device") continue
      var ep = d.serial
      var id = cache[ep]
      if (!id) continue
      if (endpointIndex[ep] !== id) { endpointIndex[ep] = id; changed = true }
      var tr = Model.transportOf(ep)
      var rec = Object.assign({}, devices[id] || ({}))
      var eps = Object.assign({}, rec.endpoints || ({}))
      if (eps[tr] !== ep) { eps[tr] = ep; rec.endpoints = eps; changed = true }
      else if (!rec.endpoints) { rec.endpoints = eps; changed = true }
      if (!rec.customName && names[ep]) { rec.customName = names[ep]; delete names[ep]; changed = true }
      if (!rec.customName && names[id]) { rec.customName = names[id]; delete names[id]; changed = true }
      if (!rec.lastFolder && folders[ep]) { rec.lastFolder = folders[ep]; delete folders[ep]; changed = true }
      if (!rec.lastFolder && folders[id]) { rec.lastFolder = folders[id]; delete folders[id]; changed = true }
      if (d.model && !rec.model) { rec.model = Model.clean(d.model, 40); changed = true }
      // Merge a provisional record created before the canonical id was known.
      if (ep !== id && devices[ep]) {
        var old = devices[ep]
        if (!rec.customName && old.customName) rec.customName = old.customName
        if (!rec.lastFolder && old.lastFolder) rec.lastFolder = old.lastFolder
        if (!rec.preferredTransport && old.preferredTransport) rec.preferredTransport = old.preferredTransport
        if (!rec.model && old.model) rec.model = old.model
        delete devices[ep]
        changed = true
      }
      if (root.serial === ep && rec.preferredTransport !== tr) { rec.preferredTransport = tr; changed = true }
      if (JSON.stringify(devices[id] || null) !== JSON.stringify(rec)) {
        devices[id] = rec
        changed = true
      }
    }
    if (changed) {
      saved = Object.assign({}, saved, {
        devices: devices,
        endpointIndex: endpointIndex,
        names: names,
        folders: folders,
      })
      persistSaved()
    }
  }

  function remember(addr, tr) {
    var t = tr || Model.transportOf(addr)
    var last = Object.assign({}, saved.last)
    last[t] = addr
    updateSaved({ history: Model.addRecent(saved.history, addr, t), last: last })
  }

  function forget(addr) {
    updateSaved({ history: Model.removeRecent(saved.history, addr) })
    setNotice(strings.t("notice.forgotten").arg(Model.clean(addr, 50)), false)
  }

  function rememberFolder(p) {
    if (!serial) return
    var id = deviceIdFor(serial)
    var tr = Model.transportOf(serial)
    var devices = Object.assign({}, saved.devices || ({}))
    var rec = Object.assign({}, devices[id] || ({}))
    var eps = Object.assign({}, rec.endpoints || ({}))
    eps[tr] = serial
    rec.endpoints = eps
    rec.lastFolder = p
    devices[id] = rec
    var folders = Object.assign({}, saved.folders || ({}))
    folders[serial] = p
    folders[id] = p
    updateSaved({ devices: devices, folders: folders })
  }

  function renameCurrent(name) {
    if (!connected) return
    var text = Model.clean(name, 40)
    var id = deviceIdFor(serial)
    var devices = Object.assign({}, saved.devices || ({}))
    var rec = Object.assign({}, devices[id] || ({}))
    if (text === "") delete rec.customName
    else rec.customName = text
    devices[id] = rec
    var names = Object.assign({}, saved.names || ({}))
    if (text === "") { delete names[serial]; delete names[id] }
    else { names[serial] = text; names[id] = text }
    updateSaved({ devices: devices, names: names })
    setNotice(strings.t("notice.renamed"), false)
  }

  // ---- merged logical devices ----------------------------------------------
  property bool switcherOpen: false

  function transportRank(serial) {
    var t = Model.transportOf(serial)
    return t === "usb" ? 0 : t === "wifi" ? 1 : 2
  }

  function primaryEndpointFor(group) {
    if (!group || !group.endpoints) return ""
    var ready = []
    for (var i = 0; i < group.endpoints.length; i++) {
      var ep = group.endpoints[i]
      if (ep && ep.state === "device") ready.push(ep.serial)
    }
    if (ready.length === 0) return ""
    var rec = saved.devices && saved.devices[group.id]
    var pref = rec && rec.preferredTransport ? rec.preferredTransport : ""
    if (pref) {
      for (var p = 0; p < ready.length; p++)
        if (Model.transportOf(ready[p]) === pref) return ready[p]
    }
    ready.sort(function(a, b) { return transportRank(a) - transportRank(b) })
    return ready[0]
  }

  readonly property var mergedDevices: {
    var list = backend.deviceList || []
    var cache = backend.identityCache || ({})
    var idx = saved.endpointIndex || ({})
    var devs = saved.devices || ({})
    var map = ({})
    var order = []
    for (var i = 0; i < list.length; i++) {
      var d = list[i]
      if (!d || !d.serial) continue
      var id = cache[d.serial] || idx[d.serial] || ""
      if (!id) id = Model.isTcpSerial(d.serial) ? "ep:" + d.serial : d.serial
      var g = map[id]
      if (!g) {
        g = { id: id, endpoints: [], label: "", ready: false, readyCount: 0, active: false, primary: "" }
        map[id] = g
        order.push(id)
      }
      g.endpoints.push(d)
    }
    var out = []
    for (var j = 0; j < order.length; j++) {
      var group = map[order[j]]
      var rec = devs[group.id] || ({})
      var model = ""
      for (var e = 0; e < group.endpoints.length; e++) {
        var ed = group.endpoints[e]
        if (ed.state === "device") group.readyCount++
        if (ed.model) model = ed.model
        if (ed.serial === backend.serial) group.active = true
      }
      group.ready = group.readyCount > 0
      group.primary = primaryEndpointFor(group)
      var first = group.endpoints[0]
      group.label = rec.customName || customNameFor(first.serial) ||
        Model.clean(model || first.model || first.serial, 40)
      out.push(group)
    }
    out.sort(function(a, b) {
      if (a.active !== b.active) return a.active ? -1 : 1
      if (a.ready !== b.ready) return a.ready ? -1 : 1
      return a.label.toLowerCase() < b.label.toLowerCase() ? -1 : 1
    })
    return out
  }

  readonly property var readyDevices: {
    var out = []
    var list = mergedDevices || []
    for (var i = 0; i < list.length; i++) if (list[i].ready) out.push(list[i])
    return out
  }

  readonly property var knownDevices: {
    var out = []
    var devs = saved.devices || ({})
    var attached = ({})
    var list = mergedDevices || []
    for (var i = 0; i < list.length; i++) attached[list[i].id] = true
    for (var id in devs) {
      if (attached[id]) continue
      var rec = devs[id] || ({})
      var eps = rec.endpoints || ({})
      var endpoints = []
      var transports = ["usb", "wifi", "tailscale"]
      for (var t = 0; t < transports.length; t++) {
        var ep = eps[transports[t]]
        if (ep) endpoints.push({ serial: ep, transport: transports[t] })
      }
      if (endpoints.length === 0) continue
      out.push({
        id: id,
        label: rec.customName || Model.clean(rec.model || endpoints[0].serial, 40),
        endpoints: endpoints,
        preferredTransport: rec.preferredTransport || "",
        hasNetwork: endpoints.some(function(e) { return Model.isTcpSerial(e.serial) }),
      })
    }
    out.sort(function(a, b) { return a.label.toLowerCase() < b.label.toLowerCase() ? -1 : 1 })
    return out
  }

  readonly property var attentionEndpoints: {
    var out = []
    var list = backend.deviceList || []
    for (var i = 0; i < list.length; i++) {
      var d = list[i]
      if (!d || !d.serial || d.state === "device") continue
      out.push({
        serial: d.serial,
        state: d.state,
        tcp: Model.isTcpSerial(d.serial),
        label: customNameFor(d.serial) || Model.clean(d.model || d.serial, 40),
      })
    }
    return out
  }

  readonly property bool attachedNeedsAttention: attentionEndpoints.length > 0

  readonly property var knownWirelessDevices: {
    var out = []
    var list = knownDevices || []
    for (var i = 0; i < list.length; i++) if (list[i].hasNetwork) out.push(list[i])
    return out
  }

  readonly property var knownUsbDevices: {
    var out = []
    var list = knownDevices || []
    for (var i = 0; i < list.length; i++) if (!list[i].hasNetwork) out.push(list[i])
    return out
  }

  readonly property var otherReadyDevices: {
    var out = []
    var list = mergedDevices || []
    for (var i = 0; i < list.length; i++) if (list[i].ready && !list[i].active) out.push(list[i])
    return out
  }

  readonly property var activeDeviceGroup: {
    var list = mergedDevices || []
    for (var i = 0; i < list.length; i++) if (list[i].active) return list[i]
    return null
  }

  readonly property var usbEndpoints: {
    var out = []
    var list = backend.deviceList || []
    for (var i = 0; i < list.length; i++) {
      var d = list[i]
      if (d && d.serial && !Model.isTcpSerial(d.serial)) out.push(d)
    }
    return out
  }

  function sessionSummaryForDevice(id) {
    var parts = []
    var list = sessions || []
    for (var i = 0; i < list.length; i++) {
      if (list[i] && list[i].deviceId === id) parts.push(modeLabel(list[i].mode))
    }
    return parts.join(" · ")
  }

  function knownEndpointsText(group) {
    if (!group || !group.endpoints) return ""
    var parts = []
    for (var i = 0; i < group.endpoints.length; i++) {
      var e = group.endpoints[i]
      if (e && Model.isTcpSerial(e.serial)) parts.push(Model.transportName(e.serial) + " " + e.serial)
    }
    return Model.clean(parts.join(" · "), 52)
  }

  function endpointErrorMatches(group, address) {
    if (!group || !group.endpoints || !address) return false
    for (var i = 0; i < group.endpoints.length; i++)
      if (group.endpoints[i] && group.endpoints[i].serial === address) return true
    return false
  }

  function forgetDevice(id) {
    if (!id) return
    var devices = Object.assign({}, saved.devices || ({}))
    var idx = Object.assign({}, saved.endpointIndex || ({}))
    var removed = ({})
    var rec = devices[id]
    if (rec && rec.endpoints) {
      for (var tr in rec.endpoints) removed[rec.endpoints[tr]] = true
    }
    delete devices[id]
    for (var k in idx) if (idx[k] === id || removed[k]) delete idx[k]
    var history = (saved.history || []).filter(function(h) { return !removed[h.a] })
    var last = Object.assign({}, saved.last || ({}))
    for (var lt in last) if (removed[last[lt]]) delete last[lt]
    var names = Object.assign({}, saved.names || ({}))
    var folders = Object.assign({}, saved.folders || ({}))
    delete names[id]; delete folders[id]
    for (var r in removed) { delete names[r]; delete folders[r] }
    updateSaved({
      devices: devices,
      endpointIndex: idx,
      history: history,
      last: last,
      names: names,
      folders: folders,
      lastActiveDeviceId: saved.lastActiveDeviceId === id ? "" : saved.lastActiveDeviceId,
    })
    setNotice(strings.t("notice.forgotten").arg(Model.clean(rec && rec.customName ? rec.customName : id, 50)), false)
  }

  function connectKnown(group) {
    if (!group || !group.endpoints || group.endpoints.length === 0) return
    var target = ""
    var pref = group.preferredTransport
    for (var i = 0; i < group.endpoints.length; i++) {
      if (pref && group.endpoints[i].transport === pref) { target = group.endpoints[i].serial; break }
    }
    if (!target) target = group.endpoints[0].serial
    if (Model.isTcpSerial(target)) connectTo(target, false)
  }

  function useEndpoint(s) {
    if (!s) return
    var id = deviceIdFor(s)
    var tr = Model.transportOf(s)
    preferredSerial = s
    switcherOpen = false
    var devices = Object.assign({}, saved.devices || ({}))
    var rec = Object.assign({}, devices[id] || ({}))
    var eps = Object.assign({}, rec.endpoints || ({}))
    eps[tr] = s
    rec.endpoints = eps
    rec.preferredTransport = tr
    devices[id] = rec
    updateSaved({ devices: devices, lastActiveDeviceId: id })
    backend.refresh()
  }

  function selectDevice(group) {
    if (!group) return
    var ep = primaryEndpointFor(group)
    if (ep) useEndpoint(ep)
  }

  function cycleDevice(dir) {
    var list = readyDevices
    if (!list || list.length < 2) return
    var idx = 0
    for (var i = 0; i < list.length; i++) if (list[i].active) idx = i
    var next = list[(idx + dir + list.length) % list.length]
    selectDevice(next)
  }

  function recoverySourceForAddress(address) {
    if (!address) return ""
    var id = deviceIdFor(address)
    var list = mergedDevices || []
    for (var i = 0; i < list.length; i++) {
      var group = list[i]
      if (group.id !== id && !(group.endpoints && group.endpoints.some(function(e) { return e.serial === address }))) continue
      for (var j = 0; j < group.endpoints.length; j++) {
        var ep = group.endpoints[j]
        if (!ep || ep.state !== "device" || ep.serial === address) continue
        var tr = Model.transportOf(ep.serial)
        if (tr === "usb" || tr === "wifi") return ep.serial
      }
    }
    return ""
  }

  function recoverClosedPort(address) {
    var source = recoverySourceForAddress(address)
    if (!source) { setNotice(strings.t("error.port_no_usb"), true); return }
    enqueue([{
      cmd: ["adb", "-s", source, "tcpip", "5555"],
      label: strings.t("wireless.busy"),
      done: function(ok, out, err) {
        if (ok) {
          root.connectFailAddr = ""
          root.connectFailRefused = false
          root.setNotice(strings.t("wireless.enabled"), false)
          root.connectTo(address, false)
        } else {
          root.setNotice(Model.errorText(out, err) || strings.t("error.generic"), true)
        }
      }
    }])
  }

  function useDevice(s) {
    useEndpoint(s)
  }

  function deviceSummary(group) {
    if (!group || !group.endpoints) return ""
    var parts = []
    for (var i = 0; i < group.endpoints.length; i++) {
      var ep = group.endpoints[i]
      var t = Model.transportName(ep.serial)
      if (ep.state !== "device") t += " (" + ep.state + ")"
      parts.push(t)
    }
    return parts.join(" · ")
  }

  // ---- feedback -------------------------------------------------------------
  property string notice: ""
  property bool noticeError: false

  function setNotice(text, isError) {
    notice = text || ""
    noticeError = !!isError
    if (notice !== "") noticeTimer.restart()
  }

  Timer {
    id: noticeTimer
    interval: 6000
    onTriggered: root.notice = ""
  }

  Timer {
    id: progressTimer
    interval: 2500
    onTriggered: { root.progressTotal = 0; root.progressDone = 0 }
  }

  // ---- command queues -------------------------------------------------------
  // Control lane: short queries and actions (devices, files listing, tools).
  // Transfer lane: pulls, pushes and APK installs, with its own cancel.
  property var queue: []
  property var transferQueue: []
  property bool controlBusy: false
  property string controlLabel: ""
  property bool transferBusy: false
  property string transferLabel: ""
  readonly property bool busy: controlBusy || transferBusy
  readonly property string busyLabel: transferBusy ? transferLabel : controlLabel

  function enqueue(jobs) {
    if (paused) return
    if (adbMissing && jobs.length > 0) {
      var first = jobs[0]
      if (first && first.cmd && first.cmd[0] === "adb") {
        setNotice(strings.t("error.adb_missing"), true)
        return
      }
    }
    var q = queue.slice()
    for (var i = 0; i < jobs.length; i++) q.push(jobs[i])
    queue = q
    pump()
  }

  function enqueueTransfer(jobs) {
    if (paused) return
    if (adbMissing && jobs.length > 0) {
      setNotice(strings.t("error.adb_missing"), true)
      return
    }
    var q = transferQueue.slice()
    for (var i = 0; i < jobs.length; i++) q.push(jobs[i])
    transferQueue = q
    pumpTransfer()
  }

  function pump() {
    if (workProc.running || queue.length === 0) return
    var q = queue.slice()
    var j = q.shift()
    queue = q
    workProc.job = j
    workProc.out = ""
    workProc.err = ""
    workProc.exited = false
    workProc.streamDone = false
    workProc.errDone = false
    controlBusy = true
    controlLabel = j.label || ""
    workProc.command = j.cmd
    workProc.running = true
  }

  Process {
    id: workProc
    property var job: null
    property string out: ""
    property string err: ""
    property bool exited: false
    property bool streamDone: false
    property bool errDone: false
    property int code: 0
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: { workProc.out = String(text || ""); workProc.streamDone = true; workProc.maybeDone() }
    }
    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: { workProc.err = String(text || ""); workProc.errDone = true; workProc.maybeDone() }
    }
    onExited: function(exitCode) { workProc.code = exitCode; workProc.exited = true; workProc.maybeDone() }
    onRunningChanged: {
      if (running || !job || exited) return
      Qt.callLater(function() {
        if (!workProc.running && workProc.job && !workProc.exited) {
          var j = workProc.job
          workProc.job = null
          root.controlBusy = false
          root.controlLabel = ""
          if (j && typeof j.done === "function") j.done(false, "", "")
          Qt.callLater(root.pump)
        }
      })
    }
    function maybeDone() {
      if (!exited || !streamDone || !errDone) return
      var j = job
      job = null
      root.controlBusy = false
      root.controlLabel = ""
      if (j && typeof j.done === "function") j.done(code === 0, out, err)
      if (j && j.then) root.enqueue(j.then)
      exited = false; streamDone = false; errDone = false
      Qt.callLater(root.pump)
    }
  }

  function pumpTransfer() {
    if (transferProc.running || transferQueue.length === 0) return
    var q = transferQueue.slice()
    var j = q.shift()
    transferQueue = q
    transferProc.job = j
    transferProc.out = ""
    transferProc.err = ""
    transferProc.cancelRequested = false
    transferProc.exited = false
    root.transferBusy = true
    root.transferLabel = j.label || ""
    transferProc.command = j.cmd
    transferProc.running = true
  }

  function cancelTransfer() {
    if (!transferProc.running && transferQueue.length === 0) return
    transferQueue = []
    root.progressTotal = 0
    root.progressDone = 0
    if (transferProc.running) {
      transferProc.cancelRequested = true
      transferProc.job = null
      try {
        if (transferProc.processId) transferProc.signal(15)
        else transferProc.running = false
      } catch (e) { transferProc.running = false }
      root.transferBusy = false
      root.transferLabel = ""
    }
    setNotice(strings.t("notice.transfer_cancelled"), false)
  }

  Process {
    id: transferProc
    property var job: null
    property string out: ""
    property string err: ""
    property bool cancelRequested: false
    property bool exited: false
    stdout: StdioCollector {
      id: transferOut
      waitForEnd: true
      onStreamFinished: { transferProc.out = String(text || "") }
    }
    stderr: StdioCollector {
      id: transferErr
      waitForEnd: true
      onStreamFinished: { transferProc.err = String(text || "") }
    }
    onExited: function(exitCode) {
      exited = true
      var j = job
      job = null
      var cancelled = cancelRequested
      cancelRequested = false
      root.transferBusy = false
      root.transferLabel = ""
      var out = String(transferProc.out || transferOut.text || "")
      var err = String(transferProc.err || transferErr.text || "")
      transferProc.out = ""
      transferProc.err = ""
      if (!cancelled && j) {
        if (typeof j.done === "function") j.done(exitCode === 0, out, err)
        if (j.then && exitCode === 0) root.enqueueTransfer(j.then)
      }
      Qt.callLater(root.pumpTransfer)
    }
    onRunningChanged: {
      if (running || !job || exited) return
      Qt.callLater(function() {
        if (!transferProc.running && transferProc.job && !transferProc.exited) {
          var j = transferProc.job
          transferProc.job = null
          root.transferBusy = false
          root.transferLabel = ""
          if (typeof j.done === "function") j.done(false, "", "")
          Qt.callLater(root.pumpTransfer)
        }
      })
    }
  }

  function adb(args) {
    return ["adb", "-s", serial].concat(args)
  }

  // Scripting hooks: `omarchy-shell right9code.android.files push <path>`
  // uploads a laptop file, `cd <path>` opens a folder, `download <name>`
  // pulls a file to ~/Downloads.
  ShellIpc {
    target: "right9code.android.files"
    function push(p: string): string { root.pickedFile = p; root.upload(); return "ok" }
    function cd(p: string): string { root.navigate(p); return "ok" }
    function download(name: string): string { root.download({ name: name, kind: "file" }); return "ok" }
  }

  ShellIpc {
    target: "right9code.android.control"
    function connect(addr: string): string { root.connectTo(String(addr), false); return "ok" }
    function disconnect(serial: string): string { root.disconnectDevice(String(serial)); return "ok" }
    function pause(): string { root.pausePlugin(); return "ok" }
    function resume(): string { root.resumePlugin(); return "ok" }
    function torch(): string { root.toggleTorch(); return "ok" }
  }

  // ---- connection -----------------------------------------------------------
  property string phoneMode: "devices"
  property string connectTab: "tailscale"
  property bool renamingActive: false
  property string renameDraft: ""
  property string tsHint: ""
  property var tsPeers: []
  property string addr: ""
  property bool reconnectTried: false
  property string connectFailAddr: ""
  property bool connectFailRefused: false
  property string taildropPeerOverride: ""
  property string autoReconnectSuppress: ""

  function setPhoneMode(m) {
    if (paused) return
    phoneMode = m
    if (m === "connect") {
      if (connectTab === "tailscale") detectTailscale()
      else backend.probeMdns()
    }
  }

  function initPhoneMode() {
    var attached = backend.deviceList || []
    var knownWireless = (knownDevices || []).filter(function(g) { return g.hasNetwork })
    phoneMode = (attached.length === 0 && knownWireless.length === 0) ? "connect" : "devices"
    if (phoneMode === "connect") {
      if (connectTab === "tailscale") detectTailscale()
      else backend.probeMdns()
    }
  }

  function setConnectTab(tab) {
    connectTab = tab
    if ((tab === "wifi" || tab === "tailscale") && addr === "") addr = saved.last[tab] || ""
    if (tab === "tailscale") detectTailscale()
    else if (tab === "wifi" || tab === "pair") backend.probeMdns()
  }

  function startRenameActive() {
    if (!connected) return
    renameDraft = customName || ""
    renamingActive = true
  }

  function cancelRenameActive() {
    renamingActive = false
    renameDraft = ""
  }

  function commitRenameActive() {
    if (!renamingActive) return
    var text = renameDraft
    renamingActive = false
    renameCurrent(text)
  }

  function detectTailscale() {
    if (tsProc.running) return
    if (!root.tailscaleAvailable) {
      tsPeers = []
      tsHint = strings.t("tailscale.cli_missing")
      return
    }
    tsHint = strings.t("tailscale.looking")
    tsProc.running = true
  }

  Process {
    id: tsProc
    command: ["tailscale", "status", "--json"]
    property string out: ""
    property string err: ""
    stdout: StdioCollector {
      id: tsOut
      waitForEnd: true
      onStreamFinished: { tsProc.out = String(text || "") }
    }
    stderr: StdioCollector {
      id: tsErr
      waitForEnd: true
      onStreamFinished: { tsProc.err = String(text || "") }
    }
    onExited: function(code) {
      var text = String(tsOut.text || tsProc.out || "")
      var err = String(tsErr.text || tsProc.err || "")
      tsProc.out = ""
      tsProc.err = ""
      if (code !== 0 || text.trim() === "") {
        root.tsPeers = []
        root.tsHint = root.tailscaleAvailable
          ? strings.t("tailscale.failed")
          : strings.t("tailscale.cli_missing")
        return
      }
      var st = Model.tailscaleStatus(text)
      if (!st.ok) {
        root.tsPeers = []
        root.tsHint = strings.t("tailscale.failed")
        return
      }
      root.tsPeers = st.peers
      var online = []
      for (var i = 0; i < st.peers.length; i++) if (st.peers[i].online) online.push(st.peers[i])
      if (st.backendState !== "" && st.backendState !== "Running" && st.backendState !== "Starting") {
        root.tsHint = strings.t("tailscale.state_stopped").arg(Model.clean(st.backendState, 30))
        return
      }
      if (st.peers.length === 0) {
        root.tsHint = strings.t("tailscale.no_android")
        return
      }
      if (online.length === 0) {
        root.tsHint = strings.t("tailscale.all_offline").arg(st.peers.length)
        return
      }
      if (root.addr === "") root.addr = Model.tailscaleEndpoint(online[0])
      root.tsHint = online.length === 1
        ? strings.t("tailscale.found").arg(Model.clean(online[0].name, 40))
        : strings.t("tailscale.many").arg(online.length)
    }
  }

  function hostOf(addr) {
    return Model.hostOf(addr)
  }

  function connect() {
    connectTo(String(addr || "").trim(), false)
  }

  function connectTo(addr, silent) {
    if (!addr) return
    var hadReady = (readyDevices || []).length > 0
    if (!/:\d+$/.test(addr)) addr += ":5555"
    root.addr = addr
    if (!silent) {
      root.setNotice("", false)
      root.connectFailAddr = ""
      root.connectFailRefused = false
      root.autoReconnectSuppress = ""
    }
    enqueue([{
      cmd: ["adb", "connect", addr],
      label: strings.t("busy.connect"),
      done: function(ok, out, err) {
        var text = String(out || "") + String(err || "")
        if (!ok || /cannot|failed|unable|refused/i.test(text)) {
          if (!silent) {
            root.connectFailAddr = addr
            root.connectFailRefused = /refused|closed|timed out|unreachable|failed to connect|unable to connect/i.test(text)
            root.setNotice(Model.clean(text, 200) || strings.t("error.connect"), true)
          } else {
            root.setNotice(strings.t("error.reconnect").arg(Model.clean(addr, 60)), true)
          }
        } else {
          root.connectFailAddr = ""
          root.connectFailRefused = false
          root.setNotice(strings.t("notice.connected").arg(Model.clean(addr, 60)), false)
          root.remember(addr, Model.transportOf(addr))
          root.preferredSerial = addr
          if (root.phoneMode === "connect" && !hadReady) root.phoneMode = "devices"
          backend.refresh()
        }
      }
    }])
  }

  function enableWireless() {
    var usb = usbDevice
    if (!usb) return
    setNotice(strings.t("wireless.busy"), false)
    enqueue([{
      cmd: ["adb", "-s", usb, "tcpip", "5555"],
      label: strings.t("wireless.busy"),
      done: function(ok, out, err) {
        if (ok) root.setNotice(strings.t("wireless.enabled"), false)
        else root.setNotice(Model.errorText(out, err) || strings.t("error.generic"), true)
        backend.refresh()
      }
    }])
  }

  function disconnectDevice(s) {
    if (!Model.isTcpSerial(s)) {
      setNotice(strings.t("error.unplug"), true)
      return
    }
    // Explicit disconnect must not be undone by auto-reconnect when the
    // device list becomes empty a moment later.
    autoReconnectSuppress = s
    reconnectTried = true
    enqueue([{
      cmd: ["adb", "disconnect", s],
      done: function(ok, out, err) {
        if (ok) {
          root.setNotice(strings.t("notice.disconnected").arg(Model.clean(s, 60)), false)
        } else {
          root.autoReconnectSuppress = ""
          root.setNotice(Model.errorText(out, err) || strings.t("error.generic"), true)
        }
        backend.refresh()
      }
    }])
  }

  function killServer() {
    enqueue([{
      cmd: ["adb", "kill-server"],
      label: strings.t("busy.adb"),
      done: function(ok, out, err) {
        root.setNotice(ok ? strings.t("notice.adb_restarted") : (Model.errorText(out, err) || strings.t("error.generic")), !ok)
        root.preferredSerial = ""
        backend.refresh()
      }
    }])
  }

  property string pairPollHost: ""
  property int pairPollTries: 0

  function pairDevice(address, code) {
    var a = String(address || "").trim()
    if (!a) { setNotice(strings.t("error.pair_host"), true); return }
    if (!/:\d+$/.test(a)) { setNotice(strings.t("error.pair_addr"), true); return }
    enqueue([{
      cmd: ["adb", "pair", a, code],
      label: strings.t("busy.pair"),
      done: function(ok, out, err) {
        var text = String(out || "") + String(err || "")
        if (ok && !/failed|cannot|unable/i.test(text)) {
          root.setNotice(strings.t("pair.looking"), false)
          root.startPairPoll(a)
        } else {
          root.setNotice(Model.clean(text, 200) || strings.t("error.generic"), true)
        }
      }
    }])
  }

  function startPairPoll(address) {
    pairPollHost = Model.hostOf(String(address || ""))
    pairPollTries = 0
    backend.probeMdns()
    pairPollTimer.restart()
  }

  function checkPairPoll() {
    if (!pairPollHost) { pairPollTimer.stop(); return }
    pairPollTries++
    var list = backend.mdnsServices || []
    for (var i = 0; i < list.length; i++) {
      var svc = list[i]
      if (svc.kind === "connect" && svc.host === pairPollHost) {
        pairPollTimer.stop()
        var target = svc.address
        pairPollHost = ""
        connectTo(target, false)
        return
      }
    }
    if (pairPollTries >= 24) {
      pairPollTimer.stop()
      pairPollHost = ""
      setNotice(strings.t("pair.auto_timeout"), false)
    }
  }

  Timer {
    id: pairPollTimer
    interval: 600
    repeat: true
    onTriggered: {
      backend.probeMdns()
      root.checkPairPoll()
    }
  }

  // ---- files ----------------------------------------------------------------
  readonly property string deviceRoot: "/storage/emulated/0"
  readonly property bool atRoot: path.replace(/\/+$/, "") === deviceRoot
  property string path: "/storage/emulated/0"
  property var entries: []
  property bool listing: false
  property string listedKey: ""
  property string freeSpace: ""
  property string search: ""
  property string sortMode: "name"
  property bool showHidden: false
  readonly property var shownEntries: Model.browseEntries(entries, search, sortMode, showHidden)
  readonly property var crumbList: Model.crumbs(path, deviceRoot)
  property var selected: ({})
  readonly property int selectedCount: Object.keys(selected).length
  property int fileIndex: 0
  property string pickedFile: ""
  property string pickedApk: ""
  property int progressDone: 0
  property int progressTotal: 0
  property string filePrompt: ""
  property string filePromptDraft: ""
  property string filePromptTarget: ""
  property bool deleteConfirm: false

  readonly property Item panelFlick: panel.loadedContent ? panel.loadedContent.panelFlick : null

  function ensureVisible(item) {
    if (!panelFlick || !item) return
    var point = item.mapToItem(panelFlick.contentItem, 0, 0)
    var top = point.y
    var bottom = top + item.height
    var margin = Style.space(24)
    var viewTop = panelFlick.contentY
    var viewBottom = viewTop + panelFlick.height
    var maxY = Math.max(0, panelFlick.contentHeight - panelFlick.height)
    if (top < viewTop + margin) panelFlick.contentY = Math.max(0, top - margin)
    else if (bottom > viewBottom - margin) panelFlick.contentY = Math.min(maxY, bottom + margin - panelFlick.height)
  }

  function moveFileCursor(dy) {
    if (shownEntries.length === 0) { fileIndex = 0; return }
    fileIndex = Math.max(0, Math.min(shownEntries.length - 1, fileIndex + dy))
    Qt.callLater(function() { if (root.filesPane) root.filesPane.revealFile(root.fileIndex) })
  }

  function listDir() {
    if (!connected) return
    listing = true
    enqueue([{
      cmd: adb(["shell", "ls", "-lat", Model.shQuote(path)]),
      label: strings.t("busy.list"),
      done: function(ok, out, err) {
        root.listing = false
        if (!ok) {
          root.listedKey = root.serial + ":" + root.path
          root.setNotice(Model.errorText(out, err) || strings.t("error.generic"), true)
          return
        }
        root.entries = Model.entries(out)
        root.listedKey = root.serial + ":" + root.path
        root.fileIndex = Math.max(0, Math.min(root.fileIndex, root.shownEntries.length - 1))
        if (root.noticeError) root.setNotice("", false)
        root.loadFreeSpace()
      }
    }])
  }

  function loadFreeSpace() {
    if (!connected) return
    enqueue([{ cmd: adb(["shell", "df", "-h", deviceRoot]), done: function(ok, out) { if (ok) root.freeSpace = Model.dfFree(out) } }])
  }

  function navigate(p) {
    if (!connected) return
    path = p || "/"
    entries = []
    selected = ({})
    search = ""
    fileIndex = 0
    rememberFolder(path)
    listDir()
  }

  function openEntry(e) {
    if (!e) return
    if (e.kind === "dir") { navigate(Model.joinPath(path, e.name)); return }
    if (e.kind === "link") {
      navigate(e.name.charAt(0) === "/" ? e.name : Model.joinPath(path, e.name))
      return
    }
    download(e)
  }

  function toggleSelect(e) {
    if (!e) return
    var s = Object.assign({}, selected)
    if (s[e.name]) delete s[e.name]
    else s[e.name] = true
    selected = s
  }

  function clearSelection() { selected = ({}) }

  function selectAll() {
    var s = {}
    for (var i = 0; i < shownEntries.length; i++) s[shownEntries[i].name] = true
    selected = s
  }

  function downloadSequence(name, onDone) {
    var remote = Model.joinPath(path, name)
    var local = downloads + "/" + name
    var label = strings.t("busy.download").arg(Model.clean(name, 40))
    var pullJob = {
      cmd: ["adb", "-s", serial, "pull", remote, local],
      label: label,
      done: function(ok, out, err) {
        if (typeof onDone === "function") onDone(ok, out, err, local)
      }
    }
    var probeJob = {
      cmd: Model.uniquePathArgv(downloads, name),
      done: function(ok, out, err) {
        if (!ok) return
        var chosen = String(out || "").trim()
        if (chosen !== "") {
          local = chosen
          pullJob.cmd = ["adb", "-s", serial, "pull", remote, local]
        }
      }
    }
    return [probeJob, pullJob]
  }

  function download(e) {
    if (!e || !connected) return
    var jobs = [{ cmd: ["mkdir", "-p", downloads] }]
    jobs = jobs.concat(downloadSequence(e.name, function(ok, out, err, local) {
      if (ok) root.setNotice(strings.t("notice.downloaded").arg(Model.clean(Model.baseName(local), 60)), false)
      else root.setNotice(Model.errorText(out, err) || strings.t("error.generic"), true)
    }))
    enqueueTransfer(jobs)
  }

  function downloadSelected() {
    if (!connected) return
    var names = Object.keys(selected)
    if (names.length === 0) return
    var jobs = [{ cmd: ["mkdir", "-p", downloads] }]
    progressDone = 0
    progressTotal = names.length
    for (var i = 0; i < names.length; i++) {
      jobs = jobs.concat(downloadSequence(names[i], function(ok, out, err, local) {
        root.progressDone++
        if (!ok) root.setNotice(Model.errorText(out, err) || strings.t("error.generic"), true)
        else if (root.progressDone >= root.progressTotal) {
          root.setNotice(strings.t("notice.downloaded_many").arg(root.progressTotal), false)
          progressTimer.restart()
        }
      }))
    }
    selected = ({})
    enqueueTransfer(jobs)
  }

  function pullFolder() {
    if (!connected) return
    var base = Model.baseName(path)
    var local = downloads + "/" + base
    var pullJob = {
      cmd: ["adb", "-s", serial, "pull", path, local],
      label: strings.t("busy.folder"),
      done: function(ok, out, err) {
        if (ok) root.setNotice(strings.t("notice.folder").arg(local), false)
        else root.setNotice(Model.errorText(out, err) || strings.t("error.generic"), true)
      }
    }
    var probeJob = {
      cmd: Model.uniquePathArgv(downloads, base),
      done: function(ok, out, err) {
        if (!ok) return
        var chosen = String(out || "").trim()
        if (chosen !== "") { local = chosen; pullJob.cmd = ["adb", "-s", serial, "pull", path, local] }
      }
    }
    enqueueTransfer([{ cmd: ["mkdir", "-p", downloads] }, probeJob, pullJob])
  }

  function validRemoteName(name) {
    var s = String(name || "").trim()
    if (s === "" || s === "." || s === ".." || s.indexOf("/") >= 0) return ""
    if (/[\u0000-\u001f\u007f]/.test(s) || s.length > 200) return ""
    return s
  }

  function beginNewFolder() {
    if (!connected) return
    deleteConfirm = false
    filePromptTarget = ""
    filePromptDraft = ""
    filePrompt = "newfolder"
  }

  function beginRename() {
    if (!connected) return
    var names = Object.keys(selected)
    if (names.length !== 1) { setNotice(strings.t("files.select_one"), true); return }
    deleteConfirm = false
    filePromptTarget = names[0]
    filePromptDraft = names[0]
    filePrompt = "rename"
  }

  function cancelFilePrompt() {
    filePrompt = ""
    filePromptDraft = ""
    filePromptTarget = ""
    deleteConfirm = false
  }

  function beginDelete() {
    if (!connected) return
    if (Object.keys(selected).length === 0) { setNotice(strings.t("files.select_any"), true); return }
    filePrompt = ""
    filePromptDraft = ""
    filePromptTarget = ""
    deleteConfirm = true
  }

  function commitFilePrompt() {
    if (!connected || filePrompt === "") return
    var name = validRemoteName(filePromptDraft)
    if (!name) { setNotice(strings.t("files.bad_name"), true); return }
    if (filePrompt === "newfolder") {
      var remote = Model.joinPath(path, name)
      enqueue([{
        cmd: adb(["shell", "mkdir", "-p", Model.shQuote(remote)]),
        label: strings.t("busy.mkdir"),
        done: function(ok, out, err) {
          if (ok) {
            root.cancelFilePrompt()
            root.listDir()
            root.setNotice(strings.t("notice.folder_created").arg(Model.clean(name, 60)), false)
          } else {
            root.setNotice(Model.errorText(out, err) || strings.t("error.generic"), true)
          }
        }
      }])
      return
    }
    if (filePrompt === "rename") {
      var oldName = validRemoteName(filePromptTarget)
      if (!oldName) { setNotice(strings.t("files.bad_name"), true); return }
      var oldPath = Model.joinPath(path, oldName)
      var newPath = Model.joinPath(path, name)
      enqueue([{
        cmd: adb(["shell", "mv", Model.shQuote(oldPath), Model.shQuote(newPath)]),
        label: strings.t("busy.rename"),
        done: function(ok, out, err) {
          if (ok) {
            root.cancelFilePrompt()
            root.selected = ({})
            root.listDir()
            root.setNotice(strings.t("notice.file_renamed").arg(Model.clean(name, 60)), false)
          } else {
            root.setNotice(Model.errorText(out, err) || strings.t("error.generic"), true)
          }
        }
      }])
    }
  }

  function commitDelete() {
    if (!connected) return
    var names = Object.keys(selected)
    if (names.length === 0) { deleteConfirm = false; return }
    if (path === "/" || path === "") { setNotice(strings.t("files.cannot_delete_here"), true); return }
    var args = ["shell", "rm", "-rf"]
    for (var i = 0; i < names.length; i++) {
      var n = validRemoteName(names[i])
      if (!n) { setNotice(strings.t("files.bad_name"), true); return }
      args.push(Model.shQuote(Model.joinPath(path, n)))
    }
    var count = names.length
    enqueue([{
      cmd: adb(args),
      label: strings.t("busy.delete"),
      done: function(ok, out, err) {
        if (ok) {
          root.deleteConfirm = false
          root.selected = ({})
          root.listDir()
          root.setNotice(strings.t("notice.deleted").arg(count), false)
        } else {
          root.setNotice(Model.errorText(out, err) || strings.t("error.generic"), true)
        }
      }
    }])
  }

  function pickFile() {
    if (!connected || pickerProc.running) return
    pickerProc.mode = "upload"
    pickerProc.command = ["omarchy-file-select", "--title", strings.t("upload.pick")]
    pickerProc.running = true
  }

  function pickApk() {
    if (!connected || pickerProc.running) return
    pickerProc.mode = "apk"
    pickerProc.command = ["omarchy-file-select", "--title", strings.t("tools.install_apk"), "--extensions", "apk"]
    pickerProc.running = true
  }

  Process {
    id: pickerProc
    property string mode: ""
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: { pickerProc.finish(String(text || "").trim()) }
    }
    function finish(path) {
      var m = mode
      mode = ""
      if (!path) return
      if (m === "apk") root.pickedApk = path
      else if (m === "taildrop") root.sendTaildrop(path)
      else root.pickedFile = path
    }
  }

  readonly property var taildropPeers: {
    var out = []
    var peers = tsPeers || []
    for (var i = 0; i < peers.length; i++) {
      var p = peers[i]
      if (!p || !p.online) continue
      out.push({ name: p.name, target: String(p.dnsName || p.name).replace(/\.$/, "") })
    }
    return out
  }

  function taildropPeerName() {
    var peers = tsPeers || []
    var id = activeDeviceId
    var rec = saved.devices && saved.devices[id]
    var eps = rec && rec.endpoints ? rec.endpoints : {}
    var tsEp = eps.tailscale || (Model.transportOf(serial) === "tailscale" ? serial : "")
    var host = tsEp ? Model.hostOf(tsEp) : ""
    var label = (customName || deviceModel || "").toLowerCase()
    for (var i = 0; i < peers.length; i++) {
      var p = peers[i]
      if (!p || !p.online) continue
      var target = String(p.dnsName || p.name).replace(/\.$/, "")
      if (taildropPeerOverride !== "" && target === taildropPeerOverride) return target
    }
    for (var j = 0; j < peers.length; j++) {
      var pp = peers[j]
      if (!pp || !pp.online) continue
      if (host && pp.ip === host) return String(pp.dnsName || pp.name).replace(/\.$/, "")
      if (label && String(pp.name || "").toLowerCase() === label) return String(pp.dnsName || pp.name).replace(/\.$/, "")
    }
    return ""
  }

  function pickTaildrop() {
    if (!connected || pickerProc.running) return
    if (!tailscaleAvailable) { setNotice(strings.t("tailscale.cli_missing"), true); return }
    if (taildropPeerName() === "") { setNotice(strings.t("error.taildrop_no_peer"), true); return }
    pickerProc.mode = "taildrop"
    pickerProc.command = ["omarchy-file-select", "--title", strings.t("tools.taildrop_pick")]
    pickerProc.running = true
  }

  function sendTaildrop(path) {
    var local = String(path || "").trim()
    if (!local) return
    var peer = taildropPeerName()
    if (peer === "") { setNotice(strings.t("error.taildrop_no_peer"), true); return }
    enqueue([{
      cmd: ["tailscale", "file", "cp", local, peer + ":"],
      label: strings.t("busy.taildrop"),
      done: function(ok, out, err) {
        if (ok) root.setNotice(strings.t("notice.taildrop_sent").arg(Model.clean(Model.baseName(local), 50)), false)
        else root.setNotice(Model.errorText(out, err) || strings.t("error.generic"), true)
      }
    }])
  }

  function otgDeviceSerial() {
    var found = ""
    var count = 0
    var list = deviceList || []
    for (var i = 0; i < list.length; i++) {
      var d = list[i]
      if (!d || Model.isTcpSerial(d.serial) || d.state === "offline") continue
      found = d.serial
      count++
    }
    return count === 1 ? found : ""
  }

  function toggleOtg() {
    var usb = otgDeviceSerial()
    if (!usb) { setNotice(strings.t("error.otg_usb"), true); return }
    var id = deviceIdFor(usb)
    var cur = screenSessionFor(id)
    if (cur && cur.mode === "otg") { cur.stopNotice = ""; cur.stop(); return }
    if (cur) {
      var pend = Object.assign({}, pendingScreen)
      pend[id] = "otg"
      pendingScreen = pend
      cur.stopNotice = ""
      cur.stop()
      return
    }
    startSession(id, usb, "otg")
  }

  function upload() {
    var local = pickedFile
    if (!local || !connected) return
    var remote = Model.joinPath(path, Model.baseName(local))
    enqueueTransfer([{
      cmd: ["adb", "-s", serial, "push", local, remote],
      label: strings.t("busy.upload"),
      done: function(ok, out, err) {
        if (ok) {
          root.pickedFile = ""
          root.setNotice(strings.t("notice.uploaded").arg(Model.clean(Model.baseName(local), 60)), false)
          root.listDir()
        } else {
          root.setNotice(Model.errorText(out, err) || strings.t("error.generic"), true)
        }
      }
    }])
  }

  function openDownloads() {
    enqueue([{ cmd: ["mkdir", "-p", downloads] }, { cmd: ["xdg-open", downloads] }])
  }

  function cycleSort() {
    sortMode = sortMode === "name" ? "size" : sortMode === "size" ? "date" : "name"
  }

  // ---- media: per-device scrcpy sessions ------------------------------------
  property var sessions: []
  property var pendingScreen: ({})
  property bool audioKeepPhone: false
  property string mirrorPreset: "auto"
  property string recordingPath: ""
  property string webcamFacing: "back"
  property string webcamPreset: "saver"
  property string webcamOrientation: "0"
  property bool webcamTorch: false
  property bool webcamSetupBusy: false
  property bool webcamRestartPending: false

  Item { id: sessionHost; visible: false }
  Component { id: sessionComponent; SessionProc {} }

  function findSession(key) {
    var list = sessions || []
    for (var i = 0; i < list.length; i++) if (list[i] && list[i].key === key) return list[i]
    return null
  }

  function screenSessionFor(deviceId) {
    return deviceId ? findSession(deviceId + ":screen") : null
  }

  function webcamSessionFor(deviceId) {
    return deviceId ? findSession(deviceId + ":webcam") : null
  }

  function torchSessionFor(deviceId) {
    return deviceId ? findSession(deviceId + ":torch") : null
  }

  readonly property string sessionMode: {
    var s = screenSessionFor(activeDeviceId)
    return s ? s.mode : ""
  }

  readonly property bool webcamActive: webcamSessionFor(activeDeviceId) !== null

  readonly property bool torchActive: {
    var w = webcamSessionFor(activeDeviceId)
    if (w) return webcamTorch
    return torchSessionFor(activeDeviceId) !== null
  }

  readonly property bool anyWebcamActive: {
    var list = sessions || []
    for (var i = 0; i < list.length; i++) if (list[i] && list[i].mode === "webcam") return true
    return false
  }

  readonly property var backgroundSessionInfo: {
    var out = []
    var list = sessions || []
    for (var i = 0; i < list.length; i++) {
      var s = list[i]
      if (!s || s.deviceId === activeDeviceId) continue
      out.push({
        key: s.key,
        deviceId: s.deviceId,
        mode: s.mode,
        serial: s.serial,
        label: deviceLabelById(s.deviceId),
        transport: Model.transportName(s.serial),
      })
    }
    return out
  }

  function deviceLabelById(id) {
    var rec = saved.devices && saved.devices[id]
    if (rec && rec.customName) return rec.customName
    return id
  }

  function endpointForDeviceId(deviceId) {
    var list = mergedDevices || []
    for (var i = 0; i < list.length; i++) {
      if (list[i].id === deviceId) {
        var ep = primaryEndpointFor(list[i])
        if (ep) return ep
        if (list[i].endpoints && list[i].endpoints.length > 0) return list[i].endpoints[0].serial
      }
    }
    var rec = saved.devices && saved.devices[deviceId]
    var eps = rec && rec.endpoints ? rec.endpoints : {}
    return eps[rec && rec.preferredTransport] || eps.usb || eps.wifi || eps.tailscale || ""
  }

  function pushMirrorQuality(cmd) {
    if (mirrorPreset === "low") {
      cmd.push("-m", "1280")
      cmd.push("-b", "4M")
    }
    return cmd
  }

  function buildSessionCommand(deviceId, endpoint, mode) {
    var title = deviceLabelById(deviceId) + " (" + Model.transportName(endpoint) + ")"
    var cmd = ["scrcpy", "-s", endpoint]
    if (mode === "otg") {
      return ["scrcpy", "--otg", "--window-title=OTG " + deviceLabelById(deviceId)]
    }
    if (mode === "torch") {
      return [
        "scrcpy", "-s", endpoint,
        "--video-source=camera",
        "--camera-facing=back",
        "--camera-size=1280x720",
        "--camera-torch",
        "--no-audio",
        "--no-control",
        "--no-window",
        "--no-playback",
        "--record-format=mkv",
        "--record=/dev/null",
      ]
    }
    if (mode === "webcam") {
      cmd.push("--video-source=camera")
      cmd.push("--camera-facing=" + webcamFacing)
      cmd.push("--v4l2-sink=" + webcamDisplayDevice)
      cmd.push("--no-audio")
      cmd.push("--no-control")
      cmd.push("--no-window")
      cmd.push("--no-playback")
      if (webcamTorch) cmd.push("--camera-torch")
      if (webcamPreset === "saver") cmd.push("--camera-size=1280x720")
      if (webcamOrientation !== "0") cmd.push("--capture-orientation=" + webcamOrientation)
      return cmd
    }
    if (mode === "record") {
      cmd.push("--no-window")
      cmd.push("--no-playback")
      cmd.push("--no-control")
      cmd.push("--record=" + recordingPath)
      pushMirrorQuality(cmd)
      return cmd
    }
    if (mode === "screenoff") {
      cmd.push("-S")
      cmd.push("--window-title=" + title)
      pushMirrorQuality(cmd)
    } else if (mode === "audio") {
      cmd.push("--no-video")
      cmd.push("--no-window")
      cmd.push("--no-control")
      cmd.push("--audio-buffer=200")
      if (audioKeepPhone) {
        cmd.push("--audio-source=playback")
        cmd.push("--audio-dup")
      } else {
        cmd.push("--audio-source=output")
      }
    } else {
      cmd.push("--window-title=" + title)
      pushMirrorQuality(cmd)
    }
    return cmd
  }

  function startSession(deviceId, endpoint, mode) {
    if (!deviceId || !endpoint) return
    var key = deviceId + ":" + (mode === "webcam" ? "webcam" : (mode === "torch" ? "torch" : "screen"))
    if (findSession(key)) return
    var cmd = buildSessionCommand(deviceId, endpoint, mode)
    var runner = sessionComponent.createObject(sessionHost, {
      key: key,
      deviceId: deviceId,
      serial: endpoint,
      mode: mode,
      command: cmd,
      label: deviceLabelById(deviceId) + " · " + mode,
    })
    if (!runner) {
      setNotice(strings.t("error.generic"), true)
      return
    }
    runner.finished.connect(function(cancelled, exitCode, stderrText) {
      root.handleSessionFinished(runner, cancelled, exitCode, stderrText)
    })
    var next = sessions.slice()
    next.push(runner)
    sessions = next
    runner.start()
  }

  function handleSessionFinished(runner, cancelled, exitCode, stderrText) {
    var list = sessions || []
    var idx = list.indexOf(runner)
    if (idx >= 0) {
      var next = list.slice()
      next.splice(idx, 1)
      sessions = next
    }
    var wasWebcam = runner.mode === "webcam"
    if (cancelled) {
      if (runner.stopNotice !== "") setNotice(runner.stopNotice, false)
    } else if (exitCode !== 0) {
      var msg = Model.clean(stderrText, 180)
      if (wasWebcam) setNotice(strings.t("error.webcam_failed") + (msg ? ": " + msg : ""), true)
      else if (runner.mode === "torch") setNotice(strings.t("error.torch_failed") + (msg ? ": " + msg : ""), true)
      else setNotice(msg || strings.t("error.generic"), true)
    } else if (wasWebcam) {
      setNotice(strings.t("notice.webcam_stopped"), false)
    } else if (runner.mode === "record") {
      setNotice(strings.t("notice.recording_stopped"), false)
    }
    var deviceId = runner.deviceId
    if (wasWebcam && root.webcamRestartPending) {
      root.webcamRestartPending = false
      var epw = endpointForDeviceId(deviceId)
      if (epw) startSession(deviceId, epw, "webcam")
    }
    if (!wasWebcam) {
      var pending = pendingScreen[deviceId]
      if (pending) {
        var np = Object.assign({}, pendingScreen)
        delete np[deviceId]
        pendingScreen = np
        var ep = endpointForDeviceId(deviceId)
        if (ep) startSession(deviceId, ep, pending)
      }
    }
    runner.destroy()
  }

  function toggleSession(mode) {
    if (!connected) return
    if (!scrcpyAvailable) { setNotice(strings.t("error.scrcpy_missing"), true); return }
    var deviceId = activeDeviceId
    var cur = screenSessionFor(deviceId)
    if (cur && cur.mode === mode) {
      cur.stopNotice = mode === "mirror" ? strings.t("notice.mirror_stopped")
        : mode === "record" ? strings.t("notice.recording_stopped") : ""
      cur.stop()
      return
    }
    if (cur) {
      var pend = Object.assign({}, pendingScreen)
      pend[deviceId] = mode
      pendingScreen = pend
      cur.stopNotice = ""
      cur.stop()
      return
    }
    if (mode === "record") {
      var stamp = Qt.formatDateTime(new Date(), "yyyyMMdd-hhmmss")
      recordingPath = home + "/Videos/android-" + stamp + ".mp4"
      Quickshell.execDetached(["mkdir", "-p", home + "/Videos"])
      startSession(deviceId, serial, mode)
      setNotice(strings.t("notice.recording_started").arg(recordingPath), false)
    } else {
      startSession(deviceId, serial, mode)
    }
  }

  function stopSession(message) {
    var deviceId = activeDeviceId
    var pend = Object.assign({}, pendingScreen)
    delete pend[deviceId]
    pendingScreen = pend
    var runner = screenSessionFor(deviceId)
    if (runner) {
      runner.stopNotice = message || ""
      runner.stop()
      return
    }
    if (message) setNotice(message, false)
  }

  function stopAllSessions(silent) {
    pendingScreen = ({})
    webcamRestartPending = false
    var list = (sessions || []).slice()
    for (var i = 0; i < list.length; i++) {
      var r = list[i]
      if (!r) continue
      r.stopNotice = silent ? "" : strings.t("notice.webcam_stopped")
      r.stop()
    }
  }

  function pruneSessions() {
    var list = sessions || []
    if (list.length === 0) return
    var devices = backend.deviceList || []
    for (var i = 0; i < list.length; i++) {
      var r = list[i]
      if (!r) continue
      var ready = false
      for (var j = 0; j < devices.length; j++) {
        if (devices[j] && devices[j].serial === r.serial && devices[j].state === "device") ready = true
      }
      if (!ready) {
        r.stopNotice = ""
        r.stop()
      }
    }
  }

  function toggleMirror() { toggleSession("mirror") }
  function toggleScreenOff() { toggleSession("screenoff") }
  function toggleAudio() { toggleSession("audio") }
  function toggleRecord() { toggleSession("record") }

  function setupWebcamModule() {
    if (webcamSetupBusy || webcamSetupProc.running) return
    webcamSetupBusy = true
    setNotice(strings.t("webcam.setup_busy"), false)
    var script =
      "set -e\n" +
      "if ! command -v modinfo >/dev/null 2>&1; then exit 2; fi\n" +
      "if ! modinfo v4l2loopback >/dev/null 2>&1; then\n" +
      "  if command -v pacman >/dev/null 2>&1; then\n" +
      "    pacman -S --noconfirm --needed v4l2loopback-dkms\n" +
      "  else\n" +
      "    exit 3\n" +
      "  fi\n" +
      "fi\n" +
      "modprobe v4l2loopback card_label=PhoneWebcam exclusive_caps=1 || true\n" +
      "mkdir -p /etc/modules-load.d /etc/modprobe.d\n" +
      "echo v4l2loopback > /etc/modules-load.d/v4l2loopback.conf\n" +
      "printf '%s\\n' 'options v4l2loopback card_label=PhoneWebcam exclusive_caps=1' > /etc/modprobe.d/v4l2loopback.conf\n" +
      "lsmod | grep -q '^v4l2loopback'\n"
    webcamSetupProc.command = ["pkexec", "/bin/sh", "-c", script]
    webcamSetupProc.running = true
  }

  Process {
    id: webcamSetupProc
    stdout: StdioCollector { id: webcamSetupOut; waitForEnd: true }
    stderr: StdioCollector { id: webcamSetupErr; waitForEnd: true }
    onExited: function(code) {
      root.webcamSetupBusy = false
      if (code === 0) {
        root.setNotice(strings.t("webcam.setup_done"), false)
        backend.refreshAll()
      } else {
        var detail = Model.clean(String(webcamSetupErr.text || webcamSetupOut.text || ""), 160)
        root.setNotice(strings.t("webcam.setup_failed") + (detail ? ": " + detail : ""), true)
      }
    }
  }

  function toggleTorch() {
    if (!connected) return
    var deviceId = activeDeviceId
    var w = webcamSessionFor(deviceId)
    if (w) {
      webcamTorch = !webcamTorch
      webcamRestartPending = true
      w.stopNotice = ""
      w.stop()
      return
    }
    var cur = torchSessionFor(deviceId)
    if (cur) {
      cur.stopNotice = strings.t("notice.torch_off")
      cur.stop()
      return
    }
    if (cameraIssue === "none") { setNotice(strings.t("error.no_camera"), true); return }
    if (cameraIssue === "android") { setNotice(strings.t("error.camera_android"), true); return }
    startSession(deviceId, serial, "torch")
    setNotice(strings.t("notice.torch_on"), false)
  }

  function toggleWebcam() {
    if (!connected) return
    var deviceId = activeDeviceId
    var cur = webcamSessionFor(deviceId)
    if (cur) {
      webcamRestartPending = false
      cur.stopNotice = strings.t("notice.webcam_stopped")
      cur.stop()
      return
    }
    if (cameraIssue === "none") { setNotice(strings.t("error.no_camera"), true); return }
    if (cameraIssue === "android") { setNotice(strings.t("error.camera_android"), true); return }
    if (!webcamAvailable) { setNotice(strings.t("error.webcam_loopback"), true); return }
    if (!scrcpyAvailable) { setNotice(strings.t("error.scrcpy_missing"), true); return }
    webcamRestartPending = false
    if (torchSessionFor(deviceId)) { setNotice(strings.t("error.torch_busy"), true); return }
    var list = sessions || []
    for (var i = 0; i < list.length; i++) {
      if (list[i] && list[i].mode === "webcam" && list[i].deviceId !== deviceId) {
        setNotice(strings.t("error.webcam_busy"), true)
        return
      }
    }
    startSession(deviceId, serial, "webcam")
  }

  function stopWebcam(silent) {
    webcamRestartPending = false
    var cur = webcamSessionFor(activeDeviceId)
    if (!cur) return
    cur.stopNotice = silent ? "" : strings.t("notice.webcam_stopped")
    cur.stop()
  }

  function switchWebcamFacing() {
    webcamFacing = webcamFacing === "back" ? "front" : "back"
    var cur = webcamSessionFor(activeDeviceId)
    if (!cur) return
    webcamRestartPending = true
    cur.stopNotice = ""
    cur.stop()
  }

  function stopBackgroundSession(key) {
    var r = findSession(key)
    if (!r) return
    r.stopNotice = ""
    r.stop()
  }

  function switchToBackground(info) {
    if (!info) return
    var list = mergedDevices || []
    for (var i = 0; i < list.length; i++) {
      if (list[i].id === info.deviceId) { selectDevice(list[i]); return }
    }
    if (info.serial) useEndpoint(info.serial)
  }

  function modeLabel(mode) {
    if (mode === "mirror") return strings.t("session.mode_mirror")
    if (mode === "screenoff") return strings.t("session.mode_screenoff")
    if (mode === "audio") return strings.t("session.mode_audio")
    if (mode === "webcam") return strings.t("session.mode_webcam")
    if (mode === "record") return strings.t("session.mode_record")
    if (mode === "otg") return strings.t("session.mode_otg")
    if (mode === "torch") return strings.t("session.mode_torch")
    return mode
  }

  // ---- tools ----------------------------------------------------------------
  function screenshot() {
    if (!connected) return
    var stamp = Qt.formatDateTime(new Date(), "yyyyMMdd-hhmmss")
    var remote = "/data/local/tmp/omaremote-" + stamp + ".png"
    var local = home + "/Pictures/android-" + stamp + ".png"
    enqueue([
      { cmd: adb(["shell", "screencap", "-p", remote]), label: strings.t("busy.screenshot") },
      { cmd: ["mkdir", "-p", home + "/Pictures"] },
      {
        cmd: ["adb", "-s", serial, "pull", remote, local],
        done: function(ok, out, err) {
          if (ok) root.setNotice(strings.t("notice.screenshot").arg(local), false)
          else root.setNotice(Model.errorText(out, err) || strings.t("error.generic"), true)
        }
      },
      { cmd: adb(["shell", "rm", "-f", remote]) }
    ])
  }

  function lockScreen() {
    if (!connected) return
    enqueue([{
      cmd: adb(["shell", "input", "keyevent", "223"]),
      done: function(ok, out, err) {
        if (ok) root.setNotice(strings.t("notice.locked"), false)
        else root.setNotice(Model.errorText(out, err) || strings.t("error.generic"), true)
      }
    }])
  }

  function sendToPhone(text, pressEnter) {
    if (!connected) return false
    var value = String(text || "").trim()
    if (!value) return false
    if (/^https?:\/\//i.test(value)) {
      enqueue([{
        cmd: adb(["shell", "am", "start", "-a", "android.intent.action.VIEW", "-d", Model.shQuote(value)]),
        done: function(ok, out, err) {
          var combined = String(out || "") + String(err || "")
          if (ok && !/Error:|Exception/i.test(combined)) root.setNotice(strings.t("notice.url_opened"), false)
          else root.setNotice(Model.errorText(out, err) || strings.t("error.generic"), true)
        }
      }])
      return true
    }
    var encoded = Model.inputText(value)
    if (!encoded) {
      setNotice(strings.t("error.non_ascii"), true)
      return false
    }
    var textJobs = [{
      cmd: adb(["shell", "input", "text", encoded]),
      done: function(ok, out, err) {
        if (!pressEnter) {
          if (ok) root.setNotice(strings.t("notice.text_sent"), false)
          else root.setNotice(Model.errorText(out, err) || strings.t("error.generic"), true)
        } else if (!ok) {
          root.setNotice(Model.errorText(out, err) || strings.t("error.generic"), true)
        }
      }
    }]
    if (pressEnter) {
      textJobs.push({
        cmd: adb(["shell", "input", "keyevent", "66"]),
        done: function(ok, out, err) {
          if (ok) root.setNotice(strings.t("notice.text_sent"), false)
          else root.setNotice(Model.errorText(out, err) || strings.t("error.generic"), true)
        }
      })
    }
    enqueue(textJobs)
    return true
  }

  function toggleTether() {
    if (!connected || !tetherSupported) return
    var target = tetherOn ? "mtp" : "rndis"
    enqueue([{
      cmd: adb(["shell", "svc", "usb", "setFunctions", target]),
      done: function(ok, out, err) {
        if (ok) root.setNotice(target === "rndis" ? strings.t("notice.tether_on") : strings.t("notice.tether_off"), false)
        else root.setNotice(Model.errorText(out, err) || strings.t("error.generic"), true)
        tetherRefreshTimer.restart()
      }
    }])
  }

  Timer {
    id: tetherRefreshTimer
    interval: 500
    onTriggered: backend.refreshTetherState()
  }

  function installApk(path) {
    if (!connected || !path) return
    enqueueTransfer([{
      cmd: ["adb", "-s", serial, "install", "-r", path],
      label: strings.t("busy.apk"),
      done: function(ok, out, err) {
        var text = String(out || "") + String(err || "")
        if (ok && !/Failure/i.test(text)) root.setNotice(strings.t("notice.apk_installed").arg(Model.clean(Model.baseName(path), 50)), false)
        else root.setNotice(Model.clean(text, 200) || strings.t("error.generic"), true)
      }
    }])
  }

  onPickedApkChanged: if (pickedApk !== "") { var p = pickedApk; pickedApk = ""; installApk(p) }

  // ---- device lifecycle -----------------------------------------------------
  function handleSerialChanged() {
    loadSaved()
    entries = []
    selected = ({})
    listedKey = ""
    search = ""
    fileIndex = 0
    path = folderFor(serial) || deviceRoot
    if (connected) {
      reconnectTried = false
      var id = deviceIdFor(serial)
      if (id && saved.lastActiveDeviceId !== id) {
        Qt.callLater(function() {
          if (root.activeDeviceId === id && root.saved.lastActiveDeviceId !== id)
            root.updateSaved({ lastActiveDeviceId: id })
        })
      }
      listDir()
    }
  }

  onActiveDeviceIdChanged: {
    if (!savedLoaded) return
    if (activeDeviceId !== "") {
      if (saved.lastActiveDeviceId !== activeDeviceId) {
        var targetId = activeDeviceId
        Qt.callLater(function() {
          if (root.activeDeviceId === targetId && root.saved.lastActiveDeviceId !== targetId)
            root.updateSaved({ lastActiveDeviceId: targetId })
        })
      }
      var f = folderFor(serial)
      if (f && f !== path && (path === deviceRoot || listedKey === "")) {
        path = f
        entries = []
        selected = ({})
        listedKey = ""
        fileIndex = 0
        if (connected) listDir()
      }
    }
  }

  function handleConnectedChanged() {
    if (connected) {
      reconnectTried = false
      if (listedKey !== serial + ":" + path && !listing) listDir()
      return
    }
    currentTab = "phone"
    stopAllSessions(true)
    if ((backend.deviceList || []).length === 0 && knownWirelessDevices.length === 0) phoneMode = "connect"
  }

  function handleDeviceListChanged() {
    root.pruneSessions()
    if (root.savedLoaded) root.syncIdentities()
    if (root.opened && root.savedLoaded && root.deviceList.length === 0 && !root.reconnectTried) {
      if (root.saved.history.length > 0 && !root.adbMissing) {
        var candidate = ""
        for (var i = 0; i < root.saved.history.length; i++) {
          var a = root.saved.history[i].a
          if (a && a !== root.autoReconnectSuppress) { candidate = a; break }
        }
        if (candidate !== "") {
          root.reconnectTried = true
          root.connectTo(candidate, true)
        }
      }
    }
  }

  Connections {
    target: backend
    function onSerialChanged() { root.handleSerialChanged() }
    function onConnectedChanged() { root.handleConnectedChanged() }
    function onDeviceListChanged() { root.handleDeviceListChanged() }
    function onIdentityCacheChanged() { root.syncIdentities() }
    function onTailscaleAvailableChanged() {
      if (root.tailscaleAvailable) {
        if (root.opened || root.connectTab === "tailscale") root.detectTailscale()
      } else if (root.connectTab === "tailscale") {
        root.tsPeers = []
        root.tsHint = strings.t("tailscale.cli_missing")
      }
    }
  }

  onOpenedChanged: {
    if (!opened) return
    setNotice("", false)
    loadSaved()
    switcherOpen = false
    renamingActive = false
    if (!connected) reconnectTried = false
    initPhoneMode()
    backend.refreshAll()
    detectTailscale()
    Qt.callLater(function() { if (panel.loadedContent) panel.loadedContent.forceActiveFocus() })
  }

  onShownEntriesChanged: {
    if (fileIndex >= shownEntries.length) fileIndex = Math.max(0, shownEntries.length - 1)
  }

  Component.onCompleted: {
    backend.refreshAll()
  }

  Component.onDestruction: {
    stopAllSessions(true)
    workProc.running = false
    transferProc.running = false
    backend.stop()
  }

  // ---- bar icon -------------------------------------------------------------
  function barGlyph() {
    if (paused) return "󰐥"
    return anyWebcamActive ? "󰄀" : "󰄜"
  }

  function barTooltip() {
    if (paused) return strings.t("bar.paused") + " · " + strings.t("bar.tip_resume")
    var hint = " · " + strings.t("bar.tip_pause")
    if (connected) {
      var base = displayName + " · " + Model.transportName(serial) + (battery >= 0 ? " · " + battery + "%" : "")
      if (webcamActive) return base + " · 󰄀 " + strings.t("bar.tip_webcam") + hint
      if (sessionMode === "mirror") return base + " · 󱇽 " + strings.t("bar.tip_mirror") + hint
      return base + hint
    }
    if (adbMissing) return strings.t("bar.adb_missing") + hint
    if (deviceState === "unauthorized") return strings.t("bar.unauthorized") + hint
    if (deviceState === "offline") return strings.t("bar.offline") + hint
    return strings.t("bar.disconnected") + hint
  }

  function heroMeta() {
    if (paused) return strings.t("status.paused")
    if (connected) {
      var parts = []
      if (deviceModel) parts.push(Model.clean(deviceModel, 30))
      parts.push(Model.transportName(serial))
      parts.push(Model.clean(serial, 34))
      return parts.join(" · ")
    }
    if (adbMissing) return strings.t("status.adb_missing")
    if (deviceState !== "") return strings.t("status.offline").arg(Model.clean(deviceState, 20))
    return strings.t("status.disconnected")
  }

  // ---- panel state ----------------------------------------------------------
  property string currentTab: "phone"
  readonly property string effectiveTab: connected ? currentTab : "phone"
  readonly property Item filesPane: panel.loadedContent ? panel.loadedContent.filesPane : null

  function setTab(t) {
    if (!connected && t !== "phone") return
    currentTab = t
    if (panelFlick) panelFlick.contentY = 0
    if (t === "files" && connected && listedKey !== serial + ":" + path && !listing) listDir()
  }

  function focusFilesSearch() {
    if (!connected) return
    if (currentTab !== "files") setTab("files")
    Qt.callLater(function() { if (root.filesPane) root.filesPane.focusSearch() })
  }

  function pausePlugin() {
    if (paused) return
    stopAllSessions(true)
    if (tsProc.running) tsProc.running = false
    backend.pause()
    setNotice(strings.t("notice.paused"), false)
  }

  function resumePlugin() {
    if (!paused) return
    backend.resume()
    detectTailscale()
    setNotice(strings.t("notice.resumed"), false)
  }

  function refreshEverything() {
    reconnectTried = false
    backend.refreshAll()
    detectTailscale()
  }

  function handleTextKey(text) {
    if (text === "r") { refreshEverything(); return }
    if (text >= "1" && text <= "4" && connected) {
      setTab(["phone", "files", "media", "tools"][Number(text) - 1])
      return
    }
    if (text === "/") { focusFilesSearch(); return }
    if (!connected) return
    if (text === "c" || text === "C") {
      if (effectiveTab !== "phone") { setTab("phone"); setPhoneMode("connect") }
      else setPhoneMode(phoneMode === "devices" ? "connect" : "devices")
      return
    }
    if (text === "g" || text === "G") { switcherOpen = !switcherOpen; return }
    if (text === "[") { cycleDevice(-1); return }
    if (text === "]") { cycleDevice(1); return }
    if (text === "m" || text === "M") { toggleMirror(); return }
    if (text === "v" || text === "V") { toggleRecord(); return }
    if (text === "s") { screenshot(); return }
    if (text === "w") { enableWireless(); return }
    if (effectiveTab === "phone") {
      if ((text === "e" || text === "E") && phoneMode === "devices") startRenameActive()
      return
    }
    if (effectiveTab !== "files") return
    switch (text) {
    case "a": selectAll(); break
    case "d": downloadSelected(); break
    case "u": pickFile(); break
    case "U": upload(); break
    case "p": pullFolder(); break
    case "o": openDownloads(); break
    case "n": beginNewFolder(); break
    case "e": beginRename(); break
    case "D": beginDelete(); break
    }
  }

  // ---- bar icon -------------------------------------------------------------
  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.barGlyph()
    foreground: root.paused ? root.muted : (root.connected ? root.barForeground : root.muted)
    tooltipText: root.barTooltip()
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.MiddleButton) { root.refreshEverything(); return }
      if (mouseButton === Qt.RightButton) {
        if (root.paused) root.resumePlugin()
        else root.pausePlugin()
        return
      }
      root.toggle()
    }
  }

  Rectangle {
    width: Style.space(5)
    height: width
    radius: width / 2
    anchors.right: parent.right
    anchors.top: parent.top
    color: root.paused ? root.muted
      : root.connected ? Commons.Color.accent
      : root.deviceList.length > 0 ? root.urgentColor
      : root.muted
    Behavior on color { ColorAnimation { duration: Style.duration(120) } }
  }

  // ---- panel ----------------------------------------------------------------
  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: panel.loadedContent
    contentWidth: panel.fittedContentWidth(Style.space(420))
    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight, Style.space(560))

    content: PanelKeyCatcher {
      id: keyCatcher
      property alias panelFlick: panelFlick
      property alias filesPane: filesPane
      property alias phonePane: phonePane
      implicitHeight: column.implicitHeight
      anchors.fill: parent
      blocked: root.activeFocusItem ? typeof root.activeFocusItem.placeholderText === "string" : false

      onCloseRequested: {
        if (root.effectiveTab === "phone" && root.renamingActive) { root.cancelRenameActive(); return }
        if (root.effectiveTab === "phone" && root.phoneMode === "connect" && root.readyDevices.length > 0) {
          root.phoneMode = "devices"
          return
        }
        root.close()
      }
      onTabRequested: function(direction) { root.switchPanel(direction) }
      onMoveRequested: function(dx, dy) {
        if (root.effectiveTab === "files" && dy !== 0) root.moveFileCursor(dy)
      }
      onActivateRequested: function(modifiers) {
        if (root.effectiveTab !== "files") return
        var e = root.shownEntries[root.fileIndex]
        if (!e) return
        if (modifiers & Qt.ShiftModifier) root.toggleSelect(e)
        else root.openEntry(e)
      }
      onDeleteRequested: {
        if (root.effectiveTab !== "files") return
        if (root.selectedCount > 0) root.beginDelete()
        else if (!root.atRoot) root.navigate(Model.parentPath(root.path))
      }
      onTextKey: function(text) { root.handleTextKey(text) }

      Flickable {
        id: panelFlick
        anchors.fill: parent
        contentWidth: width
        contentHeight: column.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.VerticalFlick
        interactive: contentHeight > height
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        Column {
          id: column
          width: panelFlick.width
          spacing: Style.space(8)

          // ---- hero ---------------------------------------------------------
          Item {
            id: heroHeader
            width: parent.width
            implicitHeight: hero.implicitHeight

            readonly property string panelFontFamily: root.fontFamily
            readonly property color dimColor: root.dim
            readonly property color accentColor: root.accentColor
            readonly property bool showBattery: root.connected && root.battery >= 0
            readonly property string batteryText: root.battery >= 0 ? root.battery + "%" : ""
            readonly property bool batteryCharging: root.charging
            readonly property color iconColor: root.connected ? root.foreground : root.dim

            PanelHero {
              id: hero
              width: parent.width
              title: root.paused
                ? strings.t("status.paused_title")
                : root.connected
                  ? root.displayName + (root.readyDevices.length > 1 ? "  ▾ " + root.readyDevices.length : "")
                  : "Android"
              meta: root.heroMeta()
              detail: root.connected ? Model.shortSerial(root.serial) : ""
              foreground: root.foreground
              fontFamily: root.fontFamily
              iconOpacity: root.connected ? 1.0 : 0.5
              iconComponent: Component {
                Text {
                  textFormat: Text.PlainText
                  text: "󰄜"
                  color: heroHeader.iconColor
                  font.family: heroHeader.panelFontFamily
                  font.pixelSize: Style.font.display
                }
              }
              trailingControl: Component {
                Row {
                  visible: heroHeader.showBattery
                  spacing: Style.space(4)
                  anchors.verticalCenter: parent.verticalCenter

                  Text {
                    textFormat: Text.PlainText
                    text: heroHeader.batteryText
                    color: heroHeader.dimColor
                    font.family: heroHeader.panelFontFamily
                    font.pixelSize: Style.font.body
                    anchors.verticalCenter: parent.verticalCenter
                  }
                  Text {
                    textFormat: Text.PlainText
                    text: heroHeader.batteryCharging ? "󱊦" : "󰂀"
                    color: heroHeader.batteryCharging ? heroHeader.accentColor : heroHeader.dimColor
                    font.family: heroHeader.panelFontFamily
                    font.pixelSize: Style.font.subtitle
                    anchors.verticalCenter: parent.verticalCenter
                  }
                }
              }
            }

            MouseArea {
              anchors.fill: parent
              enabled: root.connected && root.readyDevices.length > 1
              cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
              onClicked: root.switcherOpen = !root.switcherOpen
            }
          }

          // ---- device switcher (multi-device) -------------------------------
          Column {
            width: parent.width
            spacing: Style.space(4)
            visible: root.switcherOpen && root.readyDevices.length > 1

            Repeater {
              model: root.readyDevices
              delegate: AppButton {
                required property var modelData
                width: parent ? parent.width : 0
                small: true
                tone: modelData.active ? "selected" : "normal"
                text: (modelData.active ? "● " : "○ ") + modelData.label + "  ·  " + root.deviceSummary(modelData)
                foregroundOverride: root.foreground
                onClicked: root.selectDevice(modelData)
              }
            }
          }

          // ---- paused state -------------------------------------------------
          RowLayout {
            width: parent.width
            spacing: Style.space(8)
            visible: root.paused

            Text {
              Layout.fillWidth: true
              textFormat: Text.PlainText
              text: strings.t("status.paused_hint")
              color: root.muted
              font.family: root.fontFamily
              font.pixelSize: Style.font.bodySmall
              wrapMode: Text.WordWrap
            }
            AppButton {
              small: true
              tone: "accent"
              iconText: "󰐥"
              text: strings.t("action.resume_plugin")
              foregroundOverride: root.foreground
              onClicked: root.resumePlugin()
            }
          }

          // ---- persistent primary actions -----------------------------------
          RowLayout {
            width: parent.width
            spacing: Style.space(8)
            visible: root.connected && !root.paused

            AppButton {
              Layout.fillWidth: true
              tone: "accent"
              iconText: "󱇽"
              text: root.sessionMode === "mirror" ? strings.t("action.stop_mirror") : strings.t("action.mirror")
              onClicked: root.toggleMirror()
            }
            AppButton {
              Layout.fillWidth: true
              iconText: "󰹑"
              text: strings.t("action.screenshot")
              foregroundOverride: root.foreground
              onClicked: root.screenshot()
            }
          }

          // ---- notice -------------------------------------------------------
          RowLayout {
            width: parent.width
            spacing: Style.space(6)
            visible: root.notice !== ""
            opacity: root.notice !== "" ? 1 : 0

            Text {
              textFormat: Text.PlainText
              text: root.noticeError ? "󰀪" : "󰗠"
              color: root.noticeError ? root.urgentColor : root.accentColor
              font.family: root.fontFamily
              font.pixelSize: Style.font.body
              Layout.alignment: Qt.AlignTop
            }
            Text {
              Layout.fillWidth: true
              textFormat: Text.PlainText
              text: root.notice
              color: root.noticeError ? root.urgentColor : root.foreground
              font.family: root.fontFamily
              font.pixelSize: Style.font.bodySmall
              wrapMode: Text.WordWrap
              lineHeight: 1.15
            }
          }

          // ---- background sessions (other devices) --------------------------
          Column {
            width: parent.width
            spacing: Style.space(4)
            visible: root.backgroundSessionInfo.length > 0

            Repeater {
              model: root.backgroundSessionInfo
              delegate: RowLayout {
                required property var modelData
                width: root.width
                spacing: Style.space(6)

                Text {
                  textFormat: Text.PlainText
                  text: "●"
                  color: Commons.Color.accent
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.bodySmall
                }
                Text {
                  Layout.fillWidth: true
                  textFormat: Text.PlainText
                  text: Model.clean(modelData.label, 24) + " · " + root.modeLabel(modelData.mode)
                  color: root.foreground
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.bodySmall
                  elide: Text.ElideRight
                }
                AppButton {
                  small: true
                  text: strings.t("session.switch")
                  foregroundOverride: root.foreground
                  onClicked: root.switchToBackground(modelData)
                }
                AppButton {
                  small: true
                  text: strings.t("session.stop")
                  foregroundOverride: root.foreground
                  onClicked: root.stopBackgroundSession(modelData.key)
                }
              }
            }
          }

          // ---- cross-tab transfer strip -------------------------------------
          RowLayout {
            width: parent.width
            spacing: Style.space(6)
            visible: root.transferBusy && root.effectiveTab !== "files"

            Text {
              textFormat: Text.PlainText
              text: "󰔄"
              color: Commons.Color.accent
              font.family: root.fontFamily
              font.pixelSize: Style.font.bodySmall
              RotationAnimation on rotation {
                from: 0; to: 360; duration: Style.duration(900); loops: Animation.Infinite
                running: root.transferBusy && !Style.reduceMotion
              }
            }
            Text {
              Layout.fillWidth: true
              textFormat: Text.PlainText
              text: root.transferLabel !== "" ? root.transferLabel : "…"
              color: root.muted
              font.family: root.fontFamily
              font.pixelSize: Style.font.bodySmall
              elide: Text.ElideRight
            }
            AppButton {
              small: true
              text: strings.t("action.cancel")
              foregroundOverride: root.foreground
              onClicked: root.cancelTransfer()
            }
          }

          // ---- tabs ---------------------------------------------------------
          RowLayout {
            width: parent.width
            spacing: Style.space(4)
            visible: root.connected && !root.paused

            AppButton {
              Layout.fillWidth: true
              small: true
              verticalPadding: Style.space(6)
              tone: root.effectiveTab === "phone" ? "selected" : "ghost"
              text: "1  " + strings.t("tabs.phone")
              foregroundOverride: root.foreground
              horizontalPadding: Style.space(5)
              onClicked: root.setTab("phone")
            }
            AppButton {
              Layout.fillWidth: true
              small: true
              verticalPadding: Style.space(6)
              tone: root.effectiveTab === "files" ? "selected" : "ghost"
              text: "2  " + strings.t("tabs.files")
              foregroundOverride: root.foreground
              horizontalPadding: Style.space(5)
              onClicked: root.setTab("files")
            }
            AppButton {
              Layout.fillWidth: true
              small: true
              verticalPadding: Style.space(6)
              tone: root.effectiveTab === "media" ? "selected" : "ghost"
              text: "3  " + strings.t("tabs.media")
              foregroundOverride: root.foreground
              horizontalPadding: Style.space(5)
              onClicked: root.setTab("media")
            }
            AppButton {
              Layout.fillWidth: true
              small: true
              verticalPadding: Style.space(6)
              tone: root.effectiveTab === "tools" ? "selected" : "ghost"
              text: "4  " + strings.t("tabs.tools")
              foregroundOverride: root.foreground
              horizontalPadding: Style.space(5)
              onClicked: root.setTab("tools")
            }
          }

          // ---- panes --------------------------------------------------------
          PhonePane {
            id: phonePane
            app: root
            visible: !root.paused && root.effectiveTab === "phone"
          }
          FilesPane {
            id: filesPane
            app: root
            visible: !root.paused && root.effectiveTab === "files"
          }
          MediaPane {
            app: root
            visible: !root.paused && root.effectiveTab === "media"
          }
          ToolsPane {
            app: root
            visible: !root.paused && root.effectiveTab === "tools"
          }
        }
      }
    }
  }
}
