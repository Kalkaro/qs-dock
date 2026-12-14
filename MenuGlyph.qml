import QtQuick
import QtQuick.Shapes

Item {
    id: glyph

    required property string name
    property color ink: ThemeService.textPrimary
    implicitWidth: Math.max(16, ThemeService.fontSize + 2)
    implicitHeight: implicitWidth

    Shape {
        width: 20
        height: 20
        anchors.centerIn: parent
        scale: glyph.width / 20
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: glyph.ink
            strokeWidth: 1.65
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin

            PathSvg {
                path: {
                    switch (glyph.name) {
                    case "open": return "M4 16 L16 4 M6 4 H16 V14";
                    case "show": return "M1.5 10 Q10 -2 18.5 10 Q10 22 1.5 10 Z M13 10 A3 3 0 1 1 7 10 A3 3 0 1 1 13 10";
                    case "hide": return "M2 2 L18 18 M7 4.7 Q13 2 18.5 10 L16 13 M4 7 L1.5 10 Q7 18 13 15.3 M7 10 A3 3 0 0 0 10 13";
                    case "window": return "M4 3.5 H16 Q18 3.5 18 5.5 V14.5 Q18 16.5 16 16.5 H4 Q2 16.5 2 14.5 V5.5 Q2 3.5 4 3.5 Z M2 7 H18";
                    case "new": return "M4 2.5 H16 Q17.5 2.5 17.5 4 V16 Q17.5 17.5 16 17.5 H4 Q2.5 17.5 2.5 16 V4 Q2.5 2.5 4 2.5 Z M6 10 H14 M10 6 V14";
                    case "check": return "M3 10 L8 15 L17 5";
                    case "close": return "M5 5 L15 15 M5 15 L15 5";
                    case "quit": return "M10 2 A8 8 0 1 1 9.99 2 Z M7.25 7.25 L12.75 12.75 M12.75 7.25 L7.25 12.75";
                    case "pin": return "M11 2 L18 9 M12 3 L7 7 L3 7.5 L12.5 17 L13 13 L17 8 M7.75 12.25 L2.5 17.5";
                    case "unpin": return "M11 2 L18 9 M12 3 L10 5 M15 10 L17 8 M7 7 L3 7.5 L12.5 17 L13 13 M7.75 12.25 L2.5 17.5 M2 2 L18 18";
                    case "folder": return "M2 5 Q2 3.5 3.5 3.5 H8 L10.5 6 H16.5 Q18 6 18 7.5 V15 Q18 16.5 16.5 16.5 H3.5 Q2 16.5 2 15 Z M2 9 H18";
                    case "trash": return "M2.5 5 H17.5 M7 5 V3 Q7 2 8 2 H12 Q13 2 13 3 V5 M4.5 5 L5.25 16 Q5.4 18 7 18 H13 Q14.6 18 14.75 16 L15.5 5 M8 8.5 V14.5 M12 8.5 V14.5";
                    case "refresh": return "M17 8 A7 7 0 1 0 16.5 13 M17 3.5 V8 H12.5";
                    case "document": return "M4 2 H11 L16 7 V18 H4 Z M11 2 V7 H16 M7 11 H13 M7 14 H11";
                    default: return "";
                    }
                }
            }
        }
    }
}
