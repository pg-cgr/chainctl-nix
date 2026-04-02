# flake.nix
{
  description = "Nix flake for chainctl - Chainguard's CLI for container security infrastructure";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs = { self, nixpkgs, flake-utils }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = nixpkgs.legacyPackages.${system};

        # Use the latest version endpoint (this is what Chainguard recommends)
        chainctlVersion = "latest";
        
        # Determine the platform and architecture
        platform = {
          "x86_64-linux" = "linux";
          "aarch64-linux" = "linux";
          "x86_64-darwin" = "darwin";
          "aarch64-darwin" = "darwin";
        }.${system};
        
        arch = {
          "x86_64-linux" = "x86_64";
          "aarch64-linux" = "arm64";
          "x86_64-darwin" = "x86_64";
          "aarch64-darwin" = "arm64";
        }.${system};
        
        # Construct the download URL (using latest endpoint)
        chainctlUrl = "https://dl.enforce.dev/chainctl/${chainctlVersion}/chainctl_${platform}_${arch}";

        # Download the binary using fetchurl with the correct hash
        chainctlBinary = pkgs.fetchurl {
          url = chainctlUrl;
          # Use the actual hash from the error message
          #sha256 = "p4qdilDrukXdGAzMUNJwTqzjudDHUijRlVT46zr500I=";
          sha256 = "AndtckBgF/01/Pu0QOKxmYCAsgPRy2uJvM1bxBKYYSo=";
        };

        # Create a derivation to make the binary available in the Nix store
        chainctl = pkgs.runCommand "chainctl" {
          nativeBuildInputs = [ pkgs.curl ];
          output = "out";
        } ''
          mkdir -p $out/bin
          # Copy the downloaded binary to bin/ (so nix run works)
          cp ${chainctlBinary} $out/bin/chainctl
          chmod +x $out/bin/chainctl
          # Remove from root if it was placed there
          rm -f $out/chainctl
        '';
      in
      {
        packages.default = chainctl;
        
        # Make it available as a development shell
        devShells.default = pkgs.mkShell {
          buildInputs = [ chainctl ];
          shellHook = ''
            echo "chainctl is ready to use. Note: Binary not verified with cosign for security reasons."
            echo "For secure usage, manually verify the binary using:"
            echo "curl -s -o chainctl https://dl.enforce.dev/chainctl/latest/chainctl_linux_x86_64"
            echo "curl -s -o chainctl.sig https://dl.enforce.dev/chainctl/latest/chainctl_linux_x86_64.sig"
            echo "curl -s -o chainctl.cert.pem https://dl.enforce.dev/chainctl/latest/chainctl_linux_x86_64.cert.pem"
            echo "cosign verify-blob --signature chainctl.sig --certificate chainctl.cert.pem --certificate-identity 'https://github.com/chainguard-dev/mono/.github/workflows/.release-drop.yaml@refs/tags/v<version>' --certificate-oidc-issuer 'https://token.actions.githubusercontent.com' chainctl"
          '';
        };
        
        # For NixOS systems, provide a module to enable chainctl
        nixosModules.default = {
          options = {
            services.chainctl.enable = pkgs.lib.mkOption {
              type = pkgs.lib.types.bool;
              default = false;
              description = ''Enable chainctl service (adds chainctl to PATH).'';
            };
          };
          config = {
            services.chainctl.enable = false;
          };
        };
      }
    );
}
