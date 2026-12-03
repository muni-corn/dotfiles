# vim: sw=2 ts=2 expandtab
# Edit this configuration file to define what should be installed on
# your system.  Help is available in the configuration.nix(5) man page
# and in the NixOS manual (accessible by running ‘nixos-help’).
{
  config,
  pkgs,
  ...
}:
{
  boot = {
    kernel.sysctl = {
      "fs.inotify.max_user_watches" = 524288;
      "kernel.sysrq" = "0xf0";
      "kernel.task_delayacct" = 1;
    };

    kernelPackages = pkgs.linuxPackages_latest;

    # enable experimental rust support in the kernel
    kernelPatches = [
      {
        name = "Rust support";
        patch = null;
        features.rust = true;
      }
    ];

    loader = {
      efi.canTouchEfiVariables = true;
      limine = {
        enable = true;
        maxGenerations = 10;
      };
    };
  };

  environment = {
    # required for home-manager xdg portal integration
    pathsToLink = [
      "/share/xdg-desktop-portal"
      "/share/applications"
    ];

    systemPackages = with pkgs; [
      helix # default editor

      # for creating bootable usbs
      bootiso
      ntfs3g

      # misc
      busybox
      cachix
      clinfo
      dmidecode
      lsof
      keychron-udev-rules
      nmap
      pciutils
      powertop
      psmisc
      rsync
      ssh-to-age
      trash-cli
      vulkan-tools
      wget

      # for showing btrbk progress
      mbuffer
    ];

    variables = {
      EDITOR = "hx";
      VISUAL = "hx";
    };
  };

  i18n = {
    # Select internationalisation properties.
    defaultLocale = "en_US.UTF-8";

    extraLocaleSettings = {
      LC_ADDRESS = "en_US.UTF-8";
      LC_IDENTIFICATION = "en_US.UTF-8";
      LC_MEASUREMENT = "en_US.UTF-8";
      LC_MONETARY = "en_US.UTF-8";
      LC_NAME = "en_US.UTF-8";
      LC_NUMERIC = "en_US.UTF-8";
      LC_PAPER = "en_US.UTF-8";
      LC_TELEPHONE = "en_US.UTF-8";
      LC_TIME = "en_US.UTF-8";
    };
  };

  hardware.enableRedistributableFirmware = true;

  networking.nftables.enable = true;

  # with a pre-23.11 stateVersion, nixos flushes the whole ruleset on every reload, which deletes
  # the table netavark keeps for container port forwards. the rules nixos manages live in their own
  # tables, which it already deletes on reload, so a full flush isn't needed
  networking.nftables.flushRuleset = false;

  nix = {
    package = pkgs.lixPackageSets.stable.lix;

    # enables flakes
    extraOptions = ''
      experimental-features = nix-command flakes
    '';

    gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 14d";
      persistent = true;
    };

    optimise = {
      automatic = true;
      persistent = true;
    };

    settings = {
      auto-optimise-store = true;
      allowed-users = [ "muni" ];
      keep-outputs = true;
      trusted-users = [
        "muni"
        "root"
      ];
    };
  };

  # allow unfree packages to be installed
  nixpkgs.config = {
    allowUnfree = true;
    permittedInsecurePackages = [
      "libsoup-2.74.3"
      "libxml2-2.13.8"
    ];
  };

  programs = {
    fish.enable = true;
    git = {
      enable = true;
      lfs = {
        enable = true;
        enablePureSSHTransfer = true;
      };
    };

    gnupg.agent = {
      enable = true;
      enableBrowserSocket = true;
      enableSSHSupport = true;
      pinentryPackage = pkgs.pinentry-cadenza;
    };

    # only used for `nh clean` and `nh search`; hosts are deployed with
    # devenv machines
    nh.enable = true;

    nix-ld.enable = true;

    npm.enable = true;

    pay-respects = {
      enable = true;
      aiIntegration = true;
      alias = "F";
    };

    ssh = {
      knownHosts = {
        munibot = {
          hostNames = [ "192.168.68.70" ];
          publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIBCyWusqqwfvUJHBhrpI9qPGFJpg4vHvU/QDrsL9hCu6";
        };
      };
      setXAuthLocation = true;
    };
  };

  security = {
    # blacklist compromised certificates
    pki.caCertificateBlacklist = [
      "Comodo AAA Services root"
    ];

    polkit.enable = true;

    # for secure boot (i hope)
    tpm2.enable = true;
  };

  services = {
    # setup automatic local device discovery, for e.g. printers
    avahi.enable = true;

    dictd.enable = true;

    fail2ban = {
      enable = true;
      bantime = "72h";
      bantime-increment.enable = true;
      ignoreIP = [
        "192.168.68.60"
        "192.168.68.70"
        "192.168.68.80"
      ];
    };

    fwupd.enable = true;

    getty.greetingLine = "Welcome!";

    # enable touchpad support
    libinput.enable = true;

    logind.settings.Login.RuntimeDirectorySize = "2G";

    ollama = {
      enable = true;
      package = pkgs.ollama-vulkan;
    };

    upower.enable = true;
  };

  # This value determines the NixOS release from which the default
  # settings for stateful data, like file locations and database versions
  # on your system were taken. It‘s perfectly fine and recommended to leave
  # this value at the release version of the first install of this system.
  # Before changing this value read the documentation for this option
  # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
  system.stateVersion = "21.05";

  users = {
    users.muni = {
      description = "municorn";
      extraGroups = [
        "networkmanager"
        "dialout" # for xteink flasher
      ];
      hashedPasswordFile = config.sops.secrets.muni.path;
      isNormalUser = true;
      uid = 1001;

      openssh.authorizedKeys.keys = [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIMpFoYAj02WzgnBokgr2ZzFKOaffOVRK5Ru7Ngh53sjr (none)"
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIP0f4PM3RULjNQBXS2/fMOe/NwbSjzKJZc5gJFgTiudu muni@munibot"
      ];

      shell = config.home-manager.users.muni.programs.fish.package;
    };

    # devenv machines deploys over root ssh. only the personal key is
    # authorized, so a compromised munibot can't escalate to root elsewhere
    users.root = {
      openssh.authorizedKeys.keys = [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIMpFoYAj02WzgnBokgr2ZzFKOaffOVRK5Ru7Ngh53sjr (none)"
      ];

      # devenv machines runs posix sh scripts over ssh, which fish can't parse
      shell = pkgs.bashInteractive;
    };

    defaultUserShell = pkgs.fish;
  };
}
