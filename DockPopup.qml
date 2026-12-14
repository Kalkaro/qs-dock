import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

PanelWindow {
    id: popup

    required property var dockWindow
    default property alias menuItems: rows.data
    property string itemKey: ""
    property string heading: ""
    property string iconName: ""
    property string summary: ""
    property bool refreshable: false
    property int preferredWidth: Math.max(220, ThemeService.fontSize * 16)
    property bool isOpen: false
    readonly property int inset: Math.max(6, Math.ceil(ConfigService.borderWidth) + 4)
    readonly property int edge: 14
    readonly property int tipHeight: 8
    property int iconLift: 0
    readonly property int bottomGap: dockWindow.restPillHeight + ConfigService.bottomMargin + iconLift + 7
    readonly property int maxBodyHeight: Math.max(80, screen.height - bottomGap - tipHeight - 2 * edge)
    readonly property int centerX: Math.round(screen.width / 2 + dockWindow.menuOffset(itemKey))

    function close() { isOpen = false; }

    screen: dockWindow.targetScreen
    visible: isOpen || panel.opacity > 0
    color: "transparent"
    WlrLayershell.namespace: ConfigService.layerNamespace + "-menu"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    exclusiveZone: 0
    anchors { bottom: true; left: true }
    margins.left: Math.max(0, Math.min(screen.width - implicitWidth, centerX - Math.round(implicitWidth / 2)))
    margins.bottom: bottomGap - edge
    implicitWidth: Math.min(screen.width, preferredWidth + 2 * edge)
    implicitHeight: Math.min(maxBodyHeight, rows.implicitHeight + 2 * inset) + 2 * edge + tipHeight
    mask: Region { item: popup.isOpen ? panel : null; radius: panel.curve }

    HyprlandFocusGrab {
        // A click on another dock icon should switch menus, not dismiss the grab.
        windows: [popup, popup.dockWindow]
        active: popup.isOpen
        onCleared: popup.close()
    }

    Item {
        id: panel
        x: popup.edge
        y: popup.edge
        width: parent.width - 2 * popup.edge
        height: parent.height - 2 * popup.edge - popup.tipHeight
        readonly property real curve: Math.max(0, Math.min(ConfigService.cornerRadius, height / 2, width / 2 - 12))
        readonly property real tip: Math.max(curve + 12, Math.min(width - curve - 12, popup.centerX - popup.margins.left - x))

        enabled: popup.isOpen
        focus: popup.isOpen
        Keys.onEscapePressed: popup.close()
        transformOrigin: Item.Bottom
        scale: popup.isOpen ? 1 : 0.94
        opacity: popup.isOpen ? 1 : 0
        transform: Translate {
            y: popup.isOpen ? 0 : 7
            Behavior on y {
                NumberAnimation {
                    duration: ConfigService.duration(popup.isOpen ? 220 : 145)
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: popup.isOpen ? ConfigService.easeShowCurve : ConfigService.easeHideCurve
                }
            }
        }
        Behavior on scale {
            NumberAnimation {
                duration: ConfigService.duration(popup.isOpen ? 220 : 145)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: popup.isOpen ? ConfigService.easePopupOpenCurve : ConfigService.easeHideCurve
            }
        }
        Behavior on opacity {
            NumberAnimation {
                duration: ConfigService.duration(popup.isOpen ? 140 : 125)
                easing.type: Easing.OutCubic
            }
        }

        RectangularShadow {
            anchors.fill: parent
            visible: GraphicsInfo.api !== GraphicsInfo.Software && ConfigService.backgroundOpacity > 0
            radius: panel.curve
            blur: 14
            spread: -2
            offset: Qt.vector2d(0, 3)
            color: Qt.rgba(0, 0, 0, 0.24 * ConfigService.backgroundOpacity)
        }

        // Draw the pointer and panel in one pass so translucent fills never overlap.
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeColor: ThemeService.dockBorder
                strokeWidth: ConfigService.borderWidth || -1
                fillColor: ThemeService.dockBg
                joinStyle: ShapePath.RoundJoin
                PathSvg {
                    path: {
                        const w = panel.width, h = panel.height, r = panel.curve;
                        const t = panel.tip, d = popup.tipHeight;
                        return `M ${r} 0 H ${w-r} A ${r} ${r} 0 0 1 ${w} ${r}
                            V ${h-r} A ${r} ${r} 0 0 1 ${w-r} ${h}
                            H ${t+12} c -5 0 -8 ${d} -12 ${d} s -7 ${-d} -12 ${-d}
                            H ${r} A ${r} ${r} 0 0 1 0 ${h-r}
                            V ${r} A ${r} ${r} 0 0 1 ${r} 0 Z`;
                    }
                }
            }
        }

        Flickable {
            anchors.fill: parent
            anchors.margins: popup.inset
            contentHeight: rows.implicitHeight
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            onVisibleChanged: if (visible) contentY = 0

            Column {
                id: rows
                width: parent.width
                RowLayout {
                    visible: !!popup.heading
                    width: parent.width - 20
                    x: 10
                    height: Math.max(37, ThemeService.fontSize * 2 + 9)
                    spacing: 9

                    Image {
                        Layout.preferredWidth: Math.max(20, ThemeService.fontSize + 6)
                        Layout.preferredHeight: Layout.preferredWidth
                        source: AppService.iconSourceFor(popup.iconName)
                        sourceSize: Qt.size(64, 64)
                        visible: status === Image.Ready
                        fillMode: Image.PreserveAspectFit
                        mipmap: true
                    }

                    Text {
                        Layout.fillWidth: true
                        text: popup.heading
                        renderType: Text.NativeRendering
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        color: ThemeService.textPrimary
                        font.family: ThemeService.fontFamily
                        font.pixelSize: ThemeService.fontSize
                        font.weight: Font.DemiBold
                    }

                    Text {
                        visible: !!popup.summary
                        renderType: Text.NativeRendering
                        Layout.maximumWidth: rows.width * 0.38
                        text: popup.summary
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        color: ThemeService.textSecondary
                        font.family: ThemeService.fontFamily
                        font.pixelSize: ThemeService.smallFontSize
                    }

                    MenuGlyph {
                        visible: popup.refreshable
                        name: "refresh"
                        ink: refresh.containsMouse ? ThemeService.textPrimary : ThemeService.textSecondary
                        MouseArea {
                            id: refresh
                            anchors.fill: parent
                            anchors.margins: -6
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: AppService.refreshDownloads()
                        }
                    }
                }

                MenuDivider { visible: !!popup.heading }
            }
        }
    }
}
