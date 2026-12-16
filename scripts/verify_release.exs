# Validate the entire matrix before handing any files to the publisher.
defmodule VerifyRelease do
  def run(input, output, config) do
    targets = config[:cc_precompiler][:compilers]

    expected =
      for {_, compilers} <- targets,
          target <- Map.keys(compilers),
          abi <- config[:make_precompiler_nif_versions][:versions],
          into: %{} do
        {"vix-nif-#{abi}-#{target}-#{config[:version]}.tar.gz", target}
      end

    archives = Path.wildcard(Path.join(input, "*/cache/*.tar.gz"))
    names = Enum.map(archives, &Path.basename/1)
    missing = Map.keys(expected) -- names
    extra = names -- Map.keys(expected)

    if archives == [] or missing != [] or extra != [] do
      raise "Missing archives: #{inspect(missing)}. Unexpected or duplicate: #{inspect(extra)}"
    end

    File.mkdir!(output)

    checksums =
      for path <- archives do
        name = Path.basename(path)
        binary = File.read!(path)
        digest = :crypto.hash(:sha256, binary) |> Base.encode16(case: :lower)
        line = "#{digest}  #{name}"

        if String.trim(File.read!(path <> ".sha256")) != line,
          do: raise("Bad checksum for #{name}")

        verify!(binary, Map.fetch!(expected, name))
        File.write!(Path.join(output, name), binary)
        IO.puts("Verified #{name}")
        line <> "\n"
      end

    File.write!(Path.join(output, "SHA256SUMS"), Enum.sort(checksums))
  end

  defp verify!(binary, target) do
    archive = {:binary, binary}
    {:ok, names} = :erl_tar.table(archive, [:compressed])
    {:ok, files} = :erl_tar.extract(archive, [:compressed, :memory])
    [arch, os, _] = String.split(target, "-")
    arch = if arch == "armv7l", do: "arm", else: arch

    {nif, library} =
      case os do
        "linux" -> {"vix.so", ~r|^precompiled_libvips/lib/libvips-cpp\.so\.[\d.]+$|}
        "apple" -> {"vix.so", ~r|^precompiled_libvips/lib/libvips-cpp\.[\d.]+\.dylib$|}
        "windows" -> {"vix.dll", ~r|^libvips-42\.dll$|}
      end

    files = Map.new(files, fn {name, bytes} -> {to_string(name), bytes} end)
    lib = Enum.find(Map.keys(files), &Regex.match?(library, &1))

    expected = [
      nif,
      lib,
      "LICENSE",
      "precompiled_libvips/THIRD-PARTY-NOTICES.md",
      "precompiled_libvips/versions.json"
    ]

    unless length(names) == length(expected) and
             Enum.all?(expected, &(Map.get(files, &1, "") != "")) do
      raise "Unexpected files for #{target}: #{inspect(names)}"
    end

    for file <- [nif, lib] do
      unless architecture(files[file]) == {arch, os},
        do: raise("Wrong architecture for #{target}/#{file}")
    end
  end

  # Check the machine fields without executing any cross-compiled binaries.
  defp architecture(<<127, "ELF", _::binary-size(14), 62::little-16, _::binary>>),
    do: {"x86_64", "linux"}

  defp architecture(<<127, "ELF", _::binary-size(14), 183::little-16, _::binary>>),
    do: {"aarch64", "linux"}

  defp architecture(<<127, "ELF", _::binary-size(14), 40::little-16, _::binary>>),
    do: {"arm", "linux"}

  defp architecture(<<0xFEEDFACF::little-32, 0x01000007::little-32, _::binary>>),
    do: {"x86_64", "apple"}

  defp architecture(<<0xFEEDFACF::little-32, 0x0100000C::little-32, _::binary>>),
    do: {"aarch64", "apple"}

  defp architecture(<<"MZ", _::binary-size(58), offset::little-32, _::binary>> = dll) do
    <<"PE", 0, 0, 0x8664::little-16>> = binary_part(dll, offset, 6)
    {"x86_64", "windows"}
  end
end

Mix.start()
Code.require_file("mix.exs")
[input, output] = System.argv()
VerifyRelease.run(input, output, Mix.Project.config())
