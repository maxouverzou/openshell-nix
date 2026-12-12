"""Check release metadata against pinned upstream files, not copied passthru values."""

import json
from pathlib import Path
import sys
import tomllib

manifest_path, provider_source, host_source, protobuf_source, provider_version = sys.argv[1:]
releases = json.loads(Path(manifest_path).read_text())
provider = releases["provider"]
openshell = releases["openshell"]
provider_root = Path(provider_source)
host_root = Path(host_source)
protobuf_root = Path(protobuf_source)


def toml(path):
    return tomllib.loads(path.read_text())


def require(condition, message):
    if not condition:
        raise AssertionError(message)


upstream_pins = json.loads((provider_root / "versions.json").read_text())
workspace = toml(provider_root / "Cargo.toml")["workspace"]
crate = toml(provider_root / "crates/openshell-provider/Cargo.toml")
lock = toml(provider_root / "Cargo.lock")["package"]

expected_version = workspace["package"]["version"] + "-dev." + provider["revision"][:12]
require(provider_version == provider["version"] == expected_version,
        "Provider version does not identify the pinned upstream workspace and revision")
require(crate["package"]["version"] == {"workspace": True},
        "Provider crate no longer takes its version from the pinned workspace")
require(any(binary["name"] == "terraform-provider-openshell" for binary in crate["bin"]),
        "Pinned source does not declare the packaged OpenShell provider binary")
require(upstream_pins["openshell"] == provider["openshellVersion"] == openshell["version"],
        "Provider's upstream compatibility pin differs from the packaged OpenShell release")
revision = upstream_pins["openshellRevision"]
require(revision == provider["openshellRevision"] == openshell["providerSource"]["revision"],
        "Protobuf source revision differs from the provider's actual upstream pin")

expected_source = f"git+https://github.com/ai-openshell/openshell?rev={revision}#{revision}"
for name in ("openshell-core", "openshell-policy"):
    dependency = workspace["dependencies"][name]
    require(dependency["git"] == "https://github.com/ai-openshell/openshell"
            and dependency["rev"] == revision,
            f"Provider workspace dependency {name} does not use the expected source")
    entries = [package for package in lock if package["name"] == name]
    require(entries and all(package.get("source") == expected_source for package in entries),
            f"Cargo.lock does not tie {name} to the exact expected git revision")

require(toml(host_root / "Cargo.toml")["workspace"]["package"]["version"] == openshell["version"],
        "Patched host source does not report the selected OpenShell release")
for image, upstream_name in (("sandbox", "sandboxRuntime"), ("supervisor", "supervisor")):
    require(openshell["images"][image] == upstream_pins["images"][upstream_name],
            f"Default {image} image differs from the provider's upstream release pins")

host_protos = {path.relative_to(host_root / "proto"): path.read_bytes()
               for path in (host_root / "proto").rglob("*.proto")}
provider_protos = {path.relative_to(protobuf_root / "proto"): path.read_bytes()
                   for path in (protobuf_root / "proto").rglob("*.proto")}
require(host_protos and host_protos == provider_protos,
        "Provider protobuf inputs differ from the packaged gateway's protobuf schema")
