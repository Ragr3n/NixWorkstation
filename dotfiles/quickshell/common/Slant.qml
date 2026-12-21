import QtQuick
import QtQuick.Shapes

// Parallelogram that tiles at `width` pitch; it spills offset/2 past each side.
// lean: 1 draws "\", -1 draws "/".
Item {
    id: root

    property color color: Theme.background
    property int lean: 1
    property real offset: height
    default property alias content: contentItem.data

    implicitWidth: Theme.partWidth
    implicitHeight: Theme.partHeight

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: root.color
            strokeColor: "transparent"
            startX: root.lean > 0 ? -root.offset / 2 : root.offset / 2
            startY: 0
            PathLine { x: root.lean > 0 ? root.width - root.offset / 2 : root.width + root.offset / 2; y: 0 }
            PathLine { x: root.lean > 0 ? root.width + root.offset / 2 : root.width - root.offset / 2; y: root.height }
            PathLine { x: root.lean > 0 ? root.offset / 2 : -root.offset / 2; y: root.height }
            PathLine { x: root.lean > 0 ? -root.offset / 2 : root.offset / 2; y: 0 }
        }
    }

    Item {
        id: contentItem
        anchors.fill: parent
    }
}
