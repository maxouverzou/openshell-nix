{ pkgs }:
let
  # Both child manifests are selected from the upstream 0.1.12 multi-platform
  # index digests documented below. The fixed-output hashes cover the complete
  # docker-archive outputs, so the test VM never contacts a registry.
  runtime = pkgs.dockerTools.pullImage {
    imageName = "quay.io/ai-openshell/sandbox";
    imageDigest = "sha256:132883ef6eafca662b8774c82b747cb56e2a5376abf2727abb94a8b3e8dd2ccc";
    sha256 = "sha256-sVVVgLAjudQJhLc3cnKepiT5OyvHnHGfXOAl1LnXO7Y=";
    finalImageName = "quay.io/ai-openshell/sandbox";
    finalImageTag = "openshell-0.1.12-runtime";
  };
  supervisor = pkgs.dockerTools.pullImage {
    imageName = "quay.io/ai-openshell/supervisor";
    imageDigest = "sha256:0ba1ba8146511f1a12c132b80c81de812bcf149db08e6686a69b4c7884f34ea6";
    sha256 = "sha256-5mdXqkfgvbMcXm2vq+O/fp4u3nlE6mzvDJAPUqTbEJE=";
    finalImageName = "quay.io/ai-openshell/supervisor";
    finalImageTag = "openshell-0.1.12-supervisor";
  };
in
{
  inherit runtime supervisor;
}
