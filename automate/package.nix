# automate (README.md): small desktop automations kept as JSON files. One Python file, no
# dependencies; the tools it uses when it finds them (gtk-launch, xdg-open, playerctl,
# notify-send, hyprctl, swaymsg, niri) come from the system.
{ lib, stdenvNoCC, python3 }:

stdenvNoCC.mkDerivation {
  pname = "automate";
  version = "0.1.0";
  # its code is the dotfiles command's automate part (scripts/parts/automate.py)
  src = lib.fileset.toSource { root = ../.; fileset = lib.fileset.unions [ ./. ../scripts/parts/automate.py ]; };

  buildInputs = [ python3 ]; # its #!/usr/bin/env python3 is pointed at this one

  # checking, saving, listing and a dry run (no display, no network)
  doCheck = true;
  checkPhase = ''
    runHook preCheck
    ${python3.interpreter} automate/tests/test_automate.py
    runHook postCheck
  '';

  installPhase = ''
    runHook preInstall
    install -Dm755 scripts/parts/automate.py $out/bin/automate
    runHook postInstall
  '';

  meta = {
    description = "Small desktop automations, kept as JSON files, for any shell (or none)";
    mainProgram = "automate";
  };
}
