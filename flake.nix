{
  description = "Wrapper for the Shopware devenv development environment";

  inputs.nixpkgs.url = "nixpkgs/nixos-unstable";

  outputs = { self, nixpkgs }:
    let
      systems = [ "aarch64-darwin" "aarch64-linux" "x86_64-darwin" "x86_64-linux" ];
      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
    in
    {
      overlays.default = final: prev: { swde = final.callPackage ./package.nix { }; };

      packages = forAllSystems (pkgs: {
        swde = pkgs.callPackage ./package.nix { };
        default = self.packages.${pkgs.stdenv.hostPlatform.system}.swde;
      });

      devShells = forAllSystems (pkgs: {
        default = pkgs.mkShell {
          inputsFrom = [ self.packages.${pkgs.stdenv.hostPlatform.system}.swde ];
          packages = with pkgs; [ clippy rustfmt rust-analyzer ];
          RUST_LOG = "info";
          RUST_BACKTRACE = "full";
        };
      });
    };
}
