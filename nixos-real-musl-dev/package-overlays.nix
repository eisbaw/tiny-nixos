# Portability fixes shared by default guest packages, native build tools and NixOS.
final: prev: prev.lib.optionalAttrs prev.stdenv.hostPlatform.isMusl {
  # Musl provides C.UTF-8 without locale(1); retain UTF-8 security test coverage.
  rsync = prev.rsync.overrideAttrs (p: {
    patches = (p.patches or [ ]) ++ [ ./source/rsync-musl-locales.patch ];
  });
}
