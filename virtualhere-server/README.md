# VirtualHere USB Server

Home Assistant add-on that runs the [VirtualHere](https://www.virtualhere.com/)
USB-over-IP server, so a USB device plugged into your Home Assistant machine
can be used from another computer as if it were plugged in locally.

## Configuration

| Option | Default | Purpose |
|---|---|---|
| `server_name` | `haos-vh` | Name shown in the VirtualHere client |
| `allowed_devices` | *(empty — required)* | The only devices the server will expose |
| `enable_easyfind` | `false` | Register with VirtualHere's cloud relay |
| `extra_args` | *(empty)* | Extra flags passed to `vhusbd` |

### `allowed_devices` — required

By default VirtualHere exposes **every** USB device on the host to **any**
client on your network, including hardware Home Assistant itself depends on — a
Zigbee or Z-Wave stick, a Coral accelerator, a UPS cable. Claiming one takes it
away from Home Assistant.

This add-on instead writes `AllowedDevices` to `config.ini`, so **only** the
devices you list are visible to clients and everything else stays hidden. The
option ships empty, and the add-on **refuses to start** until you set it:

```
No allowed_devices configured. Set allowed_devices to the USB device(s) to share ...
```

Example, sharing a Logitech G935 receiver:

```yaml
allowed_devices: 46d/a87
```

To list your own devices, from the HAOS host shell:

```sh
for d in /sys/bus/usb/devices/*/; do
  [ -f "$d/idVendor" ] && echo "$(basename $d) $(cat $d/idVendor):$(cat $d/idProduct) $(cat $d/product 2>/dev/null)"
done
```

Format is VirtualHere's own: hexadecimal, **no leading zeros**, comma
separated, `*` allowed as a product-ID wildcard. Note `46d/a87`, not
`046d/0a87`. Whitespace is stripped.

Matching is by vendor/product ID, not bus path, so the list survives replugging
or adding a hub.

The option is the source of truth: `run.sh` rewrites the `AllowedDevices` line
in `config.ini` on every start, so changes take effect on restart.

### `enable_easyfind`

EasyFind is VirtualHere's cloud relay: it registers the server with
VirtualHere's servers and makes it reachable **from the public internet** by ID
and PIN. VirtualHere enables it on first run and writes an `EasyFindId` and
`EasyFindPin` into `config.ini`.

For a LAN-only setup that is exposure with no upside, so this add-on writes
`DisableEasyFind=1` by default and **re-enforces it on every start**, because
VirtualHere re-adds those keys on its own. Verify with `ss -tnp | grep vhusbd`:
you should see only inbound sessions from your own network.

Set `enable_easyfind: true` if you genuinely want remote access. Existing
`EasyFindId` / `EasyFindPin` lines are left in `config.ini` but are inert while
disabled.

## Notes

- Listens on **TCP 7575** on the host network, and answers UDP broadcast
  auto-discovery on the same port.
- The free VirtualHere server shares **one** device at a time with no time
  limit. The client is free.
- `config.ini` lives at `/addon_configs/<slug>/config.ini` on the host.
  VirtualHere rewrites it itself, so `run.sh` only seeds it when absent and
  afterwards just enforces the `AllowedDevices` and `DisableEasyFind` lines —
  other state VirtualHere stores there persists across restarts.
- `privileged: [SYS_RAWIO]` plus `usb`/`udev` is sufficient; `full_access` is
  not needed. `apparmor: false` is required, as the default profile blocks the
  usbfs ioctls VirtualHere uses to detach kernel drivers.

## Troubleshooting

| Symptom | Cause |
|---|---|
| Add-on stops with `No allowed_devices configured` | Set `allowed_devices` in the add-on configuration. |
| Client shows no devices | The device's ID isn't in `allowed_devices`, or has leading zeros. |
| `/usr/bin/with-contenv^M: not found` | `run.sh` saved with CRLF. Convert to LF. |
| `vhusbd: not found` (binary exists) | Built on a musl/Alpine base. `build.yaml` must use the Debian base — the binaries are glibc-linked. |
| Device listed but won't connect | AppArmor or privileges. Try `full_access: true` in place of `privileged`. |
| Audio clicks and pops | Raise **Synchro Delay** for the device in the client, ~5 ms at a time. |
