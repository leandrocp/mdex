defmodule MDEx.ParserChoice do
  @moduledoc false

  @key {__MODULE__, :installed}

  @spec parser() :: module()
  def parser do
    Application.get_env(:mdex, :parser) || :persistent_term.get(@key, nil) || installed()
  end

  @spec installed() :: module()
  defp installed do
    Application.ensure_loaded(:mdex)
    Application.get_env(:mdex, :parser) || :global.trans({@key, self()}, &detect_once/0, [node()])
  end

  @spec detect_once() :: module()
  defp detect_once do
    with nil <- :persistent_term.get(@key, nil) do
      parser =
        case {Code.ensure_loaded?(MDExNative), Code.ensure_loaded?(MDExPure)} do
          {true, true} ->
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

          {true, false} ->
            MDExNative

          {false, true} ->
            MDExPure

          {false, false} ->
            raise """
            MDEx needs a parser. Add one of them to your deps:

                {:mdex_native, "~> 0.5"}
                {:mdex_pure, "~> 0.1"}

            or set `config :mdex, parser: MyParser` in config/config.exs for another parser.
            """
        end

      if parser == MDExNative and not function_exported?(MDExNative, :validate_options, 1) do
        raise """
        MDExNative does not export validate_options/1, so it does not implement MDEx.Parser.
        MDEx 0.16 needs mdex_native 0.5.0 or later. Set it in your deps:

            {:mdex_native, "~> 0.5"}

        and run `mix deps.update mdex_native`.
        """
      end

      :persistent_term.put(@key, parser)
      parser
    end
  end
end
