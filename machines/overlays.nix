# overlays for the custom packages and for the flake inputs that provide their
# own. this is a plain list instead of a module so that nixos and home-manager
# can both use it
{ inputs }:
[
  inputs.cadenza-sounds.overlay
  inputs.devenv.overlays.default
  inputs.niri.overlays.niri
  inputs.nix-minecraft.overlay
  inputs.plymouth-theme-musicaloft-rainbow.overlay

  # custom packages overlay
  (final: prev: {
    # my stuff :3
    cocoa = inputs.cocoa.packages.${final.system}.default;
    cadenza-shell = inputs.cadenza-shell.packages.${final.system}.default;
    pinentry-cadenza = inputs.pinentry-cadenza.packages.${final.system}.default;

    # my timesheet scripts in python, baked into a submodule
    muni-scripts = final.callPackage ../pkgs/muni-scripts {
      env = inputs.muni-scripts.packages.${final.system}.default;
    };

    # rustledger stuff
    rustfava = inputs.rustfava.packages.${final.system}.desktop;
    rustledger = inputs.rustledger.packages.${final.system}.default.overrideAttrs (old: {
      doCheck = false;
    });

    # bambuddy writes its database and logs next to its source by default,
    # which is the read-only nix store. point them at the user's data dir
    # unless the caller already chose somewhere (like the system service does)
    bambuddy = prev.bambuddy.overrideAttrs (old: {
      postInstall = (old.postInstall or "") + ''
        wrapProgram $out/bin/bambuddy \
          --run 'export DATA_DIR="''${DATA_DIR:-''${XDG_DATA_HOME:-$HOME/.local/share}/bambuddy}"' \
          --run 'export LOG_DIR="''${LOG_DIR:-$DATA_DIR/logs}"' \
          --run 'mkdir -p "$DATA_DIR" "$LOG_DIR"'
      '';
    });

    # lprint links against pappl, so this fixes it too
    pappl = final.callPackage ../pkgs/pappl { inherit (prev) pappl; };

    # adds the 50x20 mm label size to the tspl driver
    lprint = final.callPackage ../pkgs/lprint { inherit (prev) lprint; };

    # exposes bluetooth serial printers as local tcp sockets, for lprint
    rfcomm-tcp-bridge = final.callPackage ../pkgs/rfcomm-tcp-bridge { };

    # package for toona, which adds third-party filaments to slicers
    toona = final.callPackage ../pkgs/toona { };

    # package for videoduplicatefinder
    videoduplicatefinder = final.callPackage ../pkgs/videoduplicatefinder { };
  })
]
