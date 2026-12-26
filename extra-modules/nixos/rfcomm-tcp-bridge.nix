{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib)
    types
    mapAttrs'
    mkIf
    mkOption
    mkPackageOption
    nameValuePair
    ;

  cfg = config.services.rfcomm-tcp-bridge;
in
{
  options.services.rfcomm-tcp-bridge = {
    package = mkPackageOption pkgs "rfcomm-tcp-bridge" { };

    instances = mkOption {
      default = { };
      example = {
        labels = {
          address = "00:11:22:33:44:55";
          port = 9100;
        };
      };
      description = ''
        Bluetooth serial printers to expose as tcp sockets on this machine's
        loopback address, by instance name. The printer has to be paired
        already.
      '';
      type = types.attrsOf (
        types.submodule {
          options = {
            address = mkOption {
              type = types.str;
              example = "00:11:22:33:44:55";
              description = "Bluetooth address of the printer.";
            };
            channel = mkOption {
              type = types.ints.between 1 30;
              default = 1;
              description = "Rfcomm channel of the printer's serial port service.";
            };
            port = mkOption {
              type = types.port;
              default = 9100;
              description = "Tcp port to listen on, on the loopback address only.";
            };
          };
        }
      );
    };
  };

  config = mkIf (cfg.instances != { }) {
    systemd.services = mapAttrs' (
      name: instance:
      nameValuePair "rfcomm-tcp-bridge-${name}" {
        description = "Bluetooth printer bridge for ${name}";
        wantedBy = [ "multi-user.target" ];
        after = [ "bluetooth.target" ];

        serviceConfig = {
          ExecStart = lib.escapeShellArgs [
            (lib.getExe cfg.package)
            instance.address
            "--channel"
            (toString instance.channel)
            "--port"
            (toString instance.port)
          ];
          Restart = "on-failure";
          RestartSec = "5s";
          DynamicUser = true;

          # it only has to listen on loopback, so refuse every other address.
          # bluetooth sockets aren't ip, so they aren't affected
          IPAddressAllow = "localhost";
          IPAddressDeny = "any";

          # filesystem: it doesn't write anything
          ProtectSystem = "strict";
          ProtectHome = true;
          PrivateTmp = true;
          PrivateDevices = true;
          UMask = "0077";

          # privileges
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

          # syscalls and other kernel features
          RestrictAddressFamilies = [
            "AF_INET"
            "AF_INET6"
            "AF_BLUETOOTH"
          ];
          RestrictNamespaces = true;
          RestrictRealtime = true;
          LockPersonality = true;
          MemoryDenyWriteExecute = true;
          SystemCallArchitectures = "native";
          SystemCallFilter = [
            "@system-service"
            "~@privileged"
            "~@resources"
          ];
        };
      }
    ) cfg.instances;
  };
}
