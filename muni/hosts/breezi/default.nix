# muni's home-manager settings that are specific to breezi, the desktop pc
{
  config,
  lib,
  pkgs,
  ...
}:
{
  imports = [ ./monitors.nix ];

  home.packages = with pkgs; [
    # photo
    gmic
    gmic-qt

    # emulators and "emulators"
    wineWow64Packages.waylandFull
    winetricks
  ];

  programs = {
    hyprlock.settings = (import ../../utils.nix { inherit config lib; }).mkHyprlockSettings "DP-2";

    niri.settings = {
      # open games on main monitor
      window-rules = [
        {
          matches = [
            {
              app-id = "^steam_app.*$";
            }
          ];

          open-on-output = "DP-2";
        }
      ];

      # desktop-specific services to start with niri
      spawn-at-startup = [
        # start openrgb
        {
          command = [
            "openrgb"
            "--startminimized"
          ];
        }

        # start corectrl with the gaming profile
        {
          command = [
            "corectrl"
            "--minimize-systray"
            "--activate-manual-profile"
            "Gaming"
          ];
        }
      ];
    };
  };

  services = {
    easyeffects = {
      enable = true;
      extraPresets.mic_boost = builtins.fromJSON (builtins.readFile ./mic_boost.json);
      preset = "mic_boost";
    };

    # desktop sleeps after 24h of inactivity
    hypridle.settings.listener = [
      {
        timeout = 86400;
        on-timeout = "systemctl suspend";
      }
    ];
  };
}
