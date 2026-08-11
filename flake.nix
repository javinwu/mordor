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
      lib = nixpkgs.lib;
      inputs = { inherit nixpkgs sauron asahi; };
    in
    {
      nixosConfigurations.sauron = nixpkgs.lib.nixosSystem {
        system = "aarch64-linux";
        specialArgs = {
          inherit inputs;
        };
        modules = [
          ./macmini/configuration.nix
          {
            nixpkgs.overlays = lib.mkAfter [
              asahi.overlays.apple-silicon-overlay
              sauron.overlays.default
            ];
          }
        ];
      };

      deploy.nodes.sauron = {
        hostname = "sauron";

        profiles.system = {
          user = "root";

          path =
            deploy-rs.lib.aarch64-linux.activate.nixos
              self.nixosConfigurations.sauron;
        };
      };

      checks =
        builtins.mapAttrs
          (system: deployLib: deployLib.deployChecks self.deploy)
          deploy-rs.lib;
    };
}