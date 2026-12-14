import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

PanelWindow {
    id: dockWindow

    // Screen assigned by shell.qml Variants
    property var targetScreen: null
    screen: targetScreen

    color: "transparent"
    visible: !ConfigService.forceHidden

    // Wayland Layer Shell configuration
    WlrLayershell.namespace: ConfigService.layerNamespace
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    // Fullscreen, solo gamescope/Proton & layer priority
    readonly property bool fullscreenActive: targetScreen
        ? AppService.hasFullscreenOnMonitor(targetScreen.name)
        : false

    readonly property bool soloGameActive: targetScreen
        ? AppService.hasSoloGamescopeOrProtonOnMonitor(targetScreen.name)
        : false

    // Disable mouse-edge dock access whenever an app is fullscreen (unless user
    // explicitly chose fullscreenBehavior === "overlay") or a single gamescope /
    // Proton instance is the only visible window on screen.
    readonly property bool suppressEdgeAccess: (fullscreenActive && ConfigService.fullscreenBehavior !== "overlay")
        || soloGameActive

    WlrLayershell.layer: {
        if (ConfigService.fullscreenBehavior === "overlay" && !soloGameActive)
            return WlrLayer.Overlay;
        if (ConfigService.fullscreenBehavior === "below")
            return WlrLayer.Top;
        // "hide" mode: stay on Overlay normally (never toggle on auto-hide so
        // Hyprland never replays layersIn slide), drop to Top when suppressed
        return suppressEdgeAccess ? WlrLayer.Top : WlrLayer.Overlay;
    }

    // Optional screen space reservation (never active during autoHide/hideWhenOccupied/smartHide)
    readonly property bool reserveNow: ConfigService.reserveSpace
        && !ConfigService.autoHide
        && !ConfigService.hideWhenOccupied
        && !ConfigService.smartHide
    exclusionMode: reserveNow ? ExclusionMode.Normal : ExclusionMode.Ignore
    exclusiveZone: reserveNow ? (restPillHeight + ConfigService.bottomMargin) : 0

    // Anchor bottom-center ONLY with generous headroom for Apple parting-wave expansion + tooltip
    anchors {
        bottom: true
    }

    readonly property int maxMagnifiedIcon: Math.ceil(ConfigService.iconSize * Math.max(1.0, ConfigService.magnificationScale))
    readonly property int maxWaveExtraWidth: Math.ceil(
        ConfigService.iconSize * Math.max(0, ConfigService.magnificationScale - 1.0)
        * Math.max(2.0, ConfigService.magnificationRadius * 1.15)
    )

    implicitWidth: Math.min(
        targetScreen ? targetScreen.width : 1920,
        Math.max(restPillWidth + maxWaveExtraWidth + 96, 480)
    )
    implicitHeight: maxMagnifiedIcon + ConfigService.bottomMargin + 128

    // -------------------------------------------------------------------------
    // Incremental ListModel Sync (Zero Delegate Churn -> Buttery Animations!)
    // -------------------------------------------------------------------------
    ListModel {
        id: dockModel
    }

    property int modelVersion: 0
    property bool initialLayoutDone: false
    property var _pendingFlipMap: null
    property real _pendingOldTotalWidth: -1

    function captureVisualSnapshot() {
        const snap = {};
        const stageX = (interactionBand.width - dockWindow.currentTotalWidth) * 0.5;
        for (let i = 0; i < dockModel.count; i++) {
            const row = dockModel.get(i);
            const del = iconRepeater.itemAt(i);
            if (row && del) {
                snap[row.key] = stageX + del.x + del.dragOffset + del.reorderOffset + del.layoutShiftX;
            }
        }
        return snap;
    }

    function syncDockModel() {
        const src = AppService.dockItems || [];
        const srcKeys = {};
        for (let i = 0; i < src.length; i++) {
            srcKeys[src[i].key] = true;
        }
        if (hoveredKey && !srcKeys[hoveredKey]) {
            hoveredKey = "";
            hoveredIndex = -1;
        }

        // Capture current visual positions for smooth FLIP transition on add/remove/reorder
        if (dockWindow.initialLayoutDone && dockModel.count > 0 && dockWindow._pendingFlipMap === null) {
            dockWindow._pendingFlipMap = captureVisualSnapshot();
            dockWindow._pendingOldTotalWidth = dockWindow.currentTotalWidth;
        }

        // 1. Remove items no longer present
        for (let i = dockModel.count - 1; i >= 0; i--) {
            if (!srcKeys[dockModel.get(i).key]) {
                dockModel.remove(i);
            }
        }

        // 2. Insert, move, and update in-place to match exact order
        for (let i = 0; i < src.length; i++) {
            const it = src[i];
            let existingIdx = -1;
            for (let j = i; j < dockModel.count; j++) {
                if (dockModel.get(j).key === it.key) {
                    existingIdx = j;
                    break;
                }
            }

            const rowObj = {
                key: String(it.key),
                itemType: String(it.type),
                appId: String(it.appId || ""),
                pinnedIndex: Number(it.pinnedIndex),
                isPinned: Boolean(it.pinned),
                appName: String(it.name || ""),
                iconName: String(it.icon || ""),
                windowCount: Number(it.windowCount || 0),
                isRunning: Boolean(it.isRunning),
                isActive: Boolean(it.isActive),
                isUrgent: Boolean(it.isUrgent)
            };

            if (existingIdx === -1) {
                dockModel.insert(i, rowObj);
            } else {
                if (existingIdx !== i) {
                    dockModel.move(existingIdx, i, 1);
                }
                const cur = dockModel.get(i);
                if (cur.itemType !== rowObj.itemType) dockModel.setProperty(i, "itemType", rowObj.itemType);
                if (cur.appId !== rowObj.appId) dockModel.setProperty(i, "appId", rowObj.appId);
                if (cur.pinnedIndex !== rowObj.pinnedIndex) dockModel.setProperty(i, "pinnedIndex", rowObj.pinnedIndex);
                if (cur.isPinned !== rowObj.isPinned) dockModel.setProperty(i, "isPinned", rowObj.isPinned);
                if (cur.appName !== rowObj.appName) dockModel.setProperty(i, "appName", rowObj.appName);
                if (cur.iconName !== rowObj.iconName) dockModel.setProperty(i, "iconName", rowObj.iconName);
                if (cur.windowCount !== rowObj.windowCount) dockModel.setProperty(i, "windowCount", rowObj.windowCount);
                if (cur.isRunning !== rowObj.isRunning) dockModel.setProperty(i, "isRunning", rowObj.isRunning);
                if (cur.isActive !== rowObj.isActive) dockModel.setProperty(i, "isActive", rowObj.isActive);
                if (cur.isUrgent !== rowObj.isUrgent) dockModel.setProperty(i, "isUrgent", rowObj.isUrgent);
            }
        }

        dockWindow.modelVersion += 1;
        Qt.callLater(dockWindow.applyLayoutTransition);
    }

    function applyLayoutTransition() {
        const snap = dockWindow._pendingFlipMap;
        const oldTotal = dockWindow._pendingOldTotalWidth;
        dockWindow._pendingFlipMap = null;
        dockWindow._pendingOldTotalWidth = -1;

        // Recompute layout geometry without advancing time
        stepWaveFrame(0);

        if (snap && dockWindow.initialLayoutDone) {
            const newStageX = (interactionBand.width - dockWindow.currentTotalWidth) * 0.5;
            for (let i = 0; i < dockModel.count; i++) {
                const row = dockModel.get(i);
                const del = iconRepeater.itemAt(i);
                if (!row || !del) continue;
                const oldVisX = snap[row.key];
                if (oldVisX !== undefined) {
                    const newVisX = newStageX + del.x + del.dragOffset + del.reorderOffset;
                    const delta = oldVisX - newVisX;
                    if (Math.abs(delta) > 0.25 && Math.abs(delta) < 600) {
                        del.layoutShiftX = delta;
                    } else {
                        del.layoutShiftX = 0;
                        del.layoutShiftVel = 0;
                    }
                }
            }
            if (oldTotal > 0) {
                const widthDrop = oldTotal - dockWindow.currentTotalWidth;
                if (widthDrop > 0.5) {
                    dockWindow.pillWidthExtra += widthDrop;
                }
            }
            wakePhysics();
        } else {
            dockWindow.initialLayoutDone = true;
            wakePhysics();
        }
    }

    Connections {
        target: AppService
        function onDockItemsChanged() {
            dockWindow.syncDockModel();
        }
    }

    Component.onCompleted: {
        syncDockModel();
        evaluateVisibility();
    }

    // -------------------------------------------------------------------------
    // Auto-Hide, Empty-Workspace Reveal, Smart-Hide & Fullscreen State Machine
    // -------------------------------------------------------------------------
    property bool dockHovered: false
    property bool edgeHovered: false
    property bool revealRequested: false

    readonly property int slotPitch: ConfigService.iconSize + ConfigService.iconSpacing
    readonly property int sepWidth: 16
    readonly property int restPillHeight: ConfigService.iconSize + 24

    readonly property real restContentWidth: {
        const _v = dockWindow.modelVersion;
        let w = 0;
        for (let i = 0; i < dockModel.count; i++) {
            const row = dockModel.get(i);
            w += (row && row.itemType === "separator") ? sepWidth : slotPitch;
        }
        return Math.max(48, w);
    }

    readonly property int restPillWidth: Math.max(96, Math.ceil(restContentWidth) + 24)

    readonly property bool workspaceHasWindows: targetScreen
        ? AppService.hasWindowsOnActiveWorkspace(targetScreen.name)
        : false

    readonly property bool windowOverlapsDock: (ConfigService.smartHide && targetScreen)
        ? AppService.hasWindowOverlap(targetScreen.name, restPillWidth, restPillHeight, ConfigService.bottomMargin)
        : false

    // Start off-screen and use the normal edge delay for the first reveal.
    property bool startupHidden: true
    property bool dockHidden: true
    onDockHiddenChanged: if (!dockHidden) startupHidden = false

    // Once a workspace is occupied, its usual hide/reveal rules take over.
    onWorkspaceHasWindowsChanged: if (workspaceHasWindows && ConfigService.hideWhenOccupied) startupHidden = false

    readonly property bool shouldAutoHideNow: {
        if (suppressEdgeAccess)
            return true;
        if (fullscreenActive && ConfigService.fullscreenBehavior === "hide")
            return true;
        if (ConfigService.autoHide)
            return true;
        if (ConfigService.hideWhenOccupied && workspaceHasWindows)
            return true;
        if (ConfigService.smartHide && windowOverlapsDock)
            return true;
        return startupHidden && ConfigService.revealOnEdge;
    }

    // Keep the dock anchored through the fade when switching between menus.
    readonly property bool popupVisible: contextMenu.visible || downloadsPopup.visible
    readonly property bool keepVisible: !suppressEdgeAccess && (windowPointer.hovered
        || dockHovered || edgeHovered || revealRequested || isDragging)

    function evaluateVisibility(hideImmediately = false) {
        if (suppressEdgeAccess) {
            showTimer.stop();
            hideTimer.stop();
            dockHidden = true;
            return;
        }

        if (!shouldAutoHideNow || popupVisible) {
            showTimer.stop();
            hideTimer.stop();
            dockHidden = false;
            return;
        }

        if (keepVisible) {
            hideTimer.stop();
            if (dockHidden) {
                if (ConfigService.showDelayMs <= 0) dockHidden = false;
                else if (!showTimer.running) showTimer.start();
            }
        } else {
            showTimer.stop();
            if (!dockHidden) {
                if (hideImmediately || ConfigService.hideDelayMs <= 0) dockHidden = true;
                else if (!hideTimer.running) hideTimer.start();
            }
        }
    }

    Timer {
        id: showTimer
        interval: Math.max(0, ConfigService.showDelayMs)
        repeat: false
        onTriggered: {
            if (!dockWindow.suppressEdgeAccess && dockWindow.keepVisible)
                dockWindow.dockHidden = false;
        }
    }

    Timer {
        id: hideTimer
        interval: Math.max(0, ConfigService.hideDelayMs)
        repeat: false
        onTriggered: {
            if (dockWindow.shouldAutoHideNow && !dockWindow.keepVisible && !dockWindow.popupVisible)
                dockWindow.dockHidden = true;
        }
    }

    // A newly occupied workspace should hide as promptly as an empty one reveals.
    onShouldAutoHideNowChanged: evaluateVisibility(ConfigService.hideWhenOccupied && workspaceHasWindows)
    onPopupVisibleChanged: evaluateVisibility()
    onKeepVisibleChanged: evaluateVisibility()
    onFullscreenActiveChanged: evaluateVisibility()
    onSuppressEdgeAccessChanged: {
        if (suppressEdgeAccess) {
            edgeHovered = false;
            dockHovered = false;
            pointerActive = false;
            revealRequested = false;
            hoveredKey = "";
            hoveredIndex = -1;
            contextMenu.close();
            downloadsPopup.close();
        }
        evaluateVisibility();
    }

    // -------------------------------------------------------------------------
    // Zero-Allocation VSync-Locked Spring Parting-Wave & FLIP Physics Engine
    //   - Exact analytical damped harmonic oscillator (C1 velocity-continuous!)
    //   - Frame-rate independent (identical smoothness at 60/144/240/280 Hz)
    //   - ZERO per-frame allocations & ZERO idle CPU when settled
    // -------------------------------------------------------------------------
    property bool pointerActive: false
    property bool pointerLocked: false
    property real targetRestX: restContentWidth / 2
    property string hoveredKey: ""
    property string hoveredName: ""
    property int hoveredIndex: -1
    property real hoveredCenterInStage: 0
    property real hoveredIconScale: 1.0
    property real currentTotalWidth: restContentWidth

    // Smooth pill contraction absorber when items are removed
    property real pillWidthExtra: 0.0
    property real pillWidthExtraVel: 0.0

    // Smooth tooltip horizontal glide state
    property real tooltipCenterX: 0.0
    property real tooltipCenterVel: 0.0
    property bool _tooltipHasPos: false

    // Reusable scalar registers for zero-allocation spring integration
    property real _spX: 0.0
    property real _spV: 0.0

    readonly property bool iconHoverActive: pointerActive
        && !isDragging
        && !popupVisible
        && !dockHidden
        && !slideInAnim.running
        && !(edgeHovered && shouldAutoHideNow && ConfigService.revealOnEdge)

    // Keep the wave at the click position as the pointer moves into the menu.
    property real menuWaveX: -1
    readonly property bool holdMenuWave: contextMenu.visible && contextMenu.itemKey !== ""
        && menuWaveX >= 0 && !isDragging && !dockHidden && !slideInAnim.running
    readonly property real waveCenterX: holdMenuWave ? menuWaveX : targetRestX
    readonly property bool waveEngaged: (iconHoverActive || holdMenuWave)
        && ConfigService.enableMagnification
        && ConfigService.magnificationScale > 1.001

    function wakePhysics() {
        if (!wavePhysics.running)
            wavePhysics.running = true;
    }

    function updateWaveFrame() {
        stepWaveFrame(0);
        wakePhysics();
    }

    onWaveEngagedChanged: wakePhysics()
    onWaveCenterXChanged: wakePhysics()
    onHoveredIndexChanged: wakePhysics()
    onRestContentWidthChanged: updateWaveFrame()

    Connections {
        target: ConfigService
        function onIconSizeChanged() { dockWindow.updateWaveFrame(); }
        function onIconSpacingChanged() { dockWindow.updateWaveFrame(); }
        function onMagnificationScaleChanged() { dockWindow.updateWaveFrame(); }
        function onMagnificationRadiusChanged() { dockWindow.updateWaveFrame(); }
        function onEnableMagnificationChanged() { dockWindow.updateWaveFrame(); }
        function onAnimationSpeedChanged() { dockWindow.wakePhysics(); }
        function onAnimationEasingChanged() { dockWindow.wakePhysics(); }
    }

    // Exact analytical damped harmonic oscillator step (writes result to _spX, _spV)
    function integrateSpring(x, v, target, omega, zeta, dt) {
        const dx = x - target;
        if (zeta < 0.999) {
            const wd = omega * Math.sqrt(1.0 - zeta * zeta);
            const e = Math.exp(-zeta * omega * dt);
            const c = Math.cos(wd * dt);
            const sn = Math.sin(wd * dt);
            const b = (v + zeta * omega * dx) / wd;
            dockWindow._spX = target + e * (dx * c + b * sn);
            dockWindow._spV = e * ((b * wd - dx * zeta * omega) * c - (dx * wd + b * zeta * omega) * sn);
        } else {
            const e = Math.exp(-omega * dt);
            const vPlusWdx = v + omega * dx;
            dockWindow._spX = target + (dx + vPlusWdx * dt) * e;
            dockWindow._spV = (v - omega * vPlusWdx * dt) * e;
        }
    }

    FrameAnimation {
        id: wavePhysics
        running: false
        onTriggered: {
            const dt = Math.min(0.033, Math.max(0.001, frameTime > 0 ? frameTime : 0.004));
            dockWindow.stepWaveFrame(dt);
        }
    }

    function stepWaveFrame(dt) {
        const n = dockModel.count;
        const base = ConfigService.iconSize;
        const gap = ConfigService.iconSpacing;
        const pitch = base + gap;
        const maxS = ConfigService.magnificationScale;
        const radiusPx = Math.max(pitch * 1.1, ConfigService.magnificationRadius * pitch);
        const engaged = dockWindow.waveEngaged;
        const cursorRestX = dockWindow.waveCenterX;
        const sepW = dockWindow.sepWidth;
        const omega = ConfigService.springOmega;
        const zeta = ConfigService.springZeta;
        const advance = dt > 0;

        let restCursor = 0;
        let curX = 0;
        let anyActive = false;

        for (let i = 0; i < n; i++) {
            const row = dockModel.get(i);
            const del = iconRepeater.itemAt(i);
            const isSep = row && row.itemType === "separator";

            let sf = del ? del.slotFactor : 1.0;
            if (del && advance) {
                if (Math.abs(sf - 1.0) > 0.0004 || Math.abs(del.slotVel) > 0.002) {
                    integrateSpring(sf, del.slotVel, 1.0, omega * 0.85, 1.0, dt);
                    sf = Math.max(0.0, Math.min(1.0, dockWindow._spX));
                    del.slotFactor = sf;
                    del.slotVel = dockWindow._spV;
                    anyActive = true;
                } else {
                    sf = 1.0;
                    del.slotFactor = 1.0;
                    del.slotVel = 0.0;
                }

                if (Math.abs(del.layoutShiftX) > 0.05 || Math.abs(del.layoutShiftVel) > 0.5) {
                    integrateSpring(del.layoutShiftX, del.layoutShiftVel, 0.0, omega * 0.90, Math.max(0.86, zeta), dt);
                    del.layoutShiftX = dockWindow._spX;
                    del.layoutShiftVel = dockWindow._spV;
                    anyActive = true;
                } else if (del.layoutShiftX !== 0.0 || del.layoutShiftVel !== 0.0) {
                    del.layoutShiftX = 0.0;
                    del.layoutShiftVel = 0.0;
                }
            }

            if (isSep) {
                const w = sepW * sf;
                if (del) {
                    del.x = curX;
                    del.width = w;
                    del.iconScale = 1.0;
                    del.iconScaleVel = 0.0;
                }
                restCursor += sepW;
                curX += w;
            } else {
                const restCenter = restCursor + pitch * 0.5;
                let targetS = 1.0;
                if (engaged) {
                    const d = Math.abs(cursorRestX - restCenter);
                    if (d < radiusPx) {
                        const bell = 0.5 * (1.0 + Math.cos(Math.PI * d / radiusPx));
                        targetS = 1.0 + (maxS - 1.0) * bell;
                    }
                }

                let s = del ? del.iconScale : 1.0;
                if (del && advance) {
                    if (Math.abs(s - targetS) > 0.0004 || Math.abs(del.iconScaleVel) > 0.002) {
                        const sZeta = targetS > 1.001 ? zeta : Math.max(0.88, zeta);
                        integrateSpring(s, del.iconScaleVel, targetS, omega, sZeta, dt);
                        s = Math.max(0.94, dockWindow._spX);
                        del.iconScale = s;
                        del.iconScaleVel = dockWindow._spV;
                        anyActive = true;
                    } else {
                        s = targetS;
                        del.iconScale = targetS;
                        del.iconScaleVel = 0.0;
                    }
                }

                const w = (base * s + gap) * sf;
                if (del) {
                    del.x = curX;
                    del.width = w;
                }
                if (i === dockWindow.hoveredIndex) {
                    dockWindow.hoveredCenterInStage = curX + w * 0.5;
                    dockWindow.hoveredIconScale = s;
                }
                restCursor += pitch;
                curX += w;
            }
        }

        if (advance) {
            if (Math.abs(dockWindow.pillWidthExtra) > 0.06 || Math.abs(dockWindow.pillWidthExtraVel) > 0.5) {
                integrateSpring(dockWindow.pillWidthExtra, dockWindow.pillWidthExtraVel, 0.0, omega * 0.85, 1.0, dt);
                dockWindow.pillWidthExtra = Math.max(0.0, dockWindow._spX);
                dockWindow.pillWidthExtraVel = dockWindow._spV;
                anyActive = true;
            } else if (dockWindow.pillWidthExtra !== 0.0 || dockWindow.pillWidthExtraVel !== 0.0) {
                dockWindow.pillWidthExtra = 0.0;
                dockWindow.pillWidthExtraVel = 0.0;
            }
        }

        const totalW = Math.max(48, curX);
        dockWindow.currentTotalWidth = totalW;

        // Smooth tooltip horizontal glide synced with exact stage center (zero 1-frame lag!)
        if (tooltipContainer.shown && dockWindow.hoveredIndex >= 0) {
            const stageLeftInBand = (interactionBand.width - totalW) * 0.5;
            const ttTarget = interactionBand.x + stageLeftInBand + dockWindow.hoveredCenterInStage;
            if (!dockWindow._tooltipHasPos) {
                dockWindow.tooltipCenterX = ttTarget;
                dockWindow.tooltipCenterVel = 0.0;
                dockWindow._tooltipHasPos = true;
            } else if (advance) {
                if (Math.abs(dockWindow.tooltipCenterX - ttTarget) > 0.08 || Math.abs(dockWindow.tooltipCenterVel) > 0.5) {
                    integrateSpring(dockWindow.tooltipCenterX, dockWindow.tooltipCenterVel, ttTarget, omega * 1.25, 1.0, dt);
                    dockWindow.tooltipCenterX = dockWindow._spX;
                    dockWindow.tooltipCenterVel = dockWindow._spV;
                    anyActive = true;
                } else {
                    dockWindow.tooltipCenterX = ttTarget;
                    dockWindow.tooltipCenterVel = 0.0;
                }
            }
        }

        if (advance && !anyActive) {
            wavePhysics.running = false;
        }
    }

    readonly property bool menuOpen: contextMenu.isOpen

    // Follow the enlarged icon for context menus and the resting slot otherwise.
    function menuOffset(key) {
        if (!key) return 0;
        let x = -restContentWidth / 2;
        for (let i = 0; i < dockModel.count; i++) {
            const row = dockModel.get(i);
            if (row.key === key) {
                const icon = iconRepeater.itemAt(i);
                if (holdMenuWave && icon && contextMenu.itemKey === key)
                    return icon.x + icon.width / 2 - currentTotalWidth / 2;
                return x + slotPitch / 2;
            }
            x += row.itemType === "separator" ? sepWidth : slotPitch;
        }
        return 0;
    }

    function openContextMenuForIndex(idx, toggle = false) {
        if (suppressEdgeAccess) return;
        downloadsPopup.close();
        const row = idx >= 0 && idx < dockModel.count ? dockModel.get(idx) : null;
        const key = row && row.itemType !== "separator" ? row.key : "";
        if (toggle && contextMenu.isOpen && contextMenu.itemKey === key)
            contextMenu.close();
        else if (key) {
            menuWaveX = waveEngaged && hoveredKey === key ? targetRestX : -1;
            contextMenu.openForItem(key);
        } else
            contextMenu.openForDock();
    }

    function closeContextMenu() {
        contextMenu.close();
        downloadsPopup.close();
    }

    function openDownloadsPopup() {
        if (suppressEdgeAccess) return;
        contextMenu.close();
        downloadsPopup.toggle();
    }

    function updateHoverFromStageX(xInStage) {
        if (dockWindow.pointerLocked)
            return;
        const totalW = Math.max(1, dockWindow.currentTotalWidth);
        const clamped = Math.max(0, Math.min(totalW, xInStage));

        // Monotonic mapping into rest-space (mathematically 0% feedback oscillation)
        targetRestX = (clamped / totalW) * dockWindow.restContentWidth;

        // Identify exact icon directly under pointer
        let foundIdx = -1;
        for (let i = 0; i < dockModel.count; i++) {
            const row = dockModel.get(i);
            if (!row || row.itemType === "separator")
                continue;
            const del = iconRepeater.itemAt(i);
            if (!del) continue;
            if (xInStage >= del.x && xInStage <= (del.x + del.width)) {
                foundIdx = i;
                dockWindow.hoveredCenterInStage = del.x + del.width * 0.5;
                dockWindow.hoveredIconScale = del.iconScale;
                break;
            }
        }

        hoveredIndex = foundIdx;
        if (foundIdx >= 0) {
            const it = dockModel.get(foundIdx);
            hoveredKey = it.key;
            hoveredName = it.appName;
        } else {
            hoveredKey = "";
        }
    }

    // -------------------------------------------------------------------------
    // Drag & Drop Reorder State (Zero Mid-Drag Model Rebuilds!)
    // -------------------------------------------------------------------------
    property int dragSource: -1
    property int dragTarget: -1
    property string draggingKey: ""
    readonly property bool isDragging: dragSource >= 0

    function reorderOffsetFor(pinnedIdx) {
        if (dragSource < 0 || dragTarget < 0 || pinnedIdx < 0)
            return 0;
        const pitch = dockWindow.slotPitch;
        if (dragSource < dragTarget && pinnedIdx > dragSource && pinnedIdx <= dragTarget)
            return -pitch;
        if (dragSource > dragTarget && pinnedIdx >= dragTarget && pinnedIdx < dragSource)
            return pitch;
        return 0;
    }

    function beginDrag(key, pinnedIdx) {
        dragSource = pinnedIdx;
        dragTarget = pinnedIdx;
        draggingKey = key;
        hoveredKey = "";
        hoveredIndex = -1;
    }

    function updateDrag(centerXInStage) {
        if (dragSource < 0) return;
        const pitch = Math.max(1, dockWindow.slotPitch);
        // Visible slots can skip hidden pins in the saved order.
        let slot = Math.min(dockModel.count - 1, Math.max(0, Math.floor(centerXInStage / pitch)));
        while (slot >= 0 && !dockModel.get(slot).isPinned)
            slot--;
        if (slot >= 0)
            dragTarget = dockModel.get(slot).pinnedIndex;
    }

    function finishDrag() {
        const from = dragSource;
        const to = dragTarget;
        const willMove = from >= 0 && to >= 0 && from !== to;

        if (willMove) {
            // Snapshot visual coordinates BEFORE clearing dragOffset/reorderOffset for zero-jump FLIP
            dockWindow._pendingFlipMap = captureVisualSnapshot();
            dockWindow._pendingOldTotalWidth = dockWindow.currentTotalWidth;
        } else {
            // Smoothly spring the released icon back into its original slot
            for (let i = 0; i < dockModel.count; i++) {
                const del = iconRepeater.itemAt(i);
                if (del && Math.abs(del.dragOffset) > 0.1) {
                    del.layoutShiftX += del.dragOffset;
                }
            }
        }

        dragSource = -1;
        dragTarget = -1;
        draggingKey = "";

        for (let i = 0; i < dockModel.count; i++) {
            const del = iconRepeater.itemAt(i);
            if (del) del.dragOffset = 0;
        }

        if (willMove) {
            ConfigService.movePinned(from, to);
        } else {
            wakePhysics();
        }
    }

    // -------------------------------------------------------------------------
    // Precise Input Region Mask (Transparent background NEVER blocks windows!)
    // -------------------------------------------------------------------------
    mask: Region {
        item: dockWindow.suppressEdgeAccess
            ? null
            : (dockWindow.dockHidden
                ? (ConfigService.revealOnEdge ? edgeRevealStrip : null)
                : dockHitBox)

        Region {
            item: (!dockWindow.suppressEdgeAccess && !dockWindow.dockHidden && ConfigService.revealOnEdge)
                ? edgeRevealStrip
                : null
        }
    }

    // -------------------------------------------------------------------------
    // Root Surface Layout
    // -------------------------------------------------------------------------
    Item {
        id: rootContainer
        anchors.fill: parent

        // Thin 4px bottom-edge hot strip to reveal hidden dock (FIXED size!)
        Item {
            id: edgeRevealStrip
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(parent.width, Math.max(dockWindow.restPillWidth + 120, 420))
            height: 4

            HoverHandler {
                enabled: !dockWindow.suppressEdgeAccess
                onHoveredChanged: {
                    dockWindow.edgeHovered = hovered;
                }
            }
        }

        // FIXED-SIZE input hitbox during hover -> ZERO Wayland set_input_region commits at 240fps!
        Item {
            id: dockHitBox
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            width: Math.min(parent.width, dockWindow.restPillWidth + dockWindow.maxWaveExtraWidth + 24)
            height: dockWindow.maxMagnifiedIcon + ConfigService.bottomMargin + 30

            MouseArea {
                anchors.fill: parent
                enabled: contextMenu.isOpen || downloadsPopup.isOpen
                acceptedButtons: Qt.AllButtons
                onClicked: dockWindow.closeContextMenu()
            }

            HoverHandler {
                id: hitBoxHover
                enabled: !dockWindow.suppressEdgeAccess
                onHoveredChanged: {
                    dockWindow.dockHovered = hovered || dockHoverHandler.hovered;
                }
            }
        }

        // Authentic Apple macOS physical slide-in / slide-out with directional easing curves
        Item {
            id: slideContainer
            anchors.fill: parent

            readonly property real hiddenSlideY: dockPill.height + ConfigService.bottomMargin + 20
            property real slideY: 0
            property bool _slideInitialized: false

            function animateSlideTo(hidden) {
                slideInAnim.stop();
                slideOutAnim.stop();
                const target = hidden ? hiddenSlideY : 0;
                const dist = Math.abs(target - slideY);
                if (dist < 0.5) {
                    slideY = target;
                    return;
                }
                const ratio = Math.max(0.35, Math.min(1.0, dist / Math.max(1, hiddenSlideY)));
                const animation = hidden ? slideOutAnim : slideInAnim;
                animation.from = slideY;
                animation.to = target;
                animation.duration = ConfigService.duration(Math.round(310 * ratio));
                animation.restart();
            }

            NumberAnimation {
                id: slideInAnim
                target: slideContainer
                property: "slideY"
                easing.type: Easing.BezierSpline
                easing.bezierCurve: ConfigService.easeShowCurve
            }

            NumberAnimation {
                id: slideOutAnim
                target: slideContainer
                property: "slideY"
                easing.type: Easing.BezierSpline
                easing.bezierCurve: ConfigService.easeHideCurve
            }

            onHiddenSlideYChanged: {
                if (!slideInAnim.running && !slideOutAnim.running && dockWindow.dockHidden)
                    slideY = hiddenSlideY;
            }

            Component.onCompleted: {
                slideY = dockWindow.dockHidden ? hiddenSlideY : 0;
                _slideInitialized = true;
            }

            Connections {
                target: dockWindow
                function onDockHiddenChanged() {
                    if (slideContainer._slideInitialized)
                        slideContainer.animateSlideTo(dockWindow.dockHidden);
                    else
                        slideContainer.slideY = dockWindow.dockHidden ? slideContainer.hiddenSlideY : 0;
                }
            }

            visible: slideY < hiddenSlideY - 0.5
            opacity: Math.max(0.0, Math.min(1.0, (hiddenSlideY - slideY) / Math.max(1, hiddenSlideY * 0.22)))

            transform: Translate {
                y: slideContainer.slideY
            }

            // -----------------------------------------------------------------
            // Crisp Apple macOS Tooltip (spring-glides horizontally, locked Y!)
            // -----------------------------------------------------------------
            Item {
                id: tooltipContainer
                readonly property string hoverKey: ConfigService.enableTooltips
                    && dockWindow.iconHoverActive
                    && dockWindow.hoveredIndex >= 0
                    ? dockWindow.hoveredKey : ""
                property bool shown: false
                property real showProgress: 0.0

                onHoverKeyChanged: {
                    shown = false;
                    if (hoverKey)
                        tooltipDelay.restart();
                    else
                        tooltipDelay.stop();
                }

                Timer {
                    id: tooltipDelay
                    interval: 1500
                    onTriggered: {
                        // Keep the previous name during fade-out when switching icons.
                        tooltipText.text = dockWindow.hoveredName;
                        tooltipContainer.shown = true;
                    }
                }

                NumberAnimation {
                    id: ttShowAnim
                    target: tooltipContainer
                    property: "showProgress"
                    to: 1.0
                    duration: ConfigService.duration(155)
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: ConfigService.easePopupOpenCurve
                }

                NumberAnimation {
                    id: ttHideAnim
                    target: tooltipContainer
                    property: "showProgress"
                    to: 0.0
                    duration: ConfigService.duration(115)
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: ConfigService.easeHideCurve
                }

                onShowProgressChanged: {
                    if (showProgress < 0.02 && !shown)
                        dockWindow._tooltipHasPos = false;
                }

                onShownChanged: {
                    if (shown) {
                        ttHideAnim.stop();
                        dockWindow.wakePhysics();
                        ttShowAnim.restart();
                    } else {
                        ttShowAnim.stop();
                        ttHideAnim.restart();
                    }
                }

                readonly property real hoveredScale: dockWindow.hoveredIconScale
                readonly property real iconExtraHeight: Math.max(0, (hoveredScale - 1.0) * ConfigService.iconSize)

                x: Math.round(Math.max(
                    10,
                    Math.min(rootContainer.width - width - 10, dockWindow.tooltipCenterX - width / 2)
                ))

                // Direct Y binding tracks magnifying icon at full native refresh rate (zero restart jitter!)
                y: Math.round(Math.max(4, dockPill.y - iconExtraHeight - height - 13) + (1.0 - showProgress) * 7)

                readonly property int tipHeight: 6
                width: Math.max(28, Math.ceil(tooltipText.implicitWidth) + 20)
                height: Math.ceil(tooltipText.implicitHeight) + 10 + tipHeight

                visible: showProgress > 0.01
                opacity: showProgress
                transformOrigin: Item.Bottom
                scale: 0.90 + 0.10 * showProgress

                Behavior on width {
                    enabled: tooltipContainer.shown && tooltipContainer.showProgress > 0.15
                    NumberAnimation {
                        duration: ConfigService.duration(130)
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: ConfigService.easeShowCurve
                    }
                }

                // One outline avoids a stroke or overlapping translucent fills at the tip.
                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        fillColor: ThemeService.tooltipBg
                        strokeColor: ThemeService.dockBorder
                        strokeWidth: ConfigService.borderWidth || -1
                        joinStyle: ShapePath.RoundJoin
                        PathSvg {
                            path: {
                                const inset = ConfigService.borderWidth / 2;
                                const right = tooltipContainer.width - inset;
                                const tip = tooltipContainer.tipHeight;
                                const bottom = tooltipContainer.height - tip - inset;
                                const center = tooltipContainer.width / 2;
                                const r = 8 - inset;
                                return `M 8 ${inset} H ${right-r} A ${r} ${r} 0 0 1 ${right} 8
                                    V ${bottom-r} A ${r} ${r} 0 0 1 ${right-r} ${bottom}
                                    H ${center+tip} l ${-tip} ${tip} l ${-tip} ${-tip}
                                    H 8 A ${r} ${r} 0 0 1 ${inset} ${bottom-r}
                                    V 8 A ${r} ${r} 0 0 1 8 ${inset} Z`;
                            }
                        }
                    }
                }

                Text {
                    id: tooltipText
                    renderType: Text.NativeRendering
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: -tooltipContainer.tipHeight / 2
                    textFormat: Text.PlainText
                    color: ThemeService.textPrimary
                    font.family: ThemeService.fontFamily
                    font.pixelSize: ThemeService.smallFontSize
                    font.weight: Font.Medium
                }
            }

            // -----------------------------------------------------------------
            // Main Translucent Floating Glass Dock Pill (frame-locked width!)
            // -----------------------------------------------------------------
            Rectangle {
                id: dockPill
                x: (parent.width - width) * 0.5
                anchors.bottom: parent.bottom
                anchors.bottomMargin: ConfigService.bottomMargin
                z: 1

                readonly property real padX: 12
                width: Math.max(92, dockWindow.currentTotalWidth + dockWindow.pillWidthExtra + padX * 2)
                height: ConfigService.iconSize + 24

                Behavior on height {
                    NumberAnimation {
                        duration: ConfigService.duration(180)
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: ConfigService.easeShowCurve
                    }
                }
                Behavior on radius {
                    NumberAnimation {
                        duration: ConfigService.duration(180)
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: ConfigService.easeShowCurve
                    }
                }

                radius: Math.min(ConfigService.cornerRadius, Math.floor(height / 2))
                color: ThemeService.dockBg
                border.width: ConfigService.borderWidth
                border.color: ThemeService.dockBorder

                // Inner subtle bevel rim (macOS Sonoma/Sequoia glass edge depth)
                Rectangle {
                    visible: ConfigService.enableGlassHighlight && dockPill.height > 20
                    anchors.fill: parent
                    anchors.margins: Math.max(1, Math.ceil(ConfigService.borderWidth))
                    radius: Math.max(0, dockPill.radius - Math.max(1, Math.ceil(ConfigService.borderWidth)))
                    color: "transparent"
                    border.width: 1
                    border.color: ThemeService.isLightPalette
                        ? Qt.rgba(1, 1, 1, 0.45)
                        : Qt.rgba(0, 0, 0, 0.28)
                }

                // Right-click on empty dock background opens Dock menu
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.RightButton
                    onClicked: dockWindow.openContextMenuForIndex(-1, true)
                }
            }

            // -----------------------------------------------------------------
            // Continuous Hover Tracking Zone (FIXED width -> zero hover churn!)
            // -----------------------------------------------------------------
            Item {
                id: interactionBand
                x: (parent.width - width) * 0.5
                anchors.bottom: dockPill.bottom
                width: Math.min(rootContainer.width, dockWindow.restPillWidth + dockWindow.maxWaveExtraWidth + 24)
                height: Math.max(dockPill.height, dockWindow.maxMagnifiedIcon + 26)
                z: 2

                HoverHandler {
                    id: dockHoverHandler
                    onHoveredChanged: {
                        dockWindow.dockHovered = hovered || hitBoxHover.hovered;
                        if (hovered) {
                            const pt = iconStage.mapFromItem(interactionBand, point.position.x, point.position.y);
                            const insidePill = pt.x >= -14 && pt.x <= dockWindow.currentTotalWidth + 14;
                            dockWindow.pointerActive = insidePill;
                            if (insidePill)
                                dockWindow.updateHoverFromStageX(pt.x);
                        } else {
                            dockWindow.pointerActive = false;
                            dockWindow.hoveredKey = "";
                            dockWindow.hoveredIndex = -1;
                        }
                    }
                    onPointChanged: {
                        if (hovered) {
                            const pt = iconStage.mapFromItem(interactionBand, point.position.x, point.position.y);
                            const insidePill = pt.x >= -14 && pt.x <= dockWindow.currentTotalWidth + 14;
                            dockWindow.pointerActive = insidePill;
                            if (insidePill) {
                                dockWindow.updateHoverFromStageX(pt.x);
                            } else {
                                dockWindow.hoveredKey = "";
                                dockWindow.hoveredIndex = -1;
                            }
                        }
                    }
                }

                // Frame-locked Apple Parting-Wave Stage (ZERO Row reflow, ZERO allocations!)
                Item {
                    id: iconStage
                    // Center anchors round to pixels as magnification changes the row width.
                    x: (parent.width - width) * 0.5
                    anchors.bottom: parent.bottom
                    width: dockWindow.currentTotalWidth
                    height: ConfigService.iconSize + 24

                    Repeater {
                        id: iconRepeater
                        model: dockModel

                        onCountChanged: Qt.callLater(dockWindow.updateWaveFrame)

                        DockIcon {
                            required property int index
                            required property var model

                            itemKey: model.key
                            itemType: model.itemType
                            appId: model.appId
                            pinnedIndex: model.pinnedIndex
                            isPinned: model.isPinned
                            appName: model.appName
                            iconName: model.iconName
                            windowCount: model.windowCount
                            isRunning: model.isRunning
                            isActive: model.isActive
                            isUrgent: model.isUrgent

                            isDragMode: dockWindow.isDragging
                            isBeingDragged: dockWindow.isDragging && dockWindow.draggingKey === model.key
                            reorderOffset: dockWindow.reorderOffsetFor(model.pinnedIndex)
                            slotFactor: dockWindow.initialLayoutDone ? 0.0 : 1.0

                            Component.onCompleted: Qt.callLater(dockWindow.updateWaveFrame)

                            onClicked: k => {
                                const it = AppService.itemByKey(k);
                                if (!it) return;
                                contextMenu.close();
                                if (it.type === "downloads") {
                                    dockWindow.openDownloadsPopup();
                                } else if (it.type === "trash") {
                                    downloadsPopup.close();
                                    AppService.refreshTrash();
                                    AppService.openTrashFolder();
                                } else {
                                    downloadsPopup.close();
                                    AppService.activateOrLaunch(it);
                                }
                            }

                            onMiddleClicked: k => {
                                const it = AppService.itemByKey(k);
                                if (!it) return;
                                dockWindow.closeContextMenu();
                                if (it.type === "downloads") {
                                    AppService.openDownloadsFolder();
                                } else if (it.type === "trash") {
                                    AppService.openTrashFolder();
                                } else {
                                    AppService.launchApp(it);
                                }
                            }

                            onRightClicked: dockWindow.openContextMenuForIndex(index, true)

                            onPressStateChanged: p => dockWindow.pointerLocked = p

                            onDragStarted: (k, pIdx) => dockWindow.beginDrag(k, pIdx)
                            onDragMoved: cx => dockWindow.updateDrag(cx)
                            onDragFinished: () => dockWindow.finishDrag()
                        }
                    }
                }

                // Empty state hint if user unpins everything & hides running apps
                Row {
                    visible: dockModel.count === 0
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: Math.round((dockPill.height - height) / 2)
                    spacing: 8

                    Text {
                        text: "Dock is empty"
                        renderType: Text.NativeRendering
                        textFormat: Text.PlainText
                        color: ThemeService.textSecondary
                        font.family: ThemeService.fontFamily
                        font.pixelSize: ThemeService.smallFontSize
                    }
                }
            }
        }

        // Window-level HoverHandler guarantees zero-gap auto-hide reveal handoff
        HoverHandler {
            id: windowPointer
            enabled: !dockWindow.suppressEdgeAccess
        }
    }

    // -------------------------------------------------------------------------
    // Right-Click Context Menu & Downloads Stack Popups
    // -------------------------------------------------------------------------
    DockContextMenu {
        id: contextMenu
        dockWindow: dockWindow
        // The resting icon has 11 px of space above it inside the dock.
        iconLift: dockWindow.holdMenuWave && dockWindow.waveEngaged
            ? Math.max(0, dockWindow.maxMagnifiedIcon - ConfigService.iconSize - 11) : 0
    }

    DownloadsPopup {
        id: downloadsPopup
        dockWindow: dockWindow
    }
}
