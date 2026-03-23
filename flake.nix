{
  description = "comport - worktree-based port allocation tool";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs = { self, nixpkgs, flake-utils }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = nixpkgs.legacyPackages.${system};
        
        # Build script for generating the native binary
        buildScript = pkgs.writeShellScriptBin "build-comport" ''
          set -e
          SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
          SRC_DIR="''${1:-.}"
          
          cd "$SRC_DIR"
          
          if [ ! -f comport.scala ]; then
            echo "Error: comport.scala not found in $SRC_DIR"
            exit 1
          fi
          
          echo "Building comport native binary..."
          ${pkgs.scala-cli}/bin/scala-cli --power package comport.scala \
            --native \
            --native-mode release-full \
            --server=false \
            -o comport-bin \
            -f
          
          echo "Built: $(pwd)/comport-bin"
          echo ""
          echo "To install system-wide:"
          echo "  sudo cp comport-bin /usr/local/bin/comport"
          echo ""
          echo "Or add to git and use nix build:"
          echo "  git add comport-bin"
          echo "  nix build .#comport-local"
        '';
        
        # Package from pre-built binary in the repository
        comport-local = pkgs.stdenv.mkDerivation {
          pname = "comport";
          version = "0.1.0";
          
          src = ./.;
          
          dontBuild = true;
          
          installPhase = ''
            if [ ! -f comport-bin ]; then
              echo "Error: comport-bin not found."
              echo "Please build first: nix develop -c build-comport"
              exit 1
            fi
            
            mkdir -p $out/bin
            cp comport-bin $out/bin/comport
            chmod +x $out/bin/comport
          '';
          
          meta = with pkgs.lib; {
            description = "Worktree-based deterministic port allocation tool";
            license = licenses.mit;
            platforms = platforms.unix;
            mainProgram = "comport";
          };
        };
      in
      {
        packages = {
          default = comport-local;
          comport-local = comport-local;
        };
        
        apps = {
          default = flake-utils.lib.mkApp {
            drv = comport-local;
          };
          build = flake-utils.lib.mkApp {
            drv = buildScript;
          };
        };
        
        devShells.default = pkgs.mkShell {
          buildInputs = with pkgs; [
            scala-cli
            clang
            zlib
            s2n-tls
            openssl
            git
            buildScript
          ];
          
          LLVM_BIN = "${pkgs.llvmPackages.clang}/bin";
          
          shellHook = ''
            echo "=== comport development shell ==="
            echo ""
            echo "Commands:"
            echo "  scala-cli run comport.scala -- --help  # Run directly"
            echo "  build-comport                          # Build native binary"
            echo ""
            echo "After building:"
            echo "  git add comport-bin"
            echo "  nix build                              # Install via Nix"
          '';
        };
      }
    );
}
