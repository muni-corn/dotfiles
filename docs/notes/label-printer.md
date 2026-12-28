# Label printer

The Knaon Y813BT is a 203 dpi thermal label printer (USB id `5958:0130`, Bluetooth name
`Y813BT-20C1`, address `84:A3:4B:15:20:C1`). It speaks TSPL, like the other YXWL-made printers.
Knaon's own Linux driver is a closed source CUPS filter with an installer that writes into `/usr`,
so it isn't used here. [LPrint](https://github.com/michaelrsweet/lprint) is open source, is in
nixpkgs, and has a generic TSPL driver.

## How it fits together

- `extra-modules/nixos/lprint.nix` runs LPrint as a sandboxed system service (`services.lprint`). It
  runs as the `lprint` user in the `lp` group, which is what grants access to USB printers. Its
  state, socket and spool live in `/var/lib/lprint`, `/run/lprint` and `/var/cache/lprint`.
- `label-printer.nix` turns it on for the graphical machines and declares the queues:
  - `knaon-usb` for the printer when it's plugged in
  - `knaon-bluetooth` for the printer over Bluetooth
- `pkgs/rfcomm-tcp-bridge` and `extra-modules/nixos/rfcomm-tcp-bridge.nix` expose the printer's
  Bluetooth serial port as `127.0.0.1:9100`. LPrint can't speak Bluetooth, but it can print to a TCP
  socket.
- `pkgs/pappl` patches the library that LPrint is built on. See
  [the listener bug](#the-listener-bug).
- `pkgs/lprint` adds the 50×20 mm label size to LPrint. See [label sizes](#label-sizes).

Every graphical machine runs its own LPrint, and a queue only works on the machine that has the
printer plugged in or paired. Nothing is shared on the network: LPrint listens on `localhost` only,
publishes nothing over mDNS, and the firewall stays closed. `services.lprint.shareOnNetwork` turns
sharing on, and `openFirewall` needs it.

## Printing

Both queues show up in print dialogs, as "Knaon Y813BT (USB)" and "Knaon Y813BT (Bluetooth)", with
50×20 mm labels as the default size. Each is a CUPS queue that forwards to the local LPrint over
`ipps://localhost:8631/ipp/print/<queue>`. `lprint-cups.service` creates them at boot by asking
LPrint what the printer supports, so they need no driver. It's a service of its own on purpose: with
`hardware.printers.ensurePrinters`, an LPrint that isn't answering yet would make `cups.service`
itself fail, and take the other printers with it.

From a terminal, `lp -d knaon-bluetooth label.pdf` goes through CUPS, and this goes straight to
LPrint:

```sh
lprint-admin submit -d knaon-usb - < label.png
```

The file has to come in on standard input, because `lprint-admin` runs as the `lprint` user, which
can't read home directories. LPrint doesn't take PDFs, so print those with `lp`.

LPrint's web interface is at `https://localhost:8631/`. The certificate is self-signed, so browsers
warn about it. LPrint creates it on the first connection. LPrint only speaks TLS.

## Label sizes

A job can use any size the printer takes, so changing rolls needs no configuration. Pick the size in
the print dialog, or pass it to `lp`:

```sh
lp -d knaon-bluetooth -o media=2.25x1.25 label.pdf
```

Sizes that aren't listed are written like `-o media=Custom.40x30mm`. Nothing detects which labels
are loaded, so a wrong size prints misaligned. Firefox remembers the last size used for each
printer.

Jobs that don't pick a size get 50×20 mm, which `label-printer.nix` sets on both queues. Changes
made in LPrint's web interface last until `lprint.service` restarts. When changing the default:

- Set `media-source`, `media-tracking` and `media-type` along with `media-ready`. With `media-ready`
  alone, LPrint sends the default size in a form its own server rejects.
- A metric size also has to be added to `pkgs/lprint`, or print dialogs won't offer it. CUPS only
  lists the sizes in LPrint's list.
- CUPS copies the sizes when it creates a queue. `lprint-cups.service` restarts on deploy when the
  declared options change, but not after changes made by hand.

`lprint-admin options -d knaon-usb` lists the other options.

### Jobs that vanish

LPrint rejects a job for a size the printer can't take, such as A4, with
`Unsupported media-col collection value`. CUPS cancels the job and goes back to idle, so print
dialogs show no error. `journalctl -u cups` has the message.

## Administration

Use `lprint-admin` instead of `lprint`. The `lprint` client starts a private server of its own when
it can't find the real one's socket, so run as yourself it quietly talks to the wrong server.
`lprint-admin` runs it as the service user with the right environment.

```sh
lprint-admin printers
lprint-admin devices
lprint-admin drivers
lprint-admin status
```

Queues that are declared in Nix are applied again whenever `lprint.service` starts, so changes made
to them by hand don't last. Queues added by hand are left alone.

## Bluetooth

The printer has to be paired once on each machine that should print over Bluetooth. BlueZ pairs
automatically on the first connection, but it can also be done by hand:

```sh
bluetoothctl pair 84:A3:4B:15:20:C1
bluetoothctl trust 84:A3:4B:15:20:C1
```

There's no need to connect to the printer. The bridge connects for each job, and a connect button in
a Bluetooth manager fails with `No more profiles to connect to`, since BlueZ has nothing to run on a
serial port. The `Y813BT-20C1_LE` device isn't used.

The printer's serial port service is on RFCOMM channel 1, which is the bridge's default. To check
it, run `sdptool browse 84:A3:4B:15:20:C1` from `nix shell nixpkgs#bluez`.

The bridge accepts one client at a time, because the printer only takes one connection. If the
printer is off or out of range, the bridge hangs up on the job and keeps running, so the queue
recovers once the printer is back. `journalctl -u rfcomm-tcp-bridge-knaon` shows what happened.

LPrint can't see that failure. It writes the job into a TCP socket and is done, so a job that the
bridge couldn't deliver still shows as completed. If a label doesn't come out, check the bridge's
journal before suspecting LPrint.

### Permission denied

`couldn't reach … Permission denied` in the bridge's journal isn't a sandbox problem. Bluetooth
reports a rejected pairing that way: BlueZ kept a pairing that the printer has since forgotten,
which this printer does when it's switched off. Remove it and the next job pairs afresh:

```sh
bluetoothctl remove 84:A3:4B:15:20:C1
```

The bridge logs that advice when it sees the error.

## The listener bug

PAPPL 1.4.13, the library under LPrint, has a bug in the main loop that pauses listening on every
other pass. Any connection that arrives during a paused pass waits for the loop's 30 second timeout,
so about every second request takes half a minute. It affects the web interface, `lprint-admin` and
printing from other computers. It's
[PAPPL issue 457](https://github.com/michaelrsweet/pappl/issues/457) and fixed upstream, but not
released yet, so `pkgs/pappl` applies the one line fix. Remove it once nixpkgs has a release that
includes it.

`tests/lprint-sandbox.nix` puts a time limit on its client calls, so it fails if the delay comes
back.

## Moving it to munibot later

The plan is to run LPrint on munibot, so that the home server can print and the other machines send
jobs to it over the LAN or the VPN, without opening a port on a laptop. It waits on a Bluetooth
adapter for munibot: it has none (`/sys/class/bluetooth` is empty), so today only a USB cable would
reach the printer from there. What was worked out:

- Import `extra-modules/nixos/lprint.nix` in `server/`, and the bridge module too once there's an
  adapter (move the `rfcomm-tcp-bridge` instance there and pair the printer with munibot). Remove
  `label-printer.nix` from `common-graphical.nix`.
- Reach it through Caddy on a private-only hostname, like spoolman does, instead of opening a port:
  `import security_headers`, `import private_only` and a `reverse_proxy` to LPrint. Leave LPrint on
  loopback. That gives clients a real certificate, needs no firewall change, and behaves the same on
  the LAN and the VPN. mDNS discovery doesn't cross the VPN anyway, so the queues on the other
  machines should be declared (for example with `hardware.printers.ensurePrinters`).
- PAPPL rejects any `Host:` header that isn't `localhost`, an IP address, a `.local` name or its own
  hostname, so the vhost has to rewrite it (`header_up Host 127.0.0.1`), or LPrint answers 400. With
  `no-tls` in `server-options` the proxy can use plain http to loopback instead of skipping
  certificate verification.
- Caddy's IPP support is untested. Check that printing works through it before relying on it.
- The `lp` group on USB printer nodes comes from systemd's default udev rules, so a server without
  CUPS gets it too.

## Tests

The sandbox of each service has a VM test. They need KVM:

```sh
devenv build outputs.checks.lprint-sandbox
devenv build outputs.checks.rfcomm-tcp-bridge-sandbox
```

The VMs have no USB or Bluetooth hardware, so these tests can't cover access to the real printer.
After deploying, check that by hand:

```sh
lprint-admin devices
lprint-admin submit -d knaon-usb - < label.png
```

`lprint-admin devices` should list `usb://Knaon%20/Y813BT?serial=1234567890ABCDEF`. LPrint only
opens a USB printer when the queue's device uri matches the one it generates from the printer's
device id character for character, and the id says `MFG:Knaon ;` with a trailing space, which LPrint
encodes as `%20`. CUPS trims it, so the `usb://Knaon/Y813BT…` uri that `lpinfo -v` shows doesn't
work here. If the list shows something else, for example after a firmware update, copy that uri into
`label-printer.nix`. An empty list means the service can't open the device: check that
`/dev/bus/usb/*/*` is in the `lp` group (`ls -l` on it) and read `journalctl -u lprint`.

## Adding the printer to LPrint

LPrint doesn't recognise the Y813BT by itself yet, which is why the queue is declared by hand. The
printer reports `MFG:Knaon ;CMD: ;MODEL:Y813BT;DES:LabelPrinter;` as its IEEE 1284 device id. The
related Vevor Y428BT already has a driver entry that matches the same way, so adding one for this
model upstream should make `lprint autoadd` pick it up.
