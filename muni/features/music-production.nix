# muni's home-manager configuration for music production
{ pkgs, ... }:
{
  home.packages = with pkgs; [
    airwindows-lv2
    ardour
    audacity
    calf
    carla
    geonkick
    infamousPlugins
    lsp-plugins
    musescore
    sfizz-ui
    x42-gmsynth
    x42-plugins
    zynaddsubfx

    # reverbs
    aether-lv2
    hybridreverb2
    dragonfly-reverb
    mooSpace
    fverb
  ];
}
