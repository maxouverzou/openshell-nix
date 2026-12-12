{
  lib,
  g,
  port,
  sandboxImage,
  supervisorImage,
}:
lib.recursiveUpdate {
  openshell = {
    version = 2;
    gateway = {
      bind_address = "127.0.0.1:${toString port}";
      compute_driver = "podman";
      driver_dir = "${g.driverPackage}/bin";
    };
    drivers.podman = {
      sandbox_runtime_image = sandboxImage;
      supervisor_image = supervisorImage;
    };
  };
} g.settings
