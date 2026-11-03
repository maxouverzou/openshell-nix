# A normal unprivileged workload, not an OpenShell runtime replacement.
{ pkgs }:
pkgs.dockerTools.buildLayeredImage {
  name = "localhost/openshell-fixture";
  tag = "1";
  contents = [ pkgs.busybox ];
  # Real image files, not symlinks into /nix/store: allowing the Nix closure in
  # Landlock must not accidentally grant access to the policy test sentinels.
  extraCommands = ''
    mkdir -p etc policy-readonly policy-hidden sandbox tmp
    printf 'root:x:0:0:root:/root:/bin/sh\nsandbox:x:1000:1000:sandbox:/sandbox:/bin/sh\n' > etc/passwd
    printf 'root:x:0:\nsandbox:x:1000:\n' > etc/group
    printf 'readable-control\n' > policy-readonly/value
    printf 'hidden-control\n' > policy-hidden/value
    chmod 0755 policy-readonly policy-hidden
    chmod 0666 policy-readonly/value
    chmod 0644 policy-hidden/value
    chmod 1777 tmp sandbox
  '';
  config = {
    User = "1000:1000";
    WorkingDir = "/sandbox";
    Env = [ "PATH=/bin" ];
    Cmd = [
      "/bin/sh"
      "-c"
      "sleep 86400"
    ];
  };
}
