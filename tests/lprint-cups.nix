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

      # without the pappl fix, every second connection waits 30 seconds, and
      # without the lprint one cups doesn't offer 50x20 mm labels
      package = pkgs.callPackage ../pkgs/lprint {
        lprint = pkgs.lprint.override {
          pappl = pkgs.callPackage ../pkgs/pappl { inherit (pkgs) pappl; };
        };
      };

      printers.labels = {
        device = "socket://127.0.0.1:9100";
        driver = "tspl_203dpi";
        options = {
          media-ready = "custom_50x20mm_50x20mm";
          media-source = "main-roll";
          media-tracking = "gap";
          media-type = "labels";
        };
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

    # the printer's label size is what cups offers by default
    assert "*50x20mm" in desktop.succeed("lpoptions -p labels -l")

    # a job goes through cups' filters and into lprint, and comes out as tspl.
    # print dialogs send pdf, so use one that needs no fonts
    desktop.succeed(
        "gs -q -sDEVICE=pdfwrite -dDEVICEWIDTHPOINTS=142 -dDEVICEHEIGHTPOINTS=57"
        " -o /tmp/label.pdf -c"
        " 'newpath 10 10 moveto 132 10 lineto 132 47 lineto 10 47 lineto closepath"
        " 2 setlinewidth stroke showpage'"
    )
    desktop.succeed("lp -d labels /tmp/label.pdf")

    # the job is written in pieces, and its last command follows the bitmap
    # directly instead of starting a line, so wait for that
    desktop.wait_until_succeeds("grep -a -q 'PRINT 1,1' /tmp/printed.tspl", timeout=60)
    desktop.succeed("grep -a -q '^SIZE 50 mm,20 mm' /tmp/printed.tspl")
    desktop.succeed("grep -a -q '^BITMAP ' /tmp/printed.tspl")
    desktop.wait_until_succeeds("lpstat -W completed -o labels | grep -q labels", timeout=60)

    # another size can be picked for a single job
    desktop.succeed("lp -d labels -o media=2.25x1.25 /tmp/label.pdf")
    desktop.wait_until_succeeds("grep -a -q 'SIZE 57 mm,32 mm' /tmp/printed.tspl", timeout=60)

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
