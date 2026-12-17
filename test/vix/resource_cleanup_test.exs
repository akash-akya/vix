defmodule Vix.ResourceCleanupTest do
  # Not async: it changes the global operation cache and reads global memory stats
  use ExUnit.Case, async: false

  alias Vix.Vips
  alias Vix.Vips.Image
  alias Vix.Vips.MutableOperation

  import Vix.Support.Images

  setup do
    # the operation cache would keep the image alive
    max = Vips.cache_get_max()
    Vips.cache_set_max(0)
    on_exit(fn -> Vips.cache_set_max(max) end)
  end

  test "frees an image when the last reference is dropped" do
    baseline = settled_mem()
    parent = self()

    {pid, ref} =
      spawn_monitor(fn ->
        {:ok, img} = Image.new_from_file(img_path("puppies.jpg"))
        {:ok, _copy} = Image.copy_memory(img)
        send(parent, {:held, Vips.tracked_get_mem()})
      end)

    assert_receive {:held, held}
    assert held > baseline

    assert_receive {:DOWN, ^ref, :process, ^pid, :normal}
    assert eventually(fn -> Vips.tracked_get_mem() <= baseline end)
  end

  test "successive drawing mutations release earlier pixel buffers" do
    baseline = settled_mem()
    bytes = 512 * 512

    # Let the producer exit so only the final image is held by the BEAM.
    result =
      Task.async(fn ->
        pixels = :binary.copy(<<0>>, bytes)
        {:ok, image} = Image.new_from_binary(pixels, 512, 512, 1, :VIPS_FORMAT_UCHAR)

        Enum.reduce(1..6, image, fn value, previous ->
          {:ok, edited} =
            Image.mutate(previous, fn mutable ->
              MutableOperation.draw_rect(mutable, [value], 0, 0, 1, 1, fill: true)
            end)

          edited
        end)
      end)
      |> Task.await()

    # Allow for allocation overhead, but not a second full image.
    assert eventually(fn -> Vips.tracked_get_mem() < baseline + 2 * bytes end)
    assert {:ok, [6]} = Image.get_pixel(result, 0, 0)
  end

  # images from earlier tests may still be getting freed in the background
  defp settled_mem do
    mem = Vips.tracked_get_mem()
    Process.sleep(50)
    if Vips.tracked_get_mem() == mem, do: mem, else: settled_mem()
  end

  defp eventually(fun, attempts \\ 100) do
    cond do
      fun.() ->
        true

      attempts == 0 ->
        false

      true ->
        Process.sleep(10)
        eventually(fun, attempts - 1)
    end
  end
end
