.pragma library

// Quote a value for the shell that runs inside `adb shell`: adb joins the
// arguments after "shell" into one command string, so a value with spaces
// must arrive already quoted.
function shQuote(s) {
  return "'" + String(s).replace(/'/g, "'\\''") + "'"
}

// Parse `adb devices -l` into [{ serial, state, model }].
function devices(text) {
  var out = []
  var lines = String(text || "").split("\n")
  for (var i = 0; i < lines.length; i++) {
    var line = lines[i].trim()
    if (!line || line.indexOf("List of devices") === 0 || line.indexOf("*") === 0) continue
    var parts = line.split(/\s+/)
    if (parts.length < 2) continue
    var model = ""
    for (var j = 2; j < parts.length; j++) if (parts[j].indexOf("model:") === 0) model = parts[j].slice(6)
    out.push({ serial: parts[0], state: parts[1], model: model })
  }
  return out
}

// Pick the device to act on: preferred first, then the one already in use,
// then any ready device, then a not-offline one (unauthorized, connecting),
// then the first listed.
function pickDevice(list, preferred, current) {
  var arr = Array.isArray(list) ? list : []
  var tries = []
  if (preferred) tries.push(String(preferred))
  if (current && String(current) !== String(preferred || "")) tries.push(String(current))
  for (var t = 0; t < tries.length; t++)
    for (var i = 0; i < arr.length; i++)
      if (arr[i] && arr[i].state === "device" && arr[i].serial === tries[t]) return arr[i]
  for (var j = 0; j < arr.length; j++) if (arr[j] && arr[j].state === "device") return arr[j]
  for (var k = 0; k < arr.length; k++) if (arr[k] && arr[k].state !== "offline") return arr[k]
  return arr.length > 0 ? arr[0] : null
}

// Serial contains a port or is an mDNS wireless-debugging service name.
function isTcpSerial(serial) {
  var s = String(serial || "")
  return s.indexOf(":") >= 0 || /_adb-tls-connect\._tcp/i.test(s)
}

function hostOf(addr) {
  var a = String(addr || "")
  var i = a.lastIndexOf(":")
  return i > 0 ? a.slice(0, i) : a
}

// 100.64.0.0/10, the address range Tailscale assigns to tailnet devices.
function isTailscaleAddress(addr) {
  var host = hostOf(addr)
  var m = /^(\d{1,3})\.(\d{1,3})\.\d{1,3}\.\d{1,3}$/.exec(host)
  if (!m) return false
  var a = Number(m[1]), b = Number(m[2])
  return a === 100 && b >= 64 && b <= 127
}

// Physical USB serials have no host:port; network serials are either
// Tailscale (CGNAT range) or plain Wi-Fi/LAN.
function transportOf(serial) {
  var s = String(serial || "")
  if (!isTcpSerial(s)) return "usb"
  return isTailscaleAddress(hostOf(s)) ? "tailscale" : "wifi"
}

function transportName(serial) {
  var t = transportOf(serial)
  return t === "usb" ? "USB" : t === "tailscale" ? "Tailscale" : "Wi-Fi"
}

// Short serial for the hero pill: the last 7 characters, as the mockup shows.
function shortSerial(serial) {
  var s = String(serial || "")
  return s.length > 7 ? s.slice(-7) : s
}

// Parse Android's `ls -lat` output into entries. Names keep their spaces;
// the " -> target" of a symlink is separated out; `order` keeps the
// newest-first order ls printed.
function entries(text) {
  var out = []
  var lines = String(text || "").split("\n")
  var re = /^([dlpscb-])[rwxsStT-]{9}[.+@]?\s+\d+\s+\S+\s+\S+\s+(\d+)\s+(\d{4}-\d{2}-\d{2}\s+[\d:]+|\w{3}\s+\d+\s+[\d:]+)\s+(.*)$/
  for (var i = 0; i < lines.length; i++) {
    var m = re.exec(lines[i])
    if (!m) continue
    var name = m[4]
    var link = ""
    var arrow = name.indexOf(" -> ")
    if (arrow >= 0) {
      link = name.slice(arrow + 4)
      name = name.slice(0, arrow)
    }
    if (name === "." || name === "..") continue
    out.push({
      kind: m[1] === "d" ? "dir" : m[1] === "l" ? "link" : "file",
      name: name,
      size: Number(m[2]),
      mtime: m[3],
      link: link,
      order: out.length,
    })
  }
  return out
}

function joinPath(dir, name) {
  return String(dir).replace(/\/+$/, "") + "/" + name
}

function parentPath(p) {
  var s = String(p || "/").replace(/\/+$/, "")
  var i = s.lastIndexOf("/")
  return i <= 0 ? "/" : s.slice(0, i)
}

function baseName(p) {
  var s = String(p || "").replace(/\/+$/, "")
  return s.slice(s.lastIndexOf("/") + 1)
}

function humanSize(n) {
  var v = Number(n)
  if (!isFinite(v) || v <= 0) return ""
  var units = ["B", "KB", "MB", "GB", "TB"]
  var i = 0
  while (v >= 1024 && i < units.length - 1) {
    v /= 1024
    i++
  }
  return (i === 0 ? String(v) : v.toFixed(1)) + " " + units[i]
}

// Keep text from the phone short, single-line and safe to display.
function clean(s, max) {
  var t = String(s == null ? "" : s).replace(/[\u0000-\u001f\u007f]/g, " ").trim()
  return t.length > max ? t.slice(0, max) + "…" : t
}

function errorText(out, err, max) {
  var raw = String(err || "").trim() || String(out || "").trim()
  // Drop adb pull/push progress lines like "[ 42%] /sdcard/..." when a real error follows.
  var lines = raw.split("\n").filter(function(line) {
    return !/^\s*\[\s*\d+%\]/.test(line)
  })
  return clean(lines.join(" ").trim() || raw, max || 200)
}

// fzf-style score: the query's characters must appear in order; consecutive
// characters and matches at a word boundary score higher. -1 = no match.
function fuzzyScore(query, text) {
  var q = String(query || "").toLowerCase()
  var s = String(text || "").toLowerCase()
  if (!q) return 0
  var qi = 0, score = 0, last = -2
  for (var i = 0; i < s.length && qi < q.length; i++) {
    if (s[i] !== q[qi]) continue
    score += i === last + 1 ? 2 : 1
    if (i === 0 || /[\\/._ -]/.test(s[i - 1])) score += 2
    last = i
    qi++
  }
  return qi === q.length ? score : -1
}

function filterEntries(list, query) {
  if (!query) return list
  var scored = []
  for (var i = 0; i < list.length; i++) {
    var sc = fuzzyScore(query, list[i].name)
    if (sc >= 0) scored.push({ e: list[i], s: sc, i: i })
  }
  scored.sort(function(a, b) { return b.s - a.s || a.i - b.i })
  return scored.map(function(x) { return x.e })
}

// What the file list shows: hidden filter, fuzzy search (relevance order) or
// the chosen sort with folders first.
function browseEntries(list, query, mode, showHidden) {
  var visible = function(e) { return showHidden || e.name.charAt(0) !== "." }
  if (query) return filterEntries(list, query).filter(visible)
  var arr = list.filter(visible)
  arr.sort(function(a, b) {
    var ad = a.kind === "dir", bd = b.kind === "dir"
    if (ad !== bd) return ad ? -1 : 1
    if (mode === "size") return b.size - a.size || (a.name.toLowerCase() < b.name.toLowerCase() ? -1 : 1)
    if (mode === "date") return a.order - b.order
    return a.name.toLowerCase() < b.name.toLowerCase() ? -1 : 1
  })
  return arr
}

// Path pieces for the breadcrumb, starting at the phone's shared storage
// when the path is inside it, or at "/" otherwise.
function crumbs(p, rootPath) {
  var path = String(p || "/")
  var base = String(rootPath || "/")
  var out = []
  var rest = []
  if (path === base || path.indexOf(base + "/") === 0) {
    out.push({ name: "~", path: base })
    rest = path.slice(base.length).split("/").filter(function(x) { return x !== "" })
    var cur = base
    for (var i = 0; i < rest.length; i++) {
      cur += "/" + rest[i]
      out.push({ name: rest[i], path: cur })
    }
    return out
  }
  out.push({ name: "/", path: "/" })
  rest = path.split("/").filter(function(x) { return x !== "" })
  var acc = ""
  for (var j = 0; j < rest.length; j++) {
    acc += "/" + rest[j]
    out.push({ name: rest[j], path: acc })
  }
  return out
}

// Battery percentage and charging state from `dumpsys battery`.
function batteryInfo(text) {
  var s = String(text || "")
  var m = /level:\s*(\d+)/.exec(s)
  var level = m ? Math.max(0, Math.min(100, Number(m[1]))) : -1
  var status = /status:\s*(\d+)/.exec(s)
  var powered = /(AC|USB|Wireless) powered:\s*true/i.test(s)
  var charging = (status && Number(status[1]) === 2) || (level >= 0 && level < 100 && powered)
  return { level: level, charging: charging }
}

function battery(text) {
  return batteryInfo(text).level
}

// Available space from `df -h <path>` (the last line's Avail column).
function dfFree(text) {
  var lines = String(text || "").trim().split("\n")
  if (lines.length < 2) return ""
  var cols = lines[lines.length - 1].trim().split(/\s+/)
  return cols.length >= 4 ? cols[3] : ""
}

// Saved plugin state, stored inline in this widget's shell.json entry:
// { history, last, folders, names, devices, endpointIndex, lastActiveDeviceId }.
// Older versions kept the same object as a JSON string in `state`; that key
// is still accepted by parseState when migrating.
function emptyState() {
  return {
    history: [],
    last: {},
    folders: {},
    names: {},
    devices: {},
    endpointIndex: {},
    lastActiveDeviceId: "",
  }
}

function cleanPath(s) {
  var t = String(s == null ? "" : s).replace(/[\u0000-\u001f\u007f]/g, "")
  return t.length > 0 && t.length <= 300 ? t : ""
}

function sanitizeDevice(rec) {
  var out = {}
  if (!rec || typeof rec !== "object") return out
  var name = clean(rec.customName, 40)
  if (name) out.customName = name
  var model = clean(rec.model, 40)
  if (model) out.model = model
  var ver = clean(rec.androidVersion, 20)
  if (ver) out.androidVersion = ver
  var folder = cleanPath(rec.lastFolder)
  if (folder) out.lastFolder = folder
  var pt = String(rec.preferredTransport || "")
  if (pt === "usb" || pt === "wifi" || pt === "tailscale") out.preferredTransport = pt
  var eps = {}
  if (rec.endpoints && typeof rec.endpoints === "object") {
    var transports = ["usb", "wifi", "tailscale"]
    for (var i = 0; i < transports.length; i++) {
      var ep = clean(rec.endpoints[transports[i]], 120)
      if (ep) eps[transports[i]] = ep
    }
  }
  out.endpoints = eps
  var ls = Number(rec.lastSeen)
  if (isFinite(ls) && ls > 0) out.lastSeen = Math.floor(ls)
  return out
}

function parseState(s) {
  var empty = emptyState()
  if (!s) return empty
  var d = s
  if (typeof s === "string") {
    try { d = JSON.parse(s) } catch (e) { return empty }
  }
  if (!d || typeof d !== "object") return empty
  var hist = []
  if (Array.isArray(d.history)) {
    for (var i = 0; i < d.history.length && hist.length < 8; i++) {
      var h = d.history[i]
      var a = typeof h === "string" ? h : h && h.a
      var tr = h && h.t ? String(h.t) : ""
      if (typeof a === "string" && a.length > 0 && a.length <= 80) {
        if (!tr) tr = transportOf(a)
        hist.push({ a: a, t: tr })
      }
    }
  }
  var last = {}
  if (d.last && typeof d.last === "object") {
    for (var k in d.last) if (typeof d.last[k] === "string") last[k] = d.last[k].slice(0, 120)
  }
  var folders = {}
  if (d.folders && typeof d.folders === "object") {
    for (var f in d.folders) {
      var fp = cleanPath(d.folders[f])
      if (fp && String(f).length <= 120) folders[String(f)] = fp
    }
  }
  var names = {}
  if (d.names && typeof d.names === "object") {
    for (var n in d.names) {
      var v = clean(d.names[n], 40)
      if (v && String(n).length <= 120) names[String(n)] = v
    }
  }
  var devices = {}
  if (d.devices && typeof d.devices === "object") {
    var keys = Object.keys(d.devices).slice(0, 64)
    for (var di = 0; di < keys.length; di++) {
      var id = String(keys[di])
      if (!id || id.length > 120) continue
      var rec = sanitizeDevice(d.devices[keys[di]])
      if (Object.keys(rec).length > 0) devices[id] = rec
    }
  }
  var endpointIndex = {}
  if (d.endpointIndex && typeof d.endpointIndex === "object") {
    var count = 0
    for (var epKey in d.endpointIndex) {
      if (count >= 128) break
      var epVal = clean(d.endpointIndex[epKey], 120)
      if (epKey && String(epKey).length <= 120 && epVal) {
        endpointIndex[String(epKey)] = epVal
        count++
      }
    }
  }
  var lastActiveDeviceId = clean(d.lastActiveDeviceId, 120)

  // Migrate old per-serial names/folders into device records + endpoint index.
  var seeds = {}
  for (var nk in names) seeds[nk] = true
  for (var fk in folders) seeds[fk] = true
  for (var sk in seeds) {
    if (!devices[sk]) devices[sk] = { endpoints: {} }
    if (!devices[sk].customName && names[sk]) devices[sk].customName = names[sk]
    if (!devices[sk].lastFolder && folders[sk]) devices[sk].lastFolder = folders[sk]
    if (!endpointIndex[sk]) endpointIndex[sk] = sk
    if (sk.length <= 120) {
      var legacyTransport = transportOf(sk)
      if (!devices[sk].endpoints) devices[sk].endpoints = {}
      if (!devices[sk].endpoints[legacyTransport]) devices[sk].endpoints[legacyTransport] = sk
    }
  }

  return {
    history: hist,
    last: last,
    folders: folders,
    names: names,
    devices: devices,
    endpointIndex: endpointIndex,
    lastActiveDeviceId: lastActiveDeviceId,
  }
}

// Combine inline settings with an optional legacy `state` JSON string.
function stateFromSettings(settings, legacy) {
  var s = settings || {}
  var hasInline = Array.isArray(s.history) || (s.last && typeof s.last === "object") ||
    (s.folders && typeof s.folders === "object") || (s.names && typeof s.names === "object") ||
    (s.devices && typeof s.devices === "object") ||
    (s.endpointIndex && typeof s.endpointIndex === "object") ||
    typeof s.lastActiveDeviceId === "string"
  if (hasInline) return parseState({
    history: s.history,
    last: s.last,
    folders: s.folders,
    names: s.names,
    devices: s.devices,
    endpointIndex: s.endpointIndex,
    lastActiveDeviceId: s.lastActiveDeviceId,
  })
  return parseState(legacy || "")
}

function addRecent(history, addr, transport) {
  var out = [{ a: String(addr), t: String(transport || transportOf(addr)) }]
  for (var i = 0; i < history.length; i++) if (history[i].a !== addr && out.length < 8) out.push(history[i])
  return out
}

function removeRecent(history, addr) {
  return history.filter(function(h) { return h.a !== addr })
}

// Parse `tailscale status --json` into backend state + Android peers.
// Peers include offline devices so the UI can show them dimmed.
function tailscaleStatus(jsonText) {
  var out = { ok: false, backendState: "", peers: [] }
  try {
    var d = JSON.parse(String(jsonText || ""))
    if (!d || typeof d !== "object") return out
    out.ok = true
    out.backendState = String(d.BackendState || "")
    var peers = d.Peer || {}
    for (var k in peers) {
      var p = peers[k]
      if (!p || String(p.OS || "").toLowerCase() !== "android") continue
      var ips = Array.isArray(p.TailscaleIPs) ? p.TailscaleIPs : []
      var ip4 = "", ip6 = ""
      for (var i = 0; i < ips.length; i++) {
        var v = String(ips[i] || "")
        if (v.indexOf(":") < 0) { if (!ip4) ip4 = v }
        else if (!ip6) ip6 = v
      }
      var ip = ip4 || ip6
      if (!ip) continue
      out.peers.push({
        id: k,
        name: String(p.HostName || p.DNSName || k),
        dnsName: String(p.DNSName || ""),
        ip: ip,
        ipv6: ip4 === "" && ip6 !== "",
        online: p.Online === true,
        lastSeen: String(p.LastSeen || ""),
      })
    }
    out.peers.sort(function(a, b) {
      if (a.online !== b.online) return a.online ? -1 : 1
      return a.name.toLowerCase() < b.name.toLowerCase() ? -1 : 1
    })
  } catch (e) { /* not JSON or no tailscale */ }
  return out
}

// Online Android peers only (kept for callers that just need connectable ones).
function androidPeers(jsonText) {
  return tailscaleStatus(jsonText).peers.filter(function(p) { return p.online })
}

// `host:port` for an IPv4 or bracketed IPv6 Tailscale peer.
function tailscaleEndpoint(peer, port) {
  var ip = peer && typeof peer === "object" ? String(peer.ip || "") : String(peer || "")
  var p = port || 5555
  if (ip.indexOf(":") >= 0 && ip.charAt(0) !== "[") ip = "[" + ip + "]"
  return ip + ":" + p
}

// Compact relative age for a Tailscale RFC3339 timestamp ("2h").
function relativeAgo(iso) {
  var t = Date.parse(String(iso || ""))
  if (!isFinite(t) || t <= 0) return ""
  var s = Math.max(0, Math.floor((Date.now() - t) / 1000))
  if (s < 60) return s + "s"
  if (s < 3600) return Math.floor(s / 60) + "m"
  if (s < 86400) return Math.floor(s / 3600) + "h"
  return Math.floor(s / 86400) + "d"
}

// Parse `adb mdns services` into connectable/pairing services.
// Output lines are: <instance> <service-type> <host>:<port>
function mdnsServices(text) {
  var out = []
  var lines = String(text || "").split("\n")
  for (var i = 0; i < lines.length; i++) {
    var line = lines[i].trim()
    if (!line || line.indexOf("List of discovered") === 0) continue
    var parts = line.split(/\s+/)
    if (parts.length < 3) continue
    var name = parts[0]
    var type = parts[1]
    var kind = ""
    if (type === "_adb-tls-connect._tcp") kind = "connect"
    else if (type === "_adb-tls-pairing._tcp") kind = "pairing"
    else if (type === "_adb._tcp") kind = "legacy"
    else continue
    var addr = parts[2]
    var host = hostOf(addr)
    var colon = addr.lastIndexOf(":")
    var port = colon > 0 ? parseInt(addr.slice(colon + 1), 10) : 0
    if (!host || !isFinite(port) || port <= 0 || port > 65535) continue
    out.push({
      name: clean(name, 80),
      type: type,
      kind: kind,
      host: host,
      port: port,
      address: host + ":" + port,
    })
  }
  out.sort(function(a, b) {
    if (a.kind !== b.kind) return a.kind === "connect" ? -1 : a.kind === "legacy" ? 1 : -1
    return a.name.toLowerCase() < b.name.toLowerCase() ? -1 : 1
  })
  return out
}

// Probe phone camera availability + Android SDK from a connected device.
var CAMERA_PROBE =
  "echo sdk=$(getprop ro.build.version.sdk); " +
  "echo cams=$(dumpsys media.camera 2>/dev/null | grep -m1 -iE 'camera devices' | grep -oE '[0-9]+' | head -1); " +
  "echo hascam=$(pm list features 2>/dev/null | grep -c 'android.hardware.camera')"

function parseCameraProbe(text) {
  var s = String(text || "")
  var sdkM = /sdk=(\d+)/.exec(s)
  var camsM = /cams=(\d+)/.exec(s)
  var hasM = /hascam=(\d+)/.exec(s)
  var cams = camsM ? Number(camsM[1]) : -1
  if (cams <= 0 && hasM) {
    var n = Number(hasM[1])
    cams = n > 0 ? 1 : 0
  }
  return { sdk: sdkM ? Number(sdkM[1]) : 0, cameras: cams }
}

// USB tethering through Android's `svc usb setFunctions` (supported on
// recent Android releases; hidden in Tools when the usage text lacks it).
function supportsUsbTether(usageText) {
  return /setFunctions/.test(String(usageText || ""))
}

function usbFunctions(text) {
  var lines = String(text || "").trim().split("\n")
  return (lines.length > 0 ? lines[lines.length - 1] : "").trim()
}

function tetherActive(functionsText) {
  return /(^|,)(rndis|ncm)(,|$)/.test(usbFunctions(functionsText))
}

// `adb shell input text` treats spaces as %s and needs shell quoting for the
// rest; only printable ASCII is accepted. Returns "" when unsupported.
function inputText(text) {
  var s = String(text || "")
  if (!s || /[^\x20-\x7e]/.test(s)) return ""
  return shQuote(s.replace(/%/g, "\\%").replace(/ /g, "%s"))
}

// Local argv for a shell snippet that prints a non-clashing path under dir.
// The untrusted file name is passed as a positional argument, never inlined.
var UNIQUE_PATH_SCRIPT =
  'd="$1"; n="$2"; c="$d/$n"; i=1; ' +
  'while [ -e "$c" ]; do ' +
  'case "$n" in .?*) base="$n"; ext="";; *.*) base="${n%.*}"; ext=".${n##*.}";; *) base="$n"; ext="";; esac; ' +
  'c="$d/$base ($i)$ext"; i=$((i+1)); ' +
  'done; printf "%s" "$c"'

function uniquePathArgv(dir, name) {
  return ["sh", "-c", UNIQUE_PATH_SCRIPT, "sh", String(dir), String(name)]
}

// Probe script for v4l2loopback: prints "loaded" or "missing", then one
// "videoN=card label" line per V4L2 device.
var LOOPBACK_PROBE = "if [ -d /sys/module/v4l2loopback ]; then echo loaded; else echo missing; fi; " +
  "for d in /sys/class/video4linux/video*; do [ -r \"$d/name\" ] || continue; " +
  "echo \"$(basename \"$d\")=$(cat \"$d/name\" 2>/dev/null)\"; done"

function parseLoopback(text) {
  var lines = String(text || "").split("\n")
  var loaded = false
  var found = []
  for (var i = 0; i < lines.length; i++) {
    var line = lines[i].trim()
    if (!line) continue
    if (line === "loaded") { loaded = true; continue }
    if (line === "missing") continue
    var eq = line.indexOf("=")
    if (eq <= 0) continue
    var dev = "/dev/" + line.slice(0, eq)
    var label = line.slice(eq + 1).trim()
    if (/dummy|loopback|v4l2|phonewebcam/i.test(label)) found.push({ device: dev, label: label })
  }
  if (found.length === 0) return { loaded: loaded, device: "", label: "", available: false, devices: [] }
  return { loaded: loaded, device: found[0].device, label: found[0].label, available: loaded, devices: found }
}

function tailscaleOf(addr) {
  return isTailscaleAddress(addr)
}
