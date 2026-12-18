import QtQuick
import MeoUI

Text {
    id: control

    property string typeRole: "body" // "title" | "body" | "label"
    property string typeSize: "medium" // "big" | "medium" | "small"
    property bool emphasized: false
    property string fontFamilyOverride: ""
    // Lets a host surface offer a local accessibility/density preference
    // without mutating the global MeoUI typography scale for every app.
    property real fontScaleOverride: 1.0
    property int weightValue: {
        if (typeToken.weight === Font.Bold) return 700;
        if (typeToken.weight === Font.DemiBold) return 600;
        if (typeToken.weight === Font.Medium) return 500;
        return 400;
    }

    readonly property real themeGlobalScale: (typeof MeoTheme !== "undefined" && typeof MeoTheme.globalScale !== "undefined") ? MeoTheme.globalScale : 1.0
    readonly property real themeFontScale: (typeof MeoTheme !== "undefined" && typeof MeoTheme.fontScale !== "undefined") ? MeoTheme.fontScale : 1.0
    readonly property var typeToken: (typeof MeoTheme !== "undefined" && typeof MeoTheme.typeToken !== "undefined")
                                     ? MeoTheme.typeToken(typeRole, typeSize, emphasized)
                                     : { "size": 14, "weight": Font.Normal, "lineHeight": 20, "letterSpacing": 0 }
    readonly property bool usesBrandTypeface: typeRole === "title" && (typeSize === "big" || typeSize === "large")

    font.family: fontFamilyOverride !== "" ? fontFamilyOverride
                 : (typeToken.family ? typeToken.family
                 : (usesBrandTypeface && typeof MeoTheme !== "undefined" ? MeoTheme.typefaceBrand : MeoTheme.typefacePlain))
    font.pixelSize: typeToken.size * themeGlobalScale * themeFontScale * fontScaleOverride
    font.weight: typeToken.weight
    font.variableAxes: ({ "wght": weightValue })
    font.letterSpacing: (typeToken.letterSpacing || 0) * themeGlobalScale * themeFontScale * fontScaleOverride
    // Fixed MD3 line boxes avoid the apparent baseline drift that proportional
    // line height causes when labels sit beside icons or controls.
    lineHeightMode: Text.FixedHeight
    lineHeight: typeToken.lineHeight ? typeToken.lineHeight * themeGlobalScale * themeFontScale * fontScaleOverride : font.pixelSize * 1.2
    verticalAlignment: Text.AlignVCenter

    Behavior on color {
        enabled: typeof MeoTheme !== "undefined" && !MeoTheme.reduceMotion
        ColorAnimation {
            duration: typeof MeoTheme !== "undefined" ? MeoTheme.motionDurationState : 150
            easing.type: Easing.BezierSpline
            easing.bezierCurve: typeof MeoTheme !== "undefined" ? MeoTheme.motionEasingStandard : [0.2, 0.0, 0.0, 1.0, 1.0, 1.0]
        }
    }
}
