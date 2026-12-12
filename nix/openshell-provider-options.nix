{
  pkgs,
  tofunix,
  provider,
}:
let
  tofunixLib = pkgs.callPackage tofunix { };
  # Use the packaged binary, not the unpublished NVIDIA registry. Tofunix
  # reads its schema through OpenTofu and generates typed Nix module options.
  generated = tofunixLib.generateOptions [ provider ];
in
generated.overrideAttrs (old: {
  passthru = (old.passthru or { }) // {
    tests = {
      types = import ./tests/openshell-provider-options.nix {
        inherit pkgs provider tofunixLib;
        optionsFile = ./generated/openshell-provider.nix;
      };
      freshness = pkgs.runCommand "openshell-provider-options-freshness" { } ''
        diff -u ${./generated/openshell-provider.nix} \
          ${generated}/nemoclaw-openshell-${provider.version}.nix
        touch "$out"
      '';
    };
  };
})
