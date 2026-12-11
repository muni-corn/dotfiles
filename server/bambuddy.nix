{ lib, pkgs, ... }:
let
  port = 8734;
  dataDir = "/var/lib/bambuddy";
  logDir = "/var/log/bambuddy";
in
{
  # lan and vpn only: bambuddy can control printers and show their cameras,
  # and its own login is opt-in
  services.caddy.virtualHosts =
    let
      commonConfig = ''
        import security_headers
        import private_only
        reverse_proxy 127.0.0.1:${toString port}
      '';
    in
    {
      "3dp.municorn.me".extraConfig = commonConfig;
      "bambu.municorn.me".extraConfig = commonConfig;
    };

  systemd.services.bambuddy = {
    description = "Bambuddy dashboard for Bambu Lab printers";
    wantedBy = [ "multi-user.target" ];
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];

    # the package only writes inside these directories, and otherwise defaults
    # them to its own (read-only) install path
    environment = {
      DATA_DIR = dataDir;
      LOG_DIR = logDir;
    };

    serviceConfig = {
      ExecStart = "${lib.getExe pkgs.bambuddy} --host 127.0.0.1 --port ${toString port}";
      Restart = "on-failure";
      RestartSec = "10s";

      # state lives in /var/lib/bambuddy, which the `var` subvolume's btrbk
      # snapshots and backups already cover
      DynamicUser = true;
      StateDirectory = "bambuddy";
      LogsDirectory = "bambuddy";

      # filesystem: read-only everywhere except the directories above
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

      # syscalls and other kernel features. it talks to printers over the lan
      # (mqtt, ftps, rtsp), so it needs ip sockets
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
