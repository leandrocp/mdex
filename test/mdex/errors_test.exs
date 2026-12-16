defmodule MDEx.ErrorsTest do
  use ExUnit.Case, async: true

  describe "InvalidInputError" do
    test "raises with custom message" do
      error = %MDEx.InvalidInputError{found: :invalid}

      assert Exception.message(error) =~ "expected either a Markdown string or a MDEx.Document struct"
      assert Exception.message(error) =~ ":invalid"
    end

    test "says Markdown that is not valid UTF-8 is not valid UTF-8" do
      message = Exception.message(%MDEx.InvalidInputError{found: <<97, 255, 98>>})

      assert message =~ "Markdown is not valid UTF-8"
      assert message =~ "<<97, 255, 98>>"
      refute message =~ "expected either"
    end

    test "keeps the message for a valid string" do
      message = Exception.message(%MDEx.InvalidInputError{found: "a\n\nb"})

      assert message =~ "expected either a Markdown string or a MDEx.Document struct"
      refute message =~ "UTF-8"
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
