pragma Singleton

import QtQuick

// The tokens the card slot, its cards and the context menu read.

QtObject {
    id: root

    readonly property int spacing: 10
    readonly property int menuWidth: 236
    readonly property int menuMaxWidth: 340
    readonly property int menuItemHeight: 30
    readonly property int menuHeaderHeight: 40
    readonly property int menuGlyphWidth: 16
    readonly property int menuMargin: 4
    readonly property int menuSeparatorHeight: 5
    readonly property int menuLabelHeight: 20
    readonly property int menuSubmenuGap: 2
    readonly property int scrollbarWidth: 6
    readonly property int appIconSize: 28
    readonly property int hoverMs: 0
    readonly property int armedEdgeWidth: 2
    readonly property real pressScaleRow: 0.985
    readonly property int rowSpacing: 8
    readonly property int fieldPadding: 5
    readonly property int hairlineHeight: 1
    readonly property int panelPadding: 12
    readonly property int cardHPadding: 12
    readonly property int cardPadding: 12
    readonly property int cardRadius: 8
    readonly property int listSpacing: 6
    readonly property int pillHPadding: 10
    readonly property int pillVPadding: 4
    readonly property int pillRadius: 8
    readonly property int quietButtonHPadding: 6
    readonly property int quietButtonVPadding: 2
    readonly property int pressMs: 160
    readonly property int pressReleaseMs: 100
    readonly property real pressScalePill: 0.96
    readonly property int uiBodySize: 14
    readonly property int uiCaptionSize: 12
    readonly property int uiPillSize: 13
    readonly property real uiLetterSpacing: 0.6
    readonly property string uiFontFamily: "sans"
    readonly property string iconFontFamily: "sans"
    property bool reducedMotion: false
    readonly property var easeOutCurve: [0.2, 0, 0, 1, 1, 1]
    readonly property int appDotSize: 9
    readonly property int workspaceWindowIconSize: 18
    readonly property int workspaceWindowIconMargin: 2
    readonly property real workspaceWindowFillMix: 0.22
    readonly property real workspaceWindowBorderMix: 0.55
    readonly property int workspaceDragThreshold: 4
    readonly property int radius: 5
    readonly property int junctionRadiusDefault: 16
    readonly property int junctionRadiusMax: 32
    readonly property string fontFamily: "sans"
    readonly property int scrollbarRadius: 3
    readonly property int wheelMs: 0
    readonly property int wheelStep: 60
    readonly property int petriCellSize: 5
    readonly property int petriStepMs: 20
    readonly property int volumeLabelWidth: 100
}
