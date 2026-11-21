function rice --description 'tmux rice layouts: rice [default|music|dash|zen]'
    if not command -q tmux
        echo "tmux is not installed: yay -S tmux unimatrix-git pipes-rs-bin"; return 1
    end

    set -l mode default
    set -q argv[1]; and set mode $argv[1]
    if not contains -- $mode default music dash zen
        echo "usage: rice [default|music|dash|zen]"
        echo "  default  shell + katakana rain + pipes"
        echo "  music    shell + cava visualizer + rain"
        echo "  dash     btop + fastfetch + clock + cava"
        echo "  zen      shell + clock + bonsai (or pipes)"
        return 1
    end

    # Pane commands (with fallbacks for tools that aren't installed)
    set -l rain "unimatrix -s 93 -c yellow -l k -n -f -o"
    set -l pipes "pipes-rs -c ansi -p 1 -r 0.5 -k heavy,curved"
    set -l clock "watch -t -n1 date +%H:%M:%S"
    command -q tty-clock; and set clock "tty-clock -c -s -C 6"
    set -l bonsai $pipes
    command -q cbonsai; and set bonsai "cbonsai -l -i -w 2"
    set -l info "fastfetch; exec fish"
    # cava's ncurses output can't set custom colors inside tmux; use a noncurses copy of its config
    set -l cava cava
    if test -f ~/.config/cava/config
        set -l cfg (set -q XDG_RUNTIME_DIR; and echo $XDG_RUNTIME_DIR; or echo /tmp)/cava-rice.conf
        sed 's/^method = ncurses/method = noncurses/' ~/.config/cava/config >$cfg
        set cava "cava -p $cfg"
    end

    # Session name: reuse a detached one, otherwise make a new one (name, name-2, ...)
    set -l base $USER
    test $mode != default; and set base $USER-$mode
    set -l s $base
    set -l n 1
    while tmux has-session -t "=$s" 2>/dev/null
        if test (tmux list-sessions -F '#{session_name} #{session_attached}' | string match -rg '^'$s' (\d+)$') -eq 0
            test -n "$TMUX"; and tmux switch-client -t "=$s"; or tmux attach -t "=$s"
            return
        end
        set n (math $n + 1)
        set s $base-$n
    end

    set -l t "=$s:"
    switch $mode
        case default
            tmux new-session -d -s $s -x (tput cols) -y (tput lines)
            command -q unimatrix; and tmux split-window -h -l 24% -t $t $rain
            command -q pipes-rs; and tmux split-window -v -l 55% -t $t $pipes
        case music
            tmux new-session -d -s $s -x (tput cols) -y (tput lines)
            command -q cava; and tmux split-window -h -l 40% -t $t $cava
            command -q unimatrix; and tmux split-window -v -l 40% -t $t $rain
        case dash
            tmux new-session -d -s $s -x (tput cols) -y (tput lines) btop
            tmux split-window -h -l 40% -t $t $info
            tmux split-window -v -l 60% -t $t $clock
            command -q cava; and tmux split-window -v -l 60% -t $t $cava
        case zen
            tmux new-session -d -s $s -x (tput cols) -y (tput lines)
            tmux split-window -h -l 35% -t $t $clock
            tmux split-window -v -l 75% -t $t $bonsai
    end
    tmux select-pane -t "$t""0.0"
    test -n "$TMUX"; and tmux switch-client -t $t; or tmux attach -t $t
end

