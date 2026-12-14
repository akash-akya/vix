defmodule Vix.MixProject do
  use Mix.Project

  @version "0.45.0"
  @scm_url "https://github.com/akash-akya/vix"
  @valid_compilation_modes [
    "PRECOMPILED_NIF_AND_LIBVIPS",
    "PRECOMPILED_LIBVIPS",
    "PLATFORM_PROVIDED_LIBVIPS"
  ]

  def project do
    [
      app: :vix,
      version: @version,
      elixir: "~> 1.12",
      start_permanent: Mix.env() == :prod,
      elixirc_paths: elixirc_paths(Mix.env()),
      compilers: [:elixir_make] ++ Mix.compilers(),
      make_targets: ["all"],
      make_clean: ["clean"],
      deps: deps(),
      aliases: aliases(),
      dialyzer: [
        plt_local_path: "priv/plts",
        plt_core_path: "priv/plts"
      ],

      # elixir_make config
      make_precompiler: make_precompiler(),
      make_precompiler_url: "#{@scm_url}/releases/download/v#{@version}/@{artefact_filename}",
      make_precompiler_priv_paths: [
        "vix.*",
        "precompiled_libvips/lib/libvips-cpp.*.dylib",
        "precompiled_libvips/lib/libvips-cpp.so.*",
        "precompiled_libvips/lib/*.dll",
        "precompiled_libvips/lib/*.lib"
      ],
      make_precompiler_nif_versions: [
        versions: ["2.16", "2.17"]
      ],
      make_force_build: make_force_build(),
      cc_precompiler: [
        cleanup: "clean_precompiled_libvips",
        allow_missing_compiler: true,
        compilers: %{
          {:unix, :linux} => %{
            "x86_64-linux-gnu" => "x86_64-linux-gnu-",
            "aarch64-linux-gnu" => "aarch64-linux-gnu-",
            "armv7l-linux-gnueabihf" => "arm-linux-gnueabihf-",
            "arm-linux-gnueabihf" => "arm-linux-gnueabihf-",
            "x86_64-linux-musl" => "x86_64-buildroot-linux-musl-",
            "aarch64-linux-musl" => "aarch64-buildroot-linux-musl-"
          },
          {:unix, :darwin} => %{
            "x86_64-apple-darwin" => {
              "gcc",
              "g++",
              "<%= cc %> -arch x86_64",
              "<%= cxx %> -arch x86_64"
            },
            "aarch64-apple-darwin" => {
              "gcc",
              "g++",
              "<%= cc %> -arch arm64",
              "<%= cxx %> -arch arm64"
            }
          },
          {:win32, :nt} => %{}
        }
      ],

      # Coverage
      test_coverage: [tool: ExCoveralls],

      # Package
      package: package(),
      description: description(),

      # Docs
      source_url: @scm_url,
      homepage_url: @scm_url,
      docs: [
        main: "readme",
        source_ref: "v#{@version}",
        extras: [
          "README.md",
          "CHANGELOG.md",
          "DEVELOPMENT.md",
          "LICENSE",
          "livebooks/introduction.livemd",
          "livebooks/picture-language.livemd",
          "livebooks/rainbow.livemd",
          "livebooks/auto_correct_rotation.livemd"
        ],
        groups_for_extras: [
          Livebooks: Path.wildcard("livebooks/*.livemd")
        ]
      ]
    ] ++ maybe_add_preferred_cli(System.version())
  end

  def maybe_add_preferred_cli(version) do
    if Version.compare(version, "1.14.0") == :lt do
      cli()
    else
      []
    end
  end

  def cli do
    [
      preferred_envs: [
        coveralls: :test,
        "coveralls.detail": :test,
        "coveralls.post": :test,
        "coveralls.html": :test
      ]
    ]
  end

  def application do
    [
      extra_applications: [:logger, :public_key, :ssl, :inets]
    ]
  end

  defp description do
    "NIF based bindings for libvips"
  end

  defp package do
    [
      maintainers: ["Akash Hiremath"],
      licenses: ["MIT"],
      # Keep the Hex package limited to runtime build inputs.
      # Repository-only helpers such as scripts/ are intentionally excluded.
      files:
        ~w(lib build_scripts checksum.exs mix.exs README.md CHANGELOG.md DEVELOPMENT.md LICENSE Makefile c_src/Makefile c_src/*.{h,c} c_src/g_object/*.{h,c}),
      links: %{
        GitHub: @scm_url,
        libvips: "https://libvips.github.io/libvips"
      }
    ]
  end

  defp deps do
    maybe_kino() ++
      [
        {:elixir_make, "~> 0.10.1", runtime: false},
        {:cc_precompiler, "~> 0.2 or ~> 0.1.4", runtime: false},

        # development & test
        {:credo, "~> 1.6", only: [:dev], runtime: false},
        {:dialyxir, "~> 1.4", only: [:dev], runtime: false},
        {:ex_doc, ">= 0.0.0", only: :dev},
        {:excoveralls, "~> 0.15", only: :test},
        {:briefly, "~> 0.5.0", only: :test}
      ]
  end

  defp maybe_kino do
    if Version.compare(System.version(), "1.14.0") in [:gt, :eq] do
      [{:kino, "~> 0.7", optional: true}]
    else
      []
    end
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp aliases do
    [
      deep_clean: "cmd make clean_precompiled_libvips",
      precompile: [
        "deep_clean",
        "elixir_make.precompile"
      ]
    ]
  end

  defp make_precompiler do
    if compilation_mode() == "PLATFORM_PROVIDED_LIBVIPS" do
      nil
    else
      {:nif, CCPrecompiler}
    end
  end

  defp make_force_build, do: compilation_mode() == "PRECOMPILED_LIBVIPS"

  defp compilation_mode do
    mode =
      (System.get_env("VIX_COMPILATION_MODE") || "PRECOMPILED_NIF_AND_LIBVIPS")
      |> String.upcase()

    if mode in @valid_compilation_modes do
      mode
    else
      raise "invalid VIX_COMPILATION_MODE #{inspect(mode)}. Valid modes: #{Enum.join(@valid_compilation_modes, ", ")}"
    end
  end
end
