import QtQuick
import QtTest
import qs.config
import "../components"

// Renders the real components/Icon.qml and measures the drawn pixels: a glyph
// must sit in the middle of its item whether the item is sized to its content,
// wider, or narrower than the glyph. Wired into scripts/test-fonts.sh.
TestCase {
    id: root

    readonly property int margin: 40

    name: "IconCentering"
    when: windowShown
    visible: true
    width: 200
    height: 100

    Rectangle {
        id: idCanvas

        width: 200
        height: 100
        color: "black"

        Icon {
            id: idIcon

            x: root.margin
            y: 20
        }
    }

    function inkOffset(): real {
        const image = root.grabImage(idCanvas);
        let first = -1;
        let last = -1;
        for (let x = 0; x < idCanvas.width; x++) {
            for (let y = 0; y < idCanvas.height; y++) {
                if (image.red(x, y) > 60) {
                    if (first === -1)
                        first = x;
                    last = x;
                    break;
                }
            }
        }
        root.verify(first !== -1, "the glyph drew nothing");
        return (first + last + 1) / 2 - (idIcon.x + idIcon.width / 2);
    }

    function test_centered_data(): var {
        const glyphs = {
            wifi: 0xF0928,
            wifiOff: 0xF05AA,
            bluetooth: 0xF00AF,
            brightness: 0xF00DF,
            bell: 0xF009A,
            play: 0xF040A,
            sunny: 0xF0599
        };
        const rows = [];
        for (const name in glyphs) {
            for (const size of [12, 14, 16, 28]) {
                for (const slot of [0, 10, 60])
                    rows.push({ tag: name + "-" + size + "-slot" + slot, code: glyphs[name], size: size, slot: slot });
            }
        }
        return rows;
    }

    function test_centered(data): void {
        if (Qt.fontFamilies().indexOf(Globals.iconFontFamily) === -1)
            root.skip("the default icon font is not installed");
        idIcon.text = String.fromCodePoint(data.code);
        idIcon.size = data.size;
        idIcon.width = data.slot === 0 ? undefined : data.slot;
        const offset = root.inkOffset();
        root.verify(Math.abs(offset) <= 1.5, "ink is " + offset + "px off center");
    }

    function test_leftAlignedIsUntouched(): void {
        idIcon.horizontalAlignment = Text.AlignLeft;
        idIcon.text = String.fromCodePoint(0xF0928);
        root.compare(idIcon.leftPadding, 0);
        root.compare(idIcon.rightPadding, 0);
        idIcon.horizontalAlignment = Text.AlignHCenter;
    }
}
