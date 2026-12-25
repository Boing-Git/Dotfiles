"""nixos: the NixOS app's helper (shared/nixos). Reads and edits your NixOS flake (~/Nixos) and
prints JSON. It learns what can be written from your own config's docs: every NixOS option of
every module you import (yours included) and every Home Manager option, plus nixpkgs' packages.

    dotfiles nixos info                        the flake, its inputs, this system, and what's missing
    dotfiles nixos discover                    niche options and apps (discover.json) your config has
    dotfiles nixos browse options|apps FROM COUNT [az|za] [WORDS]
                                               everything else, a page at a time (Discover's endless
                                               part): every option you can set, every nixpkgs app
                                               (only those with all the WORDS, when given)
    dotfiles nixos packages                    every package in the config's package lists
    dotfiles nixos search WORDS                nixpkgs packages that match (the index takes ~30 s once)
    dotfiles nixos add ATTR [system|home]      put a package in your main system (or home) list
                                               (search and add take --from SOURCE: a flake input's
                                               packages instead of nixpkgs')
    dotfiles nixos sources                     the flake's inputs: what they are and where they're
                                               used, and popular ones to add
    dotfiles nixos source add NAME ADDRESS     another place for packages: owner/repo, a GitHub link
                                               or any flake address; fetched and checked first
    dotfiles nixos source remove NAME          take an input nothing uses out again
    dotfiles nixos remove FILE LINE [NAME]     take out the package that starts on that line (if
                                               it's still NAME)
    dotfiles nixos clear packages              take out every package `add` put in (your own stay)
    dotfiles nixos home                        Home Manager: the programs, services, files and packages
                                               it gives you, and the home options set in this app
    dotfiles nixos options WORDS               NixOS and Home Manager options that match
    dotfiles nixos option NAME                 one option: its docs, its value now, where it's set
    dotfiles nixos values NAME...              options' values now (booleans, numbers, words), at once
    dotfiles nixos ask WORDS                   ask the local AI how to do it: options (with values)
                                               and apps from your config and nixpkgs; sets nothing
    dotfiles nixos set NAME VALUE [--nix]      set it in the app's file (VALUE is JSON, or Nix with
                                               --nix); the config is evaluated, and a value it
                                               refuses is taken back out
    dotfiles nixos unset NAME                  take the app's setting out again
    dotfiles nixos clear options               take out every setting the app wrote
    dotfiles nixos unused [DAYS]               listed apps not used in DAYS (30) days
    dotfiles nixos diff OLD NEW                what changed between two system generations
    dotfiles nixos run WHAT                    root jobs, the password on stdin (never stored):
                                               switch | boot | test | rollback N | clean KEEP;
                                               update and fix need no password (fix: do what the
                                               evaluation warnings say, then check it evaluates)

NIXOS_FLAKE is the flake's folder (~/Nixos), NIXOS_HOST its configuration (this host's name).
Every path input (the Dotfiles) is evaluated as it is now, so the lock never goes stale.

Each job is its own file here: base (the flake, nix, the cache), packages, sources, options, discover,
unused, system (info, generations, root jobs), ai (the local AI's search), warnfix (evaluation
warnings that say what to do, done).
"""
import sys

from . import ai, base, discover, home, options, packages, sources, system, unused


def main(argv):
    if not argv:
        sys.exit(__doc__)
    cmd, args, source = argv[0], argv[1:], "nixpkgs"
    if cmd in ("search", "add") and len(args) >= 2 and args[-2] == "--from":
        args, source = args[:-2], args[-1]
    try:
        if cmd == "info":
            return system.info()
        if cmd == "discover":
            return discover.discover()
        if cmd == "browse" and len(args) >= 3 and args[0] in ("options", "apps") and args[1].isdigit() and args[2].isdigit():
            return discover.browse(args[0], int(args[1]), min(int(args[2]), 200), args[3] if len(args) > 3 else "az", " ".join(args[4:]))
        if cmd == "values" and args:
            return options.values(args)
        if cmd == "ask" and args:
            return ai.ai(" ".join(args))
        if cmd == "packages":
            return base.out(packages.packages())
        if cmd == "search":
            return packages.search(" ".join(args), source)
        if cmd == "add" and args:
            return packages.add(args[0], args[1] if len(args) > 1 and args[1] in ("system", "home") else "system", source)
        if cmd == "remove" and len(args) in (2, 3) and args[1].isdigit():
            return packages.remove(args[0], int(args[1]), args[2] if len(args) == 3 else None)
        if cmd == "sources":
            return sources.sources()
        if cmd == "source" and len(args) == 3 and args[0] == "add":
            return sources.add(args[1], args[2])
        if cmd == "source" and len(args) == 2 and args[0] == "remove":
            return sources.remove(args[1])
        if cmd == "clear" and args == ["packages"]:
            return packages.clear()
        if cmd == "clear" and args == ["options"]:
            return options.clear_options()
        if cmd == "home":
            return home.home()
        if cmd == "options":
            return options.options(" ".join(args))
        if cmd == "option" and args:
            return options.option(args[0])
        if cmd == "set" and len(args) >= 2:
            return options.set_option(args[0], args[1], "--nix" in args[2:])
        if cmd == "unset" and args:
            return options.unset_option(args[0])
        if cmd == "unused":
            return unused.unused(int(args[0]) if args and args[0].isdigit() else 30)
        if cmd == "diff" and len(args) == 2:
            return system.diff(*args)
        if cmd == "run" and args:
            return system.run(args[0], args[1] if len(args) > 1 else "")
    except (RuntimeError, OSError, KeyError) as e:
        return base.fail(str(e))
    sys.exit(__doc__)
