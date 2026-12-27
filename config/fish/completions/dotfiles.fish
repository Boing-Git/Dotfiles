# `dotfiles` + Tab: its commands with what each does (scripts/dotfiles keeps the list), then files
complete -c dotfiles -n '__fish_is_first_arg; or __fish_seen_subcommand_from help' -f -a '(dotfiles help --names 2>/dev/null)'
complete -c dotfiles -n '__fish_is_first_arg' -f -a help -d 'how one is used'
complete -c dotfiles -n '__fish_seen_subcommand_from publish' -f -a 'nixos screentime emoji clipboard wallmaker omniaction'
complete -c dotfiles -n '__fish_seen_subcommand_from publish' -l dry -d 'only builds the copies'
complete -c dotfiles -n '__fish_seen_subcommand_from shell' -f -a 'list current start switch restart stop lock'
complete -c dotfiles -n '__fish_seen_subcommand_from brightness' -f -a 'up down'
