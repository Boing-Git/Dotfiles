# fastfetch once, above the first prompt of a new terminal
function __run_fastfetch_once --on-event fish_prompt
    if not set -q __fastfetch_ran
        set -g __fastfetch_ran 1
        fastfetch
    end
end
