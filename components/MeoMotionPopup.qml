import QtQuick
import QtQuick.Controls
import MeoUI

Popup {
    id: control

    // Lifecycle and placement behavior adapted from the small, reusable parts
    // of DankMaterialShell's DankPopout/TransientSurfaceTracker (MIT,
    // Copyright 2025 Avenge Media LLC). Reimplemented for Qt Quick Controls:
    // no Quickshell window, DMS theme, SettingsData, or service code is used.

    enum Presentation {
        Dialog,
        Menu,
        BottomSheet,
        SideSheet,
        FullScreen
    }

    property int presentation: MeoMotionPopup.Dialog
    property real surfaceRadius: isMenu ? MeoTheme.shapeLargeIncreased
                                        : isFullScreen ? MeoTheme.shapeNone
                                                       : MeoTheme.shapeExtraLarge
    property color surfaceColor: isMenu ? MeoTheme.surfaceContainer
                                        : isFullScreen ? MeoTheme.surface
                                                       : MeoTheme.surfaceContainerHigh
    property real scrimOpacity: 0.32
    property string motionProfile: "pixel"
    property real entranceOffset: MeoMotion.popupOffset(motionProfile) * MeoTheme.globalScale
    property real entranceScale: MeoMotion.popupClosedScale(motionProfile)
    // Frequently summoned surfaces (launchers, quick search) may use the
    // "fast" spatial spring and shorter fades. Defaults keep M3 roles.
    property string revealSpeed: isMenu ? "fast" : "default"
    property int enterEffectsDuration: MeoTheme.motionDurationPopupEffectsEnter
    property int exitEffectsDuration: MeoTheme.motionDurationPopupEffectsExit
    property real viewportMargin: 24 * MeoTheme.globalScale
    property bool centerInViewport: false
    property Item initialFocusItem: null
    property Item focusReturnItem: null
    // `contentActive` is the common gate for nested Loaders, discovery work,
    // timers, and indeterminate indicators. Popup content itself stays owned
    // by Qt; a host opts in by binding its expensive children to this flag.
    property bool keepContentWarm: false
    property bool prewarmBeforeOpen: true
    // A child dialog, password prompt, or submenu registers itself here while
    // open. The parent then ignores outside presses until that transient closes.
    property var transientSurface: null
    // Manual preserves the existing API. Opt into auto/below/above/right/left
    // only for anchored transient surfaces that want viewport-aware placement.
    property string placement: "manual"
    property Item placementAnchor: null
    property real placementGap: 8 * MeoTheme.globalScale
    property bool _openRequested: false
    property bool _retainingExitContent: false
    property bool _spatialRevealActive: false
    property string _resolvedPlacement: "below"
    property real _spatialRestX: 0
    property real _spatialRestY: 0
    property bool _spatialPositioning: false
    property bool _applyingSpatialPosition: false

    readonly property bool isMenu: presentation === MeoMotionPopup.Menu
    readonly property bool isBottomSheet: presentation === MeoMotionPopup.BottomSheet
    readonly property bool isSideSheet: presentation === MeoMotionPopup.SideSheet
    readonly property bool isFullScreen: presentation === MeoMotionPopup.FullScreen
    readonly property real popupElevation: isFullScreen ? 0
                                         : isMenu ? MeoTheme.elevationLevel2
                                         : isSideSheet ? MeoTheme.elevationLevel1
                                         : MeoTheme.elevationLevel3
    // When hosted in a native Popup.Window, reserve a transparent outer margin
    // >= shadow blur + offset so MeoElevationShadow never clips to a square edge.
    readonly property real shadowMargin: (popupType === Popup.Window && !isFullScreen && popupElevation > 0)
                                       ? Math.ceil(32 * MeoTheme.elevationShadowBlur(popupElevation)
                                                   + Math.abs(MeoTheme.elevationShadowOffset(popupElevation)))
                                       : 0
    readonly property string effectivePlacement: placement === "auto"
                                                ? _resolvedPlacement : placement
    // Effects and travel stay on semantic Bezier tokens; the scale reveal
    // itself is an interruptible analytic spring shared with other MeoUI
    // transient surfaces.
    // Hidden/fully closed popups expose neutral public geometry. During a
    // reveal or retained exit, the sampled spring values become the visual
    // transform. This avoids leaking the seeded closed scale into callers
    // that merely inspect a popup before it opens.
    readonly property real spatialRevealScale: (_spatialPositioning || _retainingExitContent)
                                                ? popupReveal.resolvedScale : 1.0
    readonly property real spatialRevealOffsetX: (_spatialPositioning || _retainingExitContent)
                                                  ? popupReveal.resolvedOffsetX : 0.0
    readonly property real spatialRevealOffsetY: (_spatialPositioning || _retainingExitContent)
                                                  ? popupReveal.resolvedOffsetY : 0.0
    readonly property int enterDuration: isMenu ? MeoTheme.motionDurationMenuEnter
                                                 : isBottomSheet || isSideSheet ? MeoTheme.motionDurationSheetEnter
                                                                               : MeoTheme.motionDurationDialogEnter
    readonly property int exitDuration: isMenu ? MeoTheme.motionDurationMenuExit
                                                : isBottomSheet || isSideSheet ? MeoTheme.motionDurationSheetExit
                                                                              : MeoTheme.motionDurationDialogExit
    readonly property bool contentActive: keepContentWarm || opened || _openRequested
                                         || _retainingExitContent
    readonly property bool hasOpenTransientSurface: transientSurface
                                                    && (transientSurface.opened
                                                        || transientSurface.visible)
    readonly property int defaultClosePolicy: isFullScreen ? Popup.CloseOnEscape
                                                           : Popup.CloseOnEscape | Popup.CloseOnPressOutside
    readonly property real measuredImplicitWidth: Math.max(implicitWidth, contentItem ? contentItem.implicitWidth : 0)
    readonly property real measuredImplicitHeight: Math.max(implicitHeight, contentItem ? contentItem.implicitHeight : 0)

    function openFrom(item) {
        focusReturnItem = item || null
        placementAnchor = item || placementAnchor
        requestOpen()
    }

    function requestOpen() {
        if (opened || _openRequested)
            return
        _openRequested = true
        if (!prewarmBeforeOpen) {
            open()
            return
        }
        // Queue one polish turn so a Loader activated by contentActive can
        // report its intrinsic size before the enter transition starts.
        Qt.callLater(function() {
            if (!_openRequested || opened)
                return
            // Reading both values forces QML to evaluate content geometry
            // after active Loaders have received contentActive.
            const measuredWidth = measuredImplicitWidth
            const measuredHeight = measuredImplicitHeight
            void measuredWidth
            void measuredHeight
            positionForAnchor()
            clampToViewport()
            open()
        })
    }

    function registerTransientSurface(surface) {
        transientSurface = surface || null
    }

    function unregisterTransientSurface(surface) {
        if (!surface || transientSurface === surface)
            transientSurface = null
    }

    function positionForAnchor() {
        const anchor = placementAnchor
        if (placement === "manual" || !anchor || !parent || isFullScreen
                || isBottomSheet || isSideSheet)
            return false

        const globalPoint = anchor.mapToGlobal(0, 0)
        const point = parent.mapFromGlobal(globalPoint.x, globalPoint.y)
        const popupWidth = Math.max(width, measuredImplicitWidth)
        const popupHeight = Math.max(height, measuredImplicitHeight)
        const below = parent.height - (point.y + anchor.height) - viewportMargin
        const above = point.y - viewportMargin
        const right = parent.width - (point.x + anchor.width) - viewportMargin
        const left = point.x - viewportMargin
        let direction = placement
        if (direction === "auto") {
            // Prefer the vertical edge with enough room. If neither fits,
            // choose the largest remaining side before viewport clamping.
            if (below >= popupHeight || below >= above)
                direction = "below"
            else if (above >= popupHeight)
                direction = "above"
            else
                direction = right >= left ? "right" : "left"
        }

        _resolvedPlacement = direction

        if (direction === "above") {
            x = point.x
            y = point.y - popupHeight - placementGap
        } else if (direction === "right") {
            x = point.x + anchor.width + placementGap
            y = point.y
        } else if (direction === "left") {
            x = point.x - popupWidth - placementGap
            y = point.y
        } else {
            x = point.x
            y = point.y + anchor.height + placementGap
        }
        return true
    }

    function clampToViewport() {
        if (!parent || isFullScreen || isBottomSheet || isSideSheet)
            return
        const maximumX = Math.max(viewportMargin, parent.width - width - viewportMargin)
        const maximumY = Math.max(viewportMargin, parent.height - height - viewportMargin)
        x = Math.max(viewportMargin, Math.min(x, maximumX))
        y = Math.max(viewportMargin, Math.min(y, maximumY))
    }

    // Qt Quick Controls Popup exposes x/y/scale but is not an Item, so it has
    // no transform list. Keep a stable resting geometry and project the shared
    // reveal's X/Y spring values onto Popup coordinates instead. This preserves
    // the public Popup contract while making the same reveal primitive usable
    // by ordinary Items, shell surfaces, and native Controls popups.
    function captureSpatialRestPosition() {
        if (isBottomSheet || isSideSheet || isFullScreen) {
            _spatialPositioning = false
            return
        }
        _spatialRestX = x
        _spatialRestY = y
        _spatialPositioning = true
    }

    function centerOnViewport() {
        if (!centerInViewport || !parent || parent.width <= 0 || parent.height <= 0)
            return
        _spatialPositioning = false
        x = (parent.width - width) / 2
        y = (parent.height - height) / 2
        clampToViewport()
        captureSpatialRestPosition()
        applySpatialPosition()
    }

    function applySpatialPosition() {
        if (!_spatialPositioning)
            return
        _applyingSpatialPosition = true
        x = _spatialRestX + popupReveal.resolvedOffsetX
        y = _spatialRestY + popupReveal.resolvedOffsetY
        _applyingSpatialPosition = false
    }

    onXChanged: {
        if (_spatialPositioning && !_applyingSpatialPosition)
            _spatialRestX = x - popupReveal.resolvedOffsetX
    }
    onYChanged: {
        if (_spatialPositioning && !_applyingSpatialPosition)
            _spatialRestY = y - popupReveal.resolvedOffsetY
    }

    MeoRevealMotion {
        id: popupReveal
        active: control._spatialRevealActive
        motionProfile: control.motionProfile
        speed: control.revealSpeed
        closedScale: control.entranceScale
        // Anchored transient surfaces grow from the trigger-facing edge.
        // Geometry stays fixed; the generic reveal transform supplies the
        // interruptible spatial travel and overshoot.
        closedOffsetX: control.isMenu && control.effectivePlacement === "left" ? control.entranceOffset
                     : control.isMenu && control.effectivePlacement === "right" ? -control.entranceOffset
                     : 0
        closedOffsetY: control.isMenu && control.effectivePlacement === "above" ? control.entranceOffset
                     : control.isMenu && control.effectivePlacement === "below" ? -control.entranceOffset
                     : (!control.isBottomSheet && !control.isSideSheet && !control.isFullScreen
                        ? -control.entranceOffset : 0)
    }

    scale: spatialRevealScale

    Connections {
        target: popupReveal
        function onResolvedOffsetXChanged() { control.applySpatialPosition() }
        function onResolvedOffsetYChanged() { control.applySpatialPosition() }
    }

    modal: !isMenu
    focus: true
    padding: shadowMargin
    closePolicy: hasOpenTransientSurface ? Popup.CloseOnEscape : defaultClosePolicy
    transformOrigin: isSideSheet ? Item.Right
                                 : isBottomSheet ? Item.Bottom
                                 : isMenu && effectivePlacement === "above" ? Item.BottomLeft
                                 : isMenu && effectivePlacement === "left" ? Item.Right
                                 : isMenu && effectivePlacement === "right" ? Item.Left
                                 : isMenu ? Item.TopLeft : Item.Center

    onAboutToShow: {
        _spatialRevealActive = false
        if (prewarmBeforeOpen) {
            const measuredWidth = measuredImplicitWidth
            const measuredHeight = measuredImplicitHeight
            void measuredWidth
            void measuredHeight
        }
        positionForAnchor()
        if (centerInViewport && parent && parent.width > 0 && parent.height > 0) {
            x = (parent.width - width) / 2
            y = (parent.height - height) / 2
        }
        clampToViewport()
        captureSpatialRestPosition()
        popupReveal.snapToActiveState()
        applySpatialPosition()
        Qt.callLater(function() {
            if (control.visible || control.opened) {
                centerOnViewport()
                control._spatialRevealActive = true
                // Give focus on the first frame, not after the enter
                // transition: keys typed while the surface animates in must
                // reach the initial focus item instead of being dropped.
                control._applyInitialFocus()
            }
        })
    }
    function _applyInitialFocus() {
        if (initialFocusItem && initialFocusItem.visible && initialFocusItem.enabled)
            initialFocusItem.forceActiveFocus(Qt.PopupFocusReason)
        else if (contentItem && !contentItem.activeFocus)
            contentItem.forceActiveFocus(Qt.PopupFocusReason)
    }
    onOpened: {
        _openRequested = false
        Qt.callLater(function() {
            centerOnViewport()
            // Re-assert only if nothing inside the popup took focus yet.
            if (contentItem && !contentItem.activeFocus)
                control._applyInitialFocus()
        })
    }
    onAboutToHide: {
        // A popup closed during its enter transition never emits opened().
        // Clearing the request here keeps requestOpen() usable; otherwise the
        // popup could never be opened again.
        _openRequested = false
        _retainingExitContent = true
        _spatialRevealActive = false
    }
    onClosed: {
        _openRequested = false
        _retainingExitContent = false
        if (_spatialPositioning) {
            _applyingSpatialPosition = true
            x = _spatialRestX
            y = _spatialRestY
            _applyingSpatialPosition = false
            _spatialPositioning = false
        }
        popupReveal.snapToActiveState()
        if (focusReturnItem && focusReturnItem.visible && focusReturnItem.enabled)
            focusReturnItem.forceActiveFocus(Qt.PopupFocusReason)
    }

    Overlay.modal: Rectangle {
        color: Qt.rgba(MeoTheme.scrim.r, MeoTheme.scrim.g, MeoTheme.scrim.b, control.scrimOpacity)
        Behavior on opacity {
            NumberAnimation {
                duration: control.presentation === MeoMotionPopup.SideSheet
                          || control.presentation === MeoMotionPopup.BottomSheet
                          ? MeoTheme.motionDurationSheetExit : MeoTheme.motionDurationDialogExit
                easing.type: Easing.BezierSpline
                easing.bezierCurve: MeoTheme.motionEasingLinear
            }
        }
    }

    background: Item {
        clip: false

        // Shared M3 elevation model (menus level 2, side sheets level 1,
        // popovers/dialog surfaces level 3) instead of two hard-edged offset
        // rectangles that only imitated a shadow.
        MeoElevationShadow {
            target: popupSurface
            elevation: control.popupElevation
            radius: popupSurface.radius
            color: popupSurface.color
        }

        Rectangle {
            id: popupSurface
            anchors.fill: parent
            anchors.margins: control.shadowMargin
            radius: control.surfaceRadius
            color: control.surfaceColor
            border.width: control.isFullScreen ? 0 : MeoTheme.strokeWidthThin
            border.color: Qt.rgba(MeoTheme.outline.r, MeoTheme.outline.g, MeoTheme.outline.b, 0.22)

            Behavior on radius {
                NumberAnimation {
                    duration: MeoTheme.motionDurationSelection
                    easing.type: Easing.BezierSpline; easing.bezierCurve: MeoTheme.motionEasingEmphasized
                }
            }
        }
    }

    enter: Transition {
        ParallelAnimation {
            NumberAnimation {
                property: "opacity"
                from: 0
                to: 1
                duration: control.enterEffectsDuration
                easing.type: Easing.BezierSpline; easing.bezierCurve: MeoTheme.motionEasingStandardDecelerate
            }
            NumberAnimation {
                target: control
                property: "x"
                from: control.isSideSheet && control.parent && !MeoTheme.reduceMotion
                      ? control.parent.width : control.x
                to: control.isSideSheet && control.parent
                    ? control.parent.width - control.width : control.x
                duration: control.isSideSheet ? control.enterDuration : 0
                easing.type: Easing.BezierSpline
                easing.bezierCurve: MeoTheme.motionEasingEmphasizedDecelerate
            }
            NumberAnimation {
                target: control
                property: "y"
                // Menus/dialogs project the shared reveal spring onto x/y.
                // Bottom sheets still travel by geometry because their final
                // edge is viewport-relative.
                from: control.isBottomSheet && control.parent && !MeoTheme.reduceMotion
                      ? control.parent.height : control.y
                to: control.isBottomSheet && control.parent
                    ? control.parent.height - control.height : control.y
                duration: control.isBottomSheet ? control.enterDuration : 0
                easing.type: Easing.BezierSpline
                easing.bezierCurve: MeoTheme.motionEasingEmphasizedDecelerate
            }
        }
    }

    exit: Transition {
        ParallelAnimation {
            NumberAnimation {
                property: "opacity"
                from: 1
                to: 0
                duration: control.exitEffectsDuration
                easing.type: Easing.BezierSpline; easing.bezierCurve: MeoTheme.motionEasingEmphasizedAccelerate
            }
            NumberAnimation {
                target: control
                property: "x"
                from: control.x
                to: control.isSideSheet && control.parent && !MeoTheme.reduceMotion
                    ? control.parent.width : control.x
                duration: control.isSideSheet ? control.exitDuration : 0
                easing.type: Easing.BezierSpline; easing.bezierCurve: MeoTheme.motionEasingEmphasizedAccelerate
            }
            NumberAnimation {
                target: control
                property: "y"
                from: control.y
                to: control.isBottomSheet && control.parent && !MeoTheme.reduceMotion
                    ? control.parent.height : control.y
                duration: control.isBottomSheet ? control.exitDuration : 0
                easing.type: Easing.BezierSpline; easing.bezierCurve: MeoTheme.motionEasingEmphasizedAccelerate
            }
        }
    }
}
