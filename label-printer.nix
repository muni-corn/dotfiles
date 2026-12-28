# the knaon y813bt label printer, over usb or bluetooth. every graphical
# machine runs its own lprint for the printer it has plugged in or paired, and
# none of them are reachable from the network
{ ... }:
let
  # the labels that are usually loaded, used by jobs that don't pick a size.
  # media-ready needs the other three next to it, since on its own lprint sends
  # the default size in a form that its own server rejects
  options = {
    media-ready = "custom_50x20mm_50x20mm";
    media-source = "main-roll";
    media-tracking = "gap";
    media-type = "labels";
  };
in
{
  imports = [
    ./extra-modules/nixos/lprint.nix
    ./extra-modules/nixos/rfcomm-tcp-bridge.nix
  ];

  services.lprint = {
    enable = true;

    # lprint doesn't know this model yet, so it has to be added by hand. it
    # speaks tspl like the other yxwl printers
    printers.knaon-usb = {
      # lprint only opens a usb printer when this matches the uri it makes
      # from the printer's device id, character for character. the id says
      # "MFG:Knaon ;" with a trailing space, which lprint encodes. cups trims
      # it, so the uri from `lpinfo -v` doesn't work. `lprint-admin devices`
      # shows what lprint makes
      device = "usb://Knaon%20/Y813BT?serial=1234567890ABCDEF";
      driver = "tspl_203dpi";
      inherit options;

      # shows up in print dialogs
      cups = {
        enable = true;
        description = "Knaon Y813BT (USB)";
      };
    };

    # the same printer over bluetooth, through the bridge below
    printers.knaon-bluetooth = {
      device = "socket://127.0.0.1:9100";
      driver = "tspl_203dpi";
      inherit options;
      cups = {
        enable = true;
        description = "Knaon Y813BT (Bluetooth)";
      };
    };
  };

  # lprint can't speak bluetooth, so this relays the printer's serial port to
  # a socket on loopback. the printer's serial port service is on channel 1
  services.rfcomm-tcp-bridge.instances.knaon = {
    address = "84:A3:4B:15:20:C1";
    channel = 1;
    port = 9100;
  };
}
