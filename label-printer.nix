# the knaon y813bt label printer. every graphical machine runs lprint and
# advertises its queues, so the printer can be shared from whichever one it's
# plugged into
{ config, ... }:
{
  imports = [ ./extra-modules/nixos/lprint.nix ];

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
  };
}
