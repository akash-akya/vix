defmodule Vix.NifTest do
  use ExUnit.Case, async: true

  alias Vix.Nif

  import Vix.Support.Images

  test "nif_image_new_from_file" do
    path = img_path("puppies.jpg")
    {:ok, im} = Nif.nif_image_new_from_file(path)
    assert Nif.nif_g_object_type_name(im) == "VipsImage"
  end

  test "nif_image_write_area_to_binary" do
    path = img_path("puppies.jpg")
    {:ok, im} = Nif.nif_image_new_from_file(path)

    assert {:ok, {binary, 10 = width, 30 = height, 2 = bands, 0}} =
             Nif.nif_image_write_area_to_binary(im, [0, 2, 10, 30, 0, 2])

    assert IO.iodata_length(binary) == width * height * bands
  end

  describe "current native implementation" do
    @describetag :requires_current_nif

    test "image, source and boxed resources are not interchangeable" do
      {:ok, image} = Nif.nif_image_new()
      {:ok, source} = Nif.nif_source_new_from_binary("data")

      assert {:error, _} = Nif.nif_image_kill(source)
      assert {:error, _} = Nif.nif_image_new_from_source(image, "")
      assert {:error, _} = Nif.nif_image_set_metadata(image, "key", "VipsImage", source)

      ints = Nif.nif_int_array([1])
      assert {:ok, [1]} = Nif.nif_vips_int_array_to_erl_list(ints)
      assert {:error, _} = Nif.nif_vips_double_array_to_erl_list(ints)
      assert {:error, _} = Nif.nif_image_set_metadata(image, "key", "VipsArrayDouble", ints)
    end

    test "array constructors reject invalid elements" do
      {:ok, image} = Nif.nif_image_new()
      {:ok, source} = Nif.nif_source_new_from_binary("data")

      assert_raise ArgumentError, fn -> Nif.nif_int_array([1, :invalid]) end
      assert_raise ArgumentError, fn -> Nif.nif_double_array([1.0, :invalid]) end
      assert_raise ArgumentError, fn -> Nif.nif_image_array([image, source]) end
    end

    test "extract area checks do not overflow at the signed integer limit" do
      {:ok, image} = Nif.nif_image_new_from_file(img_path("puppies.jpg"))
      max = 2_147_483_647

      for params <- [[1, 0, max, 1, 0, 1], [0, 1, 1, max, 0, 1], [0, 0, 1, 1, 1, max]] do
        assert {:error, "Bad extract area" <> _} =
                 Nif.nif_image_write_area_to_binary(image, params)
      end
    end

    test "raw image dimensions and format must fit the input buffer" do
      max = 2_147_483_647
      assert {:error, _} = Nif.nif_image_new_from_binary(<<0>>, max, max, max, 0)
      assert {:error, _} = Nif.nif_image_new_from_binary(<<0>>, 1, 1, 1, -1)
      assert {:error, _} = Nif.nif_image_new_from_binary(<<0>>, 1, 1, 1, 2)
      assert {:error, _} = Nif.nif_image_new_matrix_from_array(max, max, [1.0], 1.0, 0.0)
    end

    test "metadata cannot retain its own image through another resource" do
      {:ok, image} = Nif.nif_image_new()
      {:ok, [same_image]} = Nif.nif_vips_image_array_to_erl_list(Nif.nif_image_array([image]))

      assert {:error, "Image metadata cannot reference its own image"} =
               Nif.nif_image_set_metadata(image, "preview", "VipsImage", same_image)

      assert {:error, "No such field"} = Nif.nif_image_get_header(image, "preview")
    end

    test "image array updates reject self-references and preserve the old value" do
      {:ok, image} = Nif.nif_image_new()
      {:ok, other} = Nif.nif_image_new()
      previews = Nif.nif_image_array([other])
      assert :ok = Nif.nif_image_set_metadata(image, "previews", "VipsArrayImage", previews)

      assert {:error, "Image metadata cannot reference its own image"} =
               Nif.nif_image_update_metadata(
                 image,
                 "previews",
                 Nif.nif_image_array([other, image])
               )

      assert {:ok, {"VipsArrayImage", saved}} = Nif.nif_image_get_header(image, "previews")
      assert {:ok, [_]} = Nif.nif_vips_image_array_to_erl_list(saved)
    end

    test "invalid enum and flag values leave metadata unchanged" do
      {:ok, image} = Nif.nif_image_new()

      for {type, valid, invalid, expected} <- [
            {"VipsBandFormat", 0, 200, :VIPS_FORMAT_UCHAR},
            {"VipsForeignFlags", 3, 1025, [:VIPS_FOREIGN_BIGENDIAN, :VIPS_FOREIGN_PARTIAL]}
          ] do
        assert {:error, _} = Nif.nif_image_set_metadata(image, type, type, invalid)
        assert {:error, _} = Nif.nif_image_get_header(image, type)
        assert :ok = Nif.nif_image_set_metadata(image, type, type, valid)
        assert {:error, _} = Nif.nif_image_update_metadata(image, type, invalid)
        assert {:ok, {^type, ^expected}} = Nif.nif_image_get_header(image, type)
      end
    end

    test "integer metadata keeps its full width" do
      {:ok, image} = Nif.nif_image_new()

      for {type, value} <- [
            {"guint", 4_294_967_295},
            {"gint64", -9_223_372_036_854_775_808},
            {"guint64", 18_446_744_073_709_551_615}
          ] do
        assert :ok = Nif.nif_image_set_metadata(image, type, type, value)
        assert {:ok, {^type, ^value}} = Nif.nif_image_get_header(image, type)
      end
    end

    test "filenames cannot be truncated at an embedded NUL" do
      assert_raise ArgumentError, fn ->
        Nif.nif_image_new_from_file(img_path("puppies.jpg") <> <<0>> <> ".invalid")
      end
    end

    test "native strings require exactly one trailing NUL" do
      {:ok, image} = Nif.nif_image_new()

      for value <- ["unterminated", "a\0b\0", ""] do
        assert_raise ArgumentError, fn -> Nif.nif_vips_ref_string(value) end
        assert {:error, _} = Nif.nif_image_set_metadata(image, "key", "gchararray", value)
      end
    end

    test "save stops when the reader exits" do
      parent = self()

      reader =
        spawn(fn ->
          {:ok, {_pipe, target}} = Nif.nif_target_new()
          send(parent, {:target, target})
          receive do: (:stop -> :ok)
        end)

      assert_receive {:target, target}
      {:ok, im} = Nif.nif_image_new_from_file(img_path("puppies.jpg"))

      # nobody reads, so the save waits once the pipe is full
      ref = make_ref()
      :ok = Nif.nif_image_to_target_async(ref, im, target, ".png[compression=0]")
      send(reader, :stop)

      assert_receive {^ref, {:error, _}}, 5_000
    end
  end
end
