defmodule Vix.Vips.MutableImageTest do
  use ExUnit.Case, async: true

  alias Vix.Vips.Image
  alias Vix.Vips.MutableImage
  alias Vix.Vips.MutableOperation

  import Vix.Support.Images

  test "update" do
    {:ok, im} = Image.new_from_file(img_path("puppies.jpg"))
    {:ok, mim} = MutableImage.new(im)

    assert :ok == MutableImage.update(mim, "orientation", 0)
    assert {:ok, 0} == MutableImage.get(mim, "orientation")
  end

  test "set guint" do
    {:ok, im} = Image.new_from_file(img_path("puppies.jpg"))
    {:ok, mim} = MutableImage.new(im)

    assert :ok == MutableImage.set(mim, "count", :guint, 4_294_967_295)
    assert {:ok, 4_294_967_295} == MutableImage.get(mim, "count")

    assert {:error, _} = MutableImage.set(mim, "count", :guint, 4_294_967_296)

    assert_raise ArgumentError, "expected unsigned integer. given: -1", fn ->
      MutableImage.set(mim, "count", :guint, -1)
    end
  end

  test "set" do
    {:ok, im} = Image.new_from_file(img_path("puppies.jpg"))
    {:ok, mim} = MutableImage.new(im)

    assert {:error, "No such field"} == MutableImage.get(mim, "new-field")
    assert :ok == MutableImage.set(mim, "new-field", :gdouble, 0)
    assert {:ok, 0.0} === MutableImage.get(mim, "new-field")
  end

  test "remove" do
    {:ok, im} = Image.new_from_file(img_path("puppies.jpg"))
    {:ok, mim} = MutableImage.new(im)

    assert {:ok, 1} == MutableImage.get(mim, "orientation")

    assert :ok == MutableImage.remove(mim, "orientation")
    assert {:error, "No such field"} == MutableImage.get(mim, "orientation")
  end

  test "set with invalid type" do
    {:ok, im} = Image.new_from_file(img_path("puppies.jpg"))
    {:ok, mim} = MutableImage.new(im)

    assert {:error,
            "invalid gtype. Supported types are [:gint, :guint, :gdouble, :gboolean, :gchararray, :VipsArrayInt, :VipsArrayDouble, :VipsArrayImage, :VipsRefString, :VipsBlob, :VipsImage, :VipsInterpolate]"} ==
             MutableImage.set(mim, "orientation", "asdf", 0)
  end

  test "to_image" do
    {:ok, im} = Image.new_from_file(img_path("puppies.jpg"))
    {:ok, mim} = MutableImage.new(im)

    :ok = MutableImage.set(mim, "orientation", :gint, 0)
    assert {:ok, %Vix.Vips.Image{} = new_img} = MutableImage.to_image(mim)

    assert {:ok, 0} == Image.header_value(new_img, "orientation")
  end

  test "introspection" do
    {:ok, i} = Vix.Vips.Image.new_from_file(img_path("puppies.jpg"))

    assert {:ok, {_, 518}} = Vix.Vips.Image.mutate(i, fn m -> Vix.Vips.MutableImage.width(m) end)
    assert {:ok, {_, 389}} = Vix.Vips.Image.mutate(i, fn m -> Vix.Vips.MutableImage.height(m) end)
    assert {:ok, {_, 3}} = Vix.Vips.Image.mutate(i, fn m -> Vix.Vips.MutableImage.bands(m) end)

    assert {:ok, {_, false}} =
             Vix.Vips.Image.mutate(i, fn m -> Vix.Vips.MutableImage.has_alpha?(m) end)
  end

  test "that returning the mutated image is an acceptable callback return" do
    {:ok, i} = Vix.Vips.Image.new_from_file(img_path("puppies.jpg"))

    assert {:ok, _} = Vix.Vips.Image.mutate(i, & &1)
  end

  test "mutate returns error from callback" do
    {:ok, i} = Image.new_from_file(img_path("puppies.jpg"))

    assert {:error, :boom} == Image.mutate(i, fn _ -> {:error, :boom} end)
  end

  test "drawing leaves the original image and its backing binary unchanged" do
    pixels = :binary.copy(<<11>>, 256)
    {:ok, image} = Image.new_from_binary(pixels, 16, 16, 1, :VIPS_FORMAT_UCHAR)

    assert {:ok, edited} =
             Image.mutate(image, fn mutable ->
               :ok = MutableImage.set(mutable, "marker", :gint, 42)
               MutableOperation.draw_rect(mutable, [245], 0, 0, 1, 1, fill: true)
             end)

    assert {:ok, [245]} = Image.get_pixel(edited, 0, 0)
    assert {:ok, 42} = Image.header_value(edited, "marker")
    assert {:error, "No such field"} = Image.header_value(image, "marker")
    assert {:ok, [11]} = Image.get_pixel(image, 0, 0)
    assert pixels == :binary.copy(<<11>>, 256)
  end

  test "a failed mutation discards pixel and metadata edits on a memory image" do
    {:ok, image} = Image.build_image(3, 3, [0])
    {:ok, image} = Image.copy_memory(image)

    assert {:error, :abort} =
             Image.mutate(image, fn mutable ->
               :ok = MutableImage.set(mutable, "marker", :gint, 42)
               :ok = MutableOperation.draw_rect(mutable, [255], 0, 0, 1, 1, fill: true)
               {:error, :abort}
             end)

    assert {:ok, [0]} = Image.get_pixel(image, 0, 0)
    assert {:error, "No such field"} = Image.header_value(image, "marker")
  end

  test "a metadata edit on sequential input can be streamed more than once" do
    {:ok, edited} =
      Task.async(fn ->
        {:ok, image} =
          File.stream!(img_path("puppies.jpg"), 1024, [])
          |> Image.new_from_enum(access: :VIPS_ACCESS_SEQUENTIAL)

        Image.mutate(image, &MutableImage.set(&1, "marker", :gint, 42))
      end)
      |> Task.await()

    assert {:ok, 42} = Image.header_value(edited, "marker")
    {:ok, expected} = Image.new_from_file(img_path("puppies.jpg"))
    stream = Image.write_to_stream(edited, ".png", compression: 0)

    assert [_chunk] = Enum.take(stream, 1)

    for _ <- 1..2 do
      {:ok, decoded} = Image.new_from_buffer(Enum.into(stream, <<>>))
      assert_images_equal(expected, decoded)
    end
  end

  test "mutable operations run with required and optional arguments" do
    {:ok, image} = Image.build_image(3, 3, [0])

    assert {:ok, mutated_image} =
             Image.mutate(image, fn mutable_image ->
               MutableOperation.draw_rect(
                 mutable_image,
                 [255],
                 0,
                 0,
                 1,
                 1,
                 fill: true
               )
             end)

    assert {:ok, [255]} = Image.get_pixel(mutated_image, 0, 0)
    assert {:ok, [0]} = Image.get_pixel(mutated_image, 1, 1)
  end

  test "mutable operations raise on invalid arguments without stopping the image process" do
    {:ok, image} = Image.new_from_file(img_path("puppies.jpg"))
    {:ok, mutable_image} = MutableImage.new(image)

    assert_raise ArgumentError, "value must be >= 0", fn ->
      MutableOperation.draw_flood(mutable_image, [255], -1, 0)
    end

    assert Process.alive?(mutable_image.pid)
    MutableImage.stop(mutable_image)
  end

  test "mutate raises on unsupported callback return" do
    {:ok, i} = Image.new_from_file(img_path("puppies.jpg"))

    assert_raise ArgumentError, ~r/mutate callback must return.*got: nil/, fn ->
      Image.mutate(i, fn _ -> nil end)
    end
  end
end
