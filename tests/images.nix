# Architecture-specific upstream manifests; final tags are deliberately local and
# versioned. These archives are loaded only inside the disposable VM user's store.
{ pkgs }:
let
  pull =
    imageName: imageDigest: finalImageName: finalImageTag: hash:
    pkgs.dockerTools.pullImage {
      inherit
        imageName
        imageDigest
        finalImageName
        finalImageTag
        hash
        ;
      os = "linux";
      arch = "amd64";
    };
in
{
  sandbox =
    pull "ghcr.io/nvidia/openshell/sandbox"
      "sha256:89819c03f291d9b909c3fc2962360e24af4516627422d18f3e681829f003f347"
      "localhost/openshell-sandbox"
      "0.1.7"
      "sha256-LccIkn/nFKnQqbpdW4c5DZ3ip6ZT+Ot8J3iEvxy982k=";
  supervisor =
    pull "ghcr.io/nvidia/openshell/supervisor"
      "sha256:a07864bd0c546716039c2000a919f50ce8f7f1f67ba37dda350cf64d3a7cfb06"
      "localhost/openshell-supervisor"
      "0.1.7"
      "sha256-gQWztWpkHlO/LIw6BmHM/pZ2JynVsrX392wz4zlaWPg=";
  alpine =
    pull "docker.io/library/alpine"
      "sha256:85f2b723e106c34644cd5851d7e81ee87da98ac54672b29947c052a45d31dc2f"
      "localhost/openshell-alpine"
      "3.22.2"
      "sha256-Y9Lv/3o67Ebzux/nLw0GcSSo4jbKlgElVkfBtxHoy5k=";
}
