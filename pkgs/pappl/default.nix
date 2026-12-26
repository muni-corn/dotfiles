{ pappl }:
# 1.4.13 pauses listening on every pass of its main loop, so every other
# connection waits for the loop's 30 second timeout before it's accepted. that
# makes every second request to lprint take half a minute. the fix is upstream
# (pappl issue 457) but not released, so this can go once nixpkgs has a version
# that includes it
pappl.overrideAttrs (old: {
  patches = (old.patches or [ ]) ++ [ ./listener-pause.patch ];
})
