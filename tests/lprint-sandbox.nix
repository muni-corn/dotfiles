# checks that the sandboxed lprint service starts, keeps its declared printers
# configured, keeps its state in its own directory, shares its printers over tls
# and mdns when asked to, and stays off the network when not
{ pkgs, ... }:
let
  # without the pappl fix, every second connection waits 30 seconds
  lprint = pkgs.lprint.override {
    pappl = pkgs.callPackage ../pkgs/pappl { inherit (pkgs) pappl; };
  };
in
{
  name = "lprint-sandbox";

  nodes = {
    server = {
      imports = [ ../extra-modules/nixos/lprint.nix ];

      services.lprint = {
        enable = true;
        shareOnNetwork = true;
        openFirewall = true;

        package = lprint;

        # nothing listens on the printer's port, which is fine: adding a
        # printer doesn't need it to be reachable
        printers.label = {
          device = "socket://127.0.0.1:9100";
          driver = "tspl_203dpi";
        };
      };
    };

    # the firewall is off, so only lprint's own binding keeps it off the network
    local = {
      imports = [ ../extra-modules/nixos/lprint.nix ];
      networking.firewall.enable = false;
      services.lprint = {
        enable = true;
        package = lprint;
        printers.quiet = {
          device = "socket://127.0.0.1:9100";
          driver = "tspl_203dpi";
        };
      };
    };

    client =
      { pkgs, ... }:
      {
        services.avahi = {
          enable = true;
          nssmdns4 = true;
        };
        environment.systemPackages = [
          pkgs.avahi
          pkgs.curl
        ];
      };
  };

  testScript = ''
    import re

    def printers():
        # a client that has to wait for the server's idle timeout takes 30 seconds
        return server.succeed("timeout 10 lprint-admin printers").split()

    start_all()
    server.wait_for_unit("lprint.service")
    server.wait_for_unit("lprint-printers.service")

    # the declared printer exists, and the admin wrapper reached the real
    # server instead of starting a private one
    assert printers() == ["label"]
    server.fail("pgrep -f private-server")

    # state lands in the service's own directory
    server.wait_until_succeeds("grep -q 'name=\"label\"' /var/lib/lprint/lprint.state")

    # only the service user can reach the admin socket
    server.succeed("stat -c %U /run/lprint/lprint*.sock | grep -qx lprint")
    server.fail("runuser -u nobody -- ls /run/lprint")

    # applying the same configuration twice doesn't duplicate the printer
    server.succeed("systemctl restart lprint-printers.service")
    assert printers() == ["label"]

    # restarting the server reloads its saved printers and runs the setup again
    server.succeed("systemctl restart lprint.service")
    server.wait_for_unit("lprint-printers.service")
    assert printers() == ["label"]

    # other machines get the web interface over tls, with a certificate that
    # lprint creates on the first connection
    client.wait_for_unit("multi-user.target")
    client.wait_until_succeeds(
        "curl -sk --max-time 10 https://server:8631/ | grep -qi '<html'"
    )
    for _ in range(3):
        client.succeed("curl -sk --max-time 10 https://server:8631/ > /dev/null")
    server.succeed("test -s /var/lib/lprint/.cups/ssl/server.crt")
    client.succeed("curl -sk --max-time 10 https://server:8631/ | grep -q label")

    # and they find the printer through mdns
    client.wait_until_succeeds("avahi-browse -a -t -p | grep -q label")

    # without shareOnNetwork it only listens on loopback, even with no firewall
    local.wait_for_unit("lprint.service")
    local.wait_for_unit("lprint-printers.service")
    assert local.succeed("timeout 10 lprint-admin printers").split() == ["quiet"]
    listening = local.succeed("ss -H -ltn 'sport = :8631'")
    assert "127.0.0.1:8631" in listening, listening
    for wildcard in ["0.0.0.0:8631", "[::]:8631", "*:8631"]:
        assert wildcard not in listening, listening
    local.succeed("curl -sk --max-time 10 https://localhost:8631/ | grep -qi '<html'")
    client.fail("curl -sk --max-time 5 https://local:8631/")
    client.fail("avahi-browse -a -t -p | grep -q quiet")

    journal = server.succeed("journalctl -u lprint.service -u lprint-printers.service --no-pager -o cat")
    denial = r"SIGSYS|status=31|Bad system call|permission denied|read-only file system|operation not permitted"
    assert not re.search(denial, journal, re.I), "the sandbox caused a denial"
    assert "is the Avahi daemon running" not in journal, "lprint couldn't register with avahi"
  '';
}
