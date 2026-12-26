# checks that an lprint printer with a cups queue can be printed to from cups,
# the way a print dialog does it, and that the tspl that comes out reaches the
# printer. also that cups doesn't depend on lprint to start
{ pkgs, ... }:
{
  name = "lprint-cups";

  nodes.desktop = {
    imports = [ ../extra-modules/nixos/lprint.nix ];

    services.printing = {
      enable = true;
      drivers = [
        pkgs.cups-filters
        pkgs.ghostscript
      ];
    };

    environment.systemPackages = [ pkgs.ghostscript ];

    services.lprint = {
      enable = true;

      # without the pappl fix, every second connection waits 30 seconds
      package = pkgs.lprint.override {
        pappl = pkgs.callPackage ../pkgs/pappl { inherit (pkgs) pappl; };
      };

      printers.labels = {
        device = "socket://127.0.0.1:9100";
        driver = "tspl_203dpi";
        cups = {
          enable = true;
          description = "Test labels";
        };
      };
    };

    # stands in for the printer: keeps whatever lprint sends to it
    systemd.services.fake-printer = {
      wantedBy = [ "multi-user.target" ];
      serviceConfig.ExecStart = "${pkgs.socat}/bin/socat -u TCP-LISTEN:9100,bind=127.0.0.1,reuseaddr,fork OPEN:/tmp/printed.tspl,creat,append";
    };

    virtualisation.memorySize = 2048;
  };

  testScript = ''
    import re

    desktop.wait_for_unit("fake-printer.service")
    desktop.wait_for_unit("lprint-cups.service")

    # the queue exists, is enabled, and points at lprint over tls
    assert "enabled" in desktop.succeed("lpstat -p labels")
    assert "ipps://localhost:8631/ipp/print/labels" in desktop.succeed("lpstat -v labels")
    assert "Test labels" in desktop.succeed("lpstat -l -p labels")

    # a job goes through cups' filters and into lprint, and comes out as tspl.
    # print dialogs send pdf, so use one that needs no fonts
    desktop.succeed(
        "gs -q -sDEVICE=pdfwrite -o /tmp/label.pdf -c"
        " 'newpath 50 50 moveto 500 50 lineto 500 500 lineto 50 500 lineto closepath"
        " 12 setlinewidth stroke showpage'"
    )
    desktop.succeed("lp -d labels /tmp/label.pdf")

    # the job is written in pieces, and its last command follows the bitmap
    # directly instead of starting a line, so wait for that
    desktop.wait_until_succeeds("grep -a -q 'PRINT 1,1' /tmp/printed.tspl", timeout=60)
    desktop.succeed("grep -a -q '^SIZE ' /tmp/printed.tspl")
    desktop.succeed("grep -a -q '^BITMAP ' /tmp/printed.tspl")
    desktop.wait_until_succeeds("lpstat -W completed -o labels | grep -q labels", timeout=60)

    # setting the queue up again is harmless
    desktop.succeed("systemctl restart lprint-cups.service")
    assert desktop.succeed("lpstat -p").count("labels") == 1

    # cups starts without lprint, and the queue is still there afterwards
    desktop.succeed("systemctl stop lprint-cups.service lprint-printers.service lprint.service")
    desktop.succeed("systemctl restart cups.service")
    desktop.wait_for_unit("cups.service")
    assert "enabled" in desktop.succeed("lpstat -p labels")

    journal = desktop.succeed("journalctl -u lprint-cups.service -u cups.service --no-pager -o cat")
    assert not re.search(r"SIGSYS|status=31|Bad system call", journal, re.I), "a sandbox caused a denial"
  '';
}
