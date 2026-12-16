# Needs agentica (the version of agentica.toml) and rg (ripgrep with PCRE2) on PATH.
AGC ?= agentica
COVERAGE_MIN := 80
SOURCES := main.agc src bench tests scripts

.PHONY: install check fmt-check test coverage coupling run bench bench-smoke

# The packages of agentica.toml, into deps/ (ignored by git, and not part of check, fmt or coverage).
install:
	$(AGC) install

check: coupling
	$(AGC) check $(SOURCES)

fmt-check:
	$(AGC) fmt --check

test:
	$(AGC) test tests scripts

# The server on 127.0.0.1:25565; options after OPTS, such as OPTS="--port 0".
run:
	$(AGC) main.agc $(OPTS)

# The benchmark of the server: a table of numbers, which no test checks; options after OPTS, such as OPTS="--runs 1".
bench:
	$(AGC) bench/bench.agc $(OPTS)

# Few players for a second: fails when a scenario does not finish or measures nothing.
bench-smoke:
	$(AGC) bench/bench.agc --smoke --runs 1

# A test run that fails, or a report that is missing or empty, fails the target; src/ files that no test loads count as
# uncovered (scripts/coverage_gate.agc).
coverage:
	rm -f coverage/lcov.info
	$(AGC) test --coverage tests scripts
	$(AGC) scripts/coverage.agc coverage/lcov.info src $(COVERAGE_MIN)

# The dependency rule of AGENTS.md. Each rule is a search that must find nothing: rg exits 1 for no match, and a match
# (0) or an error (2) fails the target. Arguments: the rule, the globs it covers, the pattern that is a violation.
define forbid
	@rg -n -P $(foreach glob,$(2),-g '$(glob)') '$(3)' . ; status=$$?; \
	if [ $$status -ne 1 ]; then echo "coupling: $(1)" >&2; exit 1; fi

endef

coupling:
	$(call forbid,an import that is not the facade of a sibling folder,src/**,^(?:import .*|\}) from "(\.\./(\w+)/(?!\2")|(\.\./){2}))
	$(call forbid,a pure context imports a sibling folder,src/protocol/** src/world/** src/players/**,^(?:import .*|\}) from "\.\./)
	$(call forbid,config imports a file that is not std,src/config.agc,^(?:import .*|\}) from "(?!std/))
	$(call forbid,app imports more than protocol and world and players,src/app/**,^(?:import .*|\}) from "\.\./(?!(protocol|world|players)/))
	$(call forbid,net imports more than app and protocol and config,src/net/**,^(?:import .*|\}) from "\.\./(?!(app|protocol)/|config"))
	$(call forbid,bench imports more than std and itself and the protocol facade and tests/support,bench/**,^(?:import .*|\}) from "(?!std/|[a-z_]+"|\.\./src/protocol/protocol"|\.\./tests/support/))
	$(call forbid,storage imports more than world,src/storage/**,^(?:import .*|\}) from "\.\./(?!world/))
	$(call forbid,a name of I/O in a pure folder,src/protocol/** src/world/** src/players/**,\b(TCP|File|Dir|Path|Actor|Channel|Task|ATS|Random)\.|Time\.now)
	$(call forbid,dock outside net,src/** !src/net/**,^(?:import .*|\}) from "pkg/dock/)
	$(call forbid,db outside storage,src/** !src/storage/**,^(?:import .*|\}) from "pkg/db/)
	$(call forbid,TCP outside net,src/app/** src/storage/**,\bTCP\.)
	$(call forbid,File or Dir or Path outside storage,src/app/** src/net/** src/config.agc,\b(File|Dir|Path)\.)
	$(call forbid,Actor or Channel or Task or ATS outside app and net,src/storage/** src/config.agc,\b(Actor|Channel|Task|ATS)\.)
	$(call forbid,extern outside the classic generator,src/** !src/world/classic.agc,^\s*extern\b)
	$(call forbid,the clock outside main,src/**,\bTime\.(now_ms|monotonic_ms))
