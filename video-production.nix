{ pkgs, ... }:
{
  home-manager.users.muni = ./muni/features/video-production.nix;

  # for Blender
  systemd.tmpfiles.rules = [
    "L+    /opt/rocm/hip   -    -    -     -    ${pkgs.rocmPackages.clr}"
  ];
}
