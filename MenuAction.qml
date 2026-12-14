import QtQuick
import QtQuick.Layouts

Rectangle {
    id: row

    required property string label
    required property string glyph
    property string detail: ""
    property string caption: ""
    property url thumbnail: ""
    property bool destructive: false
    property bool current: false
    property bool closable: false
    readonly property bool highlighted: enabled && (hover.hovered || activeFocus)
    readonly property color ink: destructive ? ThemeService.danger : ThemeService.textPrimary

    signal triggered()
    signal dismissRequested()

    width: parent.width
    implicitHeight: caption ? Math.max(48, ThemeService.fontSize * 3 + 5) : Math.max(30, ThemeService.fontSize * 2 + 3)
    radius: Math.max(0, Math.min(height / 2, ConfigService.cornerRadius - 6))
    color: !highlighted ? "transparent" : destructive
        ? ThemeService.withAlpha(ThemeService.danger, 0.15) : ThemeService.menuHover
    Behavior on color { ColorAnimation { duration: ConfigService.duration(75) } }

    Accessible.role: Accessible.MenuItem
    Accessible.name: label
    Accessible.onPressAction: triggered()
    activeFocusOnTab: true
    Keys.onReturnPressed: triggered()
    Keys.onEnterPressed: triggered()
    Keys.onSpacePressed: triggered()

    HoverHandler { id: hover }
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: row.triggered()
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: row.closable ? 4 : 10
        spacing: 10

        Item {
            Layout.preferredWidth: row.caption ? Math.round(row.height * 0.65) : symbol.implicitWidth
            Layout.preferredHeight: Layout.preferredWidth

            Image {
                id: preview
                anchors.fill: parent
                source: row.thumbnail
                fillMode: Image.PreserveAspectFit
                sourceSize: Qt.size(96, 96)
                asynchronous: true
                mipmap: true
            }

            MenuGlyph {
                id: symbol
                anchors.centerIn: parent
                visible: preview.status !== Image.Ready
                name: row.glyph
                ink: row.current ? ThemeService.accent : row.ink
                opacity: row.highlighted || row.current ? 1 : 0.82
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            Text {
                Layout.fillWidth: true
                text: row.label
                renderType: Text.NativeRendering
                textFormat: Text.PlainText
                elide: row.caption ? Text.ElideMiddle : Text.ElideRight
                color: row.ink
                font.family: ThemeService.fontFamily
                font.pixelSize: ThemeService.fontSize
                font.weight: row.current ? Font.Medium : Font.Normal
            }
            Text {
                visible: !!row.caption
                renderType: Text.NativeRendering
                Layout.fillWidth: true
                text: row.caption
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: ThemeService.textSecondary
                font.family: ThemeService.fontFamily
                font.pixelSize: ThemeService.smallFontSize
            }
        }

        Text {
            visible: !!row.detail
            renderType: Text.NativeRendering
            Layout.maximumWidth: row.width * 0.23
            text: row.detail
            textFormat: Text.PlainText
            elide: Text.ElideRight
            font.family: ThemeService.fontFamily
            font.pixelSize: ThemeService.smallFontSize
            color: ThemeService.textSecondary
        }

        Rectangle {
            visible: row.closable
            implicitWidth: row.height - 8
            implicitHeight: implicitWidth
            radius: width / 2
            color: dismiss.containsMouse ? ThemeService.withAlpha(ThemeService.danger, 0.22) : "transparent"

            MenuGlyph {
                anchors.centerIn: parent
                name: "close"
                ink: dismiss.containsMouse ? ThemeService.danger : ThemeService.textSecondary
            }
            MouseArea {
                id: dismiss
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: row.dismissRequested()
            }
        }
    }
}
