import QtQuick

Item {
    width: parent.width
    height: 9

    Rectangle {
        x: 10
        y: 4
        width: parent.width - 20
        height: 1
        color: ThemeService.divider
        opacity: 0.65
    }
}
