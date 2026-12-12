{
  openshell = {
    version = "0.1.12";
    rev = "v0.1.12";
    hash = "sha256-60jQVGYOa7CeOIbO9hTiN9cx4wB09ANyk9GFYdu+LRQ=";
    images = {
      sandbox = "quay.io/ai-openshell/sandbox@sha256:df6123b3de3b546e669165facec25e66fd949da08ba458effb90e48746f20362";
      supervisor = "quay.io/ai-openshell/supervisor@sha256:3750e2cb0dfda4b7985cec1e3975520174483b42561517a6971d838c1f47916f";
    };
    # NemoClaw's Cargo.lock pins this separate OpenShell revision for protobuf
    # sources. Keep it distinct from the release archive used by host packages.
    providerSource = {
      revision = "2b9b535669d7348d109ca3193a8114eb30d53435";
      hash = "sha256-60jQVGYOa7CeOIbO9hTiN9cx4wB09ANyk9GFYdu+LRQ=";
    };
    vmRuntime = {
      version = "0.1.5-runtime-2026-09-21";
      url = "https://github.com/ai-openshell/openshell/releases/download/vm-runtime/vm-runtime-linux-x86_64.tar.zst";
      hash = "sha256-mZwSUhs9IZ0pPLxzVs4AbRLdYWkUlHwP4lmfsbeiUGw=";
      platform = "x86_64-linux";
      provenancePlatform = "linux-x86_64";
      kernelVersion = "linux-6.12.109";
      umociVersion = "v0.6.0";
    };
  };
  provider = {
    revision = "4be553fef93cf3ddc1dcf6a84791f7127ed26a3f";
    version = "0.1.0-dev.4be553fef93c";
    sourceHash = "sha256-6Aj8p9XLXJZ5jtofJaSxxvCEsRRfzXL5763Q0G2kKR8=";
    cargoHash = "sha256-w1UlBOyzV/8ikGbjne524stmsOnDSSbkNbjj2tYgoKU=";
    openshellRevision = "2b9b535669d7348d109ca3193a8114eb30d53435";
    openshellVersion = "0.1.12";
  };
}
