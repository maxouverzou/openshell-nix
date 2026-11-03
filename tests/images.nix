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
      "sha256:d60222e1183ad3212436507c4b9035c0aeda1c1bba4a00a02ec7949fb0a0d7b2"
      "localhost/openshell-sandbox"
      "0.1.5"
      "sha256-yaYPwx+2I9Z34lEWX9vp7DvL2A41dRbChMG8yDIjqr0=";
  supervisor =
    pull "ghcr.io/nvidia/openshell/supervisor"
      "sha256:07cc8b62b34a0b54a3ebeb485cebe9f223cffe10dad819af550849cf0699816f"
      "localhost/openshell-supervisor"
      "0.1.5"
      "sha256-ofrp1zGpkjaOV/1xVAvJAJCiD1Bivr+gYibrivsgiL4=";
  alpine =
    pull "docker.io/library/alpine"
      "sha256:85f2b723e106c34644cd5851d7e81ee87da98ac54672b29947c052a45d31dc2f"
      "localhost/openshell-alpine"
      "3.22.2"
      "sha256-Y9Lv/3o67Ebzux/nLw0GcSSo4jbKlgElVkfBtxHoy5k=";
}
