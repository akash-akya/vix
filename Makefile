# Silence directory change messages
MAKEFLAGS += --no-print-directory

# Default target
all: compile

# Main compilation target
compile:
ifdef ERTS_INCLUDE_DIR
	@$(MAKE) -C c_src all
else
	@mix compile
endif

# Mix compilation (called by elixir_make)
calling_from_make:
	mix compile

# Clean targets
clean:
ifdef ERTS_INCLUDE_DIR
	@$(MAKE) -C c_src clean
else
	@mix clean
endif

clean_precompiled_libvips deep_clean:
ifdef MIX_APP_PATH
	@$(MAKE) -C c_src clean_precompiled_libvips
else
	@mix deep_clean
endif

# Development targets
test:
	mix test

sanitize: export MIX_ENV = test
sanitize: export MIX_BUILD_PATH = $(CURDIR)/_build/sanitizers/test
sanitize: export VIX_COMPILATION_MODE = PRECOMPILED_LIBVIPS
sanitize: export CC = gcc
sanitize: export CFLAGS = -g -fno-omit-frame-pointer -fsanitize=address,undefined -fno-sanitize-recover=all
sanitize: export LDFLAGS = -fsanitize=address,undefined
sanitize: app = $(MIX_BUILD_PATH)/lib/vix
sanitize:
ifneq ($(wildcard _build/test/lib/vix/vix_build/*.tar.gz),)
	@mkdir -p "$(app)/vix_build"
	@cp -u _build/test/lib/vix/vix_build/*.tar.gz "$(app)/vix_build/"
endif
	mix compile.elixir_make
	@# Preload the NIF's ASan runtime before the BEAM. Ignore VM-wide leak reports.
	@asan=$$(readelf -d "$(app)/priv/vix.so" | grep -o 'libasan\.so\.[0-9]*'); \
	LD_PRELOAD="$${asan:?Missing ASan runtime}" ASAN_OPTIONS=detect_leaks=0 mix test $${TEST:+"$$TEST"}

format:
	mix format

lint:
	mix credo

dialyxir:
	mix dialyxir

dialyz: dialyxir

debug:
	@$(MAKE) -C c_src debug

# Help target
help:
	@echo "Available targets:"
	@echo "  all/compile           - Build the project"
	@echo "  clean                 - Clean build artifacts"
	@echo "  clean_precompiled_libvips - Clean precompiled libvips"
	@echo "  deep_clean            - Full clean including precompiled libs"
	@echo "  test                  - Run tests"
	@echo "  sanitize              - Run tests with ASan and UBSan on Linux (TEST=path optional)"
	@echo "  format                - Format Elixir code"
	@echo "  lint                  - Run Credo linter"
	@echo "  dialyxir/dialyz       - Run Dialyzer type checking"
	@echo "  debug                 - Show native build configuration"
	@echo "  help                  - Show this help"

.PHONY: all compile clean clean_precompiled_libvips deep_clean calling_from_make test sanitize format lint dialyxir dialyz debug help
