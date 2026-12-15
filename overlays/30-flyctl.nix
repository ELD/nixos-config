_final: prev: {
  flyctl = prev.flyctl.overrideAttrs (
    old:
    prev.lib.optionalAttrs (prev.stdenv.hostPlatform.isDarwin && old.version == "0.5.28") {
      # Backport https://github.com/superfly/flyctl/pull/6105.
      patches = old.patches ++ [ ./flyctl-darwin-sandbox.patch ];
    }
  );
}
