# devenv module that exposes the nixos vm tests as outputs. build one with
# `devenv build outputs.checks.<name>` (needs kvm)
{ pkgs, inputs, ... }:
let
  # tests can import inputs' modules through specialArgs
  mkTest =
    test:
    pkgs.testers.runNixOSTest {
      imports = [ test ];
      node.specialArgs = { inherit inputs; };
    };
in
{
  outputs.checks = {
    bambuddy-sandbox = mkTest ./bambuddy-sandbox.nix;
    hdparm-sandbox = mkTest ./hdparm-sandbox.nix;
    lprint-cups = mkTest ./lprint-cups.nix;
    lprint-sandbox = mkTest ./lprint-sandbox.nix;
    munibot-sandbox = mkTest ./munibot-sandbox.nix;
    rfcomm-tcp-bridge-sandbox = mkTest ./rfcomm-tcp-bridge-sandbox.nix;
    spoolman-sandbox = mkTest ./spoolman-sandbox.nix;
    timew-sync-server-sandbox = mkTest ./timew-sync-server-sandbox.nix;
  };
}
