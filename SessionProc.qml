import QtQuick
import Quickshell
import Quickshell.Io

// One scrcpy child process, owned by the Panel's session registry.
Item {
  id: root
  visible: false

  property string key: ""
  property string deviceId: ""
  property string serial: ""
  property string mode: "mirror"
  property string label: ""
  property var command: []
  property string stopNotice: ""
  property bool stopping: false
  property bool exited: false
  property bool errDone: false
  property int code: 0
  property string err: ""

  signal finished(bool cancelled, int exitCode, string stderrText)

  property bool _emitted: false

  function start() {
    stopping = false
    exited = false
    errDone = false
    _emitted = false
    code = 0
    err = ""
    proc.command = root.command
    proc.running = true
  }

  function stop() {
    stopping = true
    if (!proc.running) {
      if (exited && errDone) apply()
      return
    }
    try {
      if (proc.processId) proc.signal(15)
      else proc.running = false
    } catch (e) {
      proc.running = false
    }
  }

  function apply() {
    if (!exited || !errDone || _emitted) return
    _emitted = true
    finished(stopping, code, String(err || ""))
  }

  Process {
    id: proc
    running: false
    command: []
    stdout: StdioCollector { waitForEnd: true }
    stderr: StdioCollector {
      id: errOut
      waitForEnd: true
      onStreamFinished: {
        root.err = String(text || "")
        root.errDone = true
        root.apply()
      }
    }
    onExited: function(exitCode) {
      root.code = exitCode
      root.exited = true
      root.apply()
    }
    onRunningChanged: {
      if (running || root.exited) return
      Qt.callLater(function() {
        if (!proc.running && !root.exited) {
          root.exited = true
          root.errDone = true
          root.code = 127
          root.apply()
        }
      })
    }
  }
}
