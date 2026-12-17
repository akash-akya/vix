# Vix Development Guide

Repo-specific notes for native builds, precompiled libvips, CI, and releases.

## Compilation Modes

Set `VIX_COMPILATION_MODE` to override the default for the current build.

- `PRECOMPILED_LIBVIPS` is the default in `dev` and `test`. It compiles Vix
  from the current C sources against the downloaded libvips SDK.
- `PRECOMPILED_NIF_AND_LIBVIPS` is the default in other environments. Mix
  normally builds dependencies in `prod`, so applications using Vix still
  get the precompiled NIF and libvips together.
- `PLATFORM_PROVIDED_LIBVIPS` links against an existing libvips installation.
  It requires GLib 2.58 or later for atomic reference-counted boxes. On Unix,
  Vix uses `pkg-config vips`. Set `VIX_LIBVIPS_PREFIX` to select a specific
  installation.

For Windows x64 source builds, install the Visual Studio C++ Build Tools and
Windows SDK. Run Mix from an x64 Developer PowerShell with `cl` and `nmake`
on PATH. In `PLATFORM_PROVIDED_LIBVIPS` mode, set `VIX_LIBVIPS_PREFIX` to a
sharp-libvips SDK containing `lib/libvips.lib` and `lib/libvips-42.dll`. The
DLL must also export GLib and GObject symbols.

Mix keeps native build files in each environment's `lib/vix/vix_build` and
runtime files in `lib/vix/priv`. If an old checkout has a top-level `priv`
directory, move it aside and run `mix clean` once. Otherwise Mix may link
multiple environments to the same native library.

```bash
mix compile
mix test
mix clean --only test

VIX_COMPILATION_MODE=PLATFORM_PROVIDED_LIBVIPS mix test

VIX_LIBVIPS_PREFIX=/path/to/libvips/prefix \
VIX_COMPILATION_MODE=PLATFORM_PROVIDED_LIBVIPS \
mix test

make debug
make V=1 all
```

Generated paths such as `_build/`, `deps/`, `cache/`, `.libvips/`,
`toolchains/`, and `checksum.exs` should not be committed.

## Sanitizers

On Linux, install GCC, binutils and the GCC ASan and UBSan runtimes
(`libasan` and `libubsan` on Fedora). Run `mix deps.get` first.

```bash
make sanitize
make sanitize TEST=test/vix/vips/image_test.exs
```

This builds the NIF from source with the bundled SDK in `_build/sanitizers`.
Leak detection is disabled because it also checks allocations held by the BEAM.

## Precompiled libvips

Vix downloads precompiled libvips from
[`akash-akya/sharp-libvips`](https://github.com/akash-akya/sharp-libvips).

Current configuration:

- sharp-libvips release tag: `v8.18.8-rc1`
- upstream libvips version: `8.18.8`
- Vix config: `@release_tag` in `build_scripts/precompiler.exs`
- asset pattern: `sharp-libvips-<platform>.tar.gz`

Current target mapping:

| Vix target | sharp-libvips asset |
| --- | --- |
| `x86_64-linux-gnu` | `sharp-libvips-linux-x64.tar.gz` |
| `x86_64-linux-musl` | `sharp-libvips-linuxmusl-x64.tar.gz` |
| `aarch64-linux-gnu` | `sharp-libvips-linux-arm64v8.tar.gz` |
| `aarch64-linux-musl` | `sharp-libvips-linuxmusl-arm64v8.tar.gz` |
| `arm-linux-gnueabihf` | `sharp-libvips-linux-armv6.tar.gz` |
| `armv7l-linux-gnueabihf` | `sharp-libvips-linux-armv6.tar.gz` |
| `x86_64-apple-darwin` | `sharp-libvips-darwin-x64.tar.gz` |
| `aarch64-apple-darwin` | `sharp-libvips-darwin-arm64v8.tar.gz` |
| `x86_64-windows-msvc` | `sharp-libvips-win32-x64.tar.gz` |

For precompiled POSIX builds, Vix links directly to `libvips-cpp`:

```text
precompiled_libvips/lib/libvips-cpp.so.*
precompiled_libvips/lib/libvips-cpp.*.dylib
```

This is expected. The sharp-libvips package exports the libvips C ABI from
`libvips-cpp`, so the precompiled POSIX package does not need a separate
`libvips.so` or `libvips.dylib`.

The files copied into precompiled Vix NIF archives are controlled by
`make_precompiler_priv_paths` in `mix.exs`.

## Local libvips Builds

Use `scripts/build_libvips.sh` when testing Vix against an upstream libvips ref
without publishing a sharp-libvips release. The script builds a normal C
libvips install for `PLATFORM_PROVIDED_LIBVIPS`.

```bash
./scripts/build_libvips.sh --ref vX.Y.Z

VIX_LIBVIPS_PREFIX="$(pwd)/.libvips/vX.Y.Z" \
VIX_COMPILATION_MODE=PLATFORM_PROVIDED_LIBVIPS \
mix test
```

If `--ref` is omitted, the script resolves the latest upstream libvips release.
Use `--overwrite` to replace an existing local prefix.

## Toolchains

`precompile.yaml` uses [Bootlin](https://toolchains.bootlin.com) musl
cross-compilers for musl NIF targets. They need binutils 2.38 or later,
because the sharp-libvips `linuxmusl-x64` build uses `DT_RELR`
(`-z pack-relative-relocs`).

```bash
./scripts/download_toolchains.sh
```

The script keeps the archives in `toolchains/`, verifies them against pinned
SHA-256 values on every run, and extracts them. CI caches `toolchains/`.
To mirror, upload `toolchains/*.tar.xz` to the
`toolchains-bootlin-<VERSION>` release; the script falls back to Bootlin when
the mirror is missing.

To update, change `VERSION` and the hashes in the script. Cross-check the
hashes with Buildroot's
`toolchain/toolchain-external/toolchain-external-bootlin/toolchain-external-bootlin.hash`.
The CI cache key follows the script contents.

The `linuxmusl` libvips bundles need musl 1.2.5+ (`statx`) and libstdc++
from GCC 13+ at runtime, i.e. Alpine 3.20 or later. This predates `DT_RELR`,
which only needs musl 1.2.4+.

## CI

- `ci.yaml` runs quality checks and tests the checkout on Linux x64, Linux
  ARM64, macOS ARM64 and Windows x64. Linux x64 and Windows also install an
  archive built from the same commit with source fallback disabled.
  Documentation-only PRs run the Linux x64 source suite and quality checks.
- `compatibility.yaml` checks the latest upstream libvips every Monday.
  Run it manually to repeat that check or test 32-bit ARM under QEMU.
- `precompile.yaml` builds and verifies the full release matrix. Run it
  manually for a dry run. Only a matching version tag on a commit in
  `master` history can publish.

## Release Process

### Standard Vix Release

1. Bump `@version` in `mix.exs`, commit, and push `master`.

   ```bash
   git add mix.exs
   git commit -m "Bump version to X.Y.Z"
   git push origin master
   ```

2. Create and push the release tag.

   ```bash
   git tag -a vX.Y.Z -m "Release vX.Y.Z"
   git push origin vX.Y.Z
   ```

3. Wait for Precompile to publish the archives and `SHA256SUMS`. The verifier
   derives the expected archives from `mix.exs` and checks their digests,
   contents and binary architectures. The publisher uses those same bytes.

4. Generate checksums.

   ```bash
   unset VIX_COMPILATION_MODE
   rm -rf cache/ _build/*/lib/vix

   ELIXIR_MAKE_CACHE_DIR="$(pwd)/cache" \
   MIX_ENV=prod \
   mix elixir_make.checksum --all

   cat checksum.exs
   ```

   `checksum.exs` is generated, ignored by Git, and should not be committed.
   The checksum task rewrites it, so deleting an old copy first is optional.
   Keep it in the working tree for `mix hex.publish`.

5. Test the release artifacts, then publish.

   ```bash
   unset VIX_COMPILATION_MODE
   rm -rf cache/ _build/*/lib/vix

   VIX_COMPILATION_MODE=PRECOMPILED_NIF_AND_LIBVIPS \
   ELIXIR_MAKE_CACHE_DIR="$(pwd)/cache" mix test
   mix hex.publish
   ```

   Before accepting the publish prompt, confirm the file list includes
   `checksum.exs` and `DEVELOPMENT.md`.

6. Optional cleanup:

   ```bash
   rm -rf cache/ checksum.exs _build/*/lib/vix doc/ vix-*.tar
   ```

   This is only housekeeping. `checksum.exs` can remain locally after publish.

### Failed Tag Build

Retry transient failures on the same tag. If an upload left a draft, inspect
it and remove the incomplete draft before retrying publication. The workflow
does not overwrite published assets. For code changes, fix `master` and tag
a new version.

### Libvips Update

Use this when Vix should consume a new sharp-libvips release.

1. Rebase the sharp-libvips fork.

   ```bash
   cd ~/repos/clang/sharp-libvips
   git fetch upstream
   git checkout main
   git rebase upstream/main
   ```

   Preserve only the fork behavior Vix needs: direct GitHub release asset
   upload, `.integrity` files, fork-local notices, and any deliberate freshness
   gate change. Do not reintroduce old C-only packaging changes; Vix expects
   precompiled POSIX packages to provide `libvips-cpp`.

2. Push and tag the sharp-libvips release candidate.

   ```bash
   git push --force-with-lease origin main
   git tag -a v<libvips-version>-rc<N> -m "libvips <libvips-version> rc<N>"
   git push origin v<libvips-version>-rc<N>
   ```

3. Verify the release assets.

   ```bash
   curl -fsSL \
     https://api.github.com/repos/akash-akya/sharp-libvips/releases/tags/v8.18.8-rc1 \
     | jq -r '.assets[].name' \
     | sort
   ```

   Vix needs the mapped tarballs above and their `.integrity` files.

4. Update Vix.

   - Update `@release_tag` and the `@sha256` map in `build_scripts/precompiler.exs`
     together. Check every mapped archive against its release digest.
   - If the package layout changed, update `c_src/Makefile`, `Makefile.win`,
     `make_precompiler_priv_paths` in `mix.exs`, and the target mapping in
     `build_scripts/precompiler.exs`.

5. Test locally.

   ```bash
   rm -rf _build/*/lib/vix cache/

   ELIXIR_MAKE_CACHE_DIR="$(pwd)/cache" \
   VIX_COMPILATION_MODE=PRECOMPILED_LIBVIPS \
   mix test

   VIX_COMPILATION_MODE=PLATFORM_PROVIDED_LIBVIPS mix test
   ```

6. Follow the standard Vix release process.

## Troubleshooting

### Precompiled libvips Download Fails

Check the configured tag and asset URL:

```bash
grep '@release_tag' build_scripts/precompiler.exs

curl -I \
  https://github.com/akash-akya/sharp-libvips/releases/download/v8.18.8-rc1/sharp-libvips-linux-x64.tar.gz
```

If Erlang reports a crypto or SSL error before downloading, fix the local
Erlang/OpenSSL installation. For example, an OTP build linked to
`libcrypto.so.1.1` will fail where that shared library is missing.

### NIF Link Fails

```bash
make deep_clean
make debug
make V=1 all

find _build/dev/lib/vix/priv/precompiled_libvips/lib -maxdepth 1 -name 'libvips-cpp*' -print
pkg-config --modversion vips
pkg-config --cflags --libs vips
```

### Checksum Verification Fails

Regenerate checksums against the intended GitHub release artifacts:

```bash
rm -rf cache/ _build/*/lib/vix

ELIXIR_MAKE_CACHE_DIR="$(pwd)/cache" \
MIX_ENV=prod \
mix elixir_make.checksum --all
```
