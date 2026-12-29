# Magnitude (magnitude.dev) for the local AI: models bigger than the graphics card, spread over the
# card, the memory and the SSD. Its own Linux installer expects a usual distribution, so on NixOS it
# runs from its official container. It answers this computer only, and asks for a key all the same
# (a container's callers count as other computers): made once here, read by scripts/parts/ask.py.
#
#   imports = [ inputs.omniformis.nixosModules.magnitude ];
#   services.dotfiles-magnitude.enable = true;
#
# then Settings → All shells → AI engine → Magnitude: the lightest model for this computer is picked and
# downloaded by itself (scripts/parts/magnitude.py). `magnitude models …` changes it.
{ config, lib, pkgs, ... }:

let
  cfg = config.services.dotfiles-magnitude;
  engine = config.virtualisation.oci-containers.backend;
  dir = "/var/lib/dotfiles-magnitude";
  enginePackage = config.virtualisation.${engine}.package;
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
    modelsDir = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "/mnt/games/magnitude-models";
      description = "Where its models go (they are large), such as another drive's folder. That drive needs a fileSystems entry: without it mounted, Magnitude waits.";
    };
  };

  config = lib.mkIf cfg.enable {
    hardware.nvidia-container-toolkit.enable = lib.mkIf cfg.nvidia true;

    systemd.services."${engine}-magnitude" = {
      preStart = lib.mkBefore (''
        mkdir -p ${dir}
        if [ ! -s ${dir}/key ]; then
          ${pkgs.openssl}/bin/openssl rand -hex 32 > ${dir}/key
        fi
        chmod 644 ${dir}/key
        echo "MAGNITUDE_NETWORK_KEY=$(cat ${dir}/key)" > ${dir}/env
        chmod 600 ${dir}/env
      '' + lib.optionalString (cfg.modelsDir != null) ''
        [ -d ${lib.escapeShellArg cfg.modelsDir} ] || install -d -m 755 -o 1000 -g 1000 ${lib.escapeShellArg cfg.modelsDir}
      '');
      unitConfig.RequiresMountsFor = lib.optional (cfg.modelsDir != null) cfg.modelsDir;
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
      volumes = [ "magnitude:/data" ] ++ lib.optional (cfg.modelsDir != null) "${cfg.modelsDir}:/data/.magnitude/models";
      environmentFiles = [ "${dir}/env" ];
      extraOptions = [ (if cfg.nvidia then "--device=nvidia.com/gpu=all" else "--device=/dev/dri") ];
    };

    # its first model: ask.py starts this, without a password (it takes no arguments), and stops
    # the container to pause the download (Magnitude goes on with what it has when it starts again)
    systemd.services.dotfiles-magnitude-setup = {
      description = "Pick and download the lightest model for this computer";
      requires = [ "${engine}-magnitude.service" ];
      after = [ "${engine}-magnitude.service" "network-online.target" ];
      wants = [ "network-online.target" ];
      path = [ enginePackage ];
      environment = {
        MAGNITUDE_CLI = "${engine} exec magnitude magnitude";
        MAGNITUDE_STATUS = "${dir}/setup.json";
        MAGNITUDE_DISK = if cfg.modelsDir != null then cfg.modelsDir else "/var/lib";
      };
      serviceConfig = {
        Type = "exec";
        ExecStart = "${pkgs.python3}/bin/python3 ${../scripts/parts/magnitude.py}";
      };
    };
    security.polkit.extraConfig = ''
      polkit.addRule(function(action, subject) {
        if (action.id == "org.freedesktop.systemd1.manage-units" &&
            ((action.lookup("unit") == "dotfiles-magnitude-setup.service" && action.lookup("verb") == "start") ||
             (action.lookup("unit") == "${engine}-magnitude.service" && action.lookup("verb") == "stop")) &&
            subject.isInGroup("users")) {
          return polkit.Result.YES;
        }
      });
    '';

    # its own command, from the container
    environment.systemPackages = [
      (pkgs.writeShellScriptBin "magnitude" ''
        tty=; [ -t 0 ] && [ -t 1 ] && tty=-t
        exec sudo ${engine} exec -i $tty magnitude magnitude "$@"
      '')
    ];
  };
}
