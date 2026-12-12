{
  pkgs,
  provider,
  tofunixLib,
  optionsFile,
}:
let
  evaluate =
    moduleConfig:
    (tofunixLib.mkModule {
      moduleConfig = {
        imports = [
          optionsFile
          fixture
          moduleConfig
        ];
      };
    }).config.final;
  fixture = { ref, ... }: {
    provider.openshell.default.destroy = false;
    data.openshell_gateway.local = {
      endpoint = "https://127.0.0.1:17670";
      required_compute_drivers = [ "podman" ];
    };
    resource.openshell_workspace.example = {
      name = "example";
      gateway = ref.data.openshell_gateway.local.ref;
    };
  };
  valid = evaluate { };
  rejects = module: !(builtins.tryEval (builtins.deepSeq (evaluate module) true)).success;
  checks = [
    (valid.terraform.required_providers.openshell.source == provider.provider-source-address)
    (valid.terraform.required_providers.openshell.version == provider.version)
    (valid.provider.openshell == [ { destroy = false; } ])
    (
      (builtins.head valid.resource.openshell_workspace).example.gateway
      == "\${data.openshell_gateway.local.ref}"
    )
    (!(builtins.head valid.resource.openshell_workspace).example ? id)
    (rejects { provider.openshell.default.destroy = "not-a-bool"; })
    (rejects { provider.openshell.default.nonexistent = true; })
    (rejects { data.openshell_gateway.local.required_compute_drivers = 123; })
    (rejects { resource.openshell_workspace.example.name = pkgs.lib.mkForce 123; })
    (rejects { resource.openshell_workspace.example.gateway = pkgs.lib.mkForce { endpoint = 123; }; })
    (rejects { resource.openshell_workspace.example.id = "computed-only"; })
  ];
  configFile = pkgs.writeText "main.tf.json" (builtins.toJSON valid);
in
assert pkgs.lib.all (check: check) checks;
pkgs.runCommand "openshell-provider-options-types"
  { nativeBuildInputs = [ (pkgs.opentofu.withPlugins (_: [ provider ])) ]; }
  ''
    export HOME="$TMPDIR/home"
    mkdir -p "$HOME" project
    export TF_IN_AUTOMATION=1
    export CHECKPOINT_DISABLE=1
    cd project
    cp ${configFile} main.tf.json
    tofu init -backend=false -input=false
    tofu validate
    mkdir -p "$out"
    cp main.tf.json "$out/"
  ''
