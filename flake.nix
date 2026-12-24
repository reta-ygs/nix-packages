{
  description = "Nix packages for upstream CLI releases";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

  outputs =
    { self, nixpkgs }:
    let
      forAllSystems = nixpkgs.lib.genAttrs [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
    in
    {
      packages = forAllSystems (
        system:
        let
          pkgs = import nixpkgs {
            inherit system;
            config.allowUnfreePredicate =
              package:
              builtins.elem (nixpkgs.lib.getName package) [
                "antigravity-cli"
                "claude-code"
                "gencode"
                "genteam-computer"
                "linear-local-coding-worker"
                "surrealdb"
              ];
          };
        in
        {
          claude-code = pkgs.callPackage ./nix/pkgs/claude-code.nix { };
          genspark-cli = pkgs.callPackage ./nix/pkgs/genspark-cli.nix { };
          genteam-computer = pkgs.callPackage ./nix/pkgs/genteam-computer.nix { };
          pi-coding-agent = pkgs.callPackage ./nix/pkgs/pi-coding-agent.nix { };
        }
        // nixpkgs.lib.optionalAttrs (system == "aarch64-darwin") {
          awscli2-macos = pkgs.callPackage ./nix/pkgs/awscli2-macos.nix { };
        }
        // nixpkgs.lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
          codex = pkgs.callPackage ./nix/pkgs/codex.nix { };
          herdr-core = pkgs.callPackage ./nix/pkgs/herdr-core.nix { };
          linear-local-coding-worker = pkgs.callPackage ./nix/pkgs/linear-local-coding-worker.nix { };
          pi-roam = pkgs.callPackage ./nix/pkgs/pi-roam.nix { };
          surrealdb = pkgs.callPackage ./nix/pkgs/surrealdb.nix { };
        }
        // nixpkgs.lib.optionalAttrs (system == "x86_64-linux") {
          antigravity-cli = pkgs.callPackage ./nix/pkgs/antigravity-cli.nix { };
          aperture-cli = pkgs.callPackage ./nix/pkgs/aperture-cli.nix { };
          gencode = pkgs.callPackage ./nix/pkgs/gencode.nix { };
          orca-server = pkgs.callPackage ./nix/pkgs/orca-server.nix { };
          sakana-code = pkgs.callPackage ./nix/pkgs/sakana-code.nix { };
          supabase-cli = pkgs.callPackage ./nix/pkgs/supabase-cli.nix { };
        }
      );
      checks = forAllSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
        in
        self.packages.${system}
        // nixpkgs.lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
          awscli2-macos-archive = pkgs.callPackage ./nix/tests/awscli2-macos-archive.nix {
            awscli2-macos = self.packages.aarch64-darwin.awscli2-macos;
          };
        }
      );
      formatter = forAllSystems (system: nixpkgs.legacyPackages.${system}.nixfmt-tree);
    };
}
