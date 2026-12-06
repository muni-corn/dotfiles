# muni's home-manager configuration for gaming
{ pkgs, ... }:
{
  home.packages = with pkgs; [
    # classics
    aisleriot
    kdePackages.kmines
    kdePackages.kpat
    chess-tui
    stockfish

    # mods and compat tools
    protonplus
    protonup-ng
    protonup-qt
    r2modman

    # launchers
    itch

    # to configure mangohud
    mangojuice

    # more for game development than gaming
    unityhub
  ];
}
