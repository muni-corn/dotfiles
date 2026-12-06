{ pkgs, ... }:
{
  imports = [
    ../art.nix
    ../virtualisation.nix
    ../firewall.nix
    ../gaming.nix
    ../music-production.nix
    ../openssh.nix
    ../sops
    ../video-production.nix
    ../vr.nix
    ./btrbk.nix
    ./hardware.nix
  ];

  hardware = {
    amdgpu = {
      initrd.enable = true;
      opencl.enable = true;
      overdrive = {
        enable = true;
        ppfeaturemask = "0xffffffff";
      };
    };
    graphics.enable32Bit = true;
  };

  home-manager.users.muni = ../muni/hosts/breezi;

  musnix.soundcardPciId = "13:00.1";

  networking = {
    hostName = "breezi";
    hostId = "edafa5da";

    # for development
    firewall.allowedTCPPorts = [ 3000 ];
  };

  programs = {
    dconf.enable = true; # for easyeffects
    corectrl.enable = true;
  };

  security.pam.loginLimits = [
    {
      domain = "muni";
      type = "hard";
      item = "nofile";
      value = "524288";
    }
  ];

  services = {
    # btrfs deduplication
    beesd.filesystems.root = {
      spec = "UUID=cef72996-6b5b-4b13-bc59-4dfbc77a8307";
      hashTableSizeMB = 128;
      extraOptions = [
        "--loadavg-target"
        "32.0"
      ];
    };

    # enable fstrim for btrfs
    fstrim.enable = true;

    # openrgb
    hardware.openrgb = {
      enable = true;
      package = pkgs.openrgb-with-all-plugins;
    };

    smartd.enable = true;
  };

  systemd = {
    settings.Manager.DefaultLimitNOFILE = 524288;
    user.settings.Manager.DefaultLimitNOFILE = 524288;
  };
}
