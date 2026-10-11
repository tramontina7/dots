if status is-interactive
# Commands to run in interactive sessions can go here

fastfetch

alias gs='git status'
alias la='ls -la'

function __fish_prepend_sudo
    set -l cmd (commandline)
    if test -z "$cmd"
        commandline -r "sudo $history[1]"
    else
        commandline -r "sudo $cmd"
    end
end
bind \e\e __fish_prepend_sudo


end

