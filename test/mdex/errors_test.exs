defmodule MDEx.ErrorsTest do
  use ExUnit.Case, async: true

  describe "InvalidInputError" do
    test "an input of the wrong type shows its inspected text" do
      {:error, error} = MDEx.to_html(:invalid)

      assert error == MDEx.InvalidInputError.exception(reason: :invalid_type, found: :invalid)
      assert Exception.message(error) == "expected either a Markdown string or a MDEx.Document struct, got: :invalid"
    end

    test "Markdown that is not valid UTF-8 shows its first bytes" do
      {:error, error} = MDEx.to_html(<<97, 255, 98>>)

      assert %MDEx.InvalidInputError{reason: :invalid_utf8, found: <<97, 255, 98>>} = error
      assert Exception.message(error) == "Markdown is not valid UTF-8, starts with: <<97, 255, 98>>"
    end

    test "a parse result passed as the input gives a short one-line message" do
      {:error, error} = MDEx.to_html(MDEx.parse_document(String.duplicate("# Title\\n\\ntext\\n\\n", 200)))

      assert %MDEx.InvalidInputError{reason: :invalid_type} = error
      assert String.starts_with?(error.found, "{:ok, %{")
      assert byte_size(error.found) <= 64
      refute Exception.message(error) =~ "\\n"
    end

    test "Markdown that is not one fragment raises with :invalid_fragment" do
      error = assert_raise MDEx.InvalidInputError, fn -> MDEx.parse_fragment!("a\n\nb") end

      assert %MDEx.InvalidInputError{reason: :invalid_fragment, found: "a\n\nb"} = error
    end
  end

  describe "InvalidSelector" do
    test "raises with custom message" do
      error = %MDEx.InvalidSelector{selector: :bad_selector}

      assert Exception.message(error) =~ "invalid Access key selector"
      assert Exception.message(error) =~ ":bad_selector"
    end
  end
end
