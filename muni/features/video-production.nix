# muni's home-manager configuration for video production
{ pkgs, ... }:
{
  home.packages = with pkgs; [
    blender
    # davinci-resolve
    friction-graphics
    # kdePackages.kdenlive
    losslesscut-bin
    movit
    synfigstudio
  ];
}
