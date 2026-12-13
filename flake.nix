{
  description = "nixon pkgs";
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    niri-icc = {
      url = "github:gonzalezerik/niri/erikg-hdr";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    niri-icclaude = {
      url = "github:blghnks/niri";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    tack = {
      url = "github:manic-systems/tack";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixon-umu = {
      url = "github:ern775/nixon-umu";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };
  outputs =
    {
      self,
      nixpkgs,
      ...
    }@inputs:
    let
      forAllSystems = nixpkgs.lib.genAttrs nixpkgs.lib.systems.flakeExposed;
    in
    {
      legacyPackages = forAllSystems (
        system:
        import ./default.nix {
          pkgs = import nixpkgs {
            inherit system;
            config = {
              allowUnfree = true;
            };
          };
          lib = nixpkgs.lib;
          inherit inputs system;
        }
      );
      packages = forAllSystems (
        system: nixpkgs.lib.filterAttrs (_: v: nixpkgs.lib.isDerivation v) self.legacyPackages.${system}
      );
      nixosModules = import ./nixos-modules;
      overlays = import ./overlays;
    };
}
