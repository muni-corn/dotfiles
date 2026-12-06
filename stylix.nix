{ inputs, ... }:
{
  imports = [
    inputs.stylix.nixosModules.stylix
    ./stylix-theme.nix
  ];

  stylix.targets = {
    # temporarily disabled due to breakage with `services.kmscon.extraConfig` being removed
    kmscon.enable = false;

    plymouth.enable = false;
  };

  home-manager.users.muni.stylix.targets.firefox = {
    profileNames = [ "muni" ];
    firefoxGnomeTheme.enable = true;
  };
}
