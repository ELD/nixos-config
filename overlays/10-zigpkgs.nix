{ zig, zls, ... }:
_: prev:
let
  inherit (prev.stdenv.hostPlatform) system;
in
{
  zigpkgs = zig.packages.${system};
  zls = zls.packages.${system}.default;

}
