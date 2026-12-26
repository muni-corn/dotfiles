{
  lib,
  stdenvNoCC,
  python3,
}:
stdenvNoCC.mkDerivation {
  pname = "rfcomm-tcp-bridge";
  version = "0.1.0";

  src = ./rfcomm_tcp_bridge.py;
  dontUnpack = true;

  # patchShebangs finds the interpreter here. python3minimal can't open
  # bluetooth sockets, so it has to be the full one
  buildInputs = [ python3 ];

  installPhase = ''
    runHook preInstall
    install -Dm755 $src $out/bin/rfcomm-tcp-bridge
    patchShebangs $out/bin/rfcomm-tcp-bridge
    runHook postInstall
  '';

  meta = {
    description = "Expose a Bluetooth serial printer as a local tcp socket";
    mainProgram = "rfcomm-tcp-bridge";
    platforms = lib.platforms.linux;
  };
}
