function fish_greeting
    # Ax-Shell style fetch. Old Caelestia greeting: fish_greeting_caelestia
    command -v fastfetch &> /dev/null; or return
    set -l cfg ~/.config/fastfetch/ax.jsonc
    # A detached tmux session (rice creates its panes with -d) has no terminal yet, so an image
    # sent now goes nowhere. Wait (max ~4 s) until a client attaches, then draw.
    if set -q TMUX
        for i in (seq 40)
            test (tmux display -p '#{session_attached}' 2>/dev/null) -gt 0 2>/dev/null; and break
            sleep 0.1
        end
    end
    if set -q KITTY_WINDOW_ID; and set -q TMUX; and command -q kitten
        # inside tmux: kitten icat draws with unicode placeholders, which tmux keeps as text,
        # so the logo survives pane splits/resizes (raw kitty-direct images get wiped on redraw)
        fastfetch -c $cfg --logo-type kitty-icat
    else if set -q KITTY_WINDOW_ID
        fastfetch -c $cfg --logo-type kitty-direct
    else if string match -q 'foot*' -- $TERM; or set -q TMUX
        fastfetch -c $cfg --logo-type sixel
    else
        fastfetch -c $cfg --logo-type none
    end
end
