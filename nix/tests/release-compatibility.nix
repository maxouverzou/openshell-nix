{ pkgs, packages }:
let
  releases = import ../releases.nix;
  provider = packages.terraform-provider-openshell;
  manifest = pkgs.writeText "openshell-release-manifest.json" (builtins.toJSON releases);
in
pkgs.runCommand "openshell-release-compatibility" { nativeBuildInputs = [ pkgs.python3 ]; } ''
  python3 ${./release-compatibility.py} \
    ${manifest} ${provider.src} ${packages.openshell.src} \
    ${provider.passthru.openshellSource} ${pkgs.lib.escapeShellArg provider.version}
  touch "$out"
''
