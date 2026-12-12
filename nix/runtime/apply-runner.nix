{
  lib,
  applyInputs,
  tofuConfig,
}:
''
  set -euo pipefail
  exec 9>.apply.lock
  flock 9
  if test -f terraform.tfstate && cmp -s ${applyInputs} .applied-config; then
    echo "OpenShell configuration unchanged; skipping apply."
    exit 0
  fi
  # Preserve all OpenTofu state, backups, plugin metadata and lockfile in place.
  rm -f .applied-config
  ln -sfn ${tofuConfig} main.tf.json
  tofu init -backend=false -input=false -upgrade
  tofu apply -input=false -auto-approve -lock-timeout=60s
  cp ${applyInputs} .applied-config.tmp
  mv .applied-config.tmp .applied-config
''
