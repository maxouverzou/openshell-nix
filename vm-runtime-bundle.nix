{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  zstd,
  binutils,
  python3,
  gcc-unwrapped,
  openshellSandboxGuest,
  openshellVmInitGuest,
  openshellSupervisor,
}:

# Experimental: this upstream release predates v0.1.5's libkrunfw pin.
# Its provenance.json is validated below; do not silently refresh this hash.
let
  runtime = (import ./nix/releases.nix).openshell.vmRuntime;
in
stdenv.mkDerivation {
  pname = "openshell-vm-runtime-bundle";
  inherit (runtime) version;

  src = fetchurl {
    inherit (runtime) url hash;
  };

  nativeBuildInputs = [
    autoPatchelfHook
    zstd
    binutils
    python3
  ];
  buildInputs = [ gcc-unwrapped.lib ];
  sourceRoot = ".";
  unpackPhase = ''
    runHook preUnpack
    tar --zstd -xf "$src"
    runHook postUnpack
  '';
  dontConfigure = true;
  dontBuild = true;
  # Patch before compression, not during the usual fixup of the final output.
  installPhase = ''
    runHook preInstall
    mkdir -p "$out" payload
    cp libkrun.so libkrunfw.so.5 umoci payload/
    cp ${openshellSandboxGuest}/bin/openshell-sandbox payload/
    cp ${openshellVmInitGuest}/bin/openshell-vm-init payload/
    cp ${openshellSupervisor}/bin/openshell-supervisor payload/
    chmod u+w payload/*
    autoPatchelf payload

    for name in umoci openshell-sandbox openshell-vm-init; do
      readelf -h "payload/$name" | grep -q 'Advanced Micro Devices X86-64'
      if readelf -l "payload/$name" | grep -q INTERP || \
         readelf -d "payload/$name" | grep -q NEEDED; then
        echo "Guest executable $name is not static" >&2
        exit 1
      fi
    done

    # Check actual dlopen/symbol resolution using the Nix host libraries.
    python3 - <<'PY'
    import ctypes
    import json
    from pathlib import Path
    provenance = json.loads(Path('provenance.json').read_text())
    assert provenance['platform'] == '${runtime.provenancePlatform}'
    assert provenance['kernel_version'] == '${runtime.kernelVersion}'
    assert provenance['umoci_version'] == '${runtime.umociVersion}'
    ctypes.CDLL(str(Path('payload/libkrunfw.so.5').resolve()), mode=ctypes.RTLD_GLOBAL)
    krun = ctypes.CDLL(str(Path('payload/libkrun.so').resolve()))
    for symbol in ['krun_init_log', 'krun_create_ctx', 'krun_free_ctx',
                   'krun_set_vm_config', 'krun_add_disk', 'krun_set_root_disk_remount',
                   'krun_set_workdir', 'krun_set_exec', 'krun_set_console_output',
                   'krun_start_enter', 'krun_disable_implicit_vsock',
                   'krun_add_vsock', 'krun_add_vsock_port2']:
        getattr(krun, symbol)
    PY

    # Compression hides ELF store references from Nix's reference scanner.
    # Keep a plaintext manifest so host runtime dependencies remain reachable.
    for name in libkrun.so libkrunfw.so.5 openshell-supervisor; do
      patchelf --print-rpath "payload/$name" >> "$out/runtime-references"
    done
    patchelf --print-interpreter payload/openshell-supervisor >> "$out/runtime-references"
    for name in libkrun.so libkrunfw.so.5 umoci openshell-sandbox openshell-supervisor openshell-vm-init; do
      test -s "payload/$name"
      zstd -19 -T1 "payload/$name" -o "$out/$name.zst"
      zstd -t "$out/$name.zst"
    done
    cp provenance.json "$out/"
    runHook postInstall
  '';

  meta = {
    description = "Experimental upstream VM runtime with OpenShell guest and host helpers";
    platforms = [ "x86_64-linux" ];
    license = with lib.licenses; [
      asl20
      lgpl2Only
      lgpl21Only
    ];
  };
}
