defmodule MDEx.ParserChoice do
  @moduledoc false

  @compiled Application.compile_env(:mdex, :parser)
  @described if(@compiled, do: "`config :mdex, parser: #{inspect(@compiled)}`", else: "no `config :mdex, parser:`")
  @key {__MODULE__, :parser}

  @spec parser() :: module()
  def parser do
    case :persistent_term.get(@key, nil) do
      nil -> :global.trans({@key, self()}, &select_once/0, [node()])
      parser -> parser
    end
  end

  @spec select_once() :: module()
  defp select_once do
    case :persistent_term.get(@key, nil) do
      nil ->
        Application.ensure_loaded(:mdex)
        parser = select(Application.get_env(:mdex, :parser))
        :persistent_term.put(@key, parser)
        parser

      parser ->
        parser
    end
  end

  @spec select(module() | nil) :: module()
  defp select(runtime) when runtime != @compiled do
    raise """
    MDEx read #{@described} at compile time, and the value is now #{inspect(runtime)}. \
    Set the key in config/config.exs, not in config/runtime.exs.\
    """
  end

  defp select(nil), do: detect(Code.ensure_loaded?(MDExNative), Code.ensure_loaded?(MDExPure))
  defp select(parser), do: parser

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
end
