# applies the shared overlays to the system's nixpkgs. `inputs` comes from the
# machine's specialArgs
{ inputs, ... }:
{
  nixpkgs.overlays = import ../overlays.nix { inherit inputs; };
}
