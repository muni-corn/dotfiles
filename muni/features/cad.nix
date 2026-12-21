{ pkgs, ... }: {
  home.packages = with pkgs; [
    freecad-wayland
    openscad-lsp
    openscad-unstable
    orca-slicer
    solidcraft
    toona
  ];
}
