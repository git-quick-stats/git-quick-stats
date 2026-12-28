---
name: add-option
description: Add, rename or remove a command-line option, a menu item or a _GIT_* variable of git-quick-stats. Use it for any new statistic too, because an option has to be changed in several places that easily get out of sync.
---

# Add or change an option

1. Run `.claude/skills/add-option/check-options.sh` and keep the output. It may
   already list older problems.
2. Pick a free short option. Follow the names of the similar long options:
   `--commits-by-…`, `--…-by-author`.
3. Change all of these places:

   | File | Place |
   |---|---|
   | `git-quick-stats` | the function, with a `DESC` / `ARGS` / `OUTS` header like the others |
   | | `usage()` |
   | | `showMenu()` |
   | | `case "$1"` for the options |
   | | `case "${opt}"` for the menu |
   | `README.md` | "Command-line arguments", and a section for a new variable |
   | `git-quick-stats.1` | the option or the variable; escape `-` as `\-` |
   | `tests/commands_test.sh` | the copy of the help text, and `assert_success` for the option |
   | `tests/stats_test.sh` | exact numbers, also for an author or a period without commits |

4. If you insert an item in the middle of the menu, renumber the following items in
   `showMenu()` and in `case "${opt}"`. People remember the numbers, so prefer the
   end of the menu.
5. If the option asks for a value, read it from a `_GIT_*` variable first, so that
   it works without a terminal. See `--changelogs-by-author`.
6. A function called from the menu must not end the script. If it can return an
   error, call it with `|| true` in `case "${opt}"`.
7. Run `check-options.sh` again. It must not list anything new.
8. Run `make test`, then the `test-portable` skill.

For a removed or renamed option, tell the user that it breaks scripts of other
people, and ask whether to keep the old name as an alias.
