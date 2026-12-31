#!/usr/bin/env bash
# Gets this repository and starts ./zrzur install:
#   curl -fsSL https://raw.githubusercontent.com/zrzur/self-hosted/main/install.sh | bash
# With options:  ... | bash -s -- --domain chat.example.com
# ZRZUR_DIR: where to put it (default: ~/zrzur). ZRZUR_REF: a branch or a release tag.
set -eu

main() {
    dir=${ZRZUR_DIR:-$HOME/zrzur}
    ref=${ZRZUR_REF:-main}
    from=${ZRZUR_FROM:-https://github.com/zrzur/self-hosted.git}

    if ! command -v git >/dev/null 2>&1; then
        echo "Git is missing; it gets Zrzur and its updates." >&2
        echo "  Debian and Ubuntu: sudo apt install git    Fedora: sudo dnf install git" >&2
        echo "  Windows: https://git-scm.com (then run this in Git Bash)" >&2
        exit 1
    fi
    if ! command -v docker >/dev/null 2>&1; then
        echo "Docker is not installed." >&2
        echo "  Linux: https://docs.docker.com/engine/install/" >&2
        echo "  Windows and macOS: https://docs.docker.com/desktop/" >&2
        echo "Then run this again." >&2
        exit 1
    fi

    if [ -f "$dir/zrzur" ]; then
        echo "Zrzur is already in $dir."
    elif [ -e "$dir" ] && [ -n "$(ls -A "$dir")" ]; then
        echo "$dir exists and holds something else. Choose another folder: ZRZUR_DIR=~/my-zrzur" >&2
        exit 1
    else
        echo "Getting Zrzur into $dir"
        git clone --quiet --branch "$ref" "$from" "$dir"
    fi
    # other accounts on this machine have no business in here
    chmod 700 "$dir" 2>/dev/null || true
    cd "$dir"
    # in "curl ... | bash" the keyboard is not stdin
    if [ ! -t 0 ] && (exec < /dev/tty) 2>/dev/null; then
        exec bash ./zrzur install "$@" < /dev/tty
    fi
    exec bash ./zrzur install "$@"
}

main "$@"
