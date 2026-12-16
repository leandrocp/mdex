defmodule MDEx.OptionsContractTest do
  use ExUnit.Case, async: true

  test "the parser package is built from this version of priv/options.exs" do
    {contract, _binding} = Code.eval_file("priv/options.exs")
    assert MDEx.Parser.adapter().options_module().contract() == contract
  end
end
