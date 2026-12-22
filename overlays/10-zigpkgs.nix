{ zig, zls, ... }:
_: prev:
let
  inherit (prev.stdenv.hostPlatform) system;
  zlsPackage = zls.packages.${system}.default;
in
{
  zigpkgs = zig.packages.${system};
  zls = zlsPackage;
  zig =
    prev.lib.findSingle (pkg: prev.lib.hasPrefix "zig-" pkg.name)
      (throw "ZLS has no Zig compiler dependency")
      (throw "ZLS has multiple Zig compiler dependencies")
      zlsPackage.nativeBuildInputs;
}
