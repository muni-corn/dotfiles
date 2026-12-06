# nixpkgs config shared by nixos and home-manager
{
  allowUnfree = true;
  permittedInsecurePackages = [
    "libsoup-2.74.3"
    "libxml2-2.13.8"
  ];
}
