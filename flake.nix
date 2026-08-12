{
  description = "Configuration for alexandria m1macmini host for photon vision";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs?ref=nixos-unstable";

    sauron = {
      url = "github:Team-1280/sauron";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    asahi = {
      url = "github:nix-community/nixos-apple-silicon";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    deploy-rs = {
      url = "github:serokell/deploy-rs";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      sauron,
      asahi,
      deploy-rs,
      ...
    }:
    let
      buildSystem = "x86_64-linux";
      hostSystem = "aarch64-linux";
      lib = nixpkgs.lib;
      inputs = { inherit nixpkgs sauron asahi; };
      pkgs = nixpkgs.legacyPackages.${buildSystem};
      deployPkgs = import nixpkgs {
        localSystem.system = buildSystem;
        crossSystem.system = hostSystem;
        overlays = [ deploy-rs.overlays.default ];
      };
    in
    {
      nixosConfigurations.sauron = nixpkgs.lib.nixosSystem {
        system = buildSystem;
        specialArgs = {
          inherit inputs;
        };
        modules = [
          sauron.nixosModules.default
          ./macmini/configuration.nix
          {
            disabledModules = [ "services/video/photonvision.nix" ];
            nixpkgs.buildPlatform = buildSystem;
            nixpkgs.hostPlatform = hostSystem;
            nixpkgs.overlays = [
              (_final: prev: {
                cpufrequtils = prev.cpufrequtils.overrideAttrs (old: {
                  meta = old.meta // {
                    platforms = lib.platforms.linux;
                  };
                });
              })
            ];
            hardware.asahi.pkgsSystem = buildSystem;
            hardware.asahi.overlay = asahi.overlays.default;
          }
        ];
      };

      deploy.nodes.sauron = {
        hostname = "photonvision.local";

        profiles.system = {
          user = "root";

          path = deployPkgs.deploy-rs.lib.activate.nixos self.nixosConfigurations.sauron;
        };
      };

      apps.${buildSystem} = rec {
        deploy = {
          type = "app";
          program = lib.getExe (
            pkgs.writeShellApplication {
              name = "deploy-photonvision";
              runtimeInputs = [
                deploy-rs.packages.${buildSystem}.default
                pkgs.avahi
                pkgs.gawk
                pkgs.nmap
              ];
              text = ''
                candidates=(photonvision.local 10.12.80.100)

                if resolved="$(avahi-resolve-host-name -4 photonvision.local 2>/dev/null)"; then
                  candidates=("''${resolved##*$'\t'}" "''${candidates[@]}")
                fi

                host=""
                for candidate in "''${candidates[@]}"; do
                  if nmap -n -Pn -p 22,5800 --open --host-timeout 2s -oG - "$candidate" 2>/dev/null \
                    | awk '/Ports:.*(22|5800)\/open/ { found = 1 } END { exit !found }'; then
                    host="$candidate"
                    break
                  fi
                done

                if [[ -z "$host" ]]; then
                  host="$(nmap -n -p 5800 --open -oG - 10.12.80.0/24 \
                    | awk '/Ports:.*5800\/open/ { print $2; exit }')"
                fi

                if [[ -z "$host" ]]; then
                  echo "Unable to find the PhotonVision host" >&2
                  exit 1
                fi

                exec deploy --hostname "$host" ".#sauron" "$@"
              '';
            }
          );
        };
        default = deploy;
      };

      checks.${buildSystem} = deploy-rs.lib.${buildSystem}.deployChecks self.deploy;
    };
}
