defmodule MDEx.DocumentInspectTest do
  use ExUnit.Case, async: false

  test "inspect prints a document as a struct while Inspect.Map is not loaded" do
    if :code.is_loaded(Inspect.Map) != false do
      :code.soft_purge(Inspect.Map)
      :code.delete(Inspect.Map)
    end

    assert :code.is_loaded(Inspect.Map) == false
    assert inspect(MDEx.new()) =~ ~r/^%MDEx.Document\{/
  end
end
