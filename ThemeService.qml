pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // Pywal cache location (XDG-compliant)
    readonly property string walPath: {
        const cache = Quickshell.env("XDG_CACHE_HOME");
        const base = (cache && cache.length > 0) ? cache : (ConfigService.homeDir + "/.cache");
        return base + "/wal/colors.json";
    }

    property var paletteColors: ({})
    property var wal: null
    readonly property bool pywalAvailable: wal !== null
    readonly property bool usePywal: pywalAvailable && (ConfigService.themeMode === "pywal"
        || (ConfigService.themeMode === "auto" && Object.keys(paletteColors).length === 0))

    function hexColor(value) {
        return typeof value === "string" && /^#?[0-9a-f]{6}$/i.test(value.trim())
            ? "#" + value.trim().replace(/^#/, "") : "";
    }

    function base16(source) {
        const colors = {};
        for (let i = 0; i < 16; ++i) {
            const key = "base0" + i.toString(16).toUpperCase();
            const value = hexColor(source[key] || source[key.toLowerCase()]);
            if (value)
                colors[key] = value;
        }
        return colors;
    }

    readonly property var colors: Object.assign({},
        ConfigService.themeMode === "auto" ? paletteColors : {}, base16(ConfigService.colors))

    // -------------------------------------------------------------------------
    // Color math & WCAG readability helpers
    // -------------------------------------------------------------------------
    function safeColor(hex, fallback) {
        if (!hex || typeof hex !== "string")
            return Qt.color(fallback);
        const s = hex.trim();
        if (!/^#([0-9a-fA-F]{6}|[0-9a-fA-F]{8})$/.test(s))
            return Qt.color(fallback);
        return Qt.color(s);
    }

    function withAlpha(c, a) {
        return Qt.rgba(c.r, c.g, c.b, Math.max(0, Math.min(1, a)));
    }

    function mix(c1, c2, t) {
        const k = Math.max(0, Math.min(1, t));
        return Qt.rgba(
            c1.r + (c2.r - c1.r) * k,
            c1.g + (c2.g - c1.g) * k,
            c1.b + (c2.b - c1.b) * k,
            c1.a + (c2.a - c1.a) * k
        );
    }

    function linearizeChannel(v) {
        return v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4);
    }

    function luminance(c) {
        return 0.2126 * linearizeChannel(c.r)
             + 0.7152 * linearizeChannel(c.g)
             + 0.0722 * linearizeChannel(c.b);
    }

    function contrastRatio(c1, c2) {
        const l1 = luminance(c1);
        const l2 = luminance(c2);
        const lighter = Math.max(l1, l2);
        const darker = Math.min(l1, l2);
        return (lighter + 0.05) / (darker + 0.05);
    }

    // Picks a legible foreground color on top of `bg` (guarantees >= 4.5:1)
    function ensureReadable(candidate, bg, fallbackLight, fallbackDark) {
        if (contrastRatio(candidate, bg) >= 4.5)
            return candidate;
        const light = Qt.color(fallbackLight || "#f5f7fb");
        const dark = Qt.color(fallbackDark || "#14161c");
        return contrastRatio(light, bg) >= contrastRatio(dark, bg) ? light : dark;
    }

    // Ensure accent stands out visibly on `bg` (>= 3.0:1)
    function ensureAccent(candidate, bg) {
        if (contrastRatio(candidate, bg) >= 3.2)
            return candidate;
        const target = isLightPalette ? Qt.color("#1a1d26") : Qt.color("#ffffff");
        let adjusted = candidate;
        for (let step = 0.2; step <= 0.85; step += 0.15) {
            adjusted = mix(candidate, target, step);
            if (contrastRatio(adjusted, bg) >= 3.2)
                return adjusted;
        }
        return adjusted;
    }

    // -------------------------------------------------------------------------
    // Explicit Base16 colors take precedence in every mode.
    // -------------------------------------------------------------------------
    readonly property color rawBg: colors.base00 || (usePywal
        ? safeColor(wal.special.background, "#161821")
        : safeColor(ConfigService.values.customBackground, "#161821"))
    readonly property color rawFg: usePywal
        ? safeColor(wal.special.foreground, "#eef1f8")
        : safeColor(ConfigService.values.customForeground, "#eef1f8")
    readonly property color rawAccent: {
        if (!usePywal)
            return safeColor(ConfigService.values.customAccent, "#7aa2f7");
        const blue = safeColor(wal.colors.color4, "#7aa2f7");
        const purple = safeColor(wal.colors.color5, "#bb9af7");
        return contrastRatio(purple, rawBg) >= contrastRatio(blue, rawBg) ? purple : blue;
    }
    readonly property color rawBorderBase: hexColor(ConfigService.values.borderColor) || colors.base05 || (usePywal
        ? (isLightPalette ? Qt.color("#14161c") : safeColor(wal.colors.color6, "#7dcfff"))
        : safeColor(ConfigService.values.customBorder, textPrimary))
    readonly property color rawDanger: usePywal
        ? safeColor(wal.colors.color1, "#f7768e")
        : safeColor(ConfigService.values.customDanger, "#f7768e")

    readonly property bool isLightPalette: luminance(rawBg) > 0.42

    // -------------------------------------------------------------------------
    // Animated semantic palette (smooth palette transitions!)
    // -------------------------------------------------------------------------
    readonly property int transitionMs: ConfigService.duration(420)

    property color dockBg: withAlpha(rawBg, ConfigService.backgroundOpacity)
    Behavior on dockBg { ColorAnimation { duration: root.transitionMs; easing.type: Easing.InOutCubic } }

    property color dockBorder: withAlpha(rawBorderBase, ConfigService.borderOpacity)
    Behavior on dockBorder { ColorAnimation { duration: root.transitionMs; easing.type: Easing.InOutCubic } }

    property color dockHighlightTop: isLightPalette
        ? withAlpha(Qt.color("#ffffff"), 0.55)
        : withAlpha(Qt.color("#ffffff"), 0.14)
    Behavior on dockHighlightTop { ColorAnimation { duration: root.transitionMs; easing.type: Easing.InOutCubic } }

    property color divider: withAlpha(textPrimary, isLightPalette ? 0.20 : 0.18)
    Behavior on divider { ColorAnimation { duration: root.transitionMs; easing.type: Easing.InOutCubic } }

    property color textPrimary: colors.base05 || ensureReadable(rawFg, rawBg, "#f4f6fa", "#14161d")
    Behavior on textPrimary { ColorAnimation { duration: root.transitionMs; easing.type: Easing.InOutCubic } }

    property color textSecondary: colors.base04 || withAlpha(textPrimary, 0.72)
    Behavior on textSecondary { ColorAnimation { duration: root.transitionMs; easing.type: Easing.InOutCubic } }

    property color textMuted: colors.base04 || withAlpha(textPrimary, 0.46)
    Behavior on textMuted { ColorAnimation { duration: root.transitionMs; easing.type: Easing.InOutCubic } }

    property color accent: colors.base0D || ensureAccent(rawAccent, rawBg)
    Behavior on accent { ColorAnimation { duration: root.transitionMs; easing.type: Easing.InOutCubic } }

    property color danger: colors.base08 || ensureAccent(rawDanger, rawBg)
    Behavior on danger { ColorAnimation { duration: root.transitionMs; easing.type: Easing.InOutCubic } }

    // Running indicators
    property color indicatorActive: accent
    Behavior on indicatorActive { ColorAnimation { duration: root.transitionMs; easing.type: Easing.InOutCubic } }

    property color indicatorRunning: withAlpha(textPrimary, isLightPalette ? 0.70 : 0.78)
    Behavior on indicatorRunning { ColorAnimation { duration: root.transitionMs; easing.type: Easing.InOutCubic } }

    // Tooltip pill
    property color tooltipBg: withAlpha(
        isLightPalette ? mix(rawBg, Qt.color("#ffffff"), 0.25) : mix(rawBg, Qt.color("#000000"), 0.20),
        0.92
    )
    Behavior on tooltipBg { ColorAnimation { duration: root.transitionMs; easing.type: Easing.InOutCubic } }

    property color menuHover: colors.base02
        ? withAlpha(Qt.color(colors.base02), 0.28)
        : withAlpha(textPrimary, isLightPalette ? 0.09 : 0.13)
    Behavior on menuHover { ColorAnimation { duration: root.transitionMs; easing.type: Easing.InOutCubic } }

    property color fallbackTileBg: withAlpha(textPrimary, isLightPalette ? 0.12 : 0.14)
    Behavior on fallbackTileBg { ColorAnimation { duration: root.transitionMs; easing.type: Easing.InOutCubic } }

    readonly property string fontFamily: ConfigService.fontFamily
    readonly property int fontSize: ConfigService.fontSize
    readonly property int smallFontSize: Math.max(8, fontSize - 2)

    function reloadTheme() {
        ConfigService.reload();
        paletteFile.reload();
        walFile.reload();
    }

    FileView {
        id: paletteFile
        path: ConfigService.palette
        preload: true
        watchChanges: true
        printErrors: false
        onPathChanged: root.paletteColors = ({})
        onLoaded: {
            try {
                root.paletteColors = root.base16(JSON.parse(text()));
            } catch (error) {
                // Keep the last complete palette during a partial write.
            }
        }
        onLoadFailed: root.paletteColors = ({})
        onFileChanged: reload()
    }

    FileView {
        id: walFile
        path: root.walPath
        preload: true
        watchChanges: true
        printErrors: false
        onLoaded: {
            try {
                const parsed = JSON.parse(text());
                if (parsed.special && parsed.colors)
                    root.wal = parsed;
            } catch (error) {
                // Pywal may still be writing the file.
            }
        }
        onLoadFailed: root.wal = null
        onFileChanged: reload()
    }
}
