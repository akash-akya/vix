defmodule Vix.LibvipsPrecompiled do
  require Logger

  def run(build_dir) do
    {:ok, _} = Application.ensure_all_started(:inets)
    {:ok, _} = Application.ensure_all_started(:ssl)

    fetch_libvips(build_dir)
  end

  @release_tag "v8.18.8-rc1"
  @sha256 %{
    "darwin-arm64v8" => "6ab695d286f371e4a910bb5bc1ec749e750ba2df1a817564451f880cdd973caa",
    "darwin-x64" => "73ab8f0388b791cb2717cc08240fe80e231c6d5596a7652566fe82c776a6c737",
    "linux-arm64v8" => "6ab63eb7a29b98c43b2babe6b9e1bc8e34b62ba6bef889c9f82c9a0d9447844c",
    "linux-armv6" => "36c873b6cbbe9546ccf170108d05b06419c52eee3fb653011d7ed258666a6fb9",
    "linux-x64" => "59b7be048cddf220f530bf3637dd124c7a67f9bbedda1af5e59108712af7f13a",
    "linuxmusl-arm64v8" => "9d90fb7d164dbda0e2eac52f61cc790a8694ba10bfef5441df6bb7dfad8b840b",
    "linuxmusl-x64" => "e03fbfaf37c7c57bd5a4e90b90dbde8a0c8f1f2859f4b25bc920b2e692b741de",
    "win32-x64" => "82f70229d76e43c4fc4a03503b4162d46a759937f296655cece61f7fe3510844"
  }

  def fetch_libvips(build_dir) do
    {:ok, suffix} = cast_target(current_target())
    filename = "sharp-libvips-#{suffix}.tar.gz"

    url =
      "https://github.com/akash-akya/sharp-libvips/releases/download/#{@release_tag}/#{filename}"

    path = Path.join(build_dir, "libvips-#{@release_tag}-#{suffix}.tar.gz")
    unless File.regular?(path), do: download(url, path)

    archive = File.read!(path)
    digest = :crypto.hash(:sha256, archive) |> Base.encode16(case: :lower)

    if digest != Map.fetch!(@sha256, suffix) do
      File.rm!(path)
      raise "SHA-256 mismatch for #{filename}"
    end

    extract(archive, build_dir)
  end

  defp cast_target(%{os: os, arch: arch, abi: abi}) do
    case {arch, os, abi} do
      {"x86_64", "linux", "musl"} ->
        {:ok, "linuxmusl-x64"}

      {"aarch64", "linux", "musl"} ->
        {:ok, "linuxmusl-arm64v8"}

      {"x86_64", "linux", "gnu"} ->
        {:ok, "linux-x64"}

      {"aarch64", "linux", "gnu"} ->
        {:ok, "linux-arm64v8"}

      {"armv7l", "linux", "gnueabihf"} ->
        {:ok, "linux-armv6"}

      {"arm", "linux", "gnueabihf"} ->
        {:ok, "linux-armv6"}

      {"x86_64", "apple", "darwin"} ->
        {:ok, "darwin-x64"}

      {"aarch64", "apple", "darwin"} ->
        {:ok, "darwin-arm64v8"}

      {"x86_64", "windows", "msvc"} ->
        {:ok, "win32-x64"}

      _ ->
        raise "Unsupported libvips target: #{arch}-#{os}-#{abi}"
    end
  end

  defp extract(archive, build_dir) do
    destination = Path.join(build_dir, "precompiled_libvips")
    staging = destination <> ".tmp"
    File.rm_rf!(staging)
    File.mkdir_p!(staging)
    :ok = :erl_tar.extract({:binary, archive}, [{:cwd, to_charlist(staging)}, :compressed])
    File.rm_rf!(destination)
    File.rename!(staging, destination)
  end

  defp download(url, path) do
    hostname = String.to_charlist(URI.parse(url).host)

    Logger.debug("Fetching #{url}")
    _ = File.rm(path)
    File.mkdir_p!(Path.dirname(path))

    case :httpc.request(
           :get,
           {String.to_charlist(url), []},
           https_opts(hostname),
           stream: String.to_charlist(path)
         ) do
      {:ok, :saved_to_file} ->
        :ok

      {:ok, {{_, status, reason}, _headers, _body}} ->
        _ = File.rm(path)
        raise "Failed to download precompiled libvips from #{url}: HTTP #{status} #{reason}"

      {:error, reason} ->
        _ = File.rm(path)
        raise "Failed to download precompiled libvips from #{url}: #{inspect(reason)}"
    end
  end

  defp https_opts(hostname) do
    [
      ssl: [
        verify: :verify_peer,
        # Use system CA certificates to avoid Mix dependencies during compilation
        cacerts: :public_key.cacerts_get(),
        server_name_indication: hostname,
        customize_hostname_check: [
          match_fun: :public_key.pkix_verify_hostname_match_fun(:https)
        ]
      ]
    ]
  end

  def current_target do
    current_target_from_env = current_target_from_env()

    {:ok, {arch, os, abi}} =
      if current_target_from_env do
        # overwrite current target triplet
        {:ok, current_target_from_env}
      else
        current_target(:os.type())
      end

    %{arch: arch, os: os, abi: abi}
  end

  defp current_target_from_env do
    if target = System.get_env("CC_PRECOMPILER_CURRENT_TARGET") do
      [arch, os, abi] = String.split(target, "-")
      {arch, os, abi}
    end
  end

  defp current_target({:win32, _}) do
    processor_architecture =
      String.downcase(String.trim(System.get_env("PROCESSOR_ARCHITECTURE")))

    compiler =
      case :erlang.system_info(:c_compiler_used) do
        {:msc, _} -> "msvc"
        {:gnuc, _} -> "gnu"
        {other, _} -> Atom.to_string(other)
      end

    # https://docs.microsoft.com/en-gb/windows/win32/winprog64/wow64-implementation-details?redirectedfrom=MSDN
    case processor_architecture do
      "amd64" ->
        {:ok, {"x86_64", "windows", compiler}}

      "ia64" ->
        {:ok, {"ia64", "windows", compiler}}

      "arm64" ->
        {:ok, {"aarch64", "windows", compiler}}

      "x86" ->
        {:ok, {"x86", "windows", compiler}}
    end
  end

  defp current_target({:unix, _}) do
    # get current target triplet from `:erlang.system_info/1`
    system_architecture = to_string(:erlang.system_info(:system_architecture))
    current = String.split(system_architecture, "-", trim: true)

    case length(current) do
      4 ->
        {:ok, {Enum.at(current, 0), Enum.at(current, 2), Enum.at(current, 3)}}

      3 ->
        case :os.type() do
          {:unix, :darwin} ->
            # could be something like aarch64-apple-darwin21.0.0
            # but we don't really need the last 21.0.0 part
            if String.match?(Enum.at(current, 2), ~r/^darwin.*/) do
              {:ok, {Enum.at(current, 0), Enum.at(current, 1), "darwin"}}
            else
              {:ok, List.to_tuple(current)}
            end

          _ ->
            {:ok, List.to_tuple(current)}
        end

      _ ->
        {:error, "cannot decide current target"}
    end
  end
end

# Main execution
case System.argv() do
  [build_dir] ->
    Vix.LibvipsPrecompiled.run(build_dir)

  _ ->
    IO.puts("Usage: elixir precompiler.exs [build_dir]")
    System.halt(1)
end
