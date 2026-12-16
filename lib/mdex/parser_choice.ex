defmodule MDEx.ParserChoice do
  @moduledoc false

  @configured Application.compile_env(:mdex, :parser)
  @native Code.ensure_loaded?(MDExNative)
  @pure Code.ensure_loaded?(MDExPure)

  @parser (cond do
             @configured ->
               @configured

             @native and @pure ->
               IO.warn(
                 "mdex_native and mdex_pure are both dependencies, and MDEx uses mdex_native. " <>
                   "Set `config :mdex, parser: MDExPure` in config/config.exs to use mdex_pure, " <>
                   "or `config :mdex, parser: MDExNative` to keep mdex_native without this warning.",
                 []
               )

               MDExNative

             @native ->
               MDExNative

             @pure ->
               MDExPure

             true ->
               raise """
               MDEx needs a parser. Add one of them to your deps:

                   {:mdex_native, "~> 0.5"}
                   {:mdex_pure, "~> 0.1"}

               or set `config :mdex, parser: MyParser` in config/config.exs for another parser.
               """
           end)

  @spec parser() :: module()
  def parser, do: @parser

  @spec __mix_recompile__?() :: boolean()
  def __mix_recompile__? do
    Application.get_env(:mdex, :parser) != @configured or Code.ensure_loaded?(MDExNative) != @native or
      Code.ensure_loaded?(MDExPure) != @pure
  end
end
