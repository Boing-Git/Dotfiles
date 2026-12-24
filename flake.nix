{
  description = "OmniFormis-Shell Nix Flake";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    # the screen AI (docs/screen-ai.md)
    free-hand.url = "github:Boing-Git/free-hand";
    free-hand.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs = { self, nixpkgs, free-hand }:
    let
      pkgs = nixpkgs.legacyPackages.x86_64-linux;
    in
    {
      homeManagerModules = {
        default = import ./nix/module.nix;
        omniformis = import ./nix/module.nix;
        # vim keys in place for a VSCodium that Home Manager sets up (docs/keyboard.md)
        vim-keys = import ./nix/vim-keys.nix;
      };

      # the keyboard layout of the login screen and the consoles, from Hyprland's KeyboardLayout
      nixosModules.keyboard = import ./nix/keyboard.nix;

      # Magnitude (docs/assistant.md): the local AI's other engine, for models bigger than the card
      nixosModules.magnitude = import ./nix/magnitude.nix;

      # Free Hand, the screen AI (screenpilot is part of it, and still its service's name)
      nixosModules.screenpilot = free-hand.nixosModules.default;
      packages.x86_64-linux.screenpilot = free-hand.packages.x86_64-linux.default;
      # `nix develop`: Cargo and Rust, for the omniformis CLI (scripts/omniformis)
      devShells.x86_64-linux.default = import ./shell.nix { inherit pkgs; };

      # automate (automate/README.md): small desktop automations kept as JSON files, for any shell
      packages.x86_64-linux.automate = pkgs.callPackage ./automate/package.nix { };
    };
}
