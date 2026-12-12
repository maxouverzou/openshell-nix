{ pkgs }:
let
  command = [
    "${pkgs.coreutils}/bin/sleep"
    "infinity"
  ];
  binaries = [ "${pkgs.coreutils}/bin/sleep" ];
  root = pkgs.buildEnv {
    name = "openshell-sandbox-fixture-root";
    paths = [ pkgs.coreutils ];
    pathsToLink = [ "/bin" ];
  };
in
{
  inherit command binaries;
  image = pkgs.dockerTools.buildImage {
    name = "localhost/openshell-nix-sandbox-fixture";
    tag = "0.1.12";
    copyToRoot = root;
    runAsRoot = ''
      mkdir -p /tmp /etc /usr
      chmod 1777 /tmp
    '';
    config = {
      Entrypoint = command;
      WorkingDir = "/tmp";
    };
  };
}
