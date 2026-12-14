import QtQuick
import QtQuick.Controls

DockPopup {
    id: popup

    itemKey: "__downloads__"
    preferredWidth: Math.max(300, ThemeService.fontSize * 22)
    heading: "Downloads"
    iconName: "folder-download"
    summary: AppService.downloadsTotalCount ? AppService.downloadsTotalCount.toString() : ""
    refreshable: true

    function toggle() {
        if (isOpen) {
            close();
            return;
        }
        AppService.refreshDownloads();
        files.positionViewAtBeginning();
        isOpen = true;
    }

    ListView {
        id: files
        readonly property int rowHeight: Math.max(48, ThemeService.fontSize * 3 + 5)
        width: parent.width
        height: Math.min(Math.max(1, count) * rowHeight, rowHeight * 6.5, popup.maxBodyHeight * 0.7)
        clip: true
        model: AppService.downloadsList
        boundsBehavior: Flickable.StopAtBounds
        ScrollIndicator.vertical: ScrollIndicator {}

        delegate: MenuAction {
            required property var modelData
            width: files.width
            height: files.rowHeight
            label: modelData.name
            glyph: modelData.isDir ? "folder" : "document"
            caption: modelData.sizeText + "  ·  " + modelData.dateText
            thumbnail: modelData.isImage
                ? "file://" + encodeURI(modelData.path).replace(/#/g, "%23").replace(/\?/g, "%3F")
                : AppService.iconSourceFor(modelData.iconName)
            onTriggered: {
                AppService.openFile(modelData.path);
                popup.close();
            }
        }

        Text {
            visible: files.count === 0
            renderType: Text.NativeRendering
            anchors.centerIn: parent
            text: "Folder is empty"
            color: ThemeService.textSecondary
            font.family: ThemeService.fontFamily
            font.pixelSize: ThemeService.fontSize
        }
    }

    MenuDivider {}

    MenuAction {
        label: "Open in Files"
        glyph: "folder"
        onTriggered: {
            AppService.openDownloadsFolder();
            popup.close();
        }
    }
}
