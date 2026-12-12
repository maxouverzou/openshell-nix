{
  lib,
  applyInputs,
  tofuConfig,
  credentials,
}:
''
  set -euo pipefail
  exec 9>.apply.lock
  flock 9
  trap 'rm -f .credentials-current.tmp' EXIT
  : > .credentials-current.tmp
  ${lib.concatMapStringsSep "\n" (credential: ''
    value="$(cat "$CREDENTIALS_DIRECTORY/${credential.env}")"
    if test -z "$value"; then
      echo 'OpenShell credential file must not be empty.' >&2
      exit 1
    fi
    export ${credential.env}="$value"
    printf '%s ' '${credential.env}' >> .credentials-current.tmp
    sha256sum < "$CREDENTIALS_DIRECTORY/${credential.env}" >> .credentials-current.tmp
  '') credentials}
  unset value
  if test -f terraform.tfstate && cmp -s ${applyInputs} .applied-config && cmp -s .credentials-current.tmp .applied-credentials; then
    echo "OpenShell configuration and credentials unchanged; skipping apply."
    exit 0
  fi
  # Preserve all OpenTofu state, backups, plugin metadata and lockfile in place.
  rm -f .applied-config .applied-credentials
  ln -sfn ${tofuConfig} main.tf.json
  tofu init -backend=false -input=false -upgrade
  tofu apply -input=false -auto-approve -lock-timeout=60s
  cp ${applyInputs} .applied-config.tmp
  mv .applied-config.tmp .applied-config
  mv .credentials-current.tmp .applied-credentials
''
