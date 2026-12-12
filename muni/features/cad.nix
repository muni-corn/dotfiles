{ pkgs, ... }: {
  home.packages = with pkgs; [
    freecad-wayland
    openscad-unstable
    openscad-lsp
    orca-slicer
    toona
  ];
}
