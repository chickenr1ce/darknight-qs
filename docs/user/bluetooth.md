# Bluetooth

The bar's Bluetooth module shows the adapter state and, when a device is
connected, its name. It opens a panel for connecting and pairing, and
Settings → Bluetooth holds the adapter switches and the paired-device list.

## Bar module

| Glyph | Meaning |
| --- | --- |
| Bluetooth, accent | Adapter on, nothing connected. |
| Bluetooth with dots, accent | At least one device connected. The name follows the glyph; two or more read `Name +1`. |
| Bluetooth off, grey | Adapter off, blocked by rfkill, or no adapter found. |

| Input | Action |
| --- | --- |
| Left click | Open or close the Bluetooth panel. |
| Right or middle click | Turn the adapter on or off. |

Hide or move the module from Settings → Layout like any other module.

## Panel

- The switch in the header turns the adapter on or off. Clicking the **Bluetooth**
  title opens Settings → Bluetooth.
- **Devices** lists paired devices, connected ones first, with battery when
  the device reports it. **Connect** / **Disconnect** act on one device.
- **Available** lists named devices that are not paired yet. **Scan** starts
  discovery; it stops on **Stop** or when the panel closes. **Pair** pairs the
  device, marks it trusted so it can reconnect on its own, and connects it.

### Pairing limits

The shell does not register a BlueZ pairing agent, so a device that needs a PIN
or passkey confirmation (most keyboards, some phones) fails to pair from the
panel. Headphones, speakers, controllers, and mice that pair with "just works"
are fine. Pair the others once with `blueman-manager` or `bluetoothctl`; after
that they connect from the panel like any paired device.

## Settings → Bluetooth

| Row | Effect |
| --- | --- |
| Power | Adapter power, same as the switch in the panel header. |
| Discoverable | Lets other devices find this computer while the adapter is on. |
| Device name in bar | Shows or hides the connected device's name beside the glyph. Default on. |
| Paired devices | Each paired device with **Forget**; click again on **Confirm** within 3 seconds to unpair it. |

Adapter power and discoverability are BlueZ's own state, so the shell keeps no
copy. Only **Device name in bar** is saved, in the `bluetooth` state file under
`$XDG_STATE_HOME/quickshell/`.

## IPC

`quickshell ipc call bluetooth toggle | close | power | status`; see
[IPC targets](ipc.md#bluetooth).
