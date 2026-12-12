import QtQuick
import QtQuick.Controls

DockPopup {
    id: popup

    readonly property var itemData: itemKey ? AppService.itemByKey(itemKey) : null
    readonly property bool isDownloads: itemData?.type === "downloads"
    readonly property bool isTrash: itemData?.type === "trash"
    readonly property bool isRegularApp: !!itemData && !isDownloads && !isTrash
    readonly property var openWindows: itemData?.windows || []

    preferredWidth: Math.max(220, ThemeService.fontSize * (openWindows.length ? 21 : 16))
    heading: isTrash ? "Корзина" : (itemData?.name || "")
    iconName: itemData?.icon || ""
    summary: isTrash ? (AppService.trashCount ? AppService.trashSizeText : "Пусто")
        : isDownloads ? AppService.downloadsTotalCount.toString() : ""

    function openForItem(key) {
        itemKey = key;
        if (isDownloads) AppService.refreshDownloads();
        if (isTrash) AppService.refreshTrash();
        visible = !!itemData;
    }

    function openForDock() {
        itemKey = "";
        visible = true;
    }

    onItemDataChanged: if (visible && itemKey && !itemData) close()
    onVisibleChanged: if (visible) windows.positionViewAtBeginning()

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
        label: popup.openWindows.length ? "Новое окно" : "Открыть"
        glyph: popup.openWindows.length ? "new" : "open"
        onTriggered: {
            AppService.launchApp(popup.itemData);
            popup.close();
        }
    }

    MenuAction {
        visible: popup.isRegularApp && !ConfigService.pinsManaged
        label: popup.itemData?.pinned ? "Открепить из Dock" : "Закрепить в Dock"
        glyph: popup.itemData?.pinned ? "unpin" : "pin"
        onTriggered: {
            AppService.togglePin(popup.itemData);
            popup.close();
        }
    }

    MenuAction {
        visible: popup.isDownloads || popup.isTrash
        label: "Открыть папку"
        glyph: "folder"
        onTriggered: {
            if (popup.isTrash) AppService.openTrashFolder();
            else AppService.openDownloadsFolder();
            popup.close();
        }
    }

    MenuAction {
        visible: popup.isDownloads || !popup.itemKey
        label: popup.isDownloads ? "Обновить список" : "Обновить палитру"
        glyph: "refresh"
        onTriggered: {
            if (popup.isDownloads) AppService.refreshDownloads();
            else ThemeService.reloadTheme();
            popup.close();
        }
    }

    MenuDivider { visible: closeAction.visible }

    MenuAction {
        id: closeAction
        visible: popup.isTrash ? AppService.trashCount > 0 : popup.openWindows.length > 0
        label: popup.isTrash ? "Очистить корзину"
            : popup.openWindows.length > 1 ? "Закрыть все окна" : "Закрыть окно"
        glyph: popup.isTrash ? "trash" : "quit"
        destructive: true
        onTriggered: {
            if (popup.isTrash) AppService.emptyTrash();
            else AppService.closeAllWindows(popup.itemData);
            popup.close();
        }
    }
}
