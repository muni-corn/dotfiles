{ lib, pkgs, ... }:
{
  imports = [
    ../art.nix
    ../virtualisation.nix
    ../firewall.nix
    ../gaming.nix
    ../music-production.nix
    ../openssh.nix
    ../sops
    ./btrbk.nix
    ./hardware.nix
    ./wireguard.nix
  ];

  boot.loader = {
    efi.efiSysMountPoint = "/boot";

    # limine is currently unable to boot images on my laptop, so switch to systemd-boot for now
    limine.enable = lib.mkForce false;
    systemd-boot.enable = true;
  };

  environment.defaultPackages = with pkgs; [ blender ];

  home-manager.users.muni = ../muni/hosts/cherri;

  musnix.soundcardPciId = "c1:00.6";

  networking = {
    hostName = "cherri";
    networkmanager.wifi.powersave = true;

    # for development
    firewall.allowedTCPPorts = [ 3000 ];
  };

  # force governor to default null to spite musnix
  powerManagement = {
    cpuFreqGovernor = lib.mkForce null;

    # auto-tunes with powertop on startup. see hardware.nix for disabling autosuspend on keyboard and macropad for Framework 16
    powertop.enable = true;
  };

  # enable fingerprint for hyprlock
  security.pam.services.hyprlock.fprintAuth = true;

  services = {
    # btrfs deduplication
    beesd.filesystems.main = {
      spec = "UUID=4c0890f1-3b9b-42b9-9e0c-ddabed974162";
      hashTableSizeMB = 128;
      extraOptions = [
        "--loadavg-target"
        "12.0"
      ];
    };

    # enable fstrim for btrfs
    fstrim.enable = true;

    # for fingerprint reader support
    fprintd.enable = true;

    logind.settings.Login = {
      HandleLidSwitch = "suspend-then-hibernate";
      HandleLidSwitchExternalPower = "suspend";
      HandleLidSwitchDocked = "ignore";
    };

    power-profiles-daemon.enable = false;

    tlp = {
      enable = true;
      pd.enable = true;
    };
  };
}
