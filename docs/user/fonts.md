# Fonts

The shell names three families:

- **Iosevka** for bar text.
- **Geist** for reading surfaces.
- **GeistMono Nerd Font** for icons.

Without Iosevka or Geist the text falls back to a default face, and the bar
still reads. Without GeistMono Nerd Font, `config/Icons.qml` renders boxes
instead of glyphs, so install it.

`scripts/install.sh` warns about a missing family and names the package for it.
The families and their fallbacks are editable under Settings → Fonts
(`services/FontService.qml`), which writes the three role properties on
`config/Globals.qml`.

**Interface scale** in the same section resizes the text and controls of panels,
menus, notifications, and the lock screen, from 90% to 150%. The bar and
the lock screen's large clock keep their size. It applies at once and is saved in the `font-settings` state file.

A newly installed font family needs no restart: opening a picker looks for new
families. If the picker is already open, close it and open it again. Two changes
do need a shell restart: new weights of a family that was already installed, and
removing a font.
