import QtQuick
import QtQuick.Shapes

Item {
    id: hexagonContainer
    width: 200
    height: 173.2 // 1:0.866, a regular hexagon

    property color fillColor: "#3584e4"
    property color strokeColor: "#ffffff"
    property int strokeWidth: 1

    Shape {
        anchors.fill: parent
        layer.enabled: true
        layer.samples: 4

        ShapePath {
            fillColor: hexagonContainer.fillColor
            strokeColor: hexagonContainer.strokeColor
            strokeWidth: hexagonContainer.strokeWidth

            PathPolyline {
                path: [
                    Qt.point(hexagonContainer.width * 0.25, 0),
                    Qt.point(hexagonContainer.width * 0.75, 0),
                    Qt.point(hexagonContainer.width, hexagonContainer.height * 0.5),
                    Qt.point(hexagonContainer.width * 0.75, hexagonContainer.height),
                    Qt.point(hexagonContainer.width * 0.25, hexagonContainer.height),
                    Qt.point(0, hexagonContainer.height * 0.5),
                    Qt.point(hexagonContainer.width * 0.25, 0)
                ]
            }
        }
    }
}