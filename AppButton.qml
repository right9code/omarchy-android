import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Panel button styled from the shell's control tokens with the tones the
// mockup uses: normal, accent, urgent, ghost and selected. Hover, focus and
// disabled handling come from the shell Button; fills and borders follow the
// active theme tokens.
Button {
  id: root

  property string tone: "normal" // normal | accent | urgent | ghost | selected
  property color foregroundOverride: Commons.Color.foreground
  property color accentOverride: Commons.Color.accent
  property color urgentOverride: Commons.Color.urgent
  property bool small: false

  readonly property bool _accent: tone === "accent"
  readonly property bool _urgent: tone === "urgent"
  readonly property bool _ghost: tone === "ghost"
  readonly property bool _selectedTone: tone === "selected"

  fontFamily: Style.font.family
  fontSize: small ? Style.font.bodySmall : Style.font.body
  iconSize: small ? Style.font.body : Style.font.subtitle
  foreground: _accent ? accentOverride : _urgent ? urgentOverride : foregroundOverride
  accent: _accent ? accentOverride : (_urgent ? urgentOverride : Commons.Color.accent)
  selected: _selectedTone
  horizontalPadding: small ? Style.space(8) : Style.space(10)
  verticalPadding: small ? Style.space(3) : Style.space(6)
  opacity: enabled ? 1 : 0.38

  color: !enabled ? "transparent"
    : hot ? (_accent ? Util.alpha(accentOverride, 0.28)
      : _urgent ? Util.alpha(urgentOverride, 0.24)
      : Style.hoverFillFor(foregroundOverride, Commons.Color.accent))
    : _accent ? Util.alpha(accentOverride, 0.20)
    : _urgent ? Util.alpha(urgentOverride, 0.15)
    : _selectedTone ? Style.selectedFillFor(foregroundOverride, Commons.Color.accent)
    : _ghost ? "transparent"
    : Style.normalFillFor(foregroundOverride, Commons.Color.accent)

  borderSpec: !enabled || _ghost || _accent || _urgent ? Border.none()
    : activeFocus ? Border.controlSpec("focus", foregroundOverride, Commons.Color.accent)
    : hot ? Border.controlSpec("hover-cursor", foregroundOverride, Commons.Color.accent)
    : _selectedTone ? Border.flat(Util.alpha(foregroundOverride, 0.34), Math.max(1, Style.normalBorderWidth))
    : Border.controlSpec("normal", foregroundOverride, Commons.Color.accent)

  // Accent / urgent buttons keep their tinted border in every state; only
  // the fill responds to hover so the badge stays recognizable.
  background: BorderSurface {
    visible: root._accent || root._urgent
    anchors.fill: parent
    color: root._accent ? Util.alpha(root.accentOverride, 0.20)
      : Util.alpha(root.urgentOverride, 0.15)
    borderSpec: root._accent
      ? Border.flat(Util.alpha(root.accentOverride, root.hot ? 0.80 : 0.60), Math.max(1, Style.normalBorderWidth))
      : Border.flat(Util.alpha(root.urgentOverride, root.hot ? 0.75 : 0.55), Math.max(1, Style.normalBorderWidth))
    radius: Style.cornerRadius
    // Keep hover feedback visible over the tinted fill.
    Rectangle {
      anchors.fill: parent
      radius: parent.radius
      color: root.hot
        ? (root._accent ? Util.alpha(root.accentOverride, 0.08) : Util.alpha(root.urgentOverride, 0.09))
        : "transparent"
      Behavior on color { ColorAnimation { duration: Style.duration(80) } }
    }
  }
}
