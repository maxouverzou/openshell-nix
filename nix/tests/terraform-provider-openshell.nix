{
  runCommand,
  opentofu,
  jq,
  provider,
}:
runCommand "terraform-provider-openshell-init"
  {
    nativeBuildInputs = [
      opentofu
      jq
    ];
  }
  ''
    export HOME="$TMPDIR/home"
    mkdir -p "$HOME" project
    export TF_IN_AUTOMATION=1
    export CHECKPOINT_DISABLE=1
    export TF_CLI_CONFIG_FILE="$TMPDIR/tofurc"
    cat > "$TF_CLI_CONFIG_FILE" <<EOF
    provider_installation {
      filesystem_mirror {
        path = "${provider}/libexec/terraform-providers"
        include = ["${provider.provider-source-address}"]
      }
    }
    EOF
    cd project
    cat > main.tf <<EOF
    terraform {
      required_version = ">= 1.12, < 2.0"
      required_providers {
        openshell = {
          source = "${provider.provider-source-address}"
          version = "${provider.version}"
        }
      }
    }
    EOF
    tofu init -backend=false -input=false
    tofu validate
    tofu providers schema -json > schema.json
    jq -e '.provider_schemas["${provider.provider-source-address}"] |
      (.resource_schemas | has("openshell_workspace") and has("openshell_sandbox")) and
      (.data_source_schemas | has("openshell_gateway"))' schema.json
    mkdir -p "$out"
    cp schema.json .terraform.lock.hcl "$out/"
  ''
