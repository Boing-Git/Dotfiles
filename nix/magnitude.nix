# Magnitude (magnitude.dev) for the local AI: models bigger than the graphics card, spread over the
# card, the memory and the SSD. Its own Linux installer expects a usual distribution, so on NixOS it
# runs from its official container. It answers this computer only, and asks for a key all the same
# (a container's callers count as other computers): made once here, read by scripts/parts/ask.py.
#
#   imports = [ inputs.omniformis.nixosModules.magnitude ];
#   services.dotfiles-magnitude.enable = true;
#
# then `magnitude models recommend`, `magnitude models pull <id>`, and Settings → All shells → AI engine.
{ config, lib, pkgs, ... }:

let
  cfg = config.services.dotfiles-magnitude;
  engine = config.virtualisation.oci-containers.backend;
  dir = "/var/lib/dotfiles-magnitude";
in
{
  options.services.dotfiles-magnitude = {
    enable = lib.mkEnableOption "Magnitude, an engine for the local AI that runs models bigger than the graphics card";
    image = lib.mkOption {
      type = lib.types.str;
      default = "docker.io/magnitudedev/magnitude:latest";
      description = "Its container. A release's own tag (magnitudedev/magnitude:0.3.29) keeps it there.";
    };
    nvidia = lib.mkOption { type = lib.types.bool; default = true; description = "Use the NVIDIA card (RTX 30 series or newer). Off: AMD and Intel cards, through /dev/dri."; };
    vramReserve = lib.mkOption { type = lib.types.str; default = ""; example = "4G"; description = "Graphics memory it leaves for everything else (games, Ollama)."; };
  };

  config = lib.mkIf cfg.enable {
    hardware.nvidia-container-toolkit.enable = lib.mkIf cfg.nvidia true;

    systemd.services."${engine}-magnitude" = {
      preStart = lib.mkBefore ''
        mkdir -p ${dir}
        if [ ! -s ${dir}/key ]; then
          ${pkgs.openssl}/bin/openssl rand -hex 32 > ${dir}/key
        fi
        chmod 644 ${dir}/key
        echo "MAGNITUDE_NETWORK_KEY=$(cat ${dir}/key)" > ${dir}/env
        chmod 600 ${dir}/env
      '';
      postStart = lib.mkIf (cfg.vramReserve != "") ''
        for _ in $(seq 30); do
          ${engine} exec magnitude magnitude memory set --vram-reserve ${lib.escapeShellArg cfg.vramReserve} && exit 0
          sleep 1
        done
        echo "the graphics memory reserve wasn't set"
      '';
    };
    virtualisation.oci-containers.containers.magnitude = {
      image = cfg.image;
      ports = [ "127.0.0.1:10100:10100" ];
      volumes = [ "magnitude:/data" ];
      environmentFiles = [ "${dir}/env" ];
      extraOptions = [ (if cfg.nvidia then "--device=nvidia.com/gpu=all" else "--device=/dev/dri") ];
    };

    # its own command, from the container
    environment.systemPackages = [
      (pkgs.writeShellScriptBin "magnitude" ''
        tty=; [ -t 0 ] && [ -t 1 ] && tty=-t
        exec sudo ${engine} exec -i $tty magnitude magnitude "$@"
      '')
    ];
  };
}
