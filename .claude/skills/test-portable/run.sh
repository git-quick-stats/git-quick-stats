#!/usr/bin/env bash
#
# Runs the tests at once in environments which often break git-quick-stats.
# Exits with 1 if the tests fail in any of them.

set -o nounset

repo="$(cd "$(dirname "$0")/../../.." && pwd -P)" || exit 2
logs="$(mktemp -d)"
export TERM="${TERM:-xterm-256color}"
[[ "$TERM" == "dumb" ]] && TERM=xterm-256color

names=()
pids=()

# start <name> <command...>: runs the command in the background
start() {
    local name="$1"
    shift
    "$@" > "$logs/$name.log" 2>&1 < /dev/null &
    names+=("$name")
    pids+=("$!")
}

skip() {
    printf '%-12s skipped, %s\n' "$1" "$2"
}

with_mawk() {
    mkdir "$logs/bin" && ln -s "$(command -v mawk)" "$logs/bin/awk" || return 1
    PATH="$logs/bin:$PATH" make -C "$repo" test
}

# container <image> <packages> <shell commands to prepare the environment>
# The tests use a copy, because they need a repository and .git can be a link to
# a directory outside of the container.
container() {
    docker run --rm -e TERM=xterm-256color -v "$repo:/src:ro" "$1" sh -c "
        apk add --no-cache -q $2 || exit 1
        $3
        cp -r /src /work && rm -rf /work/.git && cd /work || exit 1
        bash tests/commands_test.sh; status=\$?
        bash tests/stats_test.sh && exit \$status"
}

# BSD date does not have --version and -d
macos_like='
    mkdir /mac; gnu_date=$(command -v date)
    ln -s "$(command -v nawk)" /mac/awk
    printf "#!/bin/sh\nexec $gnu_date \"\$@\"\n" > /mac/gdate
    printf "#!/bin/sh\nfor a; do case \$a in --version|-d) exit 1;; esac; done\nexec $gnu_date \"\$@\"\n" > /mac/date
    chmod +x /mac/date /mac/gdate; export PATH=/mac:$PATH'

start local make -C "$repo" test

if command -v mawk >/dev/null 2>&1; then
    start mawk with_mawk
else
    skip mawk "mawk is not installed"
fi

if docker info >/dev/null 2>&1; then
    # The same packages as in the Dockerfile
    start alpine container alpine "bash git make ncurses coreutils util-linux" ""
    start macos-like container bash:3.2 "git ncurses coreutils util-linux nawk" "$macos_like"
else
    skip alpine "Docker is not running"
    skip macos-like "Docker is not running"
fi

failed=0
for i in "${!names[@]}"; do
    log="$logs/${names[$i]}.log"
    if wait "${pids[$i]}"; then
        printf '%-12s passed: %s\n' "${names[$i]}" "$(grep -E '^all [0-9]+ tests' "$log" | cut -d' ' -f2 | paste -sd+ -) tests"
    else
        failed=1
        printf '%-12s FAILED, see %s\n' "${names[$i]}" "$log"
        # The last lines tell the reason if the tests have not even started
        if grep -q '^test #' "$log"; then
            grep -A 2 '^test #' "$log" | cut -c1-200 | head -n 15
        else
            tail -n 5 "$log"
        fi
    fi
done

[[ "$failed" -eq 0 ]] && rm -rf "$logs"
exit "$failed"
