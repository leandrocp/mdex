defmodule MDEx.ParserChoice do
  @moduledoc false

  @key {__MODULE__, :installed}

  @spec parser() :: module()
  def parser do
    case Application.get_env(:mdex, :parser) do
      nil -> :persistent_term.get(@key, nil) || installed()
      parser -> implemented!(parser)
    end
  end

  @spec installed() :: module()
  defp installed do
    Application.ensure_loaded(:mdex)

    case Application.get_env(:mdex, :parser) do
      nil -> :global.trans({@key, self()}, &detect_once/0, [node()])
      parser -> implemented!(parser)
    end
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

                {:mdex_native, "~> 0.4.1"}
                {:mdex_pure, "~> 0.1"}

            or set `config :mdex, parser: MyParser` in config/config.exs for another parser.
            """
        end

      :persistent_term.put(@key, implemented!(parser))
      parser
    end
  end

  @spec implemented!(module()) :: module()
  defp implemented!(parser) do
    cond do
      function_exported?(parser, :validate_options, 1) ->
        parser

      not Code.ensure_loaded?(parser) ->
        raise """
        #{inspect(parser)} is not available. The project being compiled must list the package that defines it in the deps of its mix.exs.
        """

      function_exported?(parser, :validate_options, 1) ->
        parser

      parser == MDExNative ->
        raise """
        MDExNative does not export validate_options/1, so it does not implement MDEx.Parser.
        MDEx 0.16 needs mdex_native 0.4.1 or later. Set it in your deps:

            {:mdex_native, "~> 0.4.1"}

        and run `mix deps.update mdex_native`.
        """

      true ->
        raise "#{inspect(parser)} does not implement MDEx.Parser: it does not export validate_options/1."
    end
  end
end
