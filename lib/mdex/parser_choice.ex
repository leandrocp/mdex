defmodule MDEx.ParserChoice do
  @moduledoc false

  @installed_key {__MODULE__, :installed}

  @spec parser() :: module()
  def parser do
    case Application.get_env(:mdex, :parser) do
      nil -> installed()
      parser -> parser
    end
  end

  @spec installed() :: module()
  defp installed do
    case :persistent_term.get(@installed_key, nil) do
      nil -> :global.trans({@installed_key, self()}, &detect_once/0, [node()])
      parser -> parser
    end
  end

  @spec detect_once() :: module()
  defp detect_once do
    case :persistent_term.get(@installed_key, nil) do
      nil ->
        parser = detect(Code.ensure_loaded?(MDExNative), Code.ensure_loaded?(MDExPure))
        :persistent_term.put(@installed_key, parser)
        parser

      parser ->
        parser
    end
  end

  @spec detect(boolean(), boolean()) :: module()
  defp detect(true, true) do
    IO.puts(
      :stderr,
      IO.ANSI.format([
        :yellow,
        "warning: ",
        :reset,
        "mdex_native and mdex_pure are both dependencies, and MDEx uses mdex_native. ",
        "Set `config :mdex, parser: MDExNative` in config/config.exs to keep mdex_native without this warning, ",
        "or `config :mdex, parser: MDExPure` to use mdex_pure."
      ])
    )

    MDExNative
  end

  defp detect(true, false), do: MDExNative
  defp detect(false, true), do: MDExPure

  defp detect(false, false) do
    raise """
    MDEx needs a parser. Add one of them to your deps:

        {:mdex_native, "~> 0.5"}
        {:mdex_pure, "~> 0.1"}

    or set `config :mdex, parser: MyParser` in config/config.exs for another parser.
    """
  end

  @doc false
  @spec __reset__() :: boolean()
  def __reset__, do: :persistent_term.erase(@installed_key)
end
