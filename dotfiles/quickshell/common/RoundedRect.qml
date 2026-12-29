import QtQuick
import QtQuick.Shapes

// Rectangle with Hyprland's rounding power: corners follow |x|^p + |y|^p = r^p
// (1 = diagonal cut, 2 = arc, >2.4 = squircle).
Item {
    id: root

    property color color: "#3584e4"
    property color borderColor: "transparent"
    property real borderWidth: 0
    property real radius: 16
    // Corner size across and down; differ for stretched corners
    property real radiusX: radius
    property real radiusY: radius
    property real roundingPower: 2.0
    property int segments: 24

    // The stroke is centred on the path; inset it to stay inside
    readonly property real _i: Math.max(0, borderWidth) / 2
    readonly property real _rx: Math.max(0, Math.min(radiusX - _i, width / 2 - _i))
    readonly property real _ry: Math.max(0, Math.min(radiusY - _i, height / 2 - _i))
    readonly property real _p: Math.max(0.1, roundingPower)

    // Corners counter-clockwise from top-right
    readonly property var _points: {
        const i0 = _i, w = width - i0, h = height - i0, rx = _rx, ry = _ry, e = 2 / _p, n = segments;
        const corners = [
            { cx: w - rx,  cy: i0 + ry, sx: 1,  sy: -1, rev: false },
            { cx: i0 + rx, cy: i0 + ry, sx: -1, sy: -1, rev: true  },
            { cx: i0 + rx, cy: h - ry,  sx: -1, sy: 1,  rev: false },
            { cx: w - rx,  cy: h - ry,  sx: 1,  sy: 1,  rev: true  }
        ];
        const pts = [];
        for (const c of corners) {
            for (let i = 0; i <= n; i++) {
                const t = (c.rev ? n - i : i) / n * Math.PI / 2;
                const x = rx * Math.pow(Math.cos(t), e);
                const y = ry * Math.pow(Math.sin(t), e);
                pts.push(Qt.point(c.cx + c.sx * x, c.cy + c.sy * y));
            }
        }
        pts.push(pts[0]);
        return pts;
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        layer.enabled: true
        layer.samples: 4

        ShapePath {
            fillColor: root.color
            strokeColor: root.borderColor
            strokeWidth: root.borderWidth > 0 ? root.borderWidth : -1

            PathPolyline {
                path: root._points
            }
        }
    }
}
