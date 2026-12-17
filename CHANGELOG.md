# Changelog

## [0.46.0](https://github.com/akash-akya/vix/releases/tag/v0.46.0) — 2026-12-17

- Add Windows x64 support with precompiled binaries and MSVC source builds ([#238](https://github.com/akash-akya/vix/pull/238)).
- Fix `Image.mutate/2` modifying the original image and its backing Elixir binary, even when the callback returned an error. Metadata-only edits avoid copying pixels unless the input is sequential ([#241](https://github.com/akash-akya/vix/pull/241)).
- Prevent native memory leaks when image metadata references the image itself, directly or through an image array.
- Preserve the full range of unsigned and 64-bit integer metadata.
- Harden native builds and reject invalid resource types, out-of-bounds image regions and embedded NUL bytes in native strings.
- Compile local C sources by default in development and test. Each Mix environment now keeps its own native build.

## [0.45.0](https://github.com/akash-akya/vix/releases/tag/v0.45.0) — 2026-12-14

- Fix a BEAM crash when streaming small images concurrently. A save could finish before its thread was ready to join. Thanks to @kipcole9 for identifying the race and providing a reproducer in [#236](https://github.com/akash-akya/vix/pull/236). Fixed in [#237](https://github.com/akash-akya/vix/pull/237).
- Building against system libvips now requires GLib 2.58 or later. Precompiled packages already include it.

## [0.44.1](https://github.com/akash-akya/vix/releases/tag/v0.44.1) — 2026-12-05

- Skip pointer arguments introduced in libvips 8.19 ([#235](https://github.com/akash-akya/vix/issues/235)).
- Update precompiled libvips to 8.18.8.

## [0.44.0](https://github.com/akash-akya/vix/releases/tag/v0.44.0) — 2026-11-16

### Breaking change

`Image.new_from_enum/2` no longer streams its input. It now reads the whole enumerable into memory before loading the image.

- The function signature and return value are unchanged.
- Memory use is now the full size of the input, so very large inputs that relied on streaming will use more memory.
- The enumerable is consumed before the function returns, not lazily as later operations run.

If you need to load a large image without holding it in memory, write it to a file and use `Image.new_from_file/2`.

### Fixes

- **Streaming deadlock.** Many concurrent `new_from_enum/2` or `write_to_stream/3` calls could hang the VM, because libvips held a dirty scheduler while waiting on the Elixir side, which needed one too. This is the reason for the breaking change above ([#234](https://github.com/akash-akya/vix/issues/234)).
- **Memory growth at VM shutdown.** Freeing native resources could loop forever when the Janitor process was not running. Resources are now freed on native threads ([#231](https://github.com/akash-akya/vix/issues/231)).

### Changes

- `Image.write_to_stream/3` still streams with backpressure. The save now runs on its own thread, and at most 10 saves encode at once.

### New

libvips security and tracking APIs ([#232](https://github.com/akash-akya/vix/issues/232)):

- Restrict what libvips will run (libvips 8.13+): `Vix.Vips.block_untrusted_set/1`, `operation_block_set/2`, `allow_loaders/1`, with `loader_formats/0` and `blocked_operations/0` to inspect the result
- `Vix.Vips.Image.kill/1` to stop a running operation on an image
- `Vix.Vips.tracked_get_allocs/0`, `tracked_get_files/0` and `cache_get_size/0`
- Untrusted operations are marked in the `Operation` docs

## [0.43.0](https://github.com/akash-akya/vix/releases/tag/v0.43.0) — 2026-11-08

### Fixes

- Fix a native memory leak on every libvips operation cache hit. Repeating identical operations grew memory without bound ([#228](https://github.com/akash-akya/vix/issues/228), thanks @bbangert).
- Fix the BEAM crashing on certain SVG input. The precompiled libvips bundle now ships librsvg 2.63.4 ([#227](https://github.com/akash-akya/vix/issues/227), thanks @dkulchenko).
- Fix precompiled downloads failing with `{:header_too_long, ...}` on recent OTP releases ([#224](https://github.com/akash-akya/vix/issues/224), [#225](https://github.com/akash-akya/vix/issues/225), thanks @miguelcoba).
- Include `t()` in the `Vix.Vips.Image.header_value/2` return spec ([#226](https://github.com/akash-akya/vix/issues/226)).

### Updates

- Precompiled libvips bundle updated to sharp-libvips `v8.18.7-rc2`, including libheif 1.23.7, lcms2 2.20 and aom 3.15.3.
- Require `elixir_make ~> 0.10.1`.

## [0.42.0](https://github.com/akash-akya/vix/releases/tag/v0.42.0) — 2026-09-27

Bumped Pre-compiled libvips to v8.18.7

## [0.41.0](https://github.com/akash-akya/vix/releases/tag/v0.41.0) — 2026-08-15

- Copy libvips error buffer under lock to avoid torn error messages by @kipcole9 in [#220](https://github.com/akash-akya/vix/issues/220)
- Fix mutable operation crash and support `{:error, _}` from mutate callback by @hlindset in [#221](https://github.com/akash-akya/vix/issues/221)
- Use dynamic lookup for macOS NIF linking by @akash-akya in [#223](https://github.com/akash-akya/vix/issues/223)

## [0.40.0](https://github.com/akash-akya/vix/releases/tag/v0.40.0) — 2026-06-28

- Fix NIF registration: nif_vips_tracked_get_mem_highwater bound to wrong function by @hlindset in [#216](https://github.com/akash-akya/vix/issues/216)
- Fix BEAM segfault on unknown operation names by @AlexGx in [#212](https://github.com/akash-akya/vix/issues/212)
- Fix close-on-exec for pipe fds by @hlindset in [#218](https://github.com/akash-akya/vix/issues/218)
- Fix fd resource cleanup on owner exit by @akash-akya in [#219](https://github.com/akash-akya/vix/issues/219)

## [0.39.0](https://github.com/akash-akya/vix/releases/tag/v0.39.0) — 2026-06-23

- Use the precompiled libvips-cpp package and test bundled libvips on macOS ([#217](https://github.com/akash-akya/vix/issues/217)).
- Support a custom libvips installation prefix ([#210](https://github.com/akash-akya/vix/issues/210)).

## [0.38.0](https://github.com/akash-akya/vix/releases/tag/v0.38.0) — 2026-02-08

- c_src/Makefile: De-hardcode pkg-config by using $PKG_CONFIG by @lanodan in [#209](https://github.com/akash-akya/vix/issues/209)

## [0.37.0](https://github.com/akash-akya/vix/releases/tag/v0.37.0) — 2026-01-23

- Fix warnings for Elixir 1.20 by @kipcole9 in [#208](https://github.com/akash-akya/vix/issues/208)

## [0.36.0](https://github.com/akash-akya/vix/releases/tag/v0.36.0) — 2026-01-03

- Fix enum/flag iteration to handle libvips n_values change by @akash-akya in [#207](https://github.com/akash-akya/vix/issues/207)

## [0.35.0](https://github.com/akash-akya/vix/releases/tag/v0.35.0) — 2025-07-13

- Bumped Pre-compiled libvips to v8.17.1
- use `armv6` binaries for `armv7l` architecture to simplify the pipeline

## [0.34.0](https://github.com/akash-akya/vix/releases/tag/v0.34.0) — 2025-07-12

- Remove deprecated arguments, improve build system and other minor changes by @akash-akya in [#201](https://github.com/akash-akya/vix/issues/201)
- Fix CI build issues and add ARM support by @akash-akya in [#202](https://github.com/akash-akya/vix/issues/202)
- Update CI to use the mirrored musl toolchain

## [0.33.1](https://github.com/akash-akya/vix/releases/tag/v0.33.1) — 2025-04-28

- Ensure Janitor is always autoloaded by @josevalim in [#198](https://github.com/akash-akya/vix/issues/198)

## [0.33.0](https://github.com/akash-akya/vix/releases/tag/v0.33.0) — 2025-01-07

- Fix high CPU usage of the resource destructor ([#178](https://github.com/akash-akya/vix/issues/178)) by doing cleanup on a dirty scheduler in [#191](https://github.com/akash-akya/vix/issues/191)

## [0.32.0](https://github.com/akash-akya/vix/releases/tag/v0.32.0) — 2025-01-03

### Added

- **Bitwise Operators**: Introduced bitwise operators and updated the documentation accordingly. [#183](https://github.com/akash-akya/vix/issues/183)

- **`Image.to_list!` Function**: Added the `Image.to_list!` function for enhanced image processing capabilities. [#183](https://github.com/akash-akya/vix/issues/183)

### Changed

- **Selective Operator Importing**: Enabled selective importing of operators to provide more control over operator usage. [#183](https://github.com/akash-akya/vix/issues/183)

- **`write_to_file` and `write_to_buffer` Functions**: Updated these functions to accept keyword lists for options, improving usability and reducing errors. String options are still supported but will be deprecated in the future. [#184](https://github.com/akash-akya/vix/issues/184)

- **`new_from_enum` and `write_to_stream` Functions**: Modified these functions to accept keyword options, enhancing flexibility in their usage. [#188](https://github.com/akash-akya/vix/issues/188)

### Fixed

- **Dirty IO Schedulers**: Corrected issues related to dirty IO schedulers to improve performance and reliability. [#188](https://github.com/akash-akya/vix/issues/188)

- **Temporary Path Generation in Tests**: Switched from using `temp` to `briefly` for generating temporary paths in tests, ensuring more reliable test execution. [#188](https://github.com/akash-akya/vix/issues/188)

- **Race Condition in Pipe Closure**: Fixed a race condition occurring during pipe closure to enhance system stability. [#188](https://github.com/akash-akya/vix/issues/188)

### Documentation

- **Operator Documentation**: Completely rewrote the operator documentation to provide clearer and more comprehensive guidance. [#183](https://github.com/akash-akya/vix/issues/183)

- **Image Module Documentation**: Improved the documentation for the Image module to better assist developers. [#189](https://github.com/akash-akya/vix/issues/189)

- **Operation Documentation**: Updated the operation documentation to reflect recent changes and enhancements. [#189](https://github.com/akash-akya/vix/issues/189)

- **README**: Updated the README file to provide the latest information about the project. [#189](https://github.com/akash-akya/vix/issues/189)

## [0.31.1](https://github.com/akash-akya/vix/releases/tag/v0.31.1) — 2024-10-29

- Fix issues in handling prefix by @akash-akya in [#174](https://github.com/akash-akya/vix/issues/174)

## [0.31.0](https://github.com/akash-akya/vix/releases/tag/v0.31.0) — 2024-10-28

### Breaking Changes
Removed `VIX_LOG_ERROR` in favor of Application config. Please configure `config :vix, nif_logger_level: :error` instead if you want to enable NIF error logging.

### Fixes
- Fix the memory leak in `Image.write_to_binary/1` by @akash-akya in [#170](https://github.com/akash-akya/vix/issues/170)

### Other Changes
- Refactor NIF/libvips logging: disable logging by default by @akash-akya in [#172](https://github.com/akash-akya/vix/issues/172)
- Accept image loader options as keyword list by @akash-akya in [#171](https://github.com/akash-akya/vix/issues/171)
- Fixed broken link on LiveBook notebook by @bradhanks in [#164](https://github.com/akash-akya/vix/issues/164)
- Update picture-language.livemd by @bradhanks in [#165](https://github.com/akash-akya/vix/issues/165)
- Introduction Livebook edits by @bradhanks in [#166](https://github.com/akash-akya/vix/issues/166)
- Update README.md by @bradhanks in [#167](https://github.com/akash-akya/vix/issues/167)

## [0.30.0](https://github.com/akash-akya/vix/releases/tag/v0.30.0) — 2024-08-25

- Change image rendering in Livebook by @akash-akya in [#161](https://github.com/akash-akya/vix/issues/161)
- Bump libvips pre-built package to v8.15.3

## [0.29.0](https://github.com/akash-akya/vix/releases/tag/v0.29.0) — 2024-07-29

- [CI] Add macos SDK libraries for NIF compilation using Nix by @akash-akya in [#158](https://github.com/akash-akya/vix/issues/158)
- Fix typos again by @kianmeng in [#159](https://github.com/akash-akya/vix/issues/159)
- [CI] Support Elixir 1.17/OTP 27 in CI by @kianmeng in [#160](https://github.com/akash-akya/vix/issues/160)
- Correct typespecs by @akash-akya in [#162](https://github.com/akash-akya/vix/issues/162)
- Increase minimum supported elixir version to v1.12 by @akash-akya in [#163](https://github.com/akash-akya/vix/issues/163)

## [0.28.0](https://github.com/akash-akya/vix/releases/tag/v0.28.0) — 2024-07-26

- Add libvips observablity functions [#150](https://github.com/akash-akya/vix/issues/150)
- Allow returning the mutated image from mutate callback by @kipcole9 in [#152](https://github.com/akash-akya/vix/issues/152)
- Update Github CI & switch to nix based CI for macos in [#155](https://github.com/akash-akya/vix/issues/155)
- Add `write_area_to_binary` and `get_pixel` in [#157](https://github.com/akash-akya/vix/issues/157)
- Make undocumented functions `Image.fetch_range`, `Image.log_warn` private in [#157](https://github.com/akash-akya/vix/issues/157)
- Raise `Image.Error` instead of `RuntimeError` wherever appropriate in [#157](https://github.com/akash-akya/vix/issues/157)

## [0.27.0](https://github.com/akash-akya/vix/releases/tag/v0.27.0) — 2024-03-22

- Make error module available in operation helper in [#140](https://github.com/akash-akya/vix/issues/140)
- Fix logger macro deprecation warning in [#146](https://github.com/akash-akya/vix/issues/146)

## [0.26.0](https://github.com/akash-akya/vix/releases/tag/v0.26.0) — 2023-12-11

- Do not use reserved word as variable name in [#137](https://github.com/akash-akya/vix/issues/137)
- Correct long int types to be compatible with 32bit in [#139](https://github.com/akash-akya/vix/issues/139)

## [0.25.0](https://github.com/akash-akya/vix/releases/tag/v0.25.0) — 2023-11-16

- Bump libvips pre-built package to v8.15.0

## [0.24.0](https://github.com/akash-akya/vix/releases/tag/v0.24.0) — 2023-11-10

- Add `Image.to_list/1`
- Add `Image.supported_save_suffixes/0`
- Update documentation to list supported file formats in the pre-built binaries
- Correct typespecs

## [0.23.1](https://github.com/akash-akya/vix/releases/tag/v0.23.1) — 2023-10-16

- Fix incorrect image tensor shape in [#129](https://github.com/akash-akya/vix/issues/129). **This is a breaking change if you were relying on tensor shape field**

## [0.23.0](https://github.com/akash-akya/vix/releases/tag/v0.23.0) — 2023-10-16

- Fix incorrect image tensor shape in [#129](https://github.com/akash-akya/vix/issues/129). **This is a breaking change if you were relying on tensor shape field**

## [0.22.0](https://github.com/akash-akya/vix/releases/tag/v0.22.0) — 2023-06-20

- Precompile binaries for NIF version 2.17 to support OTP 26 by @akash-akya in [#118](https://github.com/akash-akya/vix/issues/118)

## [0.21.0](https://github.com/akash-akya/vix/releases/tag/v0.21.0) — 2023-06-18

- Vix.LibvipsPrecompiled: system_architecture -> current by @feld in [#116](https://github.com/akash-akya/vix/issues/116)

## [0.20.0](https://github.com/akash-akya/vix/releases/tag/v0.20.0) — 2023-05-26

- Make sure :ssl is available by @leandrocp in [#115](https://github.com/akash-akya/vix/issues/115)

## [0.19.0](https://github.com/akash-akya/vix/releases/tag/v0.19.0) — 2023-05-05

- Bump pre-built libvips version to current latest (`8.14.2`) in [#110](https://github.com/akash-akya/vix/issues/110)
- Support writing higher bitdepth heif/avif image in https://github.com/akash-akya/sharp-libvips/commit/ac05f0ddea482297497d9e915cecdfae681831a0. Fixes [#109](https://github.com/akash-akya/vix/issues/109)

## [0.18.0](https://github.com/akash-akya/vix/releases/tag/v0.18.0) — 2023-04-20

- Add power operator and `new_image_from_list` by @akash-akya in [#105](https://github.com/akash-akya/vix/issues/105)
- Fix typespec on generated functions for fetching image header fields by @haste in [#106](https://github.com/akash-akya/vix/issues/106)
- Correct image header typespec by @akash-akya in [#108](https://github.com/akash-akya/vix/issues/108)

## [0.17.0](https://github.com/akash-akya/vix/releases/tag/v0.17.0) — 2023-04-14

### Breaking Changes

#### 1. Change additional output type from keyword list to map.
Few operations such as `min` returns operation related metadata as last value of the returned tuple.
Previously, this value was a keyword list, now it is changed to a map to make it easy to access a single value from the metadata more intuitively when metadata contains multiple values.

If your code relies on value being a list then your code will break. You have to change to use map instead.

```elixir
# previously
{:ok, out, [distance: distance]} = Vix.Vips.Operation.fill_nearest(image)

# should be changed to
{:ok, out, %{distance: distance}} = Vix.Vips.Operation.fill_nearest(image)
```

If you are accessing values using `access` protocol, like `opt[:field]` then no change is needed.

```elixir
{:ok, min, opt} = Vix.Vips.Operation.min(image)
# no change needed
x = opt[:y]
```

#### 2. Skip returning additional output values (flags) when it is empty

Previously in certain cases few operations used to return empty metadata as last value of tuple for example `Operation.profile!` used to return `{Image.t(), Image.t(), []}`, even when we know that the operation does not have any additional output values. With this release we don't, `Operation.profile!` now returns `{Image.t(), Image.t()}`. Please change your code accordingly and test.

### Non-Breaking Changes

- Add math operators
- Inline operation documentation
- Correct typespec for function to fetch image header fields
- Add dialyzer and update CI to use cache

## [0.16.4](https://github.com/akash-akya/vix/releases/tag/v0.16.4) — 2023-03-27

- Update castore dependency to 1.x by @premist in [#97](https://github.com/akash-akya/vix/issues/97)
- Cache musl compilers by @akash-akya in [#99](https://github.com/akash-akya/vix/issues/99)

## [0.16.3](https://github.com/akash-akya/vix/releases/tag/v0.16.3) — 2023-03-24

- Create pre-built binaries for armv7l by @akash-akya in [#96](https://github.com/akash-akya/vix/issues/96)

## [0.16.2](https://github.com/akash-akya/vix/releases/tag/v0.16.2) — 2023-03-10

- Add instruction on generating checksum.exs by @kianmeng in [#95](https://github.com/akash-akya/vix/issues/95)
- Include `build_scripts` in the hex package

## [0.16.1](https://github.com/akash-akya/vix/releases/tag/v0.16.1) — 2023-02-19

- Feat: Support `~/..` paths for VIPS.Image.Image.write_to_file by @mindreframer in [#88](https://github.com/akash-akya/vix/issues/88)
- Add support for musl targets

## [0.16.0](https://github.com/akash-akya/vix/releases/tag/v0.16.0) — 2023-02-03

- Reorder tabs in Kino to show image preview first by @kipcole9 in [#85](https://github.com/akash-akya/vix/issues/85)
- Add support for pre-compiled NIF and libvips by @akash-akya in [#86](https://github.com/akash-akya/vix/issues/86)
- Handle null attributes by @akash-akya in [#87](https://github.com/akash-akya/vix/issues/87)

### Breaking changes
**With the new release, Vix will use prebuilt libvips binary over the libvips provided by the platform.**
This might break your code if you were relaying any operation which are not present in the prebuilt libvips.
Please test the latest version first before using. You should see compilation failure if you are using any such function.

If you want to continue using platform provided libvips over the prebuilt binary, please check the document: https://github.com/akash-akya/vix#pre-compiled-nif-and-libvips

## [0.15.1](https://github.com/akash-akya/vix/releases/tag/v0.15.1) — 2022-12-08

- Skip unsupported additional arguments by @akash-akya in [#83](https://github.com/akash-akya/vix/issues/83)

## [0.15.0](https://github.com/akash-akya/vix/releases/tag/v0.15.0) — 2022-12-04

- Fix typos by @kianmeng in [#64](https://github.com/akash-akya/vix/issues/64)
- Resolve no unused return values for Enum functions by @kianmeng in [#65](https://github.com/akash-akya/vix/issues/65)
- Update GitHub CI config with additional linting by @kianmeng in [#66](https://github.com/akash-akya/vix/issues/66)
- Remove unnecessary config dir to remove compiler warnings by @kipcole9 in [#70](https://github.com/akash-akya/vix/issues/70)
- Resolve Credo warnings and add Credo as GitHub CI job by @kianmeng in [#71](https://github.com/akash-akya/vix/issues/71)
- Refactor optional dep in project config by @kianmeng in [#72](https://github.com/akash-akya/vix/issues/72)
- Add coverage deps for test coverage reporting by @kianmeng in [#73](https://github.com/akash-akya/vix/issues/73)
- Use kino inputs in livebook by @joeyates in [#74](https://github.com/akash-akya/vix/issues/74)
- Resolve cyclomatic complexity in functions by @kianmeng in [#76](https://github.com/akash-akya/vix/issues/76)
- Update the Access behaviour to support slices by @kipcole9 in [#75](https://github.com/akash-akya/vix/issues/75)
- Add MutableImage attribute access by @kipcole9 in [#80](https://github.com/akash-akya/vix/issues/80)
- Add support for keyword list for Image access by @akash-akya in [#81](https://github.com/akash-akya/vix/issues/81)

## [0.14.0](https://github.com/akash-akya/vix/releases/tag/v0.14.0) — 2022-10-10

- support Kino.Render protocol by @kipcole9 in [#63](https://github.com/akash-akya/vix/issues/63)
- correct return type of the vips functions to match typespec
- expose tensor type and refactor write_to_tensor

## [0.13.0](https://github.com/akash-akya/vix/releases/tag/v0.13.0) — 2022-09-25

- Add draw_* operations to MutableImage by @kipcole9 in [#54](https://github.com/akash-akya/vix/issues/54)
- Refactor handling of mutable operations by @akash-akya in [#59](https://github.com/akash-akya/vix/issues/59)

## [0.12.0](https://github.com/akash-akya/vix/releases/tag/v0.12.0) — 2022-08-17

- Adds Access protocol support for `Range.t` selectors by @kipcole9 in [#53](https://github.com/akash-akya/vix/issues/53)
- Changes for deprecation in libvips v8.13 & correct test by @akash-akya in [#56](https://github.com/akash-akya/vix/issues/56)
- Handle GType names by @akash-akya in [#57](https://github.com/akash-akya/vix/issues/57)

## [0.11.0](https://github.com/akash-akya/vix/releases/tag/v0.11.0) — 2022-06-23

- Handle vips target write errors by @akash-akya in [#52](https://github.com/akash-akya/vix/issues/52)

Thanks to @kipcole9 for brainstorming and helping with the implementation.

## [0.10.1](https://github.com/akash-akya/vix/releases/tag/v0.10.1) — 2022-06-13

Corrected documentation and param name of `new_from_enum`

## [0.10.0](https://github.com/akash-akya/vix/releases/tag/v0.10.0) — 2022-06-12

- Add support for streaming read & write  by @akash-akya in [#36](https://github.com/akash-akya/vix/issues/36)
- Refactor handling of VipsArray by @akash-akya in [#44](https://github.com/akash-akya/vix/issues/44)
- Support loading raw pixel data from binary without copying by @akash-akya in [#45](https://github.com/akash-akya/vix/issues/45)
- Return raw pixel data of the image as binary by @akash-akya in [#46](https://github.com/akash-akya/vix/issues/46)
- Add write_to_tensor by @kipcole9 in [#43](https://github.com/akash-akya/vix/issues/43)

## [0.9.0](https://github.com/akash-akya/vix/releases/tag/v0.9.0) — 2022-04-23

- Add support for Access behaviour, add Image.has_alpha? by @kipcole9 in [#37](https://github.com/akash-akya/vix/issues/37)
- Make error logging configurable and disable it by default by @akash-akya in [#40](https://github.com/akash-akya/vix/issues/40)
- Handle null g_value by @akash-akya in [#41](https://github.com/akash-akya/vix/issues/41)

## [0.8.0](https://github.com/akash-akya/vix/releases/tag/v0.8.0) — 2022-03-09

- use correct meta field for n_pages by @cigrainger in [#32](https://github.com/akash-akya/vix/issues/32)
- Correct image header macro by @akash-akya in [#33](https://github.com/akash-akya/vix/issues/33)
- Add Image.new_from_buffer  by @akash-akya in [#30](https://github.com/akash-akya/vix/issues/30)

### Misc
- Use latest libvips in Github workflow by @akash-akya in [#31](https://github.com/akash-akya/vix/issues/31)

## [0.7.0](https://github.com/akash-akya/vix/releases/tag/v0.7.0) — 2022-01-08

### Changes
- add support for vips-interpolate
- support mutable image
- include foreign operations

## [0.6.1](https://github.com/akash-akya/vix/releases/tag/v0.6.1) — 2021-11-13

- remove arch compiler flag to address compilation issue in mac m1 (arm64)

## [0.6.0](https://github.com/akash-akya/vix/releases/tag/v0.6.0) — 2021-10-09

**Changes**
- support VipsBlob and VipsRefString

## [0.5.0](https://github.com/akash-akya/vix/releases/tag/v0.5.0) — 2021-09-04

### Breaking changes
- wrap vips-image in Elixir struct
- use binary strings instead of charlist

### Misc
- fix required output values
- return vips operation error from NIF
- refactor VixResult handling
- remove `Image.display` in favor of [Kino](https://hex.pm/packages/kino) library

## [0.4.0](https://github.com/akash-akya/vix/releases/tag/v0.4.0) — 2021-08-11

- support UTF-8 string
- fix compilation issue

## [0.3.0](https://github.com/akash-akya/vix/releases/tag/v0.3.0) — 2021-05-04

- add write_to_buffer
- support different image header values
- correct handling of double value
- add experimental image display (intended to be used with patched livebook)
- change spec for header value - do not wrap return values in tuple
- remove mutable operations
- add vips_image_copy_memory
- update documentation
- remove deprecated required arguments
- add vips_image_new_from_image

## [0.2.1](https://github.com/akash-akya/vix/releases/tag/v0.2.1) — 2021-04-26

- correct package files

## [0.2.0](https://github.com/akash-akya/vix/releases/tag/v0.2.0) — 2021-04-25

- fix duplicate definitions and update Makefile
- support vips image headers

## [0.1.0](https://github.com/akash-akya/vix/releases/tag/v0.1.0) — 2020-11-28

Initial pre-release

https://hex.pm/packages/vix/0.1.0
