{
  claude-code,
}:
let
  version = "2.1.358";
  checksums = {
    linux-x64 = "b6c7bb2d1f4e027908d26d995486368c4e28b394a9f2534d3dadfbc1660b3612";
    linux-arm64 = "06b31a022bdd171be6f45e47456ef284a6f0219c697a7ca806373a8c97e5d3fa";
    darwin-arm64 = "10d701d71c8f1905ae74e59ce61f726a2a2e728f4759c0d3d8e700e15ea6d817";
  };
in
claude-code.override {
  manifest = {
    inherit version;
    platforms = builtins.mapAttrs (_: checksum: {
      binary = "claude.zst";
      inherit checksum;
    }) checksums;
  };
}
