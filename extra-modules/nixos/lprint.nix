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
  // lib.optionalAttrs (!cfg.shareOnNetwork) { listen-hostname = "localhost"; }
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

  lprint = lib.getExe cfg.package;

  cupsPrinters = lib.filterAttrs (_: printer: printer.cups.enable) cfg.printers;

  # asking the printer what it supports (the "everywhere" model) saves needing
  # a driver for it. cups can only do that while lprint is answering, so keep
  # trying for a minute instead of giving up at boot
  createQueue =
    name: printer:
    let
      uri = "ipps://localhost:${toString cfg.port}/ipp/print/${name}";
    in
    ''
      attempts=0
      until lpadmin -p ${lib.escapeShellArg name} -E -v ${lib.escapeShellArg uri} -m everywhere \
        -D ${lib.escapeShellArg printer.cups.description}; do
        attempts=$((attempts + 1))
        if [ "$attempts" -ge 30 ]; then
          echo "cups couldn't set up ${name} from ${uri}, is lprint answering?" >&2
          exit 1
        fi
        sleep 2
      done
    '';

  # adds the printer, or updates it when an earlier boot already added it, so
  # the declared device, driver and options always win over what's saved
  configurePrinter =
    name: printer:
    let
      options = lib.concatLists (
        lib.mapAttrsToList (key: value: [
          "-o"
          "${key}=${value}"
        ]) printer.options
      );
    in
    ''
      if ${lprint} printers | grep -qxF ${lib.escapeShellArg name}; then
        action=modify
      else
        action=add
      fi
      ${lprint} "$action" -d ${lib.escapeShellArg name} \
        -v ${lib.escapeShellArg printer.device} \
        -m ${lib.escapeShellArg printer.driver} \
        ${lib.escapeShellArgs options}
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
    shareOnNetwork = mkEnableOption ''
      listening on every network address and advertising the printers over
      mdns. Without it the server only listens on the loopback address and
      nothing on the network can see it
    '';
    openFirewall = mkEnableOption "opening the port for LPrint in the firewall, which needs shareOnNetwork";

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

    printers = mkOption {
      default = { };
      example = {
        shipping = {
          device = "usb://Vendor/Model?serial=1234";
          driver = "tspl_203dpi";
        };
      };
      description = ''
        Printers to keep configured, by queue name. Printers added by hand with
        `lprint-admin` are left alone.
      '';
      type = types.attrsOf (
        types.submodule (
          { name, ... }:
          {
            options = {
              device = mkOption {
                type = types.str;
                example = "socket://127.0.0.1:9100";
                description = ''
                  Device uri of the printer, as listed by `lprint-admin devices`.
                '';
              };
              driver = mkOption {
                type = types.str;
                example = "tspl_203dpi";
                description = ''
                  Name of the driver, as listed by `lprint-admin drivers`.
                '';
              };
              options = mkOption {
                type = types.attrsOf types.str;
                default = { };
                example = {
                  printer-darkness = "60";
                };
                description = ''
                  Printer options, passed as `-o name=value`. `lprint-admin options
                  -d queue` lists the ones a printer supports.
                '';
              };
              cups = {
                enable = mkEnableOption ''
                  a CUPS queue for this printer, so that print dialogs offer it.
                  Needs services.printing
                '';
                description = mkOption {
                  type = types.str;
                  default = name;
                  description = "Name of the CUPS queue in print dialogs.";
                };
              };
            };
          }
        )
      );
    };
  };

  config = mkIf cfg.enable {
    assertions = [
      {
        assertion = cupsPrinters != { } -> config.services.printing.enable;
        message = "services.lprint.printers.<name>.cups.enable creates queues in CUPS, which needs services.printing.enable.";
      }
      {
        assertion = cfg.openFirewall -> cfg.shareOnNetwork;
        message = "services.lprint.openFirewall opens a port that lprint only listens on when services.lprint.shareOnNetwork is enabled.";
      }
    ];

    environment.systemPackages = [ admin ];

    networking.firewall.allowedTCPPorts = mkIf cfg.openFirewall [ cfg.port ];

    # lprint registers its printers with avahi as user services, which the
    # daemon refuses by default. the address records are what lets other
    # machines resolve this host's .local name after they find a printer
    services.avahi = mkIf cfg.shareOnNetwork {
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
      after = [ "network.target" ] ++ lib.optional cfg.shareOnNetwork "avahi-daemon.socket";
      wants = lib.optional cfg.shareOnNetwork "avahi-daemon.socket";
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

    # runs again whenever the server restarts, since that is when it reloads
    # its saved printers
    systemd.services.lprint-printers = mkIf (cfg.printers != { }) {
      description = "Configure LPrint printers";
      wantedBy = [ "lprint.service" ];
      after = [ "lprint.service" ];
      bindsTo = [ "lprint.service" ];
      inherit environment;
      path = [ pkgs.gnugrep ];

      # the client starts a private server when the socket is missing, which
      # would take the printers with it, so wait for the real one
      script = ''
        socket=${runtimeDir}/lprint$(id -u).sock
        for _ in $(seq 60); do
          [ -S "$socket" ] && break
          sleep 1
        done
        if [ ! -S "$socket" ]; then
          echo "lprint's socket never appeared at $socket, is lprint.service running?" >&2
          exit 1
        fi

        ${lib.concatStrings (lib.mapAttrsToList configurePrinter cfg.printers)}
      '';

      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        User = cfg.user;
        Group = cfg.group;

        # it only talks to the server over its unix socket, so it gets none of
        # the server's access to usb printers or the network
        ProtectSystem = "strict";
        ProtectHome = true;
        PrivateTmp = true;
        PrivateDevices = true;
        UMask = "0077";
        RestrictAddressFamilies = [ "AF_UNIX" ];
        CapabilityBoundingSet = "";
        NoNewPrivileges = true;
        RestrictSUIDSGID = true;
        ProtectKernelTunables = true;
        ProtectKernelModules = true;
        ProtectKernelLogs = true;
        ProtectControlGroups = true;
        RestrictNamespaces = true;
        RestrictRealtime = true;
        LockPersonality = true;
        SystemCallArchitectures = "native";
      };
    };

    # separate from the printers above, so a cups that can't be reached doesn't
    # stop them being set up, and an lprint that can't be reached doesn't stop
    # cups from starting. it runs as root, which is what lpadmin needs
    systemd.services.lprint-cups = mkIf (cupsPrinters != { }) {
      description = "Create CUPS queues for LPrint printers";
      wantedBy = [ "multi-user.target" ];
      wants = [
        "cups.service"
        "lprint-printers.service"
      ];
      after = [
        "cups.service"
        "lprint-printers.service"
      ];
      path = [ config.services.printing.package ];
      # cups only copies a printer's sizes and defaults when it makes the queue
      restartTriggers = [ config.systemd.services.lprint-printers.script ];
      script = lib.concatStrings (lib.mapAttrsToList createQueue cupsPrinters);

      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        ProtectHome = true;
        PrivateTmp = true;
        NoNewPrivileges = true;
        ProtectKernelTunables = true;
        ProtectKernelModules = true;
        ProtectControlGroups = true;
        RestrictRealtime = true;
        LockPersonality = true;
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
