#!/usr/bin/env bash

# Verify the numbers in the stats, not only that the commands run. The tests
# create their own repositories with fixed authors and dates in a temporary
# directory, so the result does not depend on the history of this repository.

top="$(cd "$(dirname "$0")/.." && pwd -P)"
src="${QUICK_STATS:-$top/git-quick-stats}"

. "$top/tests/assert.sh" -v

# Do not let the user's environment change the results
unset "${!_GIT_@}" _MENU_THEME
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export TZ=UTC LC_ALL=C TERM=xterm-256color

tmp="$(mktemp -d)"
trap 'status=$?; rm -rf "$tmp"; (exit $status); _assert_cleanup' EXIT

if date --version >/dev/null 2>&1; then
    gnu_date="$(command -v date)"
else
    gnu_date="$(command -v gdate)"
fi

# new_repo <name>: creates an empty repository and enters it
new_repo() {
    git init -q "$tmp/$1"
    cd "$tmp/$1" || exit 1
    git symbolic-ref HEAD refs/heads/main
    git config user.name "Ann"
    git config user.email "ann@example.org"
}

# commit <name> <email> <date> <message> [lines to add]
commit() {
    local i
    for (( i = 0; i < ${5:-1}; i++ )); do echo "line" >> file.txt; done
    git add file.txt
    GIT_AUTHOR_NAME="$1" GIT_AUTHOR_EMAIL="$2" GIT_AUTHOR_DATE="$3" \
    GIT_COMMITTER_NAME="$1" GIT_COMMITTER_EMAIL="$2" GIT_COMMITTER_DATE="$3" \
        git commit -q --allow-empty -m "$4"
}

# bars: reads a bar graph, prints label=count of the rows which are not zero
bars() {
    awk -F'\t' '$4 ~ /^\|/ && $3 > 0 { printf "%s%s=%s", sep, $2, $3; sep = " " }'
}

# stats_of <author>: prints commits, insertions, deletions and files from -T
stats_of() {
    awk -v author="$1" '
        /^\t [^ ]/ { found = ($0 == "\t " author ":") }
        found && /commits:|insertions:|deletions:|files:/ { printf "%s%s", sep, $2; sep = " " }'
}

# authors: prints names of the authors from -T in the order of the output
authors() {
    awk '/^\t .* <.*>:$/ { sub(/^\t /, ""); sub(/ <.*/, ""); printf "%s%s", sep, $0; sep = " " }'
}

################################################################################
# Repository with a fixed history: 2 commits in January, 1 in March, 1 in May
# and 1 in August. The messages contain texts that look like stats and dates.
################################################################################
new_repo fixed
commit "Joann"    "joann@example.org" "2024-01-10T10:00:00Z" "init"
commit "Bob, Jr." "bob@example.org"   "2024-03-11T11:00:00Z" "Meeting on Fri Feb 9 05:30 at 7 06:45" 2
commit "Bot"      "bot@example.org"   "2024-05-12T12:00:00Z" "bump" 4
commit "Joann"    "joann@example.org" "2024-08-13T13:00:00Z" "squash

 7 files changed, 100000 insertions(+), 5 deletions(-)
7 files changed, 100000 insertions(+), 5 deletions(-)" 8
commit "Ann"      "ann@example.org"   "2025-01-15T14:00:00Z" "first of Ann" 16

# The graphs work without a terminal and ignore the commit messages
assert "$src --commits-by-month </dev/null | bars" "Jan=2 Mar=1 May=1 Aug=1"
assert "$src --commits-by-weekday </dev/null | bars" "Mon=1 Tue=1 Wed=2 Sun=1"
assert "$src --commits-by-hour </dev/null | bars" "10=1 11=1 12=1 13=1 14=1"
assert "_GIT_AUTHOR=Bot $src --commits-by-author-by-weekday </dev/null | bars" "Sun=1"
assert "_GIT_AUTHOR=Bot $src --commits-by-author-by-hour </dev/null | bars" "12=1"

# All the rows are present and in order, even if there are no commits
assert "$src --commits-by-month </dev/null | awk -F'\t' '\$4 ~ /^\|/ { printf \$2 }'" "JanFebMarAprMayJunJulAugSepOctNovDec"
assert "$src --commits-by-weekday </dev/null | awk -F'\t' '\$4 ~ /^\|/ { printf \$2 }'" "MonTueWedThuFriSatSun"
assert "$src --commits-by-hour </dev/null | grep -c '|'" "24"

# Both limits apply if they are in the same year
in_2024="_GIT_SINCE='2024-02-01 00:00:00' _GIT_UNTIL='2024-06-01 00:00:00'"
assert "$in_2024 $src --commits-by-year | bars" "2024=2"
assert "_GIT_SINCE='2024-02-01 00:00:00' _GIT_UNTIL='2025-01-01 00:00:00' $src --commits-by-year | bars" "2024=3"
assert "_GIT_UNTIL='2025-12-31 00:00:00' $src --commits-by-year | bars" "2024=4 2025=1"

# Stats in a commit message are not counted
assert "$src --detailed-git-stats | stats_of 'Joann <joann@example.org>'" "2 9 0 2"
assert "$src --detailed-git-stats | stats_of 'total'" "5 31 0 5"
assert "_GIT_LOG_OPTIONS=-p $src --detailed-git-stats | stats_of 'total'" "5 31 0 5"

# A period without commits has no authors
assert "_GIT_SINCE='2030-01-01' _GIT_UNTIL='2030-01-02' $src --detailed-git-stats | grep -c ':$'" "2"

# The sort option applies to the numbers
assert "_GIT_SORT_BY=insertions-desc $src --detailed-git-stats | authors" "Ann Joann Bot Bob, Jr."
assert "_GIT_SORT_BY=name-asc $src --detailed-git-stats | authors" "Ann Bob, Jr. Bot Joann"

# The ignored authors are matched by name and email, not by numbers and dates
assert "_GIT_IGNORE_AUTHORS=Bot $src --detailed-git-stats | stats_of 'total'" "4 27 0 4"
assert "_GIT_IGNORE_AUTHORS='(Jan|2024|bob@)' $src --detailed-git-stats | stats_of 'total'" "4 29 0 4"

################################################################################
# CSV
################################################################################
csv_header="author,insertions,insertions_per,deletions,deletions_per,files,files_per,commits,commits_per,lines_changed,lines_changed_per"

assert "_GIT_BRANCH=main $src --csv-output-by-branch" "$csv_header
Ann <ann@example.org>,16,52%,0,0%,1,20%,1,20%,16,52%
\"Bob, Jr. <bob@example.org>\",2,6%,0,0%,1,20%,1,20%,2,6%
Bot <bot@example.org>,4,13%,0,0%,1,20%,1,20%,4,13%
Joann <joann@example.org>,9,29%,0,0%,2,40%,2,40%,9,29%"

# Commits of an ignored author are not assigned to somebody else
assert "_GIT_IGNORE_AUTHORS=Bot _GIT_BRANCH=main $src --csv-output-by-branch" "$csv_header
Ann <ann@example.org>,16,59%,0,0%,1,25%,1,25%,16,59%
\"Bob, Jr. <bob@example.org>\",2,7%,0,0%,1,25%,1,25%,2,7%
Joann <joann@example.org>,9,33%,0,0%,2,50%,2,50%,9,33%"

# A branch that does not exist is an error, there are no stats of another branch
assert "_GIT_BRANCH=nope $src --csv-output-by-branch" ""
assert "_GIT_BRANCH=nope $src --csv-output-by-branch 2>&1" "Branch nope does not exist."
assert_raises "_GIT_BRANCH=nope $src --csv-output-by-branch" 1

################################################################################
# New contributors
################################################################################
# ann@example.org is a part of joann@example.org, who has older commits
since="$src --new-contributors <<< 2024-04-01 | sed 1,2d"
assert "$since" "ann@example.org\nbot@example.org"
assert "_GIT_IGNORE_AUTHORS=Bot $since" "ann@example.org"
assert "_GIT_IGNORE_AUTHORS='^17' $since" "ann@example.org\nbot@example.org"

git tag v1 "$(git rev-list --reverse HEAD | sed -n 4p)"
assert "_GIT_TAG=v1 $src --new-contributors-since-tag | sed 1,2d" "ann@example.org"

################################################################################
# Changed lines
################################################################################
# The same commits as above add 1, 2, 4, 8 and 16 lines
assert "$src --lines-per-day </dev/null | bars" "2024-01-10=1 2024-03-11=2 2024-05-12=4 2024-08-13=8 2025-01-15=16"
assert "$src --lines-by-month </dev/null | bars" "Jan=17 Mar=2 May=4 Aug=8"
assert "$src --lines-by-year </dev/null | bars" "2024=15 2025=16"
assert "$src --lines-by-weekday </dev/null | bars" "Mon=2 Tue=8 Wed=17 Sun=4"
assert "$src --lines-by-hour </dev/null | bars" "10=1 11=2 12=4 13=8 14=16"

# Months without a change are present, a period without commits has no rows
assert "$src --lines-by-month </dev/null | grep -c '|'" "12"
assert "_GIT_SINCE='2030-01-01' _GIT_UNTIL='2030-01-02' $src --lines-by-month </dev/null | grep -c '|'" "0"

# The submenu shows more graphs in a row, then it goes back to the main menu
assert "printf '26\n2\n3\n\n\n' | $src | bars" "Jan=17 Mar=2 May=4 Aug=8 2024=15 2025=16"
assert "printf '26\n9\n\n\n' | $src | grep -c 'Pick an option from the menu'" "1"
assert "printf '26\n1\n\n\n' | $src | grep -c 'press Enter to exit'" "2"

# The settings of the user apply
assert "_GIT_LOG_OPTIONS=-p $src --lines-by-year </dev/null | bars" "2024=15 2025=16"
assert "_GIT_IGNORE_AUTHORS=Bot $src --lines-by-month </dev/null | bars" "Jan=17 Mar=2 Aug=8"
assert "_GIT_PATHSPEC=':!file.txt' $src --lines-by-month </dev/null | grep -c '|'" "0"

# Deletions are counted too, and a patch can contain a text that looks like stats
new_repo changed-lines
printf 'a\n9 files changed, 500 insertions(+)\nb\n' > file.txt
commit "Ann" "ann@example.org" "2024-01-10T10:00:00Z" "init" 0
printf 'c\n9 files changed, 500 insertions(+)\n' > file.txt
commit "Ann" "ann@example.org" "2024-02-10T10:00:00Z" "change" 0
assert "_GIT_LOG_OPTIONS=-p $src --lines-by-month </dev/null | bars" "Jan=3 Feb=3"
# This option adds the same line of stats once more
assert "_GIT_LOG_OPTIONS=--stat $src --lines-by-month </dev/null | bars" "Jan=3 Feb=3"

################################################################################
# Unusual authors and commits
################################################################################
new_repo unusual
commit 'Joe "JJ" | ACME' "joe@example.org" "2024-01-10T10:00:00Z" "init" 3
assert "$src --detailed-git-stats | stats_of 'Joe \"JJ\" | ACME <joe@example.org>'" "1 3 0 1"
assert "_GIT_BRANCH=main $src --csv-output-by-branch | sed 1d" \
    '"Joe ""JJ"" | ACME <joe@example.org>",3,100%,0,0%,1,100%,1,100%,3,100%'

# All the columns are present even if nothing has changed
new_repo empty-commit
GIT_AUTHOR_DATE="2024-01-10T10:00:00Z" GIT_COMMITTER_DATE="2024-01-10T10:00:00Z" \
    git commit -q --allow-empty -m "init"
assert "_GIT_BRANCH=main $src --csv-output-by-branch | sed 1d" \
    "Ann <ann@example.org>,0,0%,0,0%,0,0%,1,100%,0,0%"

################################################################################
# Commits which change only the excluded files are not in the graphs
################################################################################
new_repo pathspec
mkdir vendor
commit "Ann" "ann@example.org" "2024-01-10T10:00:00Z" "init"
echo "1" > vendor/lib.txt && git add vendor
commit "Bob" "bob@example.org" "2025-03-11T11:00:00Z" "only vendor" 0
echo "2" > vendor/lib.txt && git add vendor
commit "Bob" "bob@example.org" "2025-04-10T12:00:00Z" "both"

exclude="_GIT_PATHSPEC=':!vendor'"
assert "$exclude $src --commits-by-month </dev/null | bars" "Jan=1 Apr=1"
assert "$exclude $src --commits-by-year </dev/null | bars" "2024=1 2025=1"
assert "$exclude $src --commits-by-weekday </dev/null | bars" "Wed=1 Thu=1"
assert "$exclude $src --commits-by-hour </dev/null | bars" "10=1 12=1"
assert "$exclude _GIT_AUTHOR=Bob $src --commits-by-author-by-weekday </dev/null | bars" "Thu=1"
assert "$exclude _GIT_AUTHOR=Bob $src --commits-by-author-by-hour </dev/null | bars" "12=1"

# A directory can be the only one in the graphs, all commits are there by default
assert "_GIT_PATHSPEC=vendor $src --commits-by-year </dev/null | bars" "2025=2"
assert "$src --commits-by-month </dev/null | bars" "Jan=1 Mar=1 Apr=1"
assert "$src --commits-by-year </dev/null | bars" "2024=1 2025=2"

################################################################################
# Repositories from somebody else. Their content must not run commands, become
# an option of git or change files outside of the output.
################################################################################
new_repo untrusted-content
echo '";touch${IFS}executed;"' > content.txt
echo "text" > '$(touch${IFS}executed)'
git add .
commit "Eve" "eve@example.org" "2024-01-10T10:00:00Z" "init"

# January 10 is Wednesday. The options add the content and the file names to
# the log, they are neither executed nor counted.
calendar="_GIT_AUTHOR=Eve $src --commits-calendar-by-author | grep -F '░'"
calendar_expected="Wed   ░░░ ... ... ... ... ... ... ... ... ... ... ...
Legend: ... = 0   ░░░ = 1–9   ▒▒▒ = 10–19   ▓▓▓ = 20+ commits"
for option in "" "-p --submodule=log" "--stat" "--name-only"; do
    assert "_GIT_LOG_OPTIONS='$option' $calendar" "$calendar_expected"
    assert_raises "test -e executed" 1
    rm -f executed
done

# Git refuses to create these names, but it accepts them from a remote
new_repo untrusted-refs
commit "Ann" "ann@example.org" "2024-01-10T10:00:00Z" "init"
git tag main
commit "Eve" "eve@example.org" "2024-02-10T10:00:00Z" "second"
git update-ref "refs/tags/--output=victim" HEAD
git update-ref "refs/heads/--output=victim" HEAD
echo "original" > victim

assert "_GIT_TAG=--output=victim $src --new-contributors-since-tag | sed 1,2d" "eve@example.org"
assert "cat victim" "original"
assert "_GIT_BRANCH=--output=victim $src --csv-output-by-branch | wc -l | tr -d ' '" "3"
assert "cat victim" "original"
assert "_GIT_BRANCH=--output=victim $src --git-stats-by-branch | stats_of 'total'" "2 2 0 2"
assert "cat victim" "original"

# An option is not a tag
assert "_GIT_TAG=--all $src --new-contributors-since-tag" "Error: Tag '--all' does not exist."
assert_raises "_GIT_TAG=--all $src --new-contributors-since-tag" 1

# There is a tag with the same name on the first commit
assert "_GIT_BRANCH=main $src --git-stats-by-branch | stats_of 'total'" "2 2 0 2"

# The encoding and the refs are escaped like the rest of JSON
new_repo untrusted-json
git config i18n.commitEncoding 'x", "commit": "forged'
commit "Eve" "eve@example.org" "2024-01-10T10:00:00Z" "init"
git tag 'v"1'
mkdir "$tmp/json"
json="$src --json-output <<< '$tmp/json'"
assert_success "$json"
# The conversion to JSON depends on GNU sed
if sed --version >/dev/null 2>&1; then
    assert "grep '\"encoding\"' '$tmp/json/output.json'" '  "encoding": "x\\", \\"commit\\": \\"forged",'
    assert "grep '\"refs\"' '$tmp/json/output.json'" '  "refs": "HEAD -> main, tag: v\\"1",'
fi

# An existing file is replaced, but not a file behind a link
echo "old" > "$tmp/json/output.json"
assert_success "$json"
assert "head -n 1 '$tmp/json/output.json'" "["
echo "original" > "$tmp/victim"
ln -sf ../victim "$tmp/json/output.json"
assert_raises "$json" 1
assert "cat '$tmp/victim'" "original"
# The menu stays open after the error
assert_success "printf '%s\\n' 7 '$tmp/json' '' | $src"
assert "cat '$tmp/victim'" "original"

# The helpers in assert.sh get such names too, commands_test.sh runs them on the
# history of this repository
new_repo untrusted-author
commit "x';touch executed;echo 'y" "eve@example.org" "2024-01-10T10:00:00Z" "init"
author="git log --format=%an"
assert_contains "$src --suggest-reviewers" "x';touch executed;echo 'y"
assert_startswith "$author" "x';touch"
assert_endswith "$author" ";echo 'y"
assert_raises "test -e executed" 1
commit "Conan O'Brien" "conan@example.org" "2024-01-11T10:00:00Z" "second"
assert_contains "$src --suggest-reviewers" "Suggested code reviewers" "1 Conan O'Brien"

# The helpers notice a wrong output. The subshell keeps the failures out of the
# result of these tests.
failures="(DEBUG=; tests_failed=0; assert_contains 'echo text' ex other; assert_startswith 'echo text' ext; assert_endswith 'echo text' tex; echo \$tests_failed)"
assert "$failures" "3"

################################################################################
# My daily stats. The dates have to be relative to the current day.
################################################################################
today="$("$gnu_date" "+%Y-%m-%d")"
yesterday="$("$gnu_date" -d "yesterday" "+%Y-%m-%d")"

# daily_fixture: 1 old commit, 2 commits from yesterday and 3 from today, 1 of
# which is from Ann
daily_fixture() {
    commit "Ann"   "ann@example.org"   "2024-01-10T10:00:00Z" "old"
    commit "Ann"   "ann@example.org"   "${yesterday}T00:00:01Z" "yesterday"
    commit "Ann"   "ann@example.org"   "${yesterday}T00:00:02Z" "yesterday"
    commit "Joann" "joann@example.org" "${today}T00:00:00Z" "today"
    commit "Joann" "joann@example.org" "${today}T00:00:00Z" "today"
    commit "Ann"   "ann@example.org"   "${today}T00:00:00Z" "today" 5
}
my_commits="$src --my-daily-stats | awk '/commits:/ { print \$2; exit }'"
my_insertions="$src --my-daily-stats | awk '/insertions:/ { print \$2; exit }'"
comparison="$src --my-daily-stats | grep -A 1 'repo comparison' | tr -s '\t ' ' '"
comparison_expected=" repo comparison ($yesterday -> $today):\n commits: 2 -> 3 (delta: 1)"

new_repo daily
daily_fixture
assert "$my_commits" "1"
assert "$my_insertions" "5"
assert "$comparison" "$comparison_expected"

# Special characters in the name are not a regular expression
git config user.name "A.n"
assert "$my_commits" "0"
git config user.name "Ann"

# macOS and FreeBSD have GNU date as gdate, their date does not know these options
mkdir "$tmp/bsd"
cat > "$tmp/bsd/date" <<SH
#!/bin/sh
for arg; do
    case "\$arg" in --version|-d) echo "date: illegal option" >&2; exit 1;; esac
done
exec "$gnu_date" "\$@"
SH
printf '#!/bin/sh\nexec "%s" "$@"\n' "$gnu_date" > "$tmp/bsd/gdate"
chmod +x "$tmp/bsd/date" "$tmp/bsd/gdate"
assert "PATH='$tmp/bsd:$PATH' $comparison" "$comparison_expected"
assert "PATH='$tmp/bsd:$PATH' $src --my-daily-stats 2>&1 | grep -c 'illegal option'" "0"

# Commit ids are longer in SHA-256 repositories
if git init -q --object-format=sha256 "$tmp/sha256" 2>/dev/null; then
    new_repo sha256
    daily_fixture
    assert "$comparison" "$comparison_expected"
fi

################################################################################
# Control characters. A name or a message from somebody else must not control the
# terminal or add a row to CSV, there is ? instead of them.
################################################################################
new_repo control-characters
esc=$'\033'
c1=$'\302\233' # the same as ESC [ in terminals with UTF-8
printf '%s\n' "a b ${esc}[2J" "${esc}[2J" > content.txt
git add content.txt
commit "Eve${esc}[2J ${c1}2J" "eve@example.org" "${today}T00:00:00Z" "raw ${esc}]0;title"$'\a'" ${c1}2J"
commit 'Lit\033[2J\nEve' "lit@example.org" "${today}T00:00:00Z" 'text \033]0;title\007'
commit "=1+1"$'\r'"Bob ° Žluť" "bob@example.org" "${today}T00:00:00Z" "last"
git tag v1

# control_characters: prints how many control characters are in the input
control_characters() {
    LC_ALL=C sed $'s/\302[\200-\237]/\001/g' | tr -cd '\001-\010\013-\037\177' | wc -c | tr -d ' '
}
assert "git log --format='%an %s' | control_characters" "6"

settings="_GIT_BRANCH=main _GIT_TAG=v1 _GIT_AUTHOR=\"Eve\$esc\""
for option in -T -R -c -L -S -V -b -D -C -n -N -a -d -m -Y -w -W -o -A -z -Z -k -r; do
    assert "$settings $src $option | control_characters" "0" "2024-01-01"
done
# The user can add the content of the files or colors to the log
for option in -T -c -S -V -b -C -n -a -d -z -r; do
    assert "_GIT_LOG_OPTIONS='-p --color' $settings $src $option | control_characters" "0" "2024-01-01"
done

# Everything else is printed as it is, a backslash has no special meaning
assert "$src --contributors | sed 1,2d | cut -f2" "=1+1?Bob ° Žluť\nEve?[2J ?2J\nLit\\\\033[2J\\\\nEve"
assert "$src --changelogs | sed -n '/ \* /p' | sort" " * last (=1+1?Bob ° Žluť)
 * raw ?]0;title? ?2J (Eve?[2J ?2J)
 * text \\\\033]0;title\\\\007 (Lit\\\\033[2J\\\\nEve)"
assert "$src --my-daily-stats | grep -cF 'Lit\\033[2J\\nEve'" "1"
assert "_GIT_AUTHOR='Lit\\\\' $src --changelogs-by-author | head -n 1" "Git changelogs for author 'Lit\\\\\\\\':"
assert "$settings $src --csv-output-by-branch | sed 1d | cut -d, -f1" "=1+1?Bob ° Žluť <bob@example.org>
Eve?[2J ?2J <eve@example.org>
Lit\\\\033[2J\\\\nEve <lit@example.org>"

################################################################################
# Heatmap: N commits in the Nth hour of yesterday have the color from the legend
################################################################################
new_repo heatmap
midnight="$("$gnu_date" -d "$yesterday" +%s)"
for hour in 1 2 3 4 5 6 7 8 9 10 11; do
    for (( i = 0; i < hour; i++ )); do
        printf 'commit refs/heads/main\ncommitter Ann <ann@example.org> %d +0000\ndata 1\nx\n' \
            "$(( midnight + hour * 3600 + i ))"
    done
done | git fast-import --quiet

# colors: prints the color code of each block, one per line
colors() {
    grep -o $'\e\\[[0-9;]*m *█' | tr -cd '0-9;\n'
}
heatmap="$(_GIT_DAYS=3 $src --commits-heatmap)"
used="$(grep -F "| $yesterday |" <<< "$heatmap" | colors | paste -sd' ' -)"
# The legend has a common color for 7-8 and for 9-10 commits
legend="$(sed '1,/Legend/d' <<< "$heatmap" | colors | sed -e 7p -e 8p | paste -sd' ' -)"
assert "wc -w <<< '$used' | tr -d ' '" "11"
assert "echo '$used'" "$legend"

################################################################################
# Commits which change only the excluded files are not in the other stats
################################################################################
new_repo excluded-files
mkdir vendor
commit "Ann" "ann@example.org" "${yesterday}T05:00:00Z" "kept yesterday"
echo "1" > vendor/lib.txt && git add vendor
commit "Ann" "ann@example.org" "${yesterday}T07:00:00Z" "vendor yesterday

Co-authored-by: Bob <bob@example.org>" 0
commit "Ann" "ann@example.org" "${today}T00:00:00Z" "kept today"
echo "2" > vendor/lib.txt && git add vendor
commit "Ann" "ann@example.org" "${today}T00:00:00Z" "vendor today" 0

exclude="_GIT_PATHSPEC=':!vendor'"
per_author="$src --commits-per-author | sed 1,2d | awk '{ print \$1, \$2, \$3 }'"
assert "$per_author" "4 Ann 80.0%\n1 Bob 20.0%"
assert "$exclude $per_author" "2 Ann 100.0%"
assert "_GIT_PATHSPEC=no-such-file $per_author" ""

changelogs="$src --changelogs | grep -F '(Ann)'"
assert "$changelogs | wc -l | tr -d ' '" "4"
assert "$exclude $changelogs" " * kept today (Ann)\n * kept yesterday (Ann)"

assert "$my_commits" "2"
assert "$exclude $my_commits" "1"

hours="$src --commits-heatmap | grep -F '| $yesterday |' | grep -o '█' | wc -l | tr -d ' '"
assert "$hours" "2"
assert "$exclude $hours" "1"

################################################################################
# Heatmap with a merge commit: 2 normal commits at 5 and 6, the merge at 7
################################################################################
new_repo heatmap-merges
commit "Ann" "ann@example.org" "${yesterday}T05:00:00Z" "first"
git checkout -q -b side
commit "Ann" "ann@example.org" "${yesterday}T06:00:00Z" "second"
git checkout -q main
GIT_AUTHOR_DATE="${yesterday}T07:00:00Z" GIT_COMMITTER_DATE="${yesterday}T07:00:00Z" \
    git merge -q --no-ff -m "merge" side

assert "$hours" "2"
assert "_GIT_MERGE_VIEW=enable $hours" "3"
assert "_GIT_MERGE_VIEW=exclusive $hours" "1"

assert_end
