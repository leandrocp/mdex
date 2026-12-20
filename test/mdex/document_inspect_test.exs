defmodule MDEx.DocumentInspectTest do
  use ExUnit.Case, async: false

  test "inspect prints a document as a struct while Inspect.Map is not loaded" do
    format = Application.get_env(:mdex, :inspect_format)
    Application.put_env(:mdex, :inspect_format, :struct)
    on_exit(fn -> Application.put_env(:mdex, :inspect_format, format) end)

    if :code.is_loaded(Inspect.Map) != false do
      :code.soft_purge(Inspect.Map)
      :code.delete(Inspect.Map)
    end

    assert :code.is_loaded(Inspect.Map) == false
    assert inspect(MDEx.new()) =~ ~r/^%MDEx.Document\{/
  end
end
