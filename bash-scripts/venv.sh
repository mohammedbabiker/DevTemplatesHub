autoload -Uz add-zsh-hook

_auto_venv() {
    local venv_dir=""
    if [[ -d ".venv/bin" ]]; then
        venv_dir=".venv"
    elif [[ -d "venv/bin" ]]; then
        venv_dir="venv"
    fi

    if [[ -n "$venv_dir" && "$VIRTUAL_ENV" != "$PWD/$venv_dir" ]]; then
        source "$venv_dir/bin/activate"
    elif [[ -z "$venv_dir" && -n "$VIRTUAL_ENV" ]]; then
        deactivate 2>/dev/null || true
    fi
}

add-zsh-hook chpwd _auto_venv
