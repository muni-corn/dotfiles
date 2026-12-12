{
  aws-lc,
  cacert,
  lib,
  stdenv,
  rustPlatform,
  fetchFromGitHub,
  fetchNpmDeps,
  cargo-tauri,
  glib-networking,
  nodejs,
  npmHooks,
  pkg-config,
  webkitgtk_4_1,
  wrapGAppsHook4,
}:
let
  appDir = "app";
in
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "toona";
  version = "0.6.9";

  src = fetchFromGitHub {
    owner = "dmellok";
    repo = "toona";
    tag = "v${finalAttrs.version}";
    hash = "sha256-Xok3uvKBFnu2TiBKHvs5JGMFBZYiBL9InBKku0Mm+pk=";
  };

  cargoHash = "sha256-jH50cXOmnX3YKRlRkSbwU2vFkBlplQJgnTyR7ReIe3s=";

  npmDeps = fetchNpmDeps {
    name = "${finalAttrs.pname}-${finalAttrs.version}-npm-deps";
    inherit (finalAttrs) src;
    sourceRoot = "${finalAttrs.src.name}/${appDir}";
    hash = "sha256-giOjutn+H2ZNeblzKoCTcfToGaaNJcYWi2FI8KiElaw=";
  };
  npmRoot = appDir;

  nativeBuildInputs = [
    cargo-tauri.hook
    nodejs
    npmHooks.npmConfigHook
    pkg-config
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [ wrapGAppsHook4 ];

  buildInputs = [
    aws-lc
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [
    glib-networking
    webkitgtk_4_1
  ];

  # the http client loads system certificates on creation, even in tests that
  # never touch the network
  nativeCheckInputs = [ cacert ];
  preCheck = ''
    export SSL_CERT_FILE=${cacert}/etc/ssl/certs/ca-bundle.crt
  '';

  buildAndTestSubdir = "${appDir}/src-tauri";

  # the in-app updater can't replace anything in the read-only store, so the
  # first-run sheet shouldn't offer to check for updates unless asked to
  postPatch = ''
    substituteInPlace ${appDir}/src/Sheets.tsx \
      --replace-fail 'const [updates, setUpdates] = useState(true);' 'const [updates, setUpdates] = useState(false);' \
      --replace-fail '? sheet.prefs.updates : true);' '? sheet.prefs.updates : false);'
  '';

  # the updater artifacts are signed with the maintainers' private key, which
  # we don't have
  tauriBuildFlags = [
    "--config"
    ''{"bundle":{"createUpdaterArtifacts":false}}''
  ];

  # the tauri hook only builds the desktop app, so build the cli separately
  postBuild = ''
    cargo build --offline --release --package toona --target-dir target
  '';

  postInstall = ''
    install -Dm755 target/release/toona $out/bin/toona
  '';

  meta = {
    description = "Add third-party filaments to Bambu Studio, OrcaSlicer and PrusaSlicer";
    homepage = "https://github.com/dmellok/toona";
    license = lib.licenses.agpl3Plus;
    maintainers = [ ];
    mainProgram = "toona-app";
    platforms = lib.platforms.linux;
  };
})
