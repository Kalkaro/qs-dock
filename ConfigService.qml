pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string homeDir: Quickshell.env("HOME") || "/tmp"
    readonly property string configHome: Quickshell.env("XDG_CONFIG_HOME") || homeDir + "/.config"
    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || homeDir + "/.local/state") + "/qs-dock"

    property var values: ({})
    property bool forceHidden: false
    property bool loaded: false

    function number(value, fallback, min, max) {
        return typeof value === "number" && isFinite(value) ? Math.max(min, Math.min(max, value)) : fallback;
    }
    function integer(value, fallback, min, max) {
        return Math.round(number(value, fallback, min, max));
    }
    function flag(value, fallback) {
        return typeof value === "boolean" ? value : fallback;
    }
    function stringValue(value, fallback) {
        return typeof value === "string" && value.length ? value : fallback;
    }
    function choice(value, options) {
        return options.includes(value) ? value : options[0];
    }
    function duration(baseMs) {
        return Math.max(16, Math.round(baseMs / animationSpeed));
    }

    readonly property string layerNamespace: stringValue(values.namespace, "qs-dock")
    readonly property var colors: values.colors || ({})
    readonly property string palette: stringValue(values.palette, configHome + "/stylix/palette.json")
    readonly property string themeMode: choice(values.themeMode, ["auto", "pywal", "custom"])
    readonly property real backgroundOpacity: number(values.opacity, 0.8, 0, 1)
    readonly property real borderOpacity: number(values.borderOpacity, 0.2, 0, 1)
    readonly property int cornerRadius: integer(values.cornerRadius, 22, 0, 40)
    readonly property real borderWidth: number(values.borderWidth, 1, 0, 4)
    readonly property string fontFamily: stringValue(values.font?.family, "Inter")
    readonly property int fontSize: integer(values.font?.size, 15, 8, 40)

    readonly property int iconSize: integer(values.iconSize, 48, 28, 84)
    readonly property int iconSpacing: integer(values.iconSpacing, 6, 0, 24)
    readonly property int bottomMargin: integer(values.bottomMargin, 10, 0, 48)
    readonly property real magnificationScale: number(values.magnificationScale, 1.52, 1, 2.2)
    readonly property real magnificationRadius: number(values.magnificationRadius, 2.3, 1, 5)
    readonly property real animationSpeed: number(values.animationSpeed, 1, 0.3, 2.5)
    readonly property string animationEasing: choice(values.animationEasing, ["smooth", "snappy", "bouncy", "gentle"])

    // Shared easing curves & spring parameters driven by animationEasing
    readonly property var easeShowCurve: {
        if (root.animationEasing === "snappy") return [0.20, 1.0, 0.25, 1.0, 1.0, 1.0];
        if (root.animationEasing === "bouncy") return [0.22, 1.12, 0.36, 1.0, 1.0, 1.0];
        if (root.animationEasing === "gentle") return [0.12, 0.96, 0.24, 1.0, 1.0, 1.0];
        return [0.16, 1.0, 0.30, 1.0, 1.0, 1.0];
    }

    readonly property var easeHideCurve: {
        if (root.animationEasing === "snappy") return [0.40, 0.0, 0.25, 1.0, 1.0, 1.0];
        if (root.animationEasing === "bouncy") return [0.45, 0.0, 0.25, 1.0, 1.0, 1.0];
        if (root.animationEasing === "gentle") return [0.38, 0.0, 0.22, 1.0, 1.0, 1.0];
        return [0.40, 0.0, 0.20, 1.0, 1.0, 1.0];
    }

    readonly property var easePopupOpenCurve: {
        if (root.animationEasing === "snappy") return [0.20, 1.04, 0.30, 1.0, 1.0, 1.0];
        if (root.animationEasing === "bouncy") return [0.20, 1.18, 0.34, 1.0, 1.0, 1.0];
        if (root.animationEasing === "gentle") return [0.16, 1.0, 0.28, 1.0, 1.0, 1.0];
        return [0.22, 1.06, 0.36, 1.0, 1.0, 1.0];
    }

    readonly property real springOmega: {
        let base = 24.0;
        if (root.animationEasing === "snappy") base = 34.0;
        else if (root.animationEasing === "bouncy") base = 26.0;
        else if (root.animationEasing === "gentle") base = 16.5;
        return base * root.animationSpeed;
    }

    readonly property real springZeta: {
        if (root.animationEasing === "bouncy") return 0.72;
        return 1.0;
    }

    readonly property bool enableMagnification: flag(values.enableMagnification, true)
    readonly property bool enableLaunchBounce: flag(values.enableLaunchBounce, true)
    readonly property bool enableTooltips: flag(values.enableTooltips, true)
    readonly property bool enableRunningIndicators: flag(values.enableRunningIndicators, true)
    readonly property bool enableGlassHighlight: flag(values.enableGlassHighlight, true) && borderOpacity > 0 && borderWidth > 0

    readonly property bool showOnlyPinned: flag(values.showOnlyPinned, false)
    readonly property bool showRunningUnpinned: flag(values.showRunningUnpinned, !showOnlyPinned)
    readonly property bool showSeparator: flag(values.showSeparator, true)
    readonly property bool showDownloads: flag(values.showDownloads, true)
    readonly property bool showTrash: flag(values.showTrash, true)

    readonly property bool autoHide: flag(values.autoHide, false)
    readonly property bool hideWhenOccupied: flag(values.hideWhenOccupied, !autoHide)
    readonly property bool smartHide: flag(values.smartHide, false)
    readonly property bool revealOnEdge: flag(values.revealOnEdge, true)
    readonly property int showDelayMs: integer(values.showDelayMs, 110, 0, 1000)
    readonly property int hideDelayMs: integer(values.hideDelayMs, 0, 0, 2000)
    readonly property string monitorMode: choice(values.monitorMode, ["primary", "focused", "all", "specific"])
    readonly property string selectedMonitor: stringValue(values.selectedMonitor, "")
    readonly property string fullscreenBehavior: choice(values.fullscreenBehavior, ["hide", "below", "overlay"])
    readonly property string clickAction: choice(values.clickAction, ["focus-or-launch", "launch"])
    readonly property bool reserveSpace: flag(values.reserveSpace, false)

    // A list in config.json owns the pins, including an explicitly empty list.
    property var localPins: null
    property bool stateDirReady: false
    readonly property var pendingWrites: new Map()
    readonly property bool pinsManaged: Array.isArray(values.pinnedApps)
    readonly property bool needsDefaultPins: !pinsManaged && localPins === null
    readonly property var pinnedApps: pinsManaged ? normalizePins(values.pinnedApps) : (localPins || [])

    property var locallyHidden: []
    readonly property var hiddenApps: {
        const configured = Array.isArray(values.hiddenApps) ? values.hiddenApps : [];
        return configured.filter(id => typeof id === "string" && id.length)
            .concat(locallyHidden.map(app => app.id)).map(normalizeAppId);
    }

    function normalizeAppId(id) {
        return id.toLowerCase().replace(/\.desktop$/, "");
    }

    function isAppHidden(id) {
        return !!id && hiddenApps.includes(normalizeAppId(id));
    }

    function hideApp(item) {
        if (!item?.appId || isAppHidden(item.appId)) return;
        locallyHidden = locallyHidden.concat([{ id: item.appId, name: item.name }]);
        saveState(hiddenFile, locallyHidden);
    }

    function restoreApp(id) {
        locallyHidden = locallyHidden.filter(app => app.id !== id);
        saveState(hiddenFile, locallyHidden);
    }

    function normalizePins(entries) {
        const pins = [];
        for (const entry of entries) {
            if (typeof entry === "string" && entry.length) {
                pins.push({ type: "desktop", id: entry });
            } else if (entry && entry.id) {
                pins.push(entry.type === "custom"
                    ? Object.assign({}, entry, { id: String(entry.id) })
                    : { type: "desktop", id: String(entry.id) });
            }
        }
        return pins;
    }

    function applyJson(raw) {
        try {
            const data = JSON.parse(raw);
            if (!data || typeof data !== "object" || Array.isArray(data))
                throw new Error("expected an object");

            // The original dock grouped preferences and mutable pins in one file.
            if (data.apps || data.appearance || data.behavior) {
                const legacy = Object.assign({}, data.apps, data.appearance, data.behavior);
                if (localPins === null && Array.isArray(legacy.pinnedApps))
                    localPins = normalizePins(legacy.pinnedApps);
                delete legacy.pinnedApps;
                legacy.opacity = legacy.backgroundOpacity;
                values = Object.assign(legacy, data);
            } else {
                values = data;
            }
        } catch (error) {
            console.warn("qs-dock: invalid config.json:", error);
        }
    }

    function reload() {
        configFile.reload();
    }

    FileView {
        id: configFile
        path: root.configHome + "/qs-dock/config.json"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.applyJson(text())
    }

    FileView {
        id: pinFile
        path: root.stateDir + "/pins.json"
        blockLoading: true
        atomicWrites: true
        printErrors: false
        onSaveFailed: error => console.warn("qs-dock: cannot save pins:", error)
    }

    FileView {
        id: hiddenFile
        path: root.stateDir + "/hidden-apps.json"
        blockLoading: true
        atomicWrites: true
        printErrors: false
        onSaveFailed: error => console.warn("qs-dock: cannot save hidden apps:", error)
    }

    Component.onCompleted: {
        const hidden = hiddenFile.text();
        if (hidden) {
            try {
                const apps = JSON.parse(hidden);
                if (Array.isArray(apps))
                    locallyHidden = apps.filter(app => typeof app?.id === "string" && app.id.length);
            } catch (error) {
                console.warn("qs-dock: invalid hidden-apps.json:", error);
            }
        }
        const saved = pinFile.text();
        if (saved) {
            try {
                const pins = JSON.parse(saved);
                if (Array.isArray(pins))
                    localPins = normalizePins(pins);
            } catch (error) {
                console.warn("qs-dock: invalid pins.json:", error);
            }
        }
        configFile.text();
        loaded = true;
    }

    Process {
        id: mkdirProc
        command: ["mkdir", "-p", root.stateDir]
        onExited: exitCode => {
            if (exitCode === 0) {
                root.stateDirReady = true;
                root.pendingWrites.forEach((text, file) => file.setText(text));
                root.pendingWrites.clear();
            } else
                console.warn("qs-dock: cannot create", root.stateDir);
        }
    }

    function saveState(file, data) {
        const text = JSON.stringify(data);
        if (stateDirReady)
            file.setText(text);
        else {
            pendingWrites.set(file, text);
            mkdirProc.running = true;
        }
    }

    function savePins(pins) {
        if (pinsManaged || !loaded)
            return;
        localPins = pins;
        saveState(pinFile, pins);
    }

    function setInitialDefaultPins(entries) {
        if (needsDefaultPins)
            savePins(entries);
    }

    function pinDesktopApp(appId) {
        if (appId && !pinnedApps.some(p => p.id.toLowerCase() === appId.toLowerCase()))
            savePins(pinnedApps.concat([{ type: "desktop", id: appId }]));
    }

    function addCustomApp(name, execCmd, iconName, wmClass) {
        if (!execCmd) return;
        savePins(pinnedApps.concat([{
            type: "custom", id: "custom-" + Date.now(),
            name: name || execCmd, exec: execCmd, icon: iconName || "", wmClass: wmClass || ""
        }]));
    }

    function unpinById(appId) {
        if (appId)
            savePins(pinnedApps.filter(p => p.id.toLowerCase() !== appId.toLowerCase()));
    }

    function movePinned(fromIndex, toIndex) {
        if (fromIndex === toIndex || fromIndex < 0 || fromIndex >= pinnedApps.length
            || toIndex < 0 || toIndex >= pinnedApps.length)
            return;
        const next = pinnedApps.slice();
        next.splice(toIndex, 0, next.splice(fromIndex, 1)[0]);
        savePins(next);
    }
}
