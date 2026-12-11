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
    readonly property string wifiStrength1: "󰤟"  // md-wifi_strength_1 U+F091F
    readonly property string wifiStrength2: "󰤢"  // md-wifi_strength_2 U+F0922
    readonly property string wifiStrength3: "󰤥"  // md-wifi_strength_3 U+F0925
    readonly property string wifiStrength4: "󰤨"  // md-wifi_strength_4 U+F0928
    readonly property string wifiOff: "󰖪"  // md-wifi_off U+F05AA
    readonly property string wifiDisconnected: "󰤯"  // md-wifi_strength_outline U+F092F
    readonly property string headphones: "󰋋"  // md-headphones U+F02CB
    readonly property string headset: "󰋎"  // md-headset U+F02CE
    readonly property string speaker: "󰓃"  // md-speaker U+F04C3
    readonly property string keyboard: "󰌌"  // md-keyboard U+F030C
    readonly property string mouse: "󰍽"  // md-mouse U+F037D
    readonly property string gamepad: "󰊗"  // md-gamepad_variant U+F0297
    readonly property string cellphone: "󰄜"  // md-cellphone U+F011C
    readonly property string laptop: "󰌢"  // md-laptop U+F0322
    readonly property string brightness: "󰃟"  // U+F00DF; the font has no plain md-brightness glyph
    readonly property string monitor: "󰍹"  // md-monitor U+F0379
    readonly property string battery: "󰁹"  // md-battery U+F0079
    readonly property string batteryAlert: "󰂃"  // md-battery_alert U+F0083
    readonly property string battery10: "󰁺"  // md-battery_10 U+F007A
    readonly property string battery20: "󰁻"  // md-battery_20 U+F007B
    readonly property string battery30: "󰁼"  // md-battery_30 U+F007C
    readonly property string battery40: "󰁽"  // md-battery_40 U+F007D
    readonly property string battery50: "󰁾"  // md-battery_50 U+F007E
    readonly property string battery60: "󰁿"  // md-battery_60 U+F007F
    readonly property string battery70: "󰂀"  // md-battery_70 U+F0080
    readonly property string battery80: "󰂁"  // md-battery_80 U+F0081
    readonly property string battery90: "󰂂"  // md-battery_90 U+F0082
    readonly property string batteryCharging10: "󰢜"  // md-battery_charging_10 U+F089C
    readonly property string batteryCharging20: "󰂆"  // md-battery_charging_20 U+F0086
    readonly property string batteryCharging30: "󰂇"  // md-battery_charging_30 U+F0087
    readonly property string batteryCharging40: "󰂈"  // md-battery_charging_40 U+F0088
    readonly property string batteryCharging50: "󰢝"  // md-battery_charging_50 U+F089D
    readonly property string batteryCharging60: "󰂉"  // md-battery_charging_60 U+F0089
    readonly property string batteryCharging70: "󰢞"  // md-battery_charging_70 U+F089E
    readonly property string batteryCharging80: "󰂊"  // md-battery_charging_80 U+F008A
    readonly property string batteryCharging90: "󰂋"  // md-battery_charging_90 U+F008B
    readonly property string batteryCharging100: "󰂅"  // md-battery_charging_100 U+F0085
    readonly property string bolt: "󱐋"  // md-lightning_bolt U+F140B
}
