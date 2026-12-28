#!/usr/bin/env bash
#
# Compares the options and variables in the code of git-quick-stats with the help,
# README, man page and tests. Prints the differences, exits with 1 if there are any.

set -o nounset
export LC_ALL=C

cd "$(dirname "$0")/../../.." || exit 2
script="git-quick-stats"
found=0

# report <problem>: prints the problem for each line of stdin
report() {
    local item
    while read -r item; do
        [[ -n "$item" ]] || continue
        printf '%-34s %s\n' "$item" "$1"
        found=1
    done
}

# compare <where> <items in the code> <items in the document>
compare() {
    report "is missing in $1" < <(comm -23 <(echo "$2") <(echo "$3"))
    report "is only in $1" < <(comm -13 <(echo "$2") <(echo "$3"))
}

# options: prints the long options from lines such as "-h, -?, --help"
options() {
    grep -E '^ *-[A-Za-z-]' | grep -oE -e '--[a-z][a-z-]+' | sort -u
}

variables() {
    grep -oE '_(GIT|MENU)_[A-Z_]+' | sort -u
}

help_text="$(sed -n '/^function usage()/,/^}/p' "$script")"
code="$(sed '/^function usage()/,/^}/d' "$script" | grep -v '^ *#')"
man_page="$(sed -e 's/\\f[BRI]//g' -e 's/\\-/-/g' git-quick-stats.1)"

code_options="$(sed -n '/^    case "\$1" in/,/^    esac/p' "$script" | tr '|)' '  ' | options)"
compare "the help" "$code_options" "$(options <<< "$help_text")"
compare "README.md" "$code_options" "$(sed -n '/^GENERATE OPTIONS/,/^```/p' README.md | options)"
compare "the man page" "$code_options" "$(options <<< "$man_page")"

report "has no test" < <(
    while read -r option; do
        grep -qE -e "src $option([^a-z-]|\$)" tests/commands_test.sh tests/stats_test.sh || echo "$option"
    done <<< "$code_options")

code_variables="$(variables <<< "$code" | grep -vx '_GIT_')"
compare "the help" "$code_variables" "$(variables <<< "$help_text")"
compare "README.md" "$code_variables" "$(variables < README.md)"
compare "the man page" "$code_variables" "$(variables <<< "$man_page")"

menu="$(sed -n '/^function showMenu()/,/^}/p' "$script" | sed -n 's/.*{NUMS} *\([0-9][0-9]*\)).*/\1/p' | sort)"
actions="$(sed -n '/^        case "\${opt}" in/,/^        esac/p' "$script" | sed -n 's/^ *\([0-9][0-9]*\)) .*/\1/p' | sort)"
compare "the menu" "$actions" "$menu"

exit "$found"
