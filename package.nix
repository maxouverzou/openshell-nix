{ lib
, rustPlatform
, fetchFromGitHub
, pkg-config
, cmake
, openssl
, zlib
, protobuf
, libclang
, git
, openssh
, cacert
, z3
}:
let
  src = fetchFromGitHub {
    owner = "NVIDIA";
    repo = "OpenShell";
    rev = "v0.1.5";
    hash = "sha256-tCZX9SXuXS6BJEeZYSFXw566/Lie+RZHVM+P4Iu442k=";
  };
in
rustPlatform.buildRustPackage {
  pname = "openshell";
  version = "0.1.5";

  inherit src;

  cargoLock.lockFile = "${src}/Cargo.lock";
  cargoBuildFlags = [ "-p" "openshell-cli" ];
  cargoTestFlags = [ "-p" "openshell-cli" ];

  nativeBuildInputs = [ pkg-config cmake protobuf ];
  buildInputs = [ openssl zlib ];
  # CLI integration tests use openshell-server, which links against Z3.
  checkInputs = [ z3 ];
  nativeCheckInputs = [ git openssh ];
  preCheck = ''
    export SSL_CERT_FILE=${cacert}/etc/ssl/certs/ca-bundle.crt
  '';
  LIBCLANG_PATH = "${libclang.lib}/lib";

  meta = {
    description = "A secure runtime for AI agents";
    homepage = "https://github.com/NVIDIA/OpenShell";
    license = lib.licenses.asl20;
    platforms = lib.platforms.linux;
    mainProgram = "openshell";
  };
}
