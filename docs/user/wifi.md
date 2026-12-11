# Wi-Fi

The bar's Wi-Fi module shows the radio state and signal strength, and opens a
panel for choosing a network. Networks are listed while the panel is open; the
shell starts a scan when the panel opens and stops it when the panel closes.

## Bar module

| Glyph | Meaning |
| --- | --- |
| Signal bars, accent | Connected. The SSID follows the glyph. |
| Signal bars, grey | Radio on, not connected. |
| Wi-Fi off, grey | Radio off, blocked by a hardware switch, or no adapter found. |

| Input | Action |
| --- | --- |
| Left click | Open or close the Wi-Fi panel. |
| Right or middle click | Turn the radio on or off. |

Hover shows the status line as a tooltip. Hide or move the module from
Settings → Layout like any other module.

## Panel

- The switch in the header turns the radio on or off.
- **Networks** lists visible networks, connected first, then by signal strength.
  Each row shows the security type and signal percentage.
- **Connect** joins a network. Open networks and networks with saved credentials
  connect straight away. A secured network the shell does not know yet opens a
  password field; **Join** or Enter submits it, Escape or **Cancel** closes it.
- **Disconnect** drops the active connection.
- **Forget** removes the saved credentials for a known network.
- A failed connection shows its reason on that network's row.

The password is sent to NetworkManager once, is cleared from the field on
submit, and is never written to logs or the IPC output.

## IPC

`quickshell ipc call wifi toggle | close | status`; see
[IPC targets](ipc.md#wifi).
