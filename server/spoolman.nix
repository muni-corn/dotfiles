{ config, ... }:
{
  services.spoolman.enable = true;

  # lan and vpn only: spoolman has no login of its own
  services.caddy.virtualHosts."spools.municorn.me".extraConfig = ''
    import security_headers
    import private_only
    reverse_proxy 127.0.0.1:${toString config.services.spoolman.port}
  '';

  # the upstream module only sets DynamicUser and a state directory. its data
  # lives in /var/lib/spoolman, which the `var` subvolume's btrbk snapshots and
  # backups already cover
  systemd.services.spoolman = {
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];

    serviceConfig = {
      Restart = "on-failure";
      RestartSec = "10s";

      # filesystem: read-only everywhere except the state directory
      ProtectSystem = "strict";
      ProtectHome = true;
      PrivateTmp = true;
      PrivateDevices = true;
      UMask = "0077";

      # privileges. it only binds a high port on loopback
      CapabilityBoundingSet = "";
      NoNewPrivileges = true;
      PrivateUsers = true;
      RestrictSUIDSGID = true;
      RemoveIPC = true;

      # kernel and process visibility
      ProtectKernelTunables = true;
      ProtectKernelModules = true;
      ProtectKernelLogs = true;
      ProtectControlGroups = true;
      ProtectClock = true;
      ProtectHostname = true;
      ProtectProc = "invisible";
      ProcSubset = "pid";

      # syscalls and other kernel features. it fetches the public filament
      # database over https, so it needs ip sockets
      RestrictAddressFamilies = [
        "AF_UNIX"
        "AF_INET"
        "AF_INET6"
      ];
      RestrictNamespaces = true;
      RestrictRealtime = true;
      LockPersonality = true;
      SystemCallArchitectures = "native";
      SystemCallFilter = [
        "@system-service"
        "~@privileged"
      ];
    };
  };
}
