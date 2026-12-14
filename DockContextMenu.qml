import QtQuick
import QtQuick.Controls

DockPopup {
    id: popup

    readonly property var itemData: itemKey ? AppService.itemByKey(itemKey) : null
    readonly property bool isDownloads: itemData?.type === "downloads"
    readonly property bool isTrash: itemData?.type === "trash"
    readonly property bool isRegularApp: !!itemData && !isDownloads && !isTrash
    readonly property var openWindows: itemData?.windows || []

    preferredWidth: Math.max(220, ThemeService.fontSize * (openWindows.length || !itemKey ? 21 : 16))
    heading: !itemKey ? "Hidden Apps" : isTrash ? "Trash" : (itemData?.name || "")
    iconName: itemData?.icon || ""
    summary: isTrash ? (AppService.trashCount ? AppService.trashSizeText : "Empty")
        : isDownloads ? AppService.downloadsTotalCount.toString() : ""

    function openForItem(key) {
        itemKey = key;
        if (isDownloads) AppService.refreshDownloads();
        if (isTrash) AppService.refreshTrash();
        isOpen = !!itemData;
    }

    function openForDock() {
        itemKey = "";
        isOpen = ConfigService.locallyHidden.length > 0;
    }

    onItemDataChanged: if (isOpen && itemKey && !itemData) close()
    onIsOpenChanged: if (isOpen) windows.positionViewAtBeginning()

    Repeater {
        model: popup.itemKey ? [] : ConfigService.locallyHidden
        delegate: MenuAction {
            required property var modelData
            label: "Show " + (modelData.name || modelData.id)
            glyph: "show"
            onTriggered: {
                popup.close();
                ConfigService.restoreApp(modelData.id);
            }
        }
    }

    ListView {
        id: windows
        readonly property int rowHeight: Math.max(30, ThemeService.fontSize * 2 + 3)
        visible: count > 0
        width: parent.width
        height: Math.min(count * rowHeight, rowHeight * 6.5, popup.maxBodyHeight * 0.5)
        model: popup.openWindows
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        ScrollIndicator.vertical: ScrollIndicator {}

        delegate: MenuAction {
            required property var modelData
            width: windows.width
            height: windows.rowHeight
            label: modelData.title || popup.heading
            current: modelData.active
            glyph: current ? "check" : "window"
            detail: (modelData.workspaceName || "").replace(/^special:/, "")
            closable: true
            onTriggered: {
                AppService.focusWindow(modelData.address);
                popup.close();
            }
            onDismissRequested: {
                AppService.closeWindow(modelData.address);
                popup.close();
            }
        }
    }

    MenuDivider { visible: windows.visible }

    MenuAction {
        visible: popup.isRegularApp
        label: popup.openWindows.length ? "New Window" : "Open"
        glyph: popup.openWindows.length ? "new" : "open"
        onTriggered: {
            AppService.launchApp(popup.itemData);
            popup.close();
        }
    }

    MenuAction {
        visible: popup.isRegularApp && !ConfigService.pinsManaged
        label: popup.itemData?.pinned ? "Unpin from Dock" : "Pin to Dock"
        glyph: popup.itemData?.pinned ? "unpin" : "pin"
        onTriggered: {
            AppService.togglePin(popup.itemData);
            popup.close();
        }
    }

    MenuAction {
        visible: popup.isRegularApp
        label: "Hide from Dock"
        glyph: "hide"
        onTriggered: {
            popup.close();
            ConfigService.hideApp(popup.itemData);
        }
    }

    MenuAction {
        visible: popup.isDownloads || popup.isTrash
        label: "Open Folder"
        glyph: "folder"
        onTriggered: {
            if (popup.isTrash) AppService.openTrashFolder();
            else AppService.openDownloadsFolder();
            popup.close();
        }
    }

    MenuAction {
        visible: popup.isDownloads
        label: "Refresh List"
        glyph: "refresh"
        onTriggered: {
            AppService.refreshDownloads();
            popup.close();
        }
    }

    MenuDivider { visible: closeAction.visible }

    MenuAction {
        id: closeAction
        visible: popup.isTrash || popup.openWindows.length > 0
        enabled: !popup.isTrash || (AppService.trashCount > 0 && !AppService.trashBusy)
        opacity: enabled ? 1 : 0.5
        label: popup.isTrash ? "Empty Trash"
            : popup.openWindows.length > 1 ? "Close All Windows" : "Close Window"
        glyph: popup.isTrash ? "trash" : "quit"
        destructive: true
        onTriggered: {
            if (!enabled) return;
            if (popup.isTrash) AppService.emptyTrash();
            else AppService.closeAllWindows(popup.itemData);
            popup.close();
        }
    }
}
