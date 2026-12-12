{ pkgs }:
let
  runner =
    generation:
    let
      configuration = pkgs.writeText "openshell-runner-${generation}.json" (
        builtins.toJSON { inherit generation; }
      );
    in
    pkgs.writeShellScript "openshell-runner-${generation}" (
      import ../runtime/apply-runner.nix {
        lib = pkgs.lib;
        tofuConfig = configuration;
        applyInputs = configuration;
      }
    );
  tofu = pkgs.writeShellScriptBin "tofu" ''
    set -euo pipefail
    case "$1" in
      init) mkdir -p .terraform ;;
      apply)
        printf 'apply\n' >> applies
        if test -e fail-next; then
          rm fail-next
          printf 'partial-state\n' > terraform.tfstate
          exit 1
        fi
        cat main.tf.json > terraform.tfstate
        ;;
      *) exit 1 ;;
    esac
  '';
in
pkgs.runCommand "openshell-apply-runner"
  {
    nativeBuildInputs = [
      tofu
      pkgs.coreutils
      pkgs.diffutils
      pkgs.util-linux
    ];
  }
  ''
    set -euo pipefail
    umask 0077
    mkdir state
    cd state

    ${runner "a"}
    test "$(wc -l < applies)" -eq 1
    ${runner "a"}
    test "$(wc -l < applies)" -eq 1

    # A partial failed apply must invalidate the prior successful configuration.
    touch fail-next
    if ${runner "b"}; then exit 1; fi
    test "$(wc -l < applies)" -eq 2
    test -s terraform.tfstate
    test ! -e .applied-config
    ${runner "a"}
    test "$(wc -l < applies)" -eq 3
    cmp terraform.tfstate ${
      pkgs.writeText "expected-runner-a.json" (builtins.toJSON { generation = "a"; })
    }

    touch "$out"
  ''
