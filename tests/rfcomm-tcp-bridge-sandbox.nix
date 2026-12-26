# checks that the sandboxed rfcomm-tcp-bridge can still open bluetooth sockets,
# that it only listens on loopback, and that it survives a printer it can't reach
{ pkgs, ... }:
{
  name = "rfcomm-tcp-bridge-sandbox";

  nodes.server = {
    imports = [ ../extra-modules/nixos/rfcomm-tcp-bridge.nix ];

    # the vm has no bluetooth adapter, but the socket family still has to exist
    # for the bridge to get as far as failing to connect
    boot.kernelModules = [
      "bluetooth"
      "rfcomm"
    ];

    services.rfcomm-tcp-bridge = {
      package = pkgs.callPackage ../pkgs/rfcomm-tcp-bridge { };
      instances.labels.address = "00:11:22:33:44:55";
    };

    environment.systemPackages = [ pkgs.netcat ];
  };

  testScript = ''
    import re

    server.wait_for_unit("rfcomm-tcp-bridge-labels.service")
    server.wait_for_open_port(9100)

    # it listens on loopback only
    listening = server.succeed("ss -H -ltn 'sport = :9100'")
    assert "127.0.0.1:9100" in listening, listening
    assert "0.0.0.0:9100" not in listening and "[::]:9100" not in listening, listening

    # a client is accepted and then hung up on when the printer can't be reached
    server.succeed("echo hello | nc -w 15 127.0.0.1 9100")
    server.wait_until_succeeds(
        "journalctl -u rfcomm-tcp-bridge-labels.service --no-pager -o cat"
        " | grep -q \"couldn't reach 00:11:22:33:44:55\""
    )

    # the failure was the missing adapter, not the sandbox
    journal = server.succeed("journalctl -u rfcomm-tcp-bridge-labels.service --no-pager -o cat")
    denial = r"SIGSYS|status=31|Bad system call|permission denied|read-only file system|operation not permitted|not supported"
    assert not re.search(denial, journal, re.I), "the sandbox caused a denial:\n" + journal

    # and the bridge is still serving
    server.succeed("systemctl is-active rfcomm-tcp-bridge-labels.service")
    server.succeed("echo again | nc -w 15 127.0.0.1 9100")
    server.succeed("systemctl is-active rfcomm-tcp-bridge-labels.service")
  '';
}
