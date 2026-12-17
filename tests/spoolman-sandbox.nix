# checks that the sandboxed spoolman service still starts, serves its web ui,
# and keeps its state in its own directory
{
  name = "spoolman-sandbox";

  nodes.server = {
    imports = [ ../server/spoolman.nix ];
    virtualisation.memorySize = 2048;
  };

  testScript = ''
    import datetime
    import re

    server.wait_for_unit("spoolman.service", timeout=180)

    # the first start runs migrations, so give the web ui time to come up
    server.wait_until_succeeds(
        "curl -sf http://127.0.0.1:7912/ | grep -qi '<html'",
        timeout=datetime.timedelta(seconds=180),
    )

    # state lands in the service's own directory
    server.succeed("test -s /var/lib/spoolman/spoolman.db")

    # it only listens on loopback
    server.fail("curl -sf --max-time 5 http://server:7912/")

    journal = server.succeed("journalctl -u spoolman.service --no-pager -o cat")
    denial = r"SIGSYS|status=31|Bad system call|permission denied|read-only file system|operation not permitted"
    assert not re.search(denial, journal, re.I), "the sandbox caused a denial"
  '';
}
