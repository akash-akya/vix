defmodule Vix.Vips.ImageTest do
  use ExUnit.Case, async: true

  alias Vix.Vips.Image
  alias Vix.Vips.MutableImage

  import Vix.Support.Images

  doctest Image

  test "new_from_file" do
    assert {:error, :invalid_path} == Image.new_from_file("invalid.jpg", [])
    assert {:error, "Failed to find load"} == Image.new_from_file(__ENV__.file, [])

    assert {:ok, %Image{ref: ref}} = Image.new_from_file(img_path("puppies.jpg"))
    assert is_reference(ref)
  end

  test "new_from_file supports optional arguments" do
    assert {:ok, %Image{ref: ref} = img1} = Image.new_from_file(img_path("puppies.jpg"))
    assert is_reference(ref)

    assert {:ok, %Image{ref: ref} = img2} =
             Image.new_from_file(img_path("puppies.jpg"), shrink: 2)

    assert is_reference(ref)

    assert Image.width(img1) == 2 * Image.width(img2)
  end

  test "new_from_file supports optional options suffix" do
    assert {:ok, %Image{ref: ref} = img1} =
             Image.new_from_file(img_path("puppies.jpg"))

    assert is_reference(ref)

    assert {:ok, %Image{ref: ref} = img2} =
             Image.new_from_file(img_path("puppies.jpg") <> "[shrink=2]")

    assert is_reference(ref)

    assert Image.width(img1) == 2 * Image.width(img2)
  end

  test "new_from_file ignores invalid options" do
    # png does not support `shrink` option
    assert {:ok, %Image{ref: ref}} =
             Image.new_from_file(img_path("gradient.png"), shrink: 2)

    assert is_reference(ref)
  end

  test "new_from_buffer" do
    assert {:error, "Failed to find load buffer"} == Image.new_from_buffer(<<>>)

    path = img_path("puppies.jpg")

    assert {:ok, img_from_buf} = Image.new_from_buffer(File.read!(path))
    img_buf_out_path = Briefly.create!(extname: ".png")
    assert :ok == Image.write_to_file(img_from_buf, img_buf_out_path)

    {:ok, img_from_file} = Image.new_from_file(path)
    img_file_out_path = Briefly.create!(extname: ".png")
    assert :ok == Image.write_to_file(img_from_file, img_file_out_path)

    assert File.read!(img_buf_out_path) == File.read!(img_file_out_path)
  end

  describe "write_to_file" do
    test "round trips a path with spaces and Unicode characters" do
      path = Path.join(Briefly.create!(directory: true), "café 画像.png")
      {:ok, image} = Image.new_from_file(img_path("puppies.jpg"))

      assert :ok = Image.write_to_file(image, path)
      assert {:ok, loaded} = Image.new_from_file(path)
      assert_images_equal(image, loaded)
    end

    test "write_to_file" do
      path = img_path("puppies.jpg")

      {:ok, %Image{ref: ref} = im} = Image.new_from_file(path)
      assert is_reference(ref)

      out_path = Briefly.create!(extname: ".png")
      assert :ok == Image.write_to_file(im, out_path)

      stat = File.stat!(out_path)
      assert stat.size > 0 and stat.type == :regular
    end

    test "write_to_file supports optional arguments" do
      {:ok, img} = Image.new_from_file(img_path("puppies.jpg"))

      out_path1 = Briefly.create!(extname: ".png")
      assert :ok = Image.write_to_file(img, out_path1, compression: 0)

      out_path2 = Briefly.create!(extname: ".png")
      assert :ok = Image.write_to_file(img, out_path2, compression: 9)

      # currently I only found this option to be verifiable easily!
      assert File.stat!(out_path1).size > File.stat!(out_path2).size
    end

    test "write_to_file supports optional options suffix" do
      {:ok, img} = Image.new_from_file(img_path("puppies.jpg"))

      out_path1 = Briefly.create!(extname: ".png")
      assert :ok = Image.write_to_file(img, out_path1 <> "[compression=0]")

      out_path2 = Briefly.create!(extname: ".png")
      assert :ok = Image.write_to_file(img, out_path2 <> "[compression=9]")

      # currently I only found this option to be verifiable easily!
      assert File.stat!(out_path1).size > File.stat!(out_path2).size
    end
  end

  test "new_matrix_from_array" do
    assert {:ok, img} =
             Image.new_matrix_from_array(2, 2, [
               [-1, -1],
               [0, 16]
             ])

    assert %{width: 2, height: 2} = Image.headers(img)

    assert {:ok,
            <<
              (<<-1::little-float, -1::little-float>>),
              (<<0::little-float, 16::little-float>>)
            >>} = Image.write_to_binary(img)
  end

  describe "new_from_list" do
    test "when argument is range" do
      assert {:ok, img} = Image.new_from_list(0..2)

      assert %{width: 3, height: 1} = Image.headers(img)

      assert {:ok, <<0::little-float, 1::little-float, 2::little-float>>} =
               Image.write_to_binary(img)
    end

    test "when argument is range within list" do
      assert {:ok, img} = Image.new_from_list([0..1, -1..0])

      assert %{width: 2, height: 2} = Image.headers(img)

      assert {:ok,
              <<
                (<<0::little-float, 1::little-float>>),
                (<<-1::little-float, 0::little-float>>)
              >>} = Image.write_to_binary(img)
    end

    test "when list is 1D" do
      assert {:ok, img} = Image.new_from_list([0, 1, 2])

      assert %{width: 3, height: 1} = Image.headers(img)

      assert {:ok, <<0::little-float, 1::little-float, 2::little-float>>} =
               Image.write_to_binary(img)
    end

    test "when list is 2D" do
      assert {:ok, img} =
               Image.new_from_list([
                 [1, 2, 3],
                 [-1, -2, -3]
               ])

      assert %{width: 3, height: 2} = Image.headers(img)

      assert {:ok,
              <<
                (<<1::little-float, 2::little-float, 3::little-float>>),
                (<<-1::little-float, -2::little-float, -3::little-float>>)
              >>} = Image.write_to_binary(img)
    end
  end

  test "mutate" do
    {:ok, im} = Image.new_from_file(img_path("puppies.jpg"))

    {:ok, updated_image} =
      Image.mutate(im, fn mut_image ->
        :ok = MutableImage.update(mut_image, "orientation", 0)
        :ok = MutableImage.set(mut_image, "new-field", :gint, 0)
      end)

    assert {:ok, 0} = Image.header_value(updated_image, "orientation")
    assert {:ok, 0} = Image.header_value(updated_image, "new-field")
  end

  test "get_fields" do
    {:ok, im} = Image.new_from_file(img_path("puppies.jpg"))
    assert {:ok, fields} = Image.header_field_names(im)

    assert Enum.all?(
             [
               "vips-loader",
               "filename",
               "yres",
               "xres",
               "yoffset",
               "xoffset",
               "bands",
               "height",
               "width"
             ],
             &Enum.member?(fields, &1)
           )
  end

  test "get_header" do
    {:ok, im} = Image.new_from_file(img_path("puppies.jpg"))
    assert {:ok, 518} = Image.header_value(im, "width")
  end

  test "headers" do
    {:ok, im} = Image.new_from_file(img_path("puppies.jpg"))

    assert %{
             bands: 3,
             coding: :VIPS_CODING_NONE,
             filename: _filename,
             format: :VIPS_FORMAT_UCHAR,
             height: 389,
             interpretation: :VIPS_INTERPRETATION_sRGB,
             mode: nil,
             "n-pages": nil,
             offset: nil,
             orientation: 1,
             "page-height": nil,
             scale: nil,
             width: 518,
             xoffset: 0,
             xres: 2.834645669291339,
             yoffset: 0,
             yres: 2.834645669291339
           } = Image.headers(im)
  end

  test "get_header binary" do
    {:ok, im} = Image.new_from_file(img_path("puppies.jpg"))
    assert {:ok, <<_::binary>>} = Image.header_value(im, "exif-data")
  end

  test "get_header image" do
    {:ok, im} = Image.build_image(4, 4, [0])
    {:ok, gainmap} = Image.build_image(2, 2, [1])

    {:ok, im} =
      Image.mutate(im, fn mut_img ->
        MutableImage.set(mut_img, "gainmap", :VipsImage, gainmap)
      end)

    assert {:ok, %Image{} = value} = Image.header_value(im, "gainmap")
    assert {2, 2, 1} == Image.shape(value)
  end

  test "get_as_string" do
    {:ok, im} = Image.new_from_file(img_path("puppies.jpg"))

    assert {:ok, "((VipsInterpretation) VIPS_INTERPRETATION_sRGB)"} =
             Image.header_value_as_string(im, "interpretation")
  end

  test "macro generated function" do
    {:ok, im} = Image.new_from_file(img_path("puppies.jpg"))
    assert 518 == Image.width(im)
    assert :VIPS_INTERPRETATION_sRGB == Image.interpretation(im)

    {:ok, im} = Image.new_from_file(img_path("boats.tif"))
    assert 2 == Image.n_pages(im)
  end

  describe "write_to_buffer" do
    test "write image to buffer" do
      {:ok, im} = Image.new_from_file(img_path("puppies.jpg"))
      {:ok, _bin} = Image.write_to_buffer(im, ".jpg[Q=90]")
    end

    test "write_to_buffer supports optional arguments" do
      {:ok, img} = Image.new_from_file(img_path("puppies.jpg"))

      assert {:ok, bin1} = Image.write_to_buffer(img, ".png", compression: 0)
      assert {:ok, bin2} = Image.write_to_buffer(img, ".png", compression: 9)

      # currently I only found this option to be verifiable easily!
      assert byte_size(bin1) > byte_size(bin2)
    end

    test "write_to_buffer supports optional options suffix" do
      {:ok, img} = Image.new_from_file(img_path("puppies.jpg"))

      assert {:ok, bin1} = Image.write_to_buffer(img, ".png[compression=0]")
      assert {:ok, bin2} = Image.write_to_buffer(img, ".png[compression=9]")

      # currently I only found this option to be verifiable easily!
      assert byte_size(bin1) > byte_size(bin2)
    end
  end

  test "new image from other image" do
    {:ok, im} = Image.new_from_file(img_path("puppies.jpg"))
    {:ok, new_im} = Image.new_from_image(im, [250])

    assert Image.width(im) == Image.width(new_im)
    assert Image.height(im) == Image.height(new_im)
    assert Image.bands(new_im) == 1
  end

  test "image has an alpha band" do
    {:ok, im} = Image.new_from_file(img_path("puppies.jpg"))
    refute Image.has_alpha?(im)

    {:ok, im} = Image.new_from_file(img_path("alpha_band.png"))
    assert Image.has_alpha?(im)
  end

  test "kill/1 stops the next evaluation" do
    {:ok, im} = Image.new_from_file(img_path("puppies.jpg"))
    {:ok, im} = Vix.Vips.Operation.invert(im)

    :ok = Image.kill(im)
    assert {:error, _} = Image.write_to_buffer(im, ".png")
    assert {:ok, _} = Image.write_to_buffer(im, ".png")
  end

  describe "new_from_enum" do
    test "new_from_enum" do
      {:ok, image} =
        File.stream!(img_path("puppies.jpg"), 1024, [])
        |> Image.new_from_enum("")

      out_path = Briefly.create!(extname: ".png")
      :ok = Image.write_to_file(image, out_path)

      stat = File.stat!(out_path)
      assert stat.size > 0 and stat.type == :regular
    end

    @tag capture_log: true
    test "new_from_enum invalid data write" do
      {:error, "argument must be stream of iodata"} = Image.new_from_enum(1..100)
      {:error, "Failed to find loader for the source"} = Image.new_from_enum(["not an image"])
    end

    test "premature end of new_from_enum" do
      {:error, "Failed to create image from VipsSource"} =
        File.stream!(img_path("puppies.jpg"), 100, [])
        |> Stream.take(1)
        |> Image.new_from_enum("")
    end

    test "passing options as keyword" do
      {:ok, img1} = Image.new_from_file(img_path("puppies.jpg"))

      {:ok, img2} =
        File.stream!(img_path("puppies.jpg"), 100, [])
        |> Image.new_from_enum(shrink: 2)

      assert Image.width(img1) == 2 * Image.width(img2)
    end

    test "passing options as string" do
      {:ok, img1} = Image.new_from_file(img_path("puppies.jpg"))

      {:ok, img2} =
        File.stream!(img_path("puppies.jpg"), 1024, [])
        |> Image.new_from_enum("[shrink=2]")

      assert Image.width(img1) == 2 * Image.width(img2)
    end
  end

  describe "write_to_stream" do
    test "write_to_stream" do
      {:ok, im} = Image.new_from_file(img_path("puppies.jpg"))

      out_path = Briefly.create!(extname: ".png")

      :ok =
        Image.write_to_stream(im, ".png")
        |> Stream.into(File.stream!(out_path))
        |> Stream.run()

      stat = File.stat!(out_path)
      assert stat.size > 0 and stat.type == :regular
    end

    test "a multi-chunk stream can be read in full after repeated early halts" do
      {:ok, image} = Image.new_from_file(img_path("puppies.jpg"))
      stream = Image.write_to_stream(image, ".png", compression: 0)

      for _ <- 1..5, do: assert([_chunk] = Enum.take(stream, 1))

      chunks = Enum.to_list(stream)
      assert length(chunks) > 1
      assert {:ok, decoded} = Image.new_from_buffer(IO.iodata_to_binary(chunks))
      assert_images_equal(image, decoded)
    end

    test "concurrent saves of small images complete without losing a stream" do
      # A small save can finish before its worker's thread handle is ready.
      image = Vix.Vips.Operation.black!(64, 64, bands: 3)

      1..16
      |> Task.async_stream(
        fn _ ->
          Enum.each(1..100, fn _ ->
            png = Image.write_to_stream(image, ".png") |> Enum.into(<<>>)
            assert <<137, "PNG", _::binary>> = png
          end)
        end,
        max_concurrency: 16,
        timeout: 10_000
      )
      |> Enum.each(fn result -> assert {:ok, :ok} = result end)
    end

    test "more concurrent streams to files than dirty IO schedulers" do
      {:ok, im} = Image.new_from_file(img_path("puppies.jpg"))
      # file writes need dirty IO schedulers, so waiting saves must not hold them
      concurrency = 3 * :erlang.system_info(:dirty_io_schedulers)

      1..concurrency
      |> Task.async_stream(
        fn _ ->
          Image.write_to_stream(im, ".png", compression: 0)
          |> Stream.into(File.stream!(Briefly.create!(extname: ".png")))
          |> Stream.run()
        end,
        max_concurrency: concurrency,
        timeout: 10_000
      )
      |> Enum.each(fn result -> assert {:ok, :ok} = result end)
    end

    test "stalled readers do not hold up other streams" do
      {:ok, im} = Image.new_from_file(img_path("puppies.jpg"))
      stream = Image.write_to_stream(im, ".png", compression: 0)
      parent = self()

      # more than the saves that can run at once
      stalled =
        for _ <- 1..20 do
          spawn(fn ->
            Enum.each(stream, fn _chunk ->
              send(parent, :stalled)
              Process.sleep(:infinity)
            end)
          end)
        end

      for _ <- stalled, do: assert_receive(:stalled, 5_000)

      assert Task.async(fn -> Enum.count(stream) end) |> Task.await(5_000) > 1

      Enum.each(stalled, &Process.exit(&1, :kill))
    end

    test "stream stops when the reader exits normally without closing it" do
      {:ok, im} = Image.new_from_file(img_path("puppies.jpg"))
      stream = Image.write_to_stream(im, ".png", compression: 0)
      parent = self()

      spawn(fn ->
        {:suspended, _, _} =
          Enumerable.reduce(stream, {:cont, nil}, fn _, _ -> {:suspend, nil} end)

        {:links, [pipe]} = Process.info(self(), :links)
        send(parent, {:pipe, pipe})
      end)

      assert_receive {:pipe, pipe}
      ref = Process.monitor(pipe)
      assert_receive {:DOWN, ^ref, :process, ^pipe, _}
    end

    test "raises when the save fails after the stream is closed" do
      {:ok, im} = Image.new_from_file(img_path("puppies.jpg"))

      # the TIFF saver needs to seek, and closes the stream before it fails
      assert_raise Image.Error, fn ->
        Image.write_to_stream(im, ".tif") |> Stream.run()
      end
    end

    test "raises on an option value of the wrong type" do
      {:ok, im} = Image.new_from_file(img_path("puppies.jpg"))

      assert_raise Image.Error, fn ->
        Image.write_to_stream(im, ".jpg", background: :x) |> Stream.run()
      end
    end

    test "write_to_stream with invalid suffix" do
      {:ok, im} = Image.new_from_file(img_path("puppies.jpg"))

      out_path = Briefly.create!(extname: ".png")

      assert_raise Vix.Vips.Image.Error, fn ->
        Image.write_to_stream(im, ".invalid")
        |> Stream.into(File.stream!(out_path))
        |> Stream.run()
      end
    end

    test "passing options as keyword" do
      {:ok, im} = Image.new_from_file(img_path("puppies.jpg"))

      buf1 =
        Image.write_to_stream(im, ".png", compression: 0)
        |> Enum.into([])

      {:ok, buf2} = Image.write_to_buffer(im, ".png", compression: 9)

      assert IO.iodata_length(buf1) > byte_size(buf2)
    end

    test "passing options as string" do
      {:ok, im} = Image.new_from_file(img_path("puppies.jpg"))

      buf1 =
        Image.write_to_stream(im, ".png[compression=0]")
        |> Enum.into([])

      {:ok, buf2} = Image.write_to_buffer(im, ".png", compression: 9)

      assert IO.iodata_length(buf1) > byte_size(buf2)
    end
  end

  test "new_from_binary" do
    {:ok, im} = Image.new_from_file(img_path("puppies.jpg"))
    # same image in raw pixel format
    bin = File.read!(img_path("puppies.raw"))

    assert {:ok, image} =
             Image.new_from_binary(
               bin,
               Image.width(im),
               Image.height(im),
               Image.bands(im),
               Image.format(im)
             )

    out_path = Briefly.create!(extname: ".png")
    :ok = Image.write_to_file(image, out_path)

    stat = File.stat!(out_path)
    assert stat.size > 0 and stat.type == :regular
  end

  test "write_to_binary" do
    {:ok, im} = Image.new_from_file(img_path("black.jpg"))
    assert {:ok, bin} = Image.write_to_binary(im)

    expected_bin_size = Image.width(im) * Image.height(im) * Image.bands(im)

    assert IO.iodata_length(bin) == expected_bin_size
    assert :binary.copy(<<0>>, expected_bin_size) == bin
  end

  test "write_to_tensor" do
    {:ok, im} = Image.new_from_file(img_path("black.jpg"))
    assert {:ok, %Vix.Tensor{} = tensor} = Image.write_to_tensor(im)

    assert tensor.shape == {Image.height(im), Image.width(im), Image.bands(im)}

    expected_bin_size = Image.width(im) * Image.height(im) * Image.bands(im)
    assert tensor.data == :binary.copy(<<0>>, expected_bin_size)
  end

  test "to_list" do
    {:ok, im} = Image.new_from_file(img_path("black.jpg"))

    {:ok, list} = Image.to_list(im)

    assert length(list) == Image.height(im)
    assert length(hd(list)) == Image.width(im)
    assert length(hd(hd(list))) == Image.bands(im)
  end

  test "supported_saver_suffixes" do
    {:ok, list} = Image.supported_saver_suffixes()

    for suffix <- ~w(.jpeg .png .gif .tiff .vips .raw) do
      assert suffix in list
    end
  end

  test "supported_loader_suffixes" do
    {:ok, list} = Image.supported_loader_suffixes()

    for suffix <- ~w(.jpeg .png .gif .tiff .vips .svg) do
      assert suffix in list
    end
  end

  test "new_from_binary and write_to_binary endianness handling" do
    {width, height} = {125, 125}

    # generate a test pixel data in native endianness
    bin =
      for y <- 1..height, into: <<>> do
        for x <- 1..width, into: <<>> do
          <<y * 2.0::native-float-32, 0::native-float-32, x * 2.0::native-float-32>>
        end
      end

    {:ok, img} = Image.new_from_binary(bin, width, height, 3, :VIPS_FORMAT_FLOAT)

    # endianness file read from disk and from memory must be same
    {:ok, expected} = Image.new_from_file(img_path("gradient.png"))
    assert_images_equal(expected, img)

    out_path = Briefly.create!(extname: ".v")
    :ok = Image.write_to_file(img, out_path)

    {:ok, vimg} = Image.new_from_file(out_path)
    {:ok, vbin} = Image.write_to_binary(vimg)

    # endianness file written to disk and memory must be same
    assert bin == vbin
  end

  test "to_list and get_pixel return complex values as tuples" do
    for {format, size} <- [VIPS_FORMAT_COMPLEX: 32, VIPS_FORMAT_DPCOMPLEX: 64] do
      # 2x2 image with 2 bands, each band is a real and an imaginary part
      bin = for value <- 1..16, into: <<>>, do: <<value::native-float-size(size)>>
      {:ok, im} = Image.new_from_binary(bin, 2, 2, 2, format)

      assert {:ok,
              [
                [[{1.0, 2.0}, {3.0, 4.0}], [{5.0, 6.0}, {7.0, 8.0}]],
                [[{9.0, 10.0}, {11.0, 12.0}], [{13.0, 14.0}, {15.0, 16.0}]]
              ]} == Image.to_list(im)

      assert {:ok, [{13.0, 14.0}, {15.0, 16.0}]} == Image.get_pixel(im, 1, 1)
    end
  end

  test "get_pixel" do
    {:ok, im} = Image.new_from_file(img_path("puppies.jpg"))
    assert {:ok, [r, g, b]} = Image.get_pixel(im, 10, 10)
    assert [r, g, b] == [80, 101, 62]

    {:ok, im} = Image.new_from_file(img_path("black.jpg"))
    assert {:ok, [0]} = Image.get_pixel(im, 10, 10)

    {:ok, im} = Image.new_from_file(img_path("alpha_band.png"))
    assert {:ok, [r, g, b, a]} = Image.get_pixel(im, 50, 10)
    assert [r, g, b, a] == [247, 247, 247, 255]
  end

  test "get_pixel!" do
    {:ok, im} = Image.new_from_file(img_path("puppies.jpg"))
    assert [x, y, z] = Image.get_pixel!(im, 10, 10)
    assert [x, y, z] == [80, 101, 62]

    assert_raise Image.Error, "Bad extract area. Ensure params are not out of bound", fn ->
      Image.get_pixel!(im, 10, 1000)
    end
  end

  test "copy_memory" do
    {:ok, im} = Image.new_from_file(img_path("puppies.jpg"))

    # Test successful copy
    assert {:ok, memory_im} = Image.copy_memory(im)
    assert %Image{} = memory_im

    # Verify the copied image has the same properties
    assert Image.width(memory_im) == Image.width(im)
    assert Image.height(memory_im) == Image.height(im)
    assert Image.bands(memory_im) == Image.bands(im)

    # Verify pixel data is identical
    assert Image.get_pixel!(memory_im, 10, 10) == Image.get_pixel!(im, 10, 10)

    # Test that copy_memory can be called multiple times
    assert {:ok, _memory_im2} = Image.copy_memory(memory_im)
  end
end
