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
  };

  outputs =
    {
      self,
      nixpkgs,
      sauron,
      asahi,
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
    };
}
