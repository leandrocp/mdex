defmodule MDEx.InspectTreeTest do
  use ExUnit.Case, async: false
  import MDEx.Sigil

  setup do
    format = Application.get_env(:mdex, :inspect_format)
    on_exit(fn -> Application.put_env(:mdex, :inspect_format, format) end)
  end

  describe "Inspect protocol" do
    test "inspect with :struct format" do
      Application.put_env(:mdex, :inspect_format, :struct)
      assert inspect(~MD[# Test]) =~ "%MDEx.Document{"
    end

    test "inspect with :tree format" do
      Application.put_env(:mdex, :inspect_format, :tree)
      assert inspect(~MD[# Test]) =~ "#MDEx.Document(2 nodes)"
    end

    test "inspect prints a document as a struct while Inspect.Map is not loaded" do
      Application.put_env(:mdex, :inspect_format, :struct)

      if :code.is_loaded(Inspect.Map) != false do
        :code.soft_purge(Inspect.Map)
        :code.delete(Inspect.Map)
      end

      assert :code.is_loaded(Inspect.Map) == false
      assert inspect(MDEx.new()) =~ ~r/^%MDEx.Document\{/
    end
  end
end
