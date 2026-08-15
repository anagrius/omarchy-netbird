import QtQuick
import QtQuick.Shapes
import qs.Commons
import qs.Ui

Item {
  id: root

  property real iconSize: Style.font.icon
  property color color: Color.foreground
  property color badgeColor: Color.urgent
  property bool crossed: false
  property bool warning: false
  property bool branded: true

  width: iconSize
  height: iconSize
  implicitWidth: iconSize
  implicitHeight: iconSize

  // Official NetBird mark (512×512 viewBox, content ~y 70–442).
  readonly property color bodyColor: branded ? "#f68330" : root.color
  readonly property color wingColor: branded ? "#f35e32" : Qt.darker(root.color, 1.18)
  readonly property real view: 512
  readonly property real contentTop: 70
  readonly property real contentHeight: 372
  readonly property real pad: iconSize * 0.04
  readonly property real markScale: (iconSize - pad * 2) / view

  Item {
    id: mark
    anchors.fill: parent
    opacity: root.crossed ? 0.5 : 1.0

    Shape {
      width: root.view
      height: root.view
      x: (root.width - width * root.markScale) / 2
      y: (root.height - root.contentHeight * root.markScale) / 2 - root.contentTop * root.markScale
      transformOrigin: Item.TopLeft
      scale: root.markScale
      antialiasing: true
      preferredRendererType: Shape.CurveRenderer
      layer.enabled: true
      layer.samples: 8
      layer.smooth: true

      ShapePath {
        fillColor: root.bodyColor
        strokeColor: "transparent"
        strokeWidth: 0
        PathSvg {
          path: "M512 69.9H363.9c-61.8 5.7-92.5 41.3-104.1 59.3l-5.2 9.1c-.4.8-.6 1.3-.6 1.3l-.1-.1-.8 1.3C144.5 88.1 0 126.9 0 126.9l162 171.8-82.9 143.4h218l71.6-123.8v-.2z"
        }
      }

      ShapePath {
        fillColor: root.wingColor
        strokeColor: "transparent"
        strokeWidth: 0
        PathSvg {
          path: "m253.1 140.8-91.2 157.9 135.2 143.4 71.6-124c-11.3-96.9-58.5-149.7-115.6-177.3"
        }
      }
    }
  }

  Rectangle {
    visible: root.crossed
    anchors.centerIn: parent
    width: parent.width * 1.18
    height: Math.max(2, parent.height * 0.13)
    radius: height / 2
    color: root.color
    rotation: -45
  }

  BorderSurface {
    visible: root.warning
    width: Math.max(7, parent.width * 0.42)
    height: width
    radius: width / 2
    color: root.badgeColor
    anchors.right: parent.right
    anchors.bottom: parent.bottom
    borderSpec: Border.flat(Color.popups.background, 1)

    Text {
      anchors.centerIn: parent
      text: "!"
      color: Color.background
      font.family: Style.font.family
      font.pixelSize: Math.max(6, parent.height * 0.72)
      font.bold: true
    }
  }
}
