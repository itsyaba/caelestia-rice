function fish_greeting
    # Ax-Shell style fetch. Old Caelestia greeting: fish_greeting_caelestia
    command -v fastfetch &> /dev/null; or return
    set -l cfg ~/.config/fastfetch/ax.jsonc
    if set -q KITTY_WINDOW_ID
        # kitty graphics; fastfetch wraps it for tmux (allow-passthrough on in tmux.conf)
        fastfetch -c $cfg --logo-type kitty-direct
    else if string match -q 'foot*' -- $TERM; or set -q TMUX
        fastfetch -c $cfg --logo-type sixel
    else
        fastfetch -c $cfg --logo-type none
    end
end
