PROJECTS := $(wildcard projects/*)

.PHONY: setup check clean distclean

setup:
	tools/setup.sh

check:
	tests/hooks.sh
	for p in $(PROJECTS); do $(MAKE) -C $$p check || exit 1; done

# Build output only.
clean:
	rm -rf $(addsuffix /build,$(PROJECTS)) $(addsuffix /lean/.lake,$(PROJECTS))

# Also removes the whole toolchain; `make setup` brings it back.
distclean: clean
	rm -rf .tools
