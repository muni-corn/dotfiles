# muni's home-manager settings that are specific to cherri, the laptop
{ config, lib, ... }:
{
  imports = [ ./monitors.nix ];

  programs.hyprlock.settings =
    ((import ../../utils.nix { inherit config lib; }).mkHyprlockSettings "eDP-1")
    // {
      auth = {
        "fingerprint:enabled" = true;
        "fingerprint:ready_message" = "Scan to unlock";
        "fingerprint:present_message" = "Checking";
      };
    };

  # laptop sleeps after 30min of inactivity
  services.hypridle.settings.listener = [
    {
      timeout = 1800;
      on-timeout = "systemctl suspend";
    }
  ];
}
