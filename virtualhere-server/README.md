# VirtualHere USB Server

Home Assistant add-on that runs the [VirtualHere](https://www.virtualhere.com/)
USB-over-IP server, so a USB device plugged into your Home Assistant machine
can be used from another computer as if it were plugged in locally.

## Configuration

| Option | Default | Purpose |
|---|---|---|
| `server_name` | `haos-vh` | Name shown in the VirtualHere client |
| `ignored_devices` | see below | Devices the server refuses to expose |
| `enable_easyfind` | `false` | Register with VirtualHere's cloud relay |
| `extra_args` | *(empty)* | Extra flags passed to `vhusbd` |

### `ignored_devices` — set this before you start the add-on

VirtualHere exposes **every** USB device on the host to **any** client on your
network. This list is the only thing stopping a client from claiming hardware
Home Assistant itself depends on — a Zigbee or Z-Wave stick, a Coral
accelerator, a UPS cable. Claiming one takes it away from Home Assistant.

The shipped defaults cover a common HA setup, but **they are examples, not
protection for your machine**. Check them against your own hardware:

| Entry | Device | Breaks if shared |
|---|---|---|
| `10c4/ea60` | CP210x serial (Sonoff Zigbee 3.0 Dongle Plus and many others) | Zigbee network |
| `18d1/9302` | Coral USB Accelerator (after firmware load) | Frigate detection |
| `1a6e/*` | Coral USB Accelerator (before firmware load) | Frigate detection |
| `a12/1` | CSR8510 A10 Bluetooth | Bluetooth integrations |
| `8087/29` | Intel Bluetooth | Bluetooth integrations |

To list your own devices, from the HAOS host shell:

```sh
for d in /sys/bus/usb/devices/*/; do
  [ -f "$d/idVendor" ] && echo "$(basename $d) $(cat $d/idVendor):$(cat $d/idProduct) $(cat $d/product 2>/dev/null)"
done
```

Format is VirtualHere's own: hexadecimal, **no leading zeros**, comma
separated, `*` allowed as a product-ID wildcard. Note `a12/1`, not `0a12/0001`.

Matching is by vendor/product ID, not bus path, so the list survives replugging
or adding a hub.

`run.sh` warns in the add-on log if one of the critical entries goes missing.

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
  VirtualHere rewrites it itself, so `run.sh` only seeds it when absent —
  devices you ignore from the client UI persist across restarts.
- `privileged: [SYS_RAWIO]` plus `usb`/`udev` is sufficient; `full_access` is
  not needed. `apparmor: false` is required, as the default profile blocks the
  usbfs ioctls VirtualHere uses to detach kernel drivers.

## Troubleshooting

| Symptom | Cause |
|---|---|
| `/usr/bin/with-contenv^M: not found` | `run.sh` saved with CRLF. Convert to LF. |
| `vhusbd: not found` (binary exists) | Built on a musl/Alpine base. `build.yaml` must use the Debian base — the binaries are glibc-linked. |
| Device listed but won't connect | AppArmor or privileges. Try `full_access: true` in place of `privileged`. |
| Audio clicks and pops | Raise **Synchro Delay** for the device in the client, ~5 ms at a time. |
