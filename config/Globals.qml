pragma Singleton
import QtQuick
import Quickshell

QtObject {
    id: root

    readonly property int barHeight: 28
    readonly property int barSpacing: 10
    readonly property int spacing: root.px(10)
    readonly property int modulePadding: 12
    readonly property int moduleMargin: 4
    property int barTopMargin: 4
    property int barSideMargin: 10
    readonly property int barTopMarginMax: 24
    readonly property int barSideMarginMax: 48
    readonly property int radius: 5
    readonly property int slabRadius: 9
    readonly property int fontPixelSize: 16
    // Font roles are chosen in Settings (Fonts) and persisted by FontService.
    // The icon picker is restricted to Nerd Fonts, so every glyph still comes
    // from qs.config Icons rather than fontconfig fallback.
    property string fontFamily: "Iosevka"
    property string uiFontFamily: "Geist"
    property string iconFontFamily: "GeistMono Nerd Font"
    // Sizes the panels, menus, toasts, and lock screen, never the bar. Chosen in
    // Settings (Fonts) and persisted by FontService; sized tokens go through px.
    property real uiScale: 1
    readonly property int uiCaptionSize: root.px(12)
    readonly property int uiTitleSize: root.px(15)
    readonly property int uiDisplaySize: root.px(28)
    readonly property int uiBodySize: root.px(14)
    readonly property int uiPillSize: root.px(13)
    readonly property int uiIconSize: root.px(20)
    readonly property int iconButtonPadding: 2

    readonly property int toastWidth: root.px(320)

    readonly property int centerWidth: root.px(380)
    readonly property int centerMaxHeight: root.px(540)

    readonly property int polkitWidth: root.px(520)
    readonly property int polkitMetaHeight: root.px(26)
    readonly property int polkitInputHeight: root.px(36)
    readonly property int polkitFooterHeight: root.px(24)
    readonly property real polkitScrimOpacity: 0.55
    readonly property int centerOpenMs: 140
    readonly property int centerCloseMs: 140
    readonly property int dashboardOpenMs: 200
    readonly property int dashboardCloseMs: 180
    readonly property int dashboardWidth: root.px(720)
    readonly property int dashboardMaxHeight: root.px(600)
    readonly property real dashboardAppsMaxFraction: 0.8
    readonly property int dashboardUsageWidth: root.px(320)
    readonly property int petriCellSize: root.px(5)
    readonly property int petriStepMs: 140
    readonly property int workspacesRefreshMs: 80
    readonly property int workspaceTileCompactWidth: root.px(100)
    readonly property real workspaceWindowGap: 2
    readonly property int workspaceWindowIconSize: root.px(18)
    readonly property int workspaceWindowIconMargin: 2
    readonly property int workspaceTileCurrentBorderWidth: 2
    readonly property real workspaceWindowFillMix: 0.22
    readonly property real workspaceWindowBorderMix: 0.55
    readonly property real workspaceTileShownBorderMix: 0.45
    readonly property int workspaceDragThreshold: 4
    readonly property int appIconSize: root.px(28)
    readonly property int appsFooterGap: root.px(8)
    readonly property int menuWidth: root.px(236)
    readonly property int menuMaxWidth: root.px(340)
    readonly property int menuItemHeight: root.px(30)
    readonly property int menuHeaderHeight: root.px(40)
    readonly property int menuGlyphWidth: root.px(16)
    readonly property int menuMargin: 4
    readonly property int menuSeparatorHeight: 5
    readonly property int menuLabelHeight: root.px(20)
    readonly property int menuSubmenuGap: 2
    readonly property int trayIconWidth: 22
    readonly property int trayMenuGap: 4
    readonly property int trayMenuLoadTimeoutMs: 1500
    readonly property int playerArtSize: root.px(86)
    readonly property int playerDeviceLabelWidth: root.px(120)
    readonly property int backgroundTileHeight: root.px(48)

    readonly property int lockBaseHeight: 900
    readonly property int lockClockSize: 112
    readonly property real lockClockLetterSpacing: -2
    readonly property int lockDateSize: root.px(16)
    readonly property real lockHeroTopFraction: 0.27
    readonly property int lockHeroDateGap: 10
    readonly property int lockChipTop: 14
    readonly property int lockChipHeight: root.px(36)
    readonly property int lockChipSide: 14
    readonly property int lockChipPadding: 6
    readonly property int lockChipClockPadding: 14
    readonly property int lockChipGap: 12
    readonly property int lockChipSeparatorHeight: root.px(14)
    readonly property int lockTimeSize: root.px(17)
    readonly property real lockCardTopFraction: 0.52
    readonly property int lockHintOffset: root.px(22)
    readonly property int lockCardWidth: root.px(360)
    readonly property int lockCardPadding: root.px(14)
    readonly property int lockCardSlide: 8
    readonly property int lockRevealMs: 200
    readonly property int lockIdleHideMs: 6000
    readonly property int lockFailureResetMs: 1800
    readonly property int lockClockTickMs: 1000
    readonly property int lockRevealTickMs: 500
    readonly property int lockFieldHeight: root.px(38)
    readonly property int lockFieldPadding: root.px(12)
    readonly property int lockFieldGap: root.px(10)
    readonly property real lockFieldFocusMix: 0.55
    readonly property int lockAvatarSize: root.px(28)
    readonly property int lockCapsSize: root.px(11)
    readonly property real lockCapsTint: 0.14
    readonly property int lockSpinnerSize: root.px(14)
    readonly property int lockSpinnerWidth: 2
    readonly property int lockSpinnerTurnMs: 600
    readonly property int lockMessageHeight: root.px(16)
    readonly property int lockShakeAmplitude: 8
    readonly property int lockShakeStepMs: 40
    readonly property int lockMediaBottomMargin: 40
    readonly property int lockMediaCardWidth: root.px(360)
    readonly property int lockMediaMetaWidth: root.px(180)
    readonly property int lockMediaButtonGap: 2
    readonly property int lockCoverSize: root.px(44)
    readonly property int lockPowerCardWidth: root.px(320)
    readonly property int lockPowerCardGap: 8
    readonly property int lockPowerCardSlide: 6
    readonly property int lockPowerButtonSize: root.px(24)
    readonly property int lockPowerActionHeight: root.px(26)
    readonly property real lockScrimOpacity: 0.3
    readonly property int lockWallpaperBlurMax: 32
    readonly property real lockWallpaperBlur: 0.9
    readonly property real lockWallpaperSaturation: 0.1
    readonly property int lockDotLetterSpacing: 2

    readonly property int settingsSidebarWidth: root.px(148)
    readonly property int settingsBodyMaxHeight: root.px(320)

    readonly property int panelTopGap: 8
    readonly property int panelEdgeMargin: root.barSideMargin
    readonly property int panelSeamOverlap: 1
    readonly property int junctionRadiusDefault: 16
    readonly property int junctionRadiusMax: 32

    readonly property int hoverMs: 140
    readonly property int pressMs: 160
    readonly property int pressReleaseMs: 100
    readonly property int tooltipDelayMs: 1000
    readonly property int wheelMs: 160
    readonly property int wheelStep: 240
    readonly property int barReorderMs: 160
    readonly property int barDragHoldMs: 300
    readonly property real barDragLiftScale: 1.05

    readonly property int toastMs: 180
    readonly property int progressSweepMs: 900
    readonly property int toastStickyClampMs: 30000
    readonly property int osdHoldMs: 1400
    readonly property int osdArmMs: 500
    readonly property int osdWidth: root.px(280)
    readonly property int osdHeight: root.px(56)
    readonly property int osdBottomMargin: 48
    readonly property int osdBarHeight: 4
    readonly property int focusWatchdogMs: 1000
    readonly property int focusRetryMs: 250
    readonly property int focusRetryTicks: 12
    readonly property int panelSettleMs: 20
    // Delay before re-sending pointer focus once a panel maps (see PanelGrab).
    readonly property int panelRefocusMs: 80
    readonly property int cavaRestartBaseMs: 1500
    readonly property int cavaRestartMaxMs: 30000

    readonly property real pressScaleModule: 0.96
    readonly property real pressScalePill: 0.95
    readonly property real disabledOpacity: 0.5
    readonly property real pressScaleRow: 0.985

    property bool reducedMotion: false

    readonly property var easeOutCurve: [0.23, 1, 0.32, 1, 1, 1]
    readonly property var easeInOutCurve: [0.77, 0, 0.175, 1, 1, 1]

    readonly property int slabInset: root.barSideMargin + slabEdgePadding
    readonly property int slabEdgePadding: 6
    readonly property int hairlineVerticalInset: 8

    readonly property int panelPadding: root.px(12)
    readonly property int cardPadding: root.px(10)
    readonly property int cardHPadding: root.px(12)
    readonly property int cardRadius: 6
    readonly property int pillRadius: 4
    readonly property int pillHPadding: root.px(8)
    readonly property int pillVPadding: root.px(3)
    readonly property int quietButtonHPadding: 2
    readonly property int quietButtonVPadding: 1
    readonly property int appDotSize: root.px(9)
    readonly property int appInlineSeparatorHeight: root.px(14)
    readonly property int themeSwatchChipSize: root.px(12)
    readonly property int appRailWidth: 3
    readonly property int scrollbarWidth: 6
    readonly property int scrollbarRadius: 3
    readonly property int scrollbarGutter: 8
    readonly property int panelRadius: slabRadius
    readonly property int headerHeight: root.px(34)
    readonly property int dayCellGap: root.px(4)
    readonly property int dayCellHeight: root.px(32)

    readonly property int eventDotSize: 4
    readonly property int agendaTimeWidth: root.px(44)
    readonly property int volumeLabelWidth: root.px(84)
    readonly property int volumeValueWidth: root.px(40)
    readonly property int volumeStep: 5
    readonly property int volumeSettleMs: 500
    readonly property int brightnessStep: 5
    readonly property int brightnessPollMs: 2000
    readonly property int meterHeight: 3
    readonly property int mixerIconSize: root.px(28)
    readonly property int mixerLabelWidth: root.px(96)
    readonly property int bluetoothLabelMaxWidth: 200
    readonly property int wifiLabelMaxWidth: 200
    readonly property int listRowHInset: root.px(8)
    readonly property int listRowVPadding: root.px(6)
    readonly property int forgetArmMs: 3000
    readonly property int pairStartMs: 3000
    readonly property int switchWidth: root.px(32)
    readonly property int switchHeight: root.px(18)
    readonly property int switchKnobInset: 3
    readonly property int usageDetailWidth: root.px(68)
    readonly property int performanceLaneHeight: root.px(54)
    readonly property int performanceGutterWidth: root.px(128)
    readonly property int performanceGridDivisions: 5
    readonly property real performanceLineWidth: 1.5
    readonly property real performanceOverLineWidth: 1
    readonly property int listSpacing: root.px(6)
    readonly property int rowSpacing: root.px(8)
    readonly property int fieldPadding: root.px(5)
    readonly property int hairlineHeight: 1
    readonly property int dropSlotInset: 2
    readonly property int armedEdgeWidth: 2
    readonly property int bodyScrollMin: root.px(160)
    readonly property real uiLetterSpacing: 0.6

    readonly property var screensByPosition: {
        const ordered = [];
        for (let i = 0; i < Quickshell.screens.length; i++)
            ordered.push(Quickshell.screens[i]);
        ordered.sort((a, b) => a.x - b.x || a.y - b.y
            || (a.name < b.name ? -1 : (a.name > b.name ? 1 : 0)));
        return ordered;
    }

    property string primaryMonitorOverride: ""

    readonly property bool primaryMonitorValid: root.screensByPosition.some(screen => screen.name === root.primaryMonitorOverride)

    readonly property string primaryMonitor: root.primaryMonitorValid
        ? root.primaryMonitorOverride
        : (root.screensByPosition.length > 0 ? root.screensByPosition[0].name : "")

    function px(value: real): int {
        return Math.round(value * root.uiScale);
    }

    function triggerCenterX(triggerItem, triggerScreen): real {
        return triggerItem.mapToGlobal(triggerItem.width / 2, 0).x - (triggerScreen ? triggerScreen.x : 0);
    }

    function onPrimaryMonitor(monitorName: string): bool {
        return monitorName === "" || monitorName === root.primaryMonitor;
    }
}
