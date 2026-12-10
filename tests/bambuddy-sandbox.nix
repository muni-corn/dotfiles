# checks that the sandboxed bambuddy service still starts, serves its web ui,
# and keeps its state in its own directories
{
  name = "bambuddy-sandbox";

  nodes.server = {
    imports = [ ../server/bambuddy.nix ];
    virtualisation.memorySize = 2048;
  };

  testScript = ''
    import datetime

    server.wait_for_unit("bambuddy.service", timeout=180)

    # the first start runs migrations, so give the web ui time to come up
    server.wait_until_succeeds(
        "curl -sf http://127.0.0.1:8734/ | grep -qi '<html'",
        timeout=datetime.timedelta(seconds=180),
    )

    # state and logs land in the service's own directories
    server.succeed("test -s /var/lib/bambuddy/bambuddy.db")
    server.succeed("test -s /var/log/bambuddy/bambuddy.log")

    # it only listens on loopback
    server.fail("curl -sf --max-time 5 http://server:8734/")

    journal = server.succeed("journalctl -u bambuddy.service --no-pager -o cat")
    denial = r"SIGSYS|status=31|Bad system call|permission denied|read-only file system|operation not permitted"
    import re
    assert not re.search(denial, journal, re.I), "the sandbox caused a denial"
  '';
}
