{ lprint }:
# cups only offers the sizes in lprint's list. setting a custom size as a
# printer's ready media makes it the default without listing it, so metric
# labels that are used here have to be in the list
lprint.overrideAttrs (old: {
  patches = (old.patches or [ ]) ++ [ ./label-sizes.patch ];
})
