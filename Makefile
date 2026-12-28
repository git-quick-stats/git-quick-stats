PREFIX ?= /usr/local
_INSTDIR ?= $(DESTDIR)$(PREFIX)
BINDIR ?= $(_INSTDIR)/bin
MANDIR ?= $(_INSTDIR)/share/man
REPO_URL = https://raw.githubusercontent.com/git-quick-stats/git-quick-stats/master
DOWNLOAD = curl -fsSL --proto '=https'
TASK_DONE = echo -e "\n✓ $@ done\n"
SHELL := $(shell which bash)

.PHONY: test

all:
	@echo "Usage:"
	@echo "  make install"
	@echo "  make reinstall"
	@echo "  make uninstall"
	@echo "  make test"

help:
	$(MAKE) all
	@$(TASK_DONE)

install:
	install -d -m 0755 $(BINDIR)
	install -m 0755 git-quick-stats $(BINDIR)/git-quick-stats
	$(MAKE) man
	@$(TASK_DONE)

uninstall:
	rm -f $(BINDIR)/git-quick-stats
	rm -f $(MANDIR)/man1/git-quick-stats.1
	@$(TASK_DONE)

# Change the files only if both downloads succeed. Without -f, curl would return
# an error page of the server and it would be installed as the script. The shell
# removes newlines at the end of the output, the added x keeps the files exact.
reinstall:
	@script="$$($(DOWNLOAD) $(REPO_URL)/git-quick-stats && echo x)" && \
	page="$$($(DOWNLOAD) $(REPO_URL)/git-quick-stats.1 && echo x)" && \
	printf '%s' "$${script%x}" > git-quick-stats && \
	printf '%s' "$${page%x}" > git-quick-stats.1
	$(MAKE) install
	@$(TASK_DONE)

man:
	install -d -m 0755 $(MANDIR)/man1/
	install -m 0644 git-quick-stats.1 $(MANDIR)/man1/

test:
	tests/commands_test.sh
	tests/stats_test.sh
	@$(TASK_DONE)
