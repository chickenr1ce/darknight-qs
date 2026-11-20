pragma Singleton

import QtQuick

// Single source of truth for icon glyphs. Every codepoint here is drawn with
// Globals.iconFontFamily (GeistMono Nerd Font, Material Design Icons set), so
// no icon depends on fontconfig fallback picking a foreign family.
QtObject {
    id: root

    readonly property string close: "󰅖"  // md-close U+F0156
    readonly property string cog: "󰒓"  // md-cog U+F0493
    readonly property string check: "󰄬"  // md-check U+F012C
    readonly property string plus: "󰐕"  // md-plus U+F0415
    readonly property string minus: "󰍴"  // md-minus U+F0374
    readonly property string chevronUp: "󰅃"  // md-chevron_up U+F0143
    readonly property string chevronDown: "󰅀"  // md-chevron_down U+F0140
    readonly property string chevronLeft: "󰅁"  // md-chevron_left U+F0141
    readonly property string chevronRight: "󰅂"  // md-chevron_right U+F0142
    readonly property string play: "󰐊"  // md-play U+F040A
    readonly property string pause: "󰏤"  // md-pause U+F03E4
    readonly property string stop: "󰓛"  // md-stop U+F04DB
    readonly property string skipNext: "󰒭"  // md-skip_next U+F04AD
    readonly property string skipPrevious: "󰒮"  // md-skip_previous U+F04AE
    readonly property string repeat: "󰑖"  // md-repeat U+F0456
    readonly property string repeatOnce: "󰑘"  // md-repeat_once U+F0458
    readonly property string shuffle: "󰒝"  // md-shuffle U+F049D
    readonly property string music: "󰝚"  // md-music U+F075A
    readonly property string star: "󰓎"  // md-star U+F04CE
    readonly property string terminal: "󰆍"  // md-console U+F018D
    readonly property string volumeHigh: "󰕾"  // md-volume_high U+F057E
    readonly property string volumeMute: "󰝟"  // md-volume_mute U+F075F
    readonly property string volumeOff: "󰖁"  // md-volume_off U+F0581
    readonly property string mic: "󰍬"  // md-microphone U+F036C
    readonly property string micOff: "󰍭"  // md-microphone_off U+F036D
    readonly property string bell: "󰂚"  // md-bell U+F009A
    readonly property string bellBadge: "󱅫"  // md-bell_badge U+F116B
    readonly property string bellOffOutline: "󰪑"  // md-bell_off_outline U+F0A91
    readonly property string weatherSunny: "󰖙"  // md-weather_sunny U+F0599
    readonly property string weatherCloudy: "󰖕"  // md-weather_cloudy U+F0595
    readonly property string weatherFog: "󰖑"  // md-weather_fog U+F0591
    readonly property string weatherRainy: "󰖗"  // md-weather_rainy U+F0597
    readonly property string weatherSnowy: "󰖘"  // md-weather_snowy U+F0598
    readonly property string weatherStorm: "󰖓"  // md-weather_lightning U+F0593
    readonly property string location: "󰍎"  // md-map_marker U+F034E
    readonly property string power: "󰐥"  // md-power U+F0425
    readonly property string powerSleep: "󰤄"  // md-power_sleep U+F0904
    readonly property string lock: "󰌾"  // md-lock U+F033E
    readonly property string logout: "󰍃"  // md-logout U+F0343
    readonly property string restart: "󰜉"  // md-restart U+F0709
    readonly property string windows: "󰍲"  // md-microsoft U+F0372
    readonly property string openExternal: "󰏌"  // md-open_in_new U+F03CC
    // Named alias: AppLogic.menuGlyphKey maps the launcher's Open item to the
    // "open" key, which AppService resolves through Icons[key].
    readonly property string open: root.openExternal
    readonly property string openInApp: "󰏋"  // md-open_in_app U+F03CB
    readonly property string copy: "󰆏"  // md-content_copy U+F018F
    readonly property string eyeOff: "󰈉"  // md-eye_off U+F0209
    readonly property string starOutline: "󰓒"  // md-star_outline U+F04D2
    readonly property string focus: "󰗝"  // md-bullseye U+F05DD
    readonly property string more: "󰇘"  // md-dots_horizontal U+F01D8
    readonly property string workspace: "󰕮"  // md-view_dashboard U+F056E
    readonly property string circle: "󰝥"  // md-circle U+F0765
    readonly property string circleOutline: "󰝦"  // md-circle_outline U+F0766
    readonly property string bluetooth: "󰂯"  // md-bluetooth U+F00AF
    readonly property string bluetoothOff: "󰂲"  // md-bluetooth_off U+F00B2
    readonly property string bluetoothConnect: "󰂱"  // md-bluetooth_connect U+F00B1
    readonly property string headphones: "󰋋"  // md-headphones U+F02CB
    readonly property string headset: "󰋎"  // md-headset U+F02CE
    readonly property string speaker: "󰓃"  // md-speaker U+F04C3
    readonly property string keyboard: "󰌌"  // md-keyboard U+F030C
    readonly property string mouse: "󰍽"  // md-mouse U+F037D
    readonly property string gamepad: "󰊗"  // md-gamepad_variant U+F0297
    readonly property string cellphone: "󰄜"  // md-cellphone U+F011C
    readonly property string laptop: "󰌢"  // md-laptop U+F0322
    readonly property string monitor: "󰍹"  // md-monitor U+F0379
}
