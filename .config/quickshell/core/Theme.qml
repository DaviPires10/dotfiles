pragma Singleton

import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool dark: true
    property bool highContrast: false
    property bool reducedMotion: false

    readonly property string transparent: "#00000000"
    readonly property string palettePath: (Quickshell.env("HOME") || "") + "/.config/polybar/colors.ini"
    property string bg: "#1b1512"
    property string barBackground: "#241c18"
    property string surface: "#2e241e"
    property string surfaceHover: "#3d2f27"
    property string surfaceActive: "#372a23"
    property string border: "#4a3a30"
    property string borderStrong: "#c29c7a"
    property string text: "#efe3d8"
    property string textStrong: "#fff7ef"
    property string paletteTextMuted: "#b8a191"
    readonly property string textMuted: highContrast ? text : paletteTextMuted
    property string placeholder: "#8a7668"
    property string accent: "#c29c7a"
    property string accentSecondary: "#a37f65"
    property string accentText: "#1a1310"
    readonly property string accentHoverText: readableText(accentText, accentSecondary)
    property string success: "#a7b98a"
    property string warning: "#ddb56f"
    property string danger: "#cf7367"
    property string dangerSurface: "#3a2420"
    readonly property string shadow: transparent

    // Semantic shell roles. Keep these derived from the existing dwm palette
    // so hot-reloaded themes remain the single source of color state.
    readonly property string popupBackground: bg
    readonly property string popupBorder: highContrast ? textStrong : borderStrong
    readonly property string popupText: text
    readonly property string menuBackground: bg
    readonly property string menuText: dark ? text : readableTextOnSurfaces(text, [menuBackground, menuHoverBackground])
    readonly property string menuMutedText: dark ? textMuted : readableTextOnSurfaces(textMuted, [menuBackground, menuHoverBackground])
    readonly property string menuActionText: readableText(accent, menuBackground)
    readonly property string menuHoverBackground: surfaceHover
    readonly property string menuHoverText: readableText(textStrong, menuHoverBackground)
    readonly property string menuSelectedBackground: surfaceActive
    readonly property string menuSelectedText: readableText(textStrong, menuSelectedBackground)
    readonly property string controlNormalFill: surface
    readonly property string controlNormalBorder: highContrast ? textStrong : border
    readonly property string controlNormalText: dark ? readableText(text, controlNormalFill) : readableTextOnSurfaces(text, [controlNormalFill, controlHoverFill])
    readonly property string controlHoverFill: surfaceHover
    readonly property string controlHoverBorder: highContrast ? textStrong : borderStrong
    readonly property string controlHoverText: readableText(text, controlHoverFill)
    readonly property string controlFocusFill: surface
    readonly property string controlFocusBorder: highContrast ? textStrong : accent
    readonly property string controlFocusText: readableText(text, controlFocusFill)
    readonly property string controlSelectedFill: surfaceActive
    readonly property string controlSelectedBorder: highContrast ? textStrong : accentSecondary
    readonly property string controlSelectedText: readableText(textStrong, controlSelectedFill)
    readonly property string controlDisabledFill: barBackground
    readonly property string controlDisabledBorder: highContrast ? textStrong : border
    readonly property string controlDisabledText: textMuted

    function parseColor(value) {
        if (!value) return null;
        let s = String(value).trim().replace(/^#/, "");
        if (s.length === 8) s = s.slice(2);
        if (s.length !== 6 || /[^0-9a-fA-F]/.test(s)) return null;
        return [parseInt(s.slice(0, 2), 16), parseInt(s.slice(2, 4), 16), parseInt(s.slice(4, 6), 16)];
    }

    function mix(a, b, t) {
        const ca = parseColor(a);
        const cb = parseColor(b);
        if (!ca || !cb) return b;
        const parts = [];
        for (let i = 0; i < 3; i++) {
            const v = Math.round(ca[i] * (1 - t) + cb[i] * t);
            parts.push(v.toString(16).padStart(2, "0"));
        }
        return "#" + parts.join("");
    }

    function applyPalette(colors) {
        const c1 = parseColor(colors.color1) ? colors.color1 : "#8F6D57";
        const c2 = parseColor(colors.color2) ? colors.color2 : "#A37F65";
        const c3 = parseColor(colors.color3) ? colors.color3 : "#C29C7A";
        const fg = parseColor(colors.foreground) ? colors.foreground : "#FFFFFF";
        const base = "#0c0a09";
        root.bg = mix(base, c1, 0.10);
        root.barBackground = mix(base, c1, 0.22);
        root.surface = mix(base, c1, 0.34);
        root.surfaceHover = mix(base, c1, 0.46);
        root.surfaceActive = mix(base, c1, 0.54);
        root.border = mix(base, c1, 0.58);
        root.accent = ensureContrast(c3, [root.bg, root.surface, root.surfaceHover], 4.5);
        root.accentSecondary = ensureContrast(c2, [root.bg, root.surface, root.surfaceActive], 4.5);
        root.borderStrong = ensureContrast(c3, [root.bg, root.surface], 3.0);
        root.text = ensureContrast(mix(fg, c3, 0.22), [root.bg, root.surface, root.surfaceHover], 4.5);
        root.textStrong = ensureContrast(mix(fg, c3, 0.05), [root.bg, root.surface, root.surfaceHover], 7.0);
        root.paletteTextMuted = ensureContrast(mix(c2, fg, 0.40), [root.bg, root.surface, root.surfaceHover], 4.5);
        root.placeholder = ensureContrast(mix(c1, fg, 0.15), [root.bg, root.surface, root.surfaceHover], 3.5);
        root.accentText = readableText("#14100e", root.accent);
        root.dangerSurface = mix(base, "#cf7367", 0.28);
    }

    function loadPalette() {
        const colors = {};
        const lines = String(colorsFile.text() || "").split("\n");
        for (let i = 0; i < lines.length; i++) {
            const line = lines[i].trim();
            if (line.length === 0 || line.startsWith(";") || line.startsWith("#") || line.startsWith("[")) continue;
            const eq = line.indexOf("=");
            if (eq < 0) continue;
            const key = line.slice(0, eq).trim();
            const value = line.slice(eq + 1).trim();
            colors[key] = value;
        }
        root.applyPalette(colors);
    }

    function luminance(color) {
        const rgb = parseColor(color);
        if (!rgb) return 0;
        const channels = rgb.map(function(value) {
            const channel = value / 255;
            return channel <= 0.04045 ? channel / 12.92 : Math.pow((channel + 0.055) / 1.055, 2.4);
        });
        return channels[0] * 0.2126 + channels[1] * 0.7152 + channels[2] * 0.0722;
    }

    function contrastRatio(a, b) {
        const la = luminance(a);
        const lb = luminance(b);
        return (Math.max(la, lb) + 0.05) / (Math.min(la, lb) + 0.05);
    }

    function minimumContrast(color, backgrounds) {
        let minimum = Infinity;
        for (let i = 0; i < backgrounds.length; i++) {
            const ratio = contrastRatio(color, backgrounds[i]);
            if (ratio < minimum) minimum = ratio;
        }
        return minimum;
    }

    // dcol palettes come from the wallpaper and can put dark text colors on a
    // dark shell. Walk the color toward the opposite pole until WCAG contrast
    // clears the target on every surface the role is drawn over.
    function ensureContrast(color, backgrounds, target) {
        const list = Array.isArray(backgrounds) ? backgrounds : [backgrounds];
        if (minimumContrast(color, list) >= target) return color;
        let surfaceLum = 0;
        for (let i = 0; i < list.length; i++) surfaceLum += luminance(list[i]);
        const pole = surfaceLum / list.length < 0.5 ? "#ffffff" : "#000000";
        for (let step = 1; step <= 20; step++) {
            const candidate = mix(color, pole, step / 20);
            if (minimumContrast(candidate, list) >= target) return candidate;
        }
        return minimumContrast("#ffffff", list) >= minimumContrast("#000000", list) ? "#ffffff" : "#000000";
    }

    function readableText(foreground, background) {
        if (contrastRatio(foreground, background) >= 4.5)
            return foreground;
        return contrastRatio("#ffffff", background) >= contrastRatio("#000000", background)
            ? "#ffffff" : "#000000";
    }

    function readableTextOnSurfaces(foreground, backgrounds) {
        // Some controls intentionally keep one text role while their fill
        // changes on hover. Check that role against both actual surfaces.
        function minimumContrast(color) {
            const fg = luminance(color);
            return Math.min.apply(null, backgrounds.map(function(background) {
                const bg = luminance(background);
                return (Math.max(fg, bg) + 0.05) / (Math.min(fg, bg) + 0.05);
            }));
        }
        if (minimumContrast(foreground) >= 4.5)
            return foreground;
        return minimumContrast("#000000") > minimumContrast("#ffffff") ? "#000000" : "#ffffff";
    }

    function lightHover(background, foreground) {
        // ANSI bright-black is a terminal foreground, not a light UI surface.
        return "#" + [1, 3, 5].map(function(offset) {
            const bg = parseInt(background.slice(offset, offset + 2), 16);
            const fg = parseInt(foreground.slice(offset, offset + 2), 16);
            return Math.round(bg * 0.92 + fg * 0.08).toString(16).padStart(2, "0");
        }).join("");
    }

    // AppearanceModel is the single owner of theme inventory and validation.
    // Existing shell surfaces continue to consume these semantic properties.
    function applyAppearanceColors(colors, darkMode) {
        root.dark = darkMode;
        root.bg = colors.background;
        root.barBackground = colors["bar-background"];
        root.surface = colors.surface;
        root.surfaceHover = darkMode ? colors["surface-hover"]
            : lightHover(colors.background, colors["text-strong"]);
        root.surfaceActive = colors["surface-active"];
        root.border = colors.border;
        root.borderStrong = colors["border-strong"];
        root.text = colors.text;
        root.textStrong = colors["text-strong"];
        root.paletteTextMuted = colors["text-muted"];
        root.placeholder = colors.placeholder;
        root.accent = colors.accent;
        root.accentSecondary = colors["accent-secondary"];
        root.accentText = readableText(colors["accent-text"], colors.accent);
        root.success = colors.success;
        root.warning = colors.warning;
        root.danger = colors.danger;
        root.dangerSurface = colors["danger-surface"];
    }

    property string fontFamily: "FiraCode Nerd Font"
    property real requestedFontScale: 1.0
    property bool desktopTypography: false
    // Qt already scales X11 windows using Xft/DPI. Apply only the remainder
    // here, so a 200% desktop never becomes a 400% shell.
    readonly property real nativeScale: Quickshell.screens.length > 0
        ? Math.max(0.1, Quickshell.screens[0].devicePixelRatio) : 1.0
    readonly property real fontScale: requestedFontScale
        / (desktopTypography ? nativeScale : 1.0)
    readonly property string iconFontFamily: "FiraCode Nerd Font"

    function applyFontPreferences(family, scale) {
        root.fontFamily = family.length > 0 ? family : "FiraCode Nerd Font";
        root.requestedFontScale = Math.max(0.75, Math.min(2.0, scale));
    }

    function applyAccessibility(highContrastEnabled, reducedMotionEnabled) {
        root.highContrast = highContrastEnabled;
        root.reducedMotion = reducedMotionEnabled;
    }

    function scaledSize(value) {
        return Math.round(value * root.fontScale);
    }

    function scaledFontSize(value, minimum) {
        // Minimums are desktop pixels too; apply them before DPI compensation.
        const desktopSize = Math.max(minimum, Math.round(value * root.requestedFontScale));
        return Math.max(1, Math.round(desktopSize / (root.desktopTypography ? root.nativeScale : 1.0)));
    }

    // Shared spacing and type scales adapted from Omarchy's shell language.
    // Values intentionally map to the pre-existing dwm-titus geometry.
    readonly property int spacingXxs: scaledSize(2)
    readonly property int spacingXs: scaledSize(3)
    readonly property int spacingSm: scaledSize(4)
    readonly property int spacingMd: scaledSize(6)
    readonly property int spacingLg: scaledSize(8)
    readonly property int spacingXl: scaledSize(10)
    readonly property int spacingXxl: scaledSize(12)
    readonly property int spacingXxxl: scaledSize(14)
    readonly property int spacingHuge: scaledSize(18)

    readonly property int fontCaptionSize: scaledFontSize(10, 8)
    readonly property int fontBodySmallSize: scaledFontSize(12, 10)
    readonly property int fontBodySize: scaledFontSize(13, 10)
    readonly property int fontSubtitleSize: scaledFontSize(14, 11)
    readonly property int fontTitleSize: scaledFontSize(18, 14)
    readonly property int largeSurfaceTitleSize: scaledFontSize(24, 18)
    readonly property int panelIconFontSize: scaledFontSize(14, 8)

    readonly property int controlHeight: scaledSize(30)
    readonly property int controlRowHeight: scaledSize(32)
    readonly property int controlPaddingX: scaledSize(9)
    readonly property int controlBorderWidth: highContrast ? 2 : 1
    readonly property int controlFocusBorderWidth: controlBorderWidth
    readonly property int controlRadius: scaledSize(6)
    readonly property int menuHeaderHeight: scaledSize(26)
    readonly property int popupPadding: spacingHuge
    readonly property int popupRadius: notificationRadius
    readonly property int notificationRadius: scaledSize(10)
    readonly property int notificationCardRadius: scaledSize(8)
    readonly property int notificationAvatarSize: scaledSize(46)
    readonly property int panelHeroIconSize: scaledSize(32)
    readonly property real panelMetaLetterSpacing: 1.2 * fontScale
    readonly property int panelSliderHeight: scaledSize(32)
    readonly property int panelSliderTrackHeight: scaledSize(6)
    readonly property int panelSliderKnobSize: scaledSize(16)
    readonly property int panelToggleWidth: scaledSize(40)
    readonly property int panelToggleHeight: scaledSize(22)
    readonly property int panelToggleKnobSize: scaledSize(14)
    readonly property int panelToggleInset: scaledSize(3)

    readonly property int panelHeight: 26
    readonly property int panelMargin: 0
    readonly property int panelEdgeMargin: 0
    readonly property int panelGap: spacingSm
    readonly property int popupMargin: popupPadding
    readonly property int popupSpacing: spacingXxl
    readonly property int controlCenterX: scaledSize(6)
    readonly property int controlCenterWidth: scaledSize(384)
    readonly property int rowSpacing: spacingXl
    readonly property int listSpacing: spacingSm
    readonly property int compactSpacing: spacingXxs
    readonly property int tightSpacing: spacingXs
    readonly property int sectionSpacing: spacingXxxl
    readonly property int radius: controlRadius
    readonly property int smallRadius: controlRadius
    readonly property int barRadius: 0
    readonly property int pillRadius: scaledSize(6)
    readonly property int pillHeight: scaledSize(26)
    readonly property int pillHorizontalPadding: scaledSize(9)
    readonly property int compactWidgetSize: scaledSize(22)
    readonly property int compactWidgetHorizontalPadding: scaledSize(6)
    readonly property real networkWidgetHorizontalPadding: 4.5 * fontScale
    readonly property int pillBorderWidth: controlBorderWidth
    readonly property int animationFast: reducedMotion ? 0 : 120
    readonly property int animationNormal: reducedMotion ? 0 : 180
    readonly property int buttonHeight: controlHeight
    readonly property int chipHeight: scaledSize(28)
    readonly property int workspaceButtonSize: scaledSize(22)
    readonly property int compactButtonHeight: scaledSize(40)
    readonly property int confirmButtonHeight: scaledSize(48)
    readonly property int notificationAccentWidth: scaledSize(4)
    readonly property int notificationAccentRadius: scaledSize(2)
    readonly property int largeSurfaceMargin: scaledSize(22)
    readonly property int largeSurfaceNavWidth: scaledSize(248)
    readonly property int largeSurfaceSearchHeight: scaledSize(44)
    readonly property int largeSurfaceCardRadius: scaledSize(8)
    readonly property int titleFontSize: fontTitleSize
    readonly property int bodyFontSize: fontSubtitleSize
    readonly property int panelFontSize: fontBodySize
    readonly property int smallFontSize: fontBodySmallSize
    readonly property int tinyFontSize: fontCaptionSize
    readonly property int inputFontSize: scaledFontSize(16, 12)
    readonly property int iconSize: scaledSize(28)
    readonly property int trayItemSize: scaledSize(24)
    readonly property int trayIconSize: scaledSize(18)
    readonly property int closeButtonSize: scaledSize(30)

    FileView {
        id: colorsFile

        path: root.palettePath
        watchChanges: true
        printErrors: false
        onLoaded: root.loadPalette()
        onFileChanged: colorsFile.reload()
    }
}
