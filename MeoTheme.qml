pragma Singleton
import QtQuick
import QtQuick.Controls

QtObject {
    id: theme

    // 🌟 全局缩放因子（用于支持高分屏自适应与圆角/字体动态调整）
    property real globalScale: 1.0
    property real cornerScale: 1.0
    property real scrollSpeedScale: 1.0

    // 🌟 主题模式开关
    // Follow KDE's scheme until a host intentionally assigns a theme override.
    property bool isDarkMode: Application.styleHints.colorScheme === Qt.Dark
    property bool isExpressive: false
    property bool isBouncy: true
    property bool reduceMotion: false
    // Accessibility: Reduce Transparency. When false, translucent surfaces
    // (MeoTheme.surfaceAlpha) render opaque. Hosts bind it to the platform
    // setting; blur-behind effects owned by the shell should follow it too.
    property bool transparencyEnabled: true
    // How see-through translucent surfaces are, relative to their designed
    // alpha: 1 keeps the design, 0 is opaque, 2 doubles the see-through part.
    // Hosts bind it to the platform preference (Meo: meo-shellrc
    // TransparencyLevel).
    property real transparencyLevel: 1.0
    // Accessibility: Increase Contrast. Raises secondary text to the primary
    // on-surface role, strengthens outlines/dividers and state layers, and
    // widens focus rings. Hosts that install full M3 contrast-level color
    // tables can keep this false and use applyDynamicColorSchemes().
    property bool highContrast: false
    function surfaceAlpha(translucentAlpha) {
        if (!transparencyEnabled)
            return 1.0
        const level = Math.max(0, Math.min(2, transparencyLevel))
        return Math.max(0, Math.min(1, 1 - (1 - translucentAlpha) * level))
    }
    // Optional frosted look. Off by default. A host that can ask the
    // compositor to blur behind its windows (meo-kde, from the shell's
    // SurfaceBlur setting) turns it on; large app surfaces then become a thin
    // tint over the blurred backdrop instead of staying solid. MeoUI itself
    // never blurs or captures anything.
    property bool blurEnabled: false
    // Tint for a window or pane background that sits directly on the blurred
    // backdrop. Opaque unless blur-behind is on and transparency is allowed.
    function blurTint(base, blurredAlpha) {
        return Qt.rgba(base.r, base.g, base.b,
                       blurEnabled ? surfaceAlpha(blurredAlpha) : 1.0)
    }
    readonly property color windowBackground: blurTint(surface, isDarkMode ? 0.80 : 0.84)

    // Desktop input contract (CSS :focus-visible / WinUI focus visuals).
    // Focus indicators render only after keyboard navigation, so a mouse or
    // touch press that moves focus does not leave a ring behind. Hosts may
    // force it on (kiosk, TV) by assigning true.
    property bool focusVisible: MeoInputModality.keyboard
    // "mouse", "touch", "pen" or "" before the first pointer press.
    readonly property string pointerType: MeoInputModality.pointerType
    readonly property bool touchInput: MeoInputModality.touch
    // Material density scale for pointer-driven UIs: 0 comfortable (default),
    // -1 compact, -2 dense, -3 densest. Each step removes 4dp from the height
    // of dense-capable components (buttons up to M, fields, list and settings
    // rows, chips, menu items, tabs) and from minimum interactive targets,
    // each clamped to a per-component floor. Touch input always resolves to 0
    // so touch targets stay 48dp, as M3 requires.
    property int density: 0
    readonly property int effectiveDensity: touchInput ? 0 : Math.max(-3, Math.min(0, Math.round(density)))
    readonly property real densityStep: 4 * globalScale
    function densityAdjusted(size, minimumDp) {
        const floor = (minimumDp === undefined ? 0 : minimumDp) * globalScale
        return Math.max(Math.min(size, Math.max(floor, size + effectiveDensity * densityStep)), 0)
    }
    // Minimum interactive target: 48dp comfortable, 44/40/36dp when denser.
    readonly property real minimumTargetSize: densityAdjusted(48 * globalScale, 32)

    // Hover dwell before a tooltip appears (WinUI/macOS-style), so sweeping
    // the pointer across a toolbar does not flash every label.
    property int tooltipShowDelay: 500

    // Material 3 adaptive window classes, expressed in effective pixels.
    readonly property real windowBreakpointMedium: 600
    readonly property real windowBreakpointExpanded: 840
    readonly property real windowBreakpointLarge: 1200
    readonly property real windowBreakpointExtraLarge: 1600
    readonly property real windowHeightBreakpointMedium: 480
    readonly property real windowHeightBreakpointExpanded: 900

    function windowWidthSizeClass(availableWidth, scaleOverride) {
        const effectiveScale = scaleOverride === undefined ? globalScale : scaleOverride
        const effectiveWidth = Math.max(0, availableWidth) / Math.max(0.1, effectiveScale)
        if (effectiveWidth < windowBreakpointMedium) return "compact"
        if (effectiveWidth < windowBreakpointExpanded) return "medium"
        if (effectiveWidth < windowBreakpointLarge) return "expanded"
        if (effectiveWidth < windowBreakpointExtraLarge) return "large"
        return "extraLarge"
    }

    function windowHeightSizeClass(availableHeight, scaleOverride) {
        const effectiveScale = scaleOverride === undefined ? globalScale : scaleOverride
        const effectiveHeight = Math.max(0, availableHeight) / Math.max(0.1, effectiveScale)
        if (effectiveHeight < windowHeightBreakpointMedium) return "compact"
        if (effectiveHeight < windowHeightBreakpointExpanded) return "medium"
        return "expanded"
    }

    function windowPageMargin(availableWidth, scaleOverride) {
        const effectiveScale = scaleOverride === undefined ? globalScale : scaleOverride
        const sizeClass = windowWidthSizeClass(availableWidth, effectiveScale)
        if (sizeClass === "compact") return 16 * effectiveScale
        if (sizeClass === "medium" || sizeClass === "expanded") return 24 * effectiveScale
        if (sizeClass === "large") return 32 * effectiveScale
        return 40 * effectiveScale
    }

    // The C++ token singleton is the canonical metric source.  Plasma can keep
    // a QML engine alive while the module plugin is replaced during a desktop
    // update, though; during that narrow handoff a singleton member may be
    // temporarily unavailable.  Keep the fallback values here, at the design
    // system boundary, so no product has to invent raw spacing or shape values
    // and a panel never receives an undefined geometry value.
    function metricToken(name, fallback) {
        if (typeof MeoTokens !== "undefined"
                && typeof MeoTokens[name] === "number") {
            return MeoTokens[name]
        }
        return fallback
    }

    // 🎨 MeoArch MD3 fallback color schemes. These are the Material Color
    // Utilities SchemeTonalSpot roles for the default Meo seed (#6750A4), so
    // the installer and offscreen consumers follow the same specification as
    // the live KDE dynamic-color bridge.
    readonly property var fallbackLightColorScheme: ({
        "primary": "#65558F",
        "onPrimary": "#FFFFFF",
        "primaryContainer": "#E9DDFF",
        "onPrimaryContainer": "#4D3D75",
        "inversePrimary": "#CFBDFE",
        "secondary": "#625B71",
        "onSecondary": "#FFFFFF",
        "secondaryContainer": "#E8DEF8",
        "onSecondaryContainer": "#4A4458",
        "tertiary": "#7E5260",
        "onTertiary": "#FFFFFF",
        "tertiaryContainer": "#FFD9E3",
        "onTertiaryContainer": "#633B48",
        "error": "#BA1A1A",
        "onError": "#FFFFFF",
        "errorContainer": "#FFDAD6",
        "onErrorContainer": "#93000A",
        "background": "#FDF7FF",
        "onBackground": "#1D1B20",
        "surface": "#FDF7FF",
        "onSurface": "#1D1B20",
        "surfaceDim": "#DED8E0",
        "surfaceBright": "#FDF7FF",
        "surfaceVariant": "#E7E0EB",
        "onSurfaceVariant": "#49454E",
        "outline": "#7A757F",
        "outlineVariant": "#CAC4CF",
        "surfaceContainerLowest": "#FFFFFF",
        "surfaceContainerLow": "#F8F2FA",
        "surfaceContainer": "#F2ECF4",
        "surfaceContainerHigh": "#ECE6EE",
        "surfaceContainerHighest": "#E6E0E9",
        "inverseSurface": "#322F35",
        "onInverseSurface": "#F5EFF7",
        "shadow": "#000000",
        "scrim": "#000000",
        "surfaceTint": "#65558F",
        "primaryFixed": "#E9DDFF",
        "primaryFixedDim": "#CFBDFE",
        "onPrimaryFixed": "#201047",
        "onPrimaryFixedVariant": "#4D3D75",
        "secondaryFixed": "#E8DEF8",
        "secondaryFixedDim": "#CBC2DB",
        "onSecondaryFixed": "#1E192B",
        "onSecondaryFixedVariant": "#4A4458",
        "tertiaryFixed": "#FFD9E3",
        "tertiaryFixedDim": "#EFB8C8",
        "onTertiaryFixed": "#31101D",
        "onTertiaryFixedVariant": "#633B48"
    })

    readonly property var fallbackDarkColorScheme: ({
        "primary": "#CFBDFE",
        "onPrimary": "#36275D",
        "primaryContainer": "#4D3D75",
        "onPrimaryContainer": "#E9DDFF",
        "inversePrimary": "#65558F",
        "secondary": "#CBC2DB",
        "onSecondary": "#332D41",
        "secondaryContainer": "#4A4458",
        "onSecondaryContainer": "#E8DEF8",
        "tertiary": "#EFB8C8",
        "onTertiary": "#4A2532",
        "tertiaryContainer": "#633B48",
        "onTertiaryContainer": "#FFD9E3",
        "error": "#FFB4AB",
        "onError": "#690005",
        "errorContainer": "#93000A",
        "onErrorContainer": "#FFDAD6",
        "background": "#141218",
        "onBackground": "#E6E0E9",
        "surface": "#141218",
        "onSurface": "#E6E0E9",
        "surfaceDim": "#141218",
        "surfaceBright": "#3B383E",
        "surfaceVariant": "#49454E",
        "onSurfaceVariant": "#CAC4CF",
        "outline": "#948F99",
        "outlineVariant": "#49454E",
        "surfaceContainerLowest": "#0F0D13",
        "surfaceContainerLow": "#1D1B20",
        "surfaceContainer": "#211F24",
        "surfaceContainerHigh": "#2B292F",
        "surfaceContainerHighest": "#36343A",
        "inverseSurface": "#E6E0E9",
        "onInverseSurface": "#322F35",
        "shadow": "#000000",
        "scrim": "#000000",
        "surfaceTint": "#CFBDFE",
        "primaryFixed": "#E9DDFF",
        "primaryFixedDim": "#CFBDFE",
        "onPrimaryFixed": "#201047",
        "onPrimaryFixedVariant": "#4D3D75",
        "secondaryFixed": "#E8DEF8",
        "secondaryFixedDim": "#CBC2DB",
        "onSecondaryFixed": "#1E192B",
        "onSecondaryFixedVariant": "#4A4458",
        "tertiaryFixed": "#FFD9E3",
        "tertiaryFixedDim": "#EFB8C8",
        "onTertiaryFixed": "#31101D",
        "onTertiaryFixedVariant": "#633B48"
    })

    // 🎨 Dynamic color provider API
    //
    // A dynamic scheme is an atomic Material/HCT role table, never a seed
    // colour or a handful of hand-picked containers.  Accepting partial maps
    // used to make one product surface dynamic while another silently fell
    // back to the purple preview palette.  Keep the validation here, at the
    // shared design-system boundary, so applications cannot accidentally
    // ship a mixed theme.
    readonly property var requiredDynamicColorRoles: Object.keys(fallbackLightColorScheme)
    property bool dynamicColorsAvailable: false
    // Keep a light/dark pair when the platform can provide one.  A legacy
    // single scheme remains supported, but only for the appearance mode in
    // which it was received; it must never recolor the opposite mode.
    property var dynamicColorScheme: ({})
    property var dynamicLightColorScheme: ({})
    property var dynamicDarkColorScheme: ({})
    property bool dynamicColorSchemeIsDark: false
    property string colorSchemeMode: "fallback" // dynamic | fallback | invalid
    property string dynamicColorSourceId: ""
    property string dynamicColorError: ""
    property int colorSchemeRevision: 0

    function hasCompleteColorScheme(scheme) {
        if (!scheme || typeof scheme !== "object")
            return false
        for (let index = 0; index < requiredDynamicColorRoles.length; ++index) {
            const role = requiredDynamicColorRoles[index]
            const value = scheme[role]
            if (typeof value === "undefined" || value === null || value === "")
                return false
        }
        return true
    }

    function dynamicSchemeForMode(darkMode) {
        const pairedScheme = darkMode ? dynamicDarkColorScheme : dynamicLightColorScheme
        if (hasCompleteColorScheme(pairedScheme))
            return pairedScheme
        if (dynamicColorsAvailable
                && dynamicColorSchemeIsDark === darkMode
                && hasCompleteColorScheme(dynamicColorScheme)) {
            return dynamicColorScheme
        }
        return ({})
    }

    readonly property bool hasActiveDynamicColorScheme: hasCompleteColorScheme(dynamicSchemeForMode(isDarkMode))

    // Returns true only when the entire MD3 role table has been installed.
    // `sourceId` is diagnostic metadata; MeoUI deliberately does not know how
    // a platform generated the table.
    function applyDynamicColorScheme(scheme, sourceId, darkMode) {
        if (!hasCompleteColorScheme(scheme)) {
            dynamicColorScheme = ({})
            dynamicLightColorScheme = ({})
            dynamicDarkColorScheme = ({})
            dynamicColorsAvailable = false
            colorSchemeMode = "invalid"
            dynamicColorSourceId = ""
            dynamicColorError = "A complete Material color-role table is required."
            colorSchemeRevision += 1
            return false
        }

        dynamicColorScheme = scheme
        // A legacy one-table update cannot prove that an already cached table
        // belongs to the same dynamic-color revision.  Drop the pair and use
        // this table only for its matching appearance; callers with both
        // tables must use applyDynamicColorSchemes().
        dynamicLightColorScheme = ({})
        dynamicDarkColorScheme = ({})
        dynamicColorSchemeIsDark = typeof darkMode === "boolean" ? darkMode : isDarkMode
        if (dynamicColorSchemeIsDark)
            dynamicDarkColorScheme = scheme
        else
            dynamicLightColorScheme = scheme
        dynamicColorsAvailable = true
        colorSchemeMode = "dynamic"
        dynamicColorSourceId = sourceId || "external"
        dynamicColorError = ""
        colorSchemeRevision += 1
        return true
    }

    // Install both schemes as one transaction.  Dynamic-color bridges should
    // prefer this when they can calculate light and dark roles together.
    function applyDynamicColorSchemes(lightScheme, darkScheme, sourceId) {
        if (!hasCompleteColorScheme(lightScheme) || !hasCompleteColorScheme(darkScheme)) {
            clearDynamicColorScheme()
            colorSchemeMode = "invalid"
            dynamicColorError = "Complete light and dark Material color-role tables are required."
            colorSchemeRevision += 1
            return false
        }

        dynamicLightColorScheme = lightScheme
        dynamicDarkColorScheme = darkScheme
        dynamicColorScheme = isDarkMode ? darkScheme : lightScheme
        dynamicColorSchemeIsDark = isDarkMode
        dynamicColorsAvailable = true
        colorSchemeMode = "dynamic"
        dynamicColorSourceId = sourceId || "external"
        dynamicColorError = ""
        colorSchemeRevision += 1
        return true
    }

    function clearDynamicColorScheme() {
        dynamicColorsAvailable = false
        dynamicColorScheme = ({})
        dynamicLightColorScheme = ({})
        dynamicDarkColorScheme = ({})
        dynamicColorSchemeIsDark = false
        colorSchemeMode = "fallback"
        dynamicColorSourceId = ""
        dynamicColorError = ""
        colorSchemeRevision += 1
    }

    function colorForRole(role, darkMode, dynamicAvailable, scheme) {
        const fallbackScheme = darkMode ? fallbackDarkColorScheme : fallbackLightColorScheme
        if (dynamicAvailable
                && scheme
                && typeof scheme[role] !== "undefined"
                && scheme[role] !== null
                && scheme[role] !== "") {
            return scheme[role]
        }
        return fallbackScheme[role]
    }

    function dynamicOrFallback(role) {
        const activeScheme = dynamicSchemeForMode(isDarkMode)
        if (hasCompleteColorScheme(activeScheme)
                && typeof activeScheme[role] !== "undefined"
                && activeScheme[role] !== null
                && activeScheme[role] !== "") {
            return activeScheme[role]
        }
        return isDarkMode ? fallbackDarkColorScheme[role] : fallbackLightColorScheme[role]
    }

    // Material does not standardise a success role.  Keep it a semantic token
    // in one place and allow a dynamic provider to supply it without making a
    // partial table valid for the core M3 roles.
    readonly property var fallbackLightSemanticColorScheme: ({
        "success": "#256D3A",
        "successContainer": "#D8F3DC",
        "onSuccessContainer": "#123C20",
        "warning": "#8A4F00",
        "warningContainer": "#FFDDB3",
        "onWarningContainer": "#2C1600"
    })
    readonly property var fallbackDarkSemanticColorScheme: ({
        "success": "#8ED6A0",
        "successContainer": "#164A27",
        "onSuccessContainer": "#C1F1CB",
        "warning": "#FFB95C",
        "warningContainer": "#663C00",
        "onWarningContainer": "#FFDDB3"
    })

    function semanticColorForRole(role) {
        const activeScheme = dynamicSchemeForMode(isDarkMode)
        if (hasCompleteColorScheme(activeScheme)
                && typeof activeScheme[role] !== "undefined"
                && activeScheme[role] !== null
                && activeScheme[role] !== "") {
            return activeScheme[role]
        }
        const fallbackScheme = isDarkMode ? fallbackDarkSemanticColorScheme : fallbackLightSemanticColorScheme
        return fallbackScheme[role]
    }

    onIsDarkModeChanged: {
        const modeScheme = dynamicSchemeForMode(isDarkMode)
        if (hasCompleteColorScheme(modeScheme))
            dynamicColorScheme = modeScheme
        colorSchemeRevision += 1
    }

    // 🎨 Active MD3 roles. Content roles use a non-`onXxx` public name because
    // QML reserves that shape for signal handlers in several compiled paths.
    property color primary: dynamicOrFallback("primary")
    property color contentOnPrimary: dynamicOrFallback("onPrimary")
    property color primaryContainer: dynamicOrFallback("primaryContainer")
    property color contentOnPrimaryContainer: dynamicOrFallback("onPrimaryContainer")
    property color inversePrimary: dynamicOrFallback("inversePrimary")

    property color secondary: dynamicOrFallback("secondary")
    property color contentOnSecondary: dynamicOrFallback("onSecondary")
    property color secondaryContainer: dynamicOrFallback("secondaryContainer")
    property color contentOnSecondaryContainer: dynamicOrFallback("onSecondaryContainer")

    property color tertiary: dynamicOrFallback("tertiary")
    property color contentOnTertiary: dynamicOrFallback("onTertiary")
    property color tertiaryContainer: dynamicOrFallback("tertiaryContainer")
    property color contentOnTertiaryContainer: dynamicOrFallback("onTertiaryContainer")

    property color error: dynamicOrFallback("error")
    property color contentOnError: dynamicOrFallback("onError")
    property color errorContainer: dynamicOrFallback("errorContainer")
    property color contentOnErrorContainer: dynamicOrFallback("onErrorContainer")

    property color background: dynamicOrFallback("background")
    property color contentOnBackground: dynamicOrFallback("onBackground")
    property color surface: dynamicOrFallback("surface")
    property color contentOnSurface: dynamicOrFallback("onSurface")
    property color surfaceDim: dynamicOrFallback("surfaceDim")
    property color surfaceBright: dynamicOrFallback("surfaceBright")
    property color surfaceVariant: dynamicOrFallback("surfaceVariant")
    property color contentOnSurfaceVariant: highContrast ? dynamicOrFallback("onSurface")
                                                         : dynamicOrFallback("onSurfaceVariant")
    property color outline: highContrast ? dynamicOrFallback("onSurfaceVariant") : dynamicOrFallback("outline")

    // M3 Content color aliases
    property color onPrimary: contentOnPrimary
    // M3 Surface Containers
    property color surfaceContainerLowest: dynamicOrFallback("surfaceContainerLowest")
    property color surfaceContainerLow: dynamicOrFallback("surfaceContainerLow")
    property color surfaceContainer: dynamicOrFallback("surfaceContainer")
    property color surfaceContainerHigh: dynamicOrFallback("surfaceContainerHigh")
    property color surfaceContainerHighest: dynamicOrFallback("surfaceContainerHighest")
    property color onPrimaryContainer: contentOnPrimaryContainer
    property color onSecondary: contentOnSecondary
    property color onSecondaryContainer: contentOnSecondaryContainer
    property color onTertiary: contentOnTertiary
    property color onTertiaryContainer: contentOnTertiaryContainer
    property color onSurface: contentOnSurface
    property color onSurfaceVariant: contentOnSurfaceVariant
    property color onError: contentOnError
    property color onErrorContainer: contentOnErrorContainer

    // Motion duration aliases
    readonly property int durationShort: motionDurationFast
    readonly property int durationMedium: motionDurationMedium
    readonly property int durationLong: motionDurationSlow



    // 🌟 Surface Tint Helper (MD3 Elevation Overlay)
    function surfaceTint(level) {
        let opacities = [0, 0.05, 0.08, 0.11, 0.12, 0.14];
        let opacity = opacities[Math.min(Math.max(level, 0), 5)];
        return Qt.tint(surface, Qt.rgba(primary.r, primary.g, primary.b, opacity));
    }

    // 🌟 Motion Tokens (MD3 Standard). Keep one duration gateway so the
    // accessibility setting and the user-selected motion scale affect every
    // semantic token consistently.
    readonly property real effectiveMotionScale: Math.max(0, Math.min(4, motionScale))

    function motionDurationFor(milliseconds) {
        return reduceMotion ? 0 : Math.max(0, Math.round(milliseconds * effectiveMotionScale))
    }

    readonly property int motionDurationShort1: motionDurationFor(50)
    readonly property int motionDurationShort2: motionDurationFor(100)
    readonly property int motionDurationShort3: motionDurationFor(150)
    readonly property int motionDurationShort4: motionDurationFor(200)
    readonly property int motionDurationMedium1: motionDurationFor(250)
    readonly property int motionDurationMedium2: motionDurationFor(300)
    readonly property int motionDurationMedium3: motionDurationFor(350)
    readonly property int motionDurationMedium4: motionDurationFor(400)
    readonly property int motionDurationLong1: motionDurationFor(450)
    readonly property int motionDurationLong2: motionDurationFor(500)
    readonly property int motionDurationLong3: motionDurationFor(550)
    readonly property int motionDurationLong4: motionDurationFor(600)
    readonly property int motionDurationExtraLong1: motionDurationFor(700)
    readonly property int motionDurationExtraLong2: motionDurationFor(800)
    readonly property int motionDurationExtraLong3: motionDurationFor(900)
    readonly property int motionDurationExtraLong4: motionDurationFor(1000)

    // Material 3 semantic motion aliases for component code.
    readonly property var motionDurationInstant: motionDurationShort1
    // Interactive desktop feedback needs to acknowledge a pointer immediately.
    // Longer values stay reserved for spatial transitions rather than hover/press.
    readonly property var motionDurationFast: motionDurationShort2
    readonly property var motionDurationMedium: motionDurationMedium1
    readonly property var motionDurationSlow: motionDurationMedium3
    readonly property int motionDurationPanelState: motionDurationShort2
    // Expressive input feedback must acknowledge the press before a spatial
    // transition can visually take over. Keep the ripple phases separate so
    // MeoStateLayer can reproduce AndroidX Material3's current bounded-ripple
    // contract instead of approximating it with the generic duration scale.
    readonly property int motionDurationPress: motionDurationShort1
    readonly property int motionDurationRippleFadeIn: motionDurationFor(75)
    readonly property int motionDurationRippleExpand: motionDurationFor(225)
    readonly property int motionDurationRippleFade: motionDurationFor(150)
    readonly property int motionDurationStateHoverEnter: motionDurationFor(15)
    readonly property int motionDurationStateFocusEnter: motionDurationFor(45)
    readonly property int motionDurationStateDragEnter: motionDurationFor(45)
    readonly property int motionDurationStateExit: motionDurationFor(15)
    readonly property int motionDurationStateDragExit: motionDurationFor(150)
    readonly property int motionDurationPopupEffectsEnter: motionDurationMedium1
    readonly property int motionDurationPopupEffectsExit: motionDurationShort3
    readonly property int motionDurationDisclosureEnter: motionDurationMedium2
    readonly property int motionDurationDisclosureExit: motionDurationShort4
    readonly property int motionDurationPageEnter: motionDurationMedium3
    readonly property int motionDurationPageExit: motionDurationMedium1
    readonly property int motionDurationCalendarPage: motionDurationMedium2
    readonly property int motionDurationExternalValue: motionDurationShort4
    // Shared view transitions. A zero effective duration is represented by a
    // null Transition in MeoListTransitions to avoid Qt delegate cleanup
    // issues during reduced-motion updates.
    readonly property int motionDurationListInsert: motionDurationShort4
    readonly property int motionDurationListRemove: motionDurationShort3
    readonly property int motionDurationListDisplaced: motionDurationShort4
    readonly property int motionListStaggerDelay: motionDurationFor(15)
    readonly property int motionListStaggerCap: 8
    // Delay a busy affordance just long enough to avoid flashing it for an
    // already-completed backend action. This is a semantic delay, not an
    // animation duration; it still respects the central motion scale.
    readonly property int motionBusyIndicatorDelay: motionDurationFor(150)
    readonly property int motionDurationState: motionDurationShort2
    readonly property int motionDurationSelection: motionDurationShort4
    readonly property int motionDurationShapeEnter: motionDurationShort3
    readonly property int motionDurationShapeSettle: motionDurationMedium1
    readonly property int motionDurationDialogEnter: motionDurationMedium2
    readonly property int motionDurationDialogExit: motionDurationShort4
    readonly property int motionDurationMenuEnter: motionDurationShort4
    readonly property int motionDurationMenuExit: motionDurationShort3
    readonly property int motionDurationSheetEnter: motionDurationMedium4
    readonly property int motionDurationSheetExit: motionDurationMedium2
    readonly property int motionDurationPage: motionDurationMedium3
    readonly property int motionDurationTooltipExit: motionDurationShort2
    // Continuous indicators are intentionally slower than a page transition,
    // but still pass through the same accessibility and speed-scale gateway.
    readonly property int motionDurationIndeterminateCycle: motionDurationExtraLong4
    readonly property int motionDurationWaveCycle: motionDurationExtraLong4
    readonly property int motionDurationSkeletonPulse: motionDurationExtraLong3
    readonly property int motionDurationSkeletonShimmer: motionDurationFor(1500)
    readonly property int motionDurationProgressLinearCycle: motionDurationFor(1750)
    readonly property int motionDurationProgressPillTravel: motionDurationFor(1100)
    readonly property int motionDurationProgressCircularPhase: motionDurationFor(1333)
    readonly property int motionDurationLoadingMorph: motionDurationFor(650)
    readonly property int motionDurationLoadingRotation: motionDurationFor(4666)
    // Perceived-performance thresholds are separate from the indicator's
    // internal Pixel motion. A short operation should keep the immediate press
    // feedback without flashing a loader; once shown, feedback remains long
    // enough to be understood instead of flickering for a single frame.
    readonly property int loadingFeedbackDelay: 120
    readonly property int loadingFeedbackMinimumVisible: 300
    readonly property int motionDurationLoadingFeedbackFade: motionDurationShort2
    readonly property int motionDurationHoldRelease: motionDurationShort1
    readonly property int motionStaggerDelay: motionDurationShort1
    readonly property int motionSubmenuDelay: motionDurationShort2

    readonly property list<real> motionEasingStandard: [0.2, 0, 0, 1]
    readonly property list<real> motionEasingStandardAccelerate: [0.3, 0, 1, 1]
    readonly property list<real> motionEasingStandardDecelerate: [0, 0, 0, 1]
    readonly property list<real> motionEasingEmphasized: [
        0.05, 0, 0.133333, 0.06, 0.166666, 0.4,
        0.208333, 0.82, 0.25, 1, 1, 1
    ]
    readonly property list<real> motionEasingEmphasizedAccelerate: [0.3, 0, 0.8, 0.15]
    readonly property list<real> motionEasingEmphasizedDecelerate: [0.05, 0.7, 0.1, 1]
    // AndroidX RippleAnimation uses FastOutSlowInEasing for radius and
    // LinearEasing for alpha and center interpolation.
    readonly property list<real> motionEasingRippleRadius: [0.4, 0, 0.2, 1]
    readonly property list<real> motionEasingLinear: [0, 0, 1, 1]
    readonly property list<real> motionEasingEnter: motionEasingStandardDecelerate
    readonly property list<real> motionEasingExit: motionEasingStandardAccelerate

    // 🌟 M3E Spring Physics Motion Curves (Spatial vs Effect)
    // Deprecated compatibility aliases. These cubic curves are not physical,
    // interruptible springs; use MeoMotion spatialSpec()/effectsSpec().
    readonly property list<real> motionEasingSpringBouncy: isBouncy ? [0.34, 1.35, 0.64, 1.0] : motionEasingEmphasizedDecelerate
    readonly property list<real> motionEasingSpringStiff: isBouncy ? [0.18, 0.89, 0.32, 1.25] : motionEasingStandardDecelerate
    readonly property list<real> motionEasingSpringSubtle: isBouncy ? [0.22, 1.1, 0.36, 1.0] : motionEasingEmphasizedDecelerate

    // Compatibility & Primary M3E Curve
    readonly property list<real> motionEasingSoul: motionEasingEmphasized

    // 🌟 M3E Motion Scheme Categories
    // Spatial Motion (Position, Size, Bounds, Shape Morphing)
    readonly property int motionDurationSpatialFast: motionDurationShort4
    readonly property int motionDurationSpatialDefault: motionDurationMedium3
    readonly property int motionDurationSpatialSlow: motionDurationLong2

    // Effect Motion (Opacity, Color, State Layer, Scrim - Monotonic without Overshoot)
    readonly property int motionDurationEffectFast: motionDurationShort2
    readonly property int motionDurationEffectDefault: motionDurationShort4
    readonly property int motionDurationEffectSlow: motionDurationMedium2

    // 🌟 字体族 Token (Font Family Tokens)
    // Consumers may bind these to the platform font provider. Keep a concrete
    // family here: QFont's `family` property is a single family name, not a CSS
    // comma-separated fallback declaration.
    property string fontFamily: "Roboto"
    property string fontFamilyMonospace: "Roboto Mono"
    property string fontFamilyBrand: "Comfortaa"

    // 🌟 字体全局缩放 (Font Scale Token)
    property real fontScale: 1.0
    // Text sizing for components: layout scale times the accessibility text
    // size (clamped 0.5-3). Icons and containers use globalScale only.
    readonly property real textScale: globalScale * Math.max(0.5, Math.min(3, fontScale))

    // 🌟 动画时间与曲线全局倍率 (Motion Duration & Speed Scale)
    property real motionScale: 1.0

    // 🌟 图标尺寸 Token (Icon Size Tokens)
    readonly property real iconSizeXS: metricToken("iconSizeXS", 16) * globalScale
    readonly property real iconSizeS: metricToken("iconSizeS", 18) * globalScale
    readonly property real iconSizeM: metricToken("iconSizeM", 24) * globalScale
    readonly property real iconSizeL: metricToken("iconSizeL", 32) * globalScale
    readonly property real iconSizeXL: metricToken("iconSizeXL", 48) * globalScale

    // 🌟 悬浮/阴影 Token (Elevation Tokens)
    readonly property real elevationLevel0: 0
    readonly property real elevationLevel1: 1 * globalScale
    readonly property real elevationLevel2: 3 * globalScale
    readonly property real elevationLevel3: 6 * globalScale
    readonly property real elevationLevel4: 8 * globalScale
    readonly property real elevationLevel5: 12 * globalScale

    // One shadow model for every elevated surface. Inputs are elevation
    // values in scaled pixels (the elevationLevelN tokens above, or a value
    // interpolated between them). The table maps the six M3 levels
    // (0/1/3/6/8/12dp) to a key-shadow offset and blur; values between levels
    // interpolate so hover/press elevation changes animate smoothly.
    // Elevation tokens are already scaled: never multiply by globalScale
    // again (that made HiDPI offsets grow with scale²).
    readonly property var _elevationDp: [0, 1, 3, 6, 8, 12]
    readonly property var _shadowOffsetDp: [0, 1, 2, 4, 6, 8]
    readonly property var _shadowBlur: [0, 0.14, 0.24, 0.38, 0.46, 0.56]

    function _elevationLookup(elevation, table) {
        const dp = Math.max(0, (Number(elevation) || 0) / Math.max(0.0001, globalScale))
        const levels = _elevationDp
        if (dp >= levels[levels.length - 1])
            return table[table.length - 1]
        for (let i = 1; i < levels.length; ++i) {
            if (dp <= levels[i]) {
                const t = (dp - levels[i - 1]) / (levels[i] - levels[i - 1])
                return table[i - 1] + (table[i] - table[i - 1]) * t
            }
        }
        return 0
    }

    function elevationShadowOffset(elevation) {
        return _elevationLookup(elevation, _shadowOffsetDp) * globalScale
    }

    // MultiEffect.shadowBlur is a 0..1 fraction of blurMax (item pixels), so
    // it is scaled with globalScale and saturates at 1.
    function elevationShadowBlur(elevation) {
        return Math.min(1, _elevationLookup(elevation, _shadowBlur) * globalScale)
    }

    // Shadows read weaker on dark surfaces; M3 compensates with tonal
    // elevation, and the key shadow stays visible but subtle.
    readonly property real elevationShadowOpacity: isDarkMode ? 0.32 : 0.16

    // MD3 state-layer opacity tokens.
    readonly property real stateOpacityHover: metricToken("stateOpacityHover", 0.08) + (highContrast ? 0.04 : 0)
    readonly property real stateOpacityFocus: metricToken("stateOpacityFocus", 0.10) + (highContrast ? 0.04 : 0)
    readonly property real stateOpacityPressed: metricToken("stateOpacityPressed", 0.10)
    readonly property real stateOpacityDragged: metricToken("stateOpacityDragged", 0.16)
    readonly property real rippleStartRadiusFactor: 0.30
    readonly property real rippleBoundedExtraRadius: 10 * globalScale
    readonly property real rippleEdgeFeather: 2 * globalScale
    readonly property real stateMaskEdgeFeather: Math.max(0.75, globalScale)

    // Semantic feedback and surface roles used by products consuming MeoUI.
    readonly property real disabledContainerOpacity: 0.12
    readonly property real disabledContentOpacity: 0.38
    readonly property color scrim: dynamicOrFallback("scrim")
    readonly property color shadow: dynamicOrFallback("shadow")
    readonly property color inverseSurface: dynamicOrFallback("inverseSurface")
    readonly property color contentOnInverseSurface: dynamicOrFallback("onInverseSurface")
    readonly property color success: semanticColorForRole("success")
    readonly property color successContainer: semanticColorForRole("successContainer")
    readonly property color contentOnSuccessContainer: semanticColorForRole("onSuccessContainer")
    readonly property color warning: semanticColorForRole("warning")
    readonly property color warningContainer: semanticColorForRole("warningContainer")
    readonly property color contentOnWarningContainer: semanticColorForRole("onWarningContainer")

    property color outlineVariant: highContrast ? dynamicOrFallback("outline") : dynamicOrFallback("outlineVariant")

    // MD3 Fixed Colors remain stable across light/dark, but follow the active
    // HCT source when a dynamic scheme is installed.
    property color primaryFixed: dynamicOrFallback("primaryFixed")
    property color fixedOnPrimary: dynamicOrFallback("onPrimaryFixed")
    property color primaryFixedDim: dynamicOrFallback("primaryFixedDim")
    property color fixedOnPrimaryVariant: dynamicOrFallback("onPrimaryFixedVariant")

    property color secondaryFixed: dynamicOrFallback("secondaryFixed")
    property color fixedOnSecondary: dynamicOrFallback("onSecondaryFixed")
    property color secondaryFixedDim: dynamicOrFallback("secondaryFixedDim")
    property color fixedOnSecondaryVariant: dynamicOrFallback("onSecondaryFixedVariant")

    property color tertiaryFixed: dynamicOrFallback("tertiaryFixed")
    property color fixedOnTertiary: dynamicOrFallback("onTertiaryFixed")
    property color tertiaryFixedDim: dynamicOrFallback("tertiaryFixedDim")
    property color fixedOnTertiaryVariant: dynamicOrFallback("onTertiaryFixedVariant")

    // 🌟 辅助/窗口背景色
    property color windowBg: background

    // 🌟 M3 Shape Scale (MD3 Standard)
    readonly property real shapeNone: 0
    readonly property real shapeExtraSmall: metricToken("shapeExtraSmall", 4) * globalScale * cornerScale
    readonly property real shapeSmall: metricToken("shapeSmall", 8) * globalScale * cornerScale
    readonly property real shapeMedium: metricToken("shapeMedium", 12) * globalScale * cornerScale
    readonly property real shapeLarge: metricToken("shapeLarge", 16) * globalScale * cornerScale
    readonly property real shapeLargeIncreased: metricToken("shapeLargeIncreased", 20) * globalScale * cornerScale
    readonly property real shapeExtraLarge: metricToken("shapeExtraLarge", 28) * globalScale * cornerScale
    readonly property real shapeExtraLargeIncreased: metricToken("shapeExtraLargeIncreased", 32) * globalScale * cornerScale
    readonly property real expressiveShapeCornerRadius: metricToken("shapeExtraLargeIncreased", 32) * globalScale * cornerScale
    readonly property real shapeExtraExtraLarge: metricToken("shapeExtraExtraLarge", 48) * globalScale * cornerScale
    readonly property real shapeFull: 1000 * globalScale // Large value for full rounding

    // 🌟 MD3 Expressive Dimension Tokens
    readonly property real buttonHeightXS: metricToken("buttonHeightXS", 32) * globalScale
    readonly property real buttonHeightS: metricToken("buttonHeightS", 40) * globalScale
    readonly property real buttonHeightM: metricToken("buttonHeightM", 56) * globalScale
    readonly property real buttonHeightL: metricToken("buttonHeightL", 96) * globalScale
    readonly property real buttonHeightXL: metricToken("buttonHeightXL", 136) * globalScale

    // Semantic control geometry shared by MeoUI, native Qt/KDE styling and
    // the Plasma shell.  Raw shape tokens remain available for illustration;
    // product controls should prefer these role-based values.
    readonly property real controlHeight: metricToken("controlHeight", 40) * globalScale
    readonly property real controlRadius: metricToken("controlRadius", 12) * globalScale * cornerScale
    readonly property real controlPressedRadius: metricToken("controlPressedRadius", 8) * globalScale * cornerScale
    readonly property real cardRadius: metricToken("cardRadius", 20) * globalScale * cornerScale
    readonly property real dialogRadius: metricToken("dialogRadius", 28) * globalScale * cornerScale
    readonly property real windowRadius: metricToken("windowRadius", 16) * globalScale * cornerScale

    // Derives a mathematically concentric inner corner radius from an outer
    // container radius and padding inset: R_inner = max(floor, R_outer - inset).
    function concentricRadius(outerRadius, inset, minRadius) {
        const floor = minRadius !== undefined ? minRadius : shapeExtraSmall
        return Math.max(floor, outerRadius - inset)
    }
    readonly property real focusRingWidth: (metricToken("focusRingWidth", 2) + (highContrast ? 1 : 0)) * globalScale

    readonly property real iconButtonSizeXS: metricToken("iconButtonSizeXS", 32) * globalScale
    readonly property real iconButtonSizeS: metricToken("iconButtonSizeS", 40) * globalScale
    readonly property real iconButtonSizeM: metricToken("iconButtonSizeM", 56) * globalScale
    readonly property real iconButtonSizeL: metricToken("iconButtonSizeL", 96) * globalScale
    readonly property real iconButtonSizeXL: metricToken("iconButtonSizeXL", 136) * globalScale

    function buttonHeightForSize(size) {
        // Density applies to the everyday sizes; L/XL stay emphatic.
        if (size === "xs") return densityAdjusted(buttonHeightXS, 24)
        if (size === "s") return densityAdjusted(buttonHeightS, 28)
        if (size === "l") return buttonHeightL
        if (size === "xl") return buttonHeightXL
        return densityAdjusted(buttonHeightM, 40)
    }

    function iconButtonSizeForSize(size) {
        if (size === "xs") return iconButtonSizeXS
        if (size === "s") return iconButtonSizeS
        if (size === "l") return iconButtonSizeL
        if (size === "xl") return iconButtonSizeXL
        return iconButtonSizeM
    }

    // M3 Expressive icon buttons provide narrow, uniform, and wide visual
    // containers. Keep the public QML strings aligned with AndroidX's
    // IconButtonWidthOption without leaking toolkit enums into QML.
    function iconButtonWidthForSize(size, widthOption) {
        const option = widthOption || "uniform"
        const widths = {
            "xs": option === "narrow" ? 28 : option === "wide" ? 40 : 32,
            "s": option === "narrow" ? 32 : option === "wide" ? 52 : 40,
            "m": option === "narrow" ? 48 : option === "wide" ? 72 : 56,
            "l": option === "narrow" ? 64 : option === "wide" ? 128 : 96,
            "xl": option === "narrow" ? 104 : option === "wide" ? 184 : 136
        }
        return (widths[size] || widths.m) * globalScale
    }

    function buttonRadiusForHeight(height, pressed) {
        if (!pressed) return height / 2
        return Math.min(height / 2,
                        Math.max(controlPressedRadius,
                                 Math.min(controlRadius, height / 2 - space8)))
    }

    // M3 Expressive Slider size tokens. The default is XS; larger sizes use
    // their own track and handle dimensions instead of proportional scaling.
    readonly property real sliderTrackHeightXS: metricToken("sliderTrackHeightXS", 16) * globalScale
    readonly property real sliderTrackHeightS: metricToken("sliderTrackHeightS", 24) * globalScale
    readonly property real sliderTrackHeightM: metricToken("sliderTrackHeightM", 40) * globalScale
    readonly property real sliderTrackHeightL: metricToken("sliderTrackHeightL", 56) * globalScale
    readonly property real sliderTrackHeightXL: metricToken("sliderTrackHeightXL", 96) * globalScale

    // External corners and trailing-stop insets for the five M3 Expressive
    // sizes. S-XL intentionally do not use half the track height.
    readonly property real sliderTrackCornerRadiusXS: metricToken("sliderTrackCornerRadiusXS", 8) * globalScale
    readonly property real sliderTrackCornerRadiusS: metricToken("sliderTrackCornerRadiusS", 8) * globalScale
    readonly property real sliderTrackCornerRadiusM: metricToken("sliderTrackCornerRadiusM", 12) * globalScale
    readonly property real sliderTrackCornerRadiusL: metricToken("sliderTrackCornerRadiusL", 16) * globalScale
    readonly property real sliderTrackCornerRadiusXL: metricToken("sliderTrackCornerRadiusXL", 28) * globalScale
    readonly property real sliderTrackInsideCornerRadius: metricToken("sliderTrackInsideCornerRadius", 2) * globalScale

    readonly property real sliderThumbWidthExpressive: metricToken("sliderThumbWidth", 4) * globalScale
    readonly property real sliderThumbPressedWidthExpressive: metricToken("sliderThumbPressedWidth", 2) * globalScale
    readonly property real sliderThumbHeightXS: metricToken("sliderThumbHeightXS", 44) * globalScale
    readonly property real sliderThumbHeightS: metricToken("sliderThumbHeightS", 44) * globalScale
    readonly property real sliderThumbHeightM: metricToken("sliderThumbHeightM", 52) * globalScale
    readonly property real sliderThumbHeightL: metricToken("sliderThumbHeightL", 68) * globalScale
    readonly property real sliderThumbHeightXL: metricToken("sliderThumbHeightXL", 108) * globalScale
    // Compatibility alias for callers that did not select an explicit size.
    readonly property real sliderThumbHeightExpressive: sliderThumbHeightXS
    readonly property real sliderThumbGapExpressive: metricToken("sliderThumbGap", 6) * globalScale
    readonly property real sliderStopSizeExpressive: metricToken("sliderStopSize", 4) * globalScale
    readonly property real sliderValueIndicatorSize: 40 * globalScale
    readonly property real sliderValueIndicatorGap: 12 * globalScale
    readonly property real sliderInsetIconSizeM: 24 * globalScale
    readonly property real sliderInsetIconSizeL: 24 * globalScale
    readonly property real sliderInsetIconSizeXL: 32 * globalScale

    // Linear progress geometry shared with the native Qt style.
    readonly property real progressTrackThickness: metricToken("progressTrackThickness", 4) * globalScale
    readonly property real progressThickStrokeThickness: metricToken("progressThickStrokeThickness", 8) * globalScale
    readonly property real progressTrackActiveGap: metricToken("progressTrackActiveGap", 4) * globalScale
    readonly property real progressStopSize: metricToken("progressStopSize", 4) * globalScale

    function sliderTrackCornerRadiusForSize(size) {
        if (size === "s") return sliderTrackCornerRadiusS
        if (size === "m") return sliderTrackCornerRadiusM
        if (size === "l") return sliderTrackCornerRadiusL
        if (size === "xl") return sliderTrackCornerRadiusXL
        return sliderTrackCornerRadiusXS
    }

    function sliderInsetIconSizeForSize(size) {
        if (size === "m") return sliderInsetIconSizeM
        if (size === "l") return sliderInsetIconSizeL
        if (size === "xl") return sliderInsetIconSizeXL
        return 0
    }

    // Pixel-style connected surfaces use one large outer silhouette and a
    // barely rounded inner join separated by the surrounding surface.  These
    // tokens are shared by Settings, lists, and connected button groups.
    readonly property real connectedGroupOuterRadius: shapeExtraLarge
    readonly property real connectedGroupInnerRadius: 1 * globalScale * cornerScale
    readonly property real connectedGroupGap: 2 * globalScale

    readonly property real shapeSquareRadius: 4 * globalScale

    // 🌟 Semantic thickness tokens
    readonly property real strokeWidthThin: 1 * globalScale
    readonly property real strokeWidthMedium: 2 * globalScale
    readonly property real strokeWidthThick: 3 * globalScale

    // 🌟 MD3 Expressive Shape Library (Conceptual Tokens)
    readonly property string shapeSquircle: "squircle"
    readonly property string shapeHexagon: "hexagon"
    readonly property string shapeDiamond: "diamond"
    readonly property string shapePentagon: "pentagon"
    readonly property string shapeOctagon: "octagon"

    // 🌟 M3 间距网格系统 (Spacing Tokens)
    readonly property real space2: metricToken("space2", 2) * globalScale
    readonly property real space4: metricToken("space4", 4) * globalScale
    readonly property real space6: metricToken("space6", 6) * globalScale
    readonly property real space8: metricToken("space8", 8) * globalScale
    readonly property real space12: metricToken("space12", 12) * globalScale
    readonly property real space16: metricToken("space16", 16) * globalScale
    readonly property real space24: metricToken("space24", 24) * globalScale
    readonly property real space32: metricToken("space32", 32) * globalScale
    readonly property real space40: metricToken("space40", 40) * globalScale
    readonly property real space48: metricToken("space48", 48) * globalScale

    // 🌟 兼容老版组件的 Padding 定义
    readonly property real compactPadding: 8 * globalScale
    readonly property real standardPadding: 16 * globalScale
    readonly property real largePadding: 24 * globalScale

    // Settings composition tokens.  These keep the Pixel/Material 3 rhythm in
    // one reusable contract while allowing desktop pages to remain adaptive.
    readonly property real settingsContentMaxWidth: metricToken("settingsContentMaxWidth", 760) * globalScale
    readonly property real settingsSidebarWidth: metricToken("settingsSidebarWidth", 360) * globalScale
    readonly property real settingsSidebarHorizontalMargin: metricToken("settingsSidebarHorizontalMargin", 8) * globalScale
    readonly property real settingsSidebarItemHeight: metricToken("settingsSidebarItemHeight", 56) * globalScale
    readonly property real settingsRowHeight: densityAdjusted(metricToken("settingsRowHeight", 72) * globalScale, 52)
    readonly property real settingsRowHorizontalPadding: metricToken("settingsRowHorizontalPadding", 16) * globalScale
    readonly property real settingsLeadingContainerSize: metricToken("settingsLeadingContainerSize", 40) * globalScale
    readonly property real settingsLeadingIconSize: metricToken("settingsLeadingIconSize", 24)
    readonly property real settingsIconTextGap: metricToken("settingsIconTextGap", 16) * globalScale
    readonly property real settingsSearchHeight: metricToken("settingsSearchHeight", 64) * globalScale
    readonly property real settingsSearchRadius: shapeExtraLargeIncreased
    readonly property real settingsAccountHeight: metricToken("settingsAccountHeight", 92) * globalScale
    readonly property real settingsAccountRadius: shapeExtraLarge
    readonly property real settingsAvatarSize: metricToken("settingsAvatarSize", 48) * globalScale

    // 🌟 Material Design 3 Typography (Type Scale)
    // Format: { size, weight, lineHeight, letterSpacing }
    readonly property string typefacePlain: fontFamily

    // Icon font: one shared loader for every MeoIcon (previously each icon
    // instance created its own FontLoader).
    property FontLoader _iconFontLoader: FontLoader {
        source: Qt.resolvedUrl("assets/fonts/MaterialSymbolsRounded.ttf")
    }
    readonly property string iconFontFamily: _iconFontLoader.status === FontLoader.Ready
                                             ? _iconFontLoader.name : "Material Symbols Rounded"
    // Material Symbols GRAD axis: -25 reduces glare on dark surfaces, 200
    // gives high-contrast emphasis, 0 otherwise.
    readonly property int iconGrade: highContrast ? 200 : (isDarkMode ? -25 : 0)
    readonly property string typefaceBrand: fontFamilyBrand
    readonly property string typefaceChineseFallback: "Noto Sans SC, Microsoft YaHei, Source Han Sans SC"

    // Display
    readonly property var displayLarge: { "size": 57, "weight": Font.Normal, "lineHeight": 64, "letterSpacing": -0.25 }
    readonly property var displayMedium: { "size": 45, "weight": Font.Normal, "lineHeight": 52, "letterSpacing": 0 }
    readonly property var displaySmall: { "size": 36, "weight": Font.Normal, "lineHeight": 44, "letterSpacing": 0 }

    // Headline
    readonly property var headlineLarge: { "size": 32, "weight": Font.Normal, "lineHeight": 40, "letterSpacing": 0 }
    readonly property var headlineMedium: { "size": 28, "weight": Font.Normal, "lineHeight": 36, "letterSpacing": 0 }
    readonly property var headlineSmall: { "size": 24, "weight": Font.Normal, "lineHeight": 32, "letterSpacing": 0 }

    // Title
    readonly property var titleLarge: { "size": 22, "weight": Font.Normal, "lineHeight": 28, "letterSpacing": 0 }
    readonly property var titleMedium: { "size": 16, "weight": Font.Medium, "lineHeight": 24, "letterSpacing": 0.15 }
    readonly property var titleSmall: { "size": 14, "weight": Font.Medium, "lineHeight": 20, "letterSpacing": 0.1 }

    // Body
    readonly property var bodyLarge: { "size": 16, "weight": Font.Normal, "lineHeight": 24, "letterSpacing": 0.5 }
    readonly property var bodyMedium: { "size": 14, "weight": Font.Normal, "lineHeight": 20, "letterSpacing": 0.25 }
    readonly property var bodySmall: { "size": 12, "weight": Font.Normal, "lineHeight": 16, "letterSpacing": 0.4 }

    // Label
    readonly property var labelLarge: { "size": 14, "weight": Font.Medium, "lineHeight": 20, "letterSpacing": 0.1 }
    readonly property var labelMedium: { "size": 12, "weight": Font.Medium, "lineHeight": 16, "letterSpacing": 0.5 }
    readonly property var labelSmall: { "size": 11, "weight": Font.Medium, "lineHeight": 16, "letterSpacing": 0.5 }

    // 🌟 MD3 Expressive Typography (Emphasized Type Scale)
    // Display Emphasized (Bold weight 700)
    readonly property var displayLargeEmphasized: { "size": 57, "weight": Font.Bold, "lineHeight": 64, "letterSpacing": -0.25 }
    readonly property var displayMediumEmphasized: { "size": 45, "weight": Font.Bold, "lineHeight": 52, "letterSpacing": 0 }
    readonly property var displaySmallEmphasized: { "size": 36, "weight": Font.Bold, "lineHeight": 44, "letterSpacing": 0 }

    // Headline Emphasized (Bold weight 700)
    readonly property var headlineLargeEmphasized: { "size": 32, "weight": Font.Bold, "lineHeight": 40, "letterSpacing": 0 }
    readonly property var headlineMediumEmphasized: { "size": 28, "weight": Font.Bold, "lineHeight": 36, "letterSpacing": 0 }
    readonly property var headlineSmallEmphasized: { "size": 24, "weight": Font.Bold, "lineHeight": 32, "letterSpacing": 0 }

    // Title Emphasized (DemiBold weight 600)
    readonly property var titleLargeEmphasized: { "size": 22, "weight": Font.DemiBold, "lineHeight": 28, "letterSpacing": 0 }
    readonly property var titleMediumEmphasized: { "size": 16, "weight": Font.DemiBold, "lineHeight": 24, "letterSpacing": 0.15 }
    readonly property var titleSmallEmphasized: { "size": 14, "weight": Font.DemiBold, "lineHeight": 20, "letterSpacing": 0.1 }

    // Body Emphasized (DemiBold weight 600)
    readonly property var bodyLargeEmphasized: { "size": 16, "weight": Font.DemiBold, "lineHeight": 24, "letterSpacing": 0.5 }
    readonly property var bodyMediumEmphasized: { "size": 14, "weight": Font.DemiBold, "lineHeight": 20, "letterSpacing": 0.25 }
    readonly property var bodySmallEmphasized: { "size": 12, "weight": Font.DemiBold, "lineHeight": 16, "letterSpacing": 0.4 }

    // Label Emphasized (DemiBold weight 600)
    readonly property var labelLargeEmphasized: { "size": 14, "weight": Font.DemiBold, "lineHeight": 20, "letterSpacing": 0.1 }
    readonly property var labelMediumEmphasized: { "size": 12, "weight": Font.DemiBold, "lineHeight": 16, "letterSpacing": 0.5 }
    readonly property var labelSmallEmphasized: { "size": 11, "weight": Font.DemiBold, "lineHeight": 16, "letterSpacing": 0.5 }

    // 🌟 Meo semantic typography tokens.
    // Use these in pages/components instead of raw pixel sizes.
    readonly property var titleBig: { "size": 40, "weight": Font.Bold, "lineHeight": 48, "letterSpacing": 0, "family": typefaceBrand }
    readonly property var titleMediumUi: { "size": 26, "weight": Font.Bold, "lineHeight": 34, "letterSpacing": 0, "family": typefacePlain }
    readonly property var titleSmallUi: { "size": 16, "weight": Font.Bold, "lineHeight": 24, "letterSpacing": 0, "family": typefacePlain }
    readonly property var bodyBig: { "size": 18, "weight": Font.Normal, "lineHeight": 28, "letterSpacing": 0, "family": typefacePlain }
    readonly property var bodyMediumUi: { "size": 15, "weight": Font.Normal, "lineHeight": 22, "letterSpacing": 0, "family": typefacePlain }
    readonly property var bodySmallUi: { "size": 14, "weight": Font.Normal, "lineHeight": 20, "letterSpacing": 0, "family": typefacePlain }
    readonly property var labelBig: { "size": 15, "weight": Font.Medium, "lineHeight": 20, "letterSpacing": 0, "family": typefacePlain }
    readonly property var labelMediumUi: { "size": 14, "weight": Font.Medium, "lineHeight": 20, "letterSpacing": 0, "family": typefacePlain }
    readonly property var labelSmallUi: { "size": 12, "weight": Font.Medium, "lineHeight": 16, "letterSpacing": 0, "family": typefacePlain }

    readonly property var titleBigEmphasized: titleBig
    readonly property var titleMediumUiEmphasized: titleMediumUi
    readonly property var titleSmallUiEmphasized: titleSmallUi
    readonly property var bodyBigEmphasized: { "size": 18, "weight": Font.Bold, "lineHeight": 28, "letterSpacing": 0, "family": typefacePlain }
    readonly property var bodyMediumUiEmphasized: { "size": 15, "weight": Font.Bold, "lineHeight": 22, "letterSpacing": 0, "family": typefacePlain }
    readonly property var bodySmallUiEmphasized: { "size": 14, "weight": Font.Bold, "lineHeight": 20, "letterSpacing": 0, "family": typefacePlain }
    readonly property var labelBigEmphasized: { "size": 15, "weight": Font.Bold, "lineHeight": 20, "letterSpacing": 0, "family": typefacePlain }
    readonly property var labelMediumUiEmphasized: { "size": 14, "weight": Font.Bold, "lineHeight": 20, "letterSpacing": 0, "family": typefacePlain }
    readonly property var labelSmallUiEmphasized: { "size": 12, "weight": Font.Bold, "lineHeight": 16, "letterSpacing": 0, "family": typefacePlain }

    function typeToken(role, size, emphasized) {
        const normalizedRole = role || "body"
        const normalizedSize = size || "medium"

        if (normalizedRole === "title") {
            if (normalizedSize === "big" || normalizedSize === "large") return emphasized ? titleBigEmphasized : titleBig
            if (normalizedSize === "small") return emphasized ? titleSmallUiEmphasized : titleSmallUi
            return emphasized ? titleMediumUiEmphasized : titleMediumUi
        }

        if (normalizedRole === "body") {
            if (normalizedSize === "big" || normalizedSize === "large") return emphasized ? bodyBigEmphasized : bodyBig
            if (normalizedSize === "small") return emphasized ? bodySmallUiEmphasized : bodySmallUi
            return emphasized ? bodyMediumUiEmphasized : bodyMediumUi
        }

        if (normalizedRole === "label") {
            if (normalizedSize === "big" || normalizedSize === "large") return emphasized ? labelBigEmphasized : labelBig
            if (normalizedSize === "small") return emphasized ? labelSmallUiEmphasized : labelSmallUi
            return emphasized ? labelMediumUiEmphasized : labelMediumUi
        }

        return bodyMediumUi
    }
}
