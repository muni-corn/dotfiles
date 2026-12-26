{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib)
    types
    mkDefault
    mkEnableOption
    mkIf
    mkOption
    mkPackageOption
    ;

  cfg = config.services.lprint;

  # lprint keeps everything it needs under these three directories, which
  # systemd creates for it and lets it write to
  stateDir = "/var/lib/lprint";
  runtimeDir = "/run/lprint";
  cacheDir = "/var/cache/lprint";

  # the server and its command line client find each other through a socket in
  # TMPDIR, named after the user id, so both sides need the same environment
  environment = {
    # libcups writes the self-signed tls certificate to ~/.cups/ssl
    HOME = stateDir;
    XDG_DATA_HOME = stateDir;
    TMPDIR = runtimeDir;
  };

  serverOptions = {
    log-file = "-";
    server-port = toString cfg.port;
    spool-directory = cacheDir;
  }
  // cfg.settings;

  serverArgs = lib.concatLists (
    lib.mapAttrsToList (name: value: [
      "-o"
      "${name}=${value}"
    ]) serverOptions
  );

  # the client starts a private server of its own when it can't find the
  # socket, so the only safe way to administer the real one is as its user
  admin = pkgs.writeShellScriptBin "lprint-admin" ''
    exec /run/wrappers/bin/sudo -u ${cfg.user} \
      env ${lib.escapeShellArgs (lib.mapAttrsToList (name: value: "${name}=${value}") environment)} \
      ${lib.getExe cfg.package} "$@"
  '';
in
{
  options.services.lprint = {
    enable = mkEnableOption "LPrint, a print server for label and receipt printers";
    package = mkPackageOption pkgs "lprint" { };

    user = mkOption {
      description = "Unix user to run the server under.";
      type = types.str;
      default = "lprint";
    };
    group = mkOption {
      description = "Unix group to run the server under.";
      type = types.str;
      default = "lprint";
    };

    port = mkOption {
      type = types.port;
      default = 8631;
      description = ''
        Port that the print server and its web interface listen on. It speaks
        ipps only, so clients need to connect over tls.
      '';
    };
    openFirewall = mkEnableOption "opening the port for LPrint in the firewall";

    settings = mkOption {
      type = types.attrsOf types.str;
      default = { };
      example = {
        system-name = "LPrint on my laptop";
        log-level = "info";
      };
      description = ''
        Extra options for `lprint server`, passed as `-o name=value`. See
        lprint-server(1) for the list.
      '';
    };
  };

  config = mkIf cfg.enable {
    environment.systemPackages = [ admin ];

    networking.firewall.allowedTCPPorts = mkIf cfg.openFirewall [ cfg.port ];

    # lprint registers its printers with avahi as user services, which the
    # daemon refuses by default. the address records are what lets other
    # machines resolve this host's .local name after they find a printer
    services.avahi = {
      enable = mkDefault true;
      settings.publish = {
        disable-publishing = mkDefault false;
        disable-user-service-publishing = mkDefault false;
        publish-addresses = mkDefault true;
      };
    };

    systemd.services.lprint = {
      description = "LPrint label print server";
      wantedBy = [ "multi-user.target" ];
      after = [
        "network.target"
        "avahi-daemon.socket"
      ];
      wants = [ "avahi-daemon.socket" ];
      inherit environment;

      serviceConfig = {
        User = cfg.user;
        Group = cfg.group;
        ExecStart = "${lib.getExe cfg.package} server ${lib.escapeShellArgs serverArgs}";
        Restart = "on-failure";
        RestartSec = "5s";

        StateDirectory = "lprint";
        RuntimeDirectory = "lprint";
        CacheDirectory = "lprint";
        RuntimeDirectoryMode = "0750";

        # filesystem: read-only everywhere except its own directories
        ProtectSystem = "strict";
        ProtectHome = true;
        PrivateTmp = true;
        UMask = "0077";

        # usb printers: libusb opens the device nodes directly, so they have to
        # stay visible, but nothing else under /dev does
        PrivateDevices = false;
        DevicePolicy = "closed";
        DeviceAllow = [ "char-usb_device rw" ];

        # privileges. PrivateUsers is left off on purpose: in a user namespace
        # the lp group that grants access to usb printers would show up as
        # nogroup
        CapabilityBoundingSet = "";
        NoNewPrivileges = true;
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

        # syscalls and other kernel features. unix sockets reach avahi and the
        # admin client, and libusb watches for devices over netlink
        RestrictAddressFamilies = [
          "AF_UNIX"
          "AF_INET"
          "AF_INET6"
          "AF_NETLINK"
        ];
        RestrictNamespaces = true;
        RestrictRealtime = true;
        LockPersonality = true;
        MemoryDenyWriteExecute = true;
        SystemCallArchitectures = "native";
        SystemCallFilter = [
          "@system-service"
          "~@privileged"
        ];
      };
    };

    users = {
      users.${cfg.user} = {
        isSystemUser = true;
        inherit (cfg) group;
        home = stateDir;

        # usb printer nodes belong to this group
        extraGroups = [ "lp" ];
      };
      groups.${cfg.group} = { };
    };
  };
}
