import QtQuick

// A window's titlebar as hyprbars draws it with the current theme, for the
// copies of windows the dock draws itself (Exposé, the minimize genie): a
// screen copy of a window holds only its content, hyprbars' titlebar is drawn
// by the compositor around it.
Rectangle {
  id: bar

  // { height, color, text, textSize }, as hyprbars has them.
  property var style: ({ height: 0, color: "#353b44", text: "#d2d7da", textSize: 12 })
  property string title: ""
  // How much the window is scaled: the titlebar follows it.
  property real shrink: 1
  // Room the title leaves on the right at the least, besides hyprbars' buttons.
  property real minButtonsRoom: 0
  property real buttonsOpacity: 1

  color: style.color

  Text {
    // Clear of hyprbars' buttons.
    readonly property real buttonsRoom: Math.max(bar.minButtonsRoom, (3 * 20 + 2 * 8 + 16) * bar.shrink)
    x: 10 * bar.shrink
    width: Math.max(0, parent.width - x - buttonsRoom)
    anchors.verticalCenter: parent.verticalCenter
    textFormat: Text.PlainText
    text: bar.title
    elide: Text.ElideRight
    color: bar.style.text
    font.family: "monospace"
    font.pixelSize: Math.max(1, bar.style.textSize * bar.shrink)
    visible: font.pixelSize >= 6
  }
  // hyprbars' own buttons (− □ ×), so the copy matches the window.
  Row {
    anchors.right: parent.right
    anchors.rightMargin: 10 * bar.shrink
    anchors.verticalCenter: parent.verticalCenter
    spacing: 8 * bar.shrink
    opacity: bar.buttonsOpacity
    visible: opacity > 0
    Repeater {
      model: ["−", "□", "×"]
      delegate: Text {
        required property string modelData
        width: 20 * bar.shrink
        horizontalAlignment: Text.AlignHCenter
        textFormat: Text.PlainText
        text: modelData
        color: bar.style.text
        font.family: "monospace"
        font.pixelSize: Math.max(1, bar.style.textSize * bar.shrink)
      }
    }
  }
}
