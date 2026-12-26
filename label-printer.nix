# the knaon y813bt label printer, over usb or bluetooth. every graphical
# machine runs lprint and advertises its queues, so the printer can be shared
# from whichever one it's plugged into or paired with
{ config, ... }:
{
  imports = [
    ./extra-modules/nixos/lprint.nix
    ./extra-modules/nixos/rfcomm-tcp-bridge.nix
  ];

  services.lprint = {
    enable = true;
    openFirewall = true;

    settings = {
      # what other machines see when they browse for printers
      system-name = "LPrint on ${config.networking.hostName}";

      # when two machines advertise the same queue name, tell them apart by
      # hostname instead of an opaque serial number
      server-options = "dnssd-host";
    };

    # lprint doesn't know this model yet, so it has to be added by hand. it
    # speaks tspl like the other yxwl printers. 4x6 inch labels are the
    # driver's default size
    printers.knaon-usb = {
      # lprint only opens a usb printer when this matches the uri it makes
      # from the printer's device id, character for character. the id says
      # "MFG:Knaon ;" with a trailing space, which lprint encodes. cups trims
      # it, so the uri from `lpinfo -v` doesn't work. `lprint-admin devices`
      # shows what lprint makes
      device = "usb://Knaon%20/Y813BT?serial=1234567890ABCDEF";
      driver = "tspl_203dpi";
    };

    # the same printer over bluetooth, through the bridge below
    printers.knaon-bluetooth = {
      device = "socket://127.0.0.1:9100";
      driver = "tspl_203dpi";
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
