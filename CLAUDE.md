# git-quick-stats

One bash script, `git-quick-stats`, that prints statistics of the git repository
in the current directory. It has an interactive menu and command-line options,
and it is configured by `_GIT_*` environment variables.

## Commands

- `make test` runs `tests/commands_test.sh` (help text, options) and
  `tests/stats_test.sh` (exact numbers).
- `.claude/skills/test-portable/run.sh` runs the same tests with other versions
  of bash, awk and date. Run it after a change of the script.
- `.claude/skills/add-option/check-options.sh` compares the options in the code
  with the help, README, man page and tests.

## Portability

The script has to work with bash 3.2 and BSD tools (macOS, FreeBSD), mawk
(Debian, Ubuntu) and BusyBox (the Docker image).

- bash: no `declare -A`, `mapfile`, `${var,,}` or `local -n`.
- awk: no arrays of arrays, `gensub`, `strftime`, `asort` or `length(array)`.
- sed and grep: no `\t`, `\w`, `\b`, `-P` or `sed -i`. The JSON export still needs
  GNU sed.
- date: call `$_DATE_CMD`, never `date`. GNU date is `gdate` on macOS and FreeBSD.

## Reading the git log

Mistakes here print wrong numbers without any error.

- Pass `--use-mailmap $_merges "$_since" "$_until" $_log_options $_pathspec` and
  `-c log.showSignature=false`, so that the user's settings apply.
- Always set `--format`. The default one depends on the user's git config.
- Do not print the commit message if you only count something. A message can look
  like a date, an author or stats.
- `_GIT_LOG_OPTIONS` can add patches or file names to the output. Accept only
  lines with the expected format.
- Do not use `git shortlog` without a revision. It reads stdin if there is no
  terminal.
- `--author` is a regular expression that matches a part of the name or email. To
  find one person, compare whole values in awk.
- Apply `_GIT_IGNORE_AUTHORS` with `filterIgnoredRows` after the stats are grouped
  by author. If you remove lines from the log, the rest of the commit is counted
  for the previous author.
- Names, file names, branches and tags come from other people. Do not pass them to
  `eval`, or to a command in awk `getline` and `system`.
- Send each text from git that is printed through `printable`, right after
  `git log`. It replaces escape sequences for the terminal. Print the text with
  `printf '%s\n'`, not with `echo -e`.
- Read the log once and group it in awk, not once per author or day.

Use the existing helpers: `authorStats`, `contributorsSince`,
`commitsByDatePart`, `filterIgnoredRows`, `printable`.

## Tests

- A fix of a wrong number needs a test in `tests/stats_test.sh` that fails without
  the fix. Use a repository with fixed authors and dates, not the history of this
  one.
- `assert` runs its first argument with an unquoted `eval`, so newlines in the
  command become spaces.
- The help text is copied in `tests/commands_test.sh` and has to match exactly.
- The script exits if `TERM` is not set.
