if Code.ensure_loaded?(Igniter) do
  defmodule Mix.Tasks.Mdex.Install do
    @shortdoc "Sets up MDEx with a parser and a syntax highlighter engine"

    @moduledoc """
    #{@shortdoc}

    Asks which parser and which engine to use, then adds their packages and config to the project.

    ## Example

    ```sh
    mix igniter.install mdex
    ```

    ## Options

    Each option answers its question:

    * `--parser` - `native` or `pure`. Defaults to the parser the project already has, else `native`.
    * `--syntax-highlighter-engine` - `none`, `lumis`, `makeup` or `syntect`. Defaults to `none`. `syntect` needs the `native` parser.

    With `--yes`, the installer asks nothing and uses the defaults:

    ```sh
    mix igniter.install mdex --yes --parser pure --syntax-highlighter-engine lumis
    ```
    """

    use Igniter.Mix.Task

    alias Igniter.Project.Config
    alias Igniter.Project.Deps

    @parsers [
      {"native", "mdex_native - Rust NIF, stable"},
      {"pure", "mdex_pure - written in Elixir, experimental"}
    ]

    @engines [
      {"none", "None - code blocks have no colors"},
      {"lumis", "Lumis - Tree-sitter parsers and Neovim themes"},
      {"makeup", "Makeup - lexers written in Elixir"},
      {"syntect", "Syntect - Sublime Text grammars"}
    ]

    @impl Igniter.Mix.Task
    def info(_argv, _composing_task) do
      %Igniter.Mix.Task.Info{
        group: :mdex,
        example: "mix igniter.install mdex",
        schema: [parser: :string, syntax_highlighter_engine: :string, yes: :boolean]
      }
    end

    @impl Igniter.Mix.Task
    def igniter(igniter) do
      with {:ok, parser} <- choose(igniter, :parser, "Which parser should MDEx use?", parsers(igniter)),
           {:ok, engine} <- choose(igniter, :syntax_highlighter_engine, "Which syntax highlighter engine should MDEx use?", engines(parser)) do
        igniter
        |> add_parser(parser, engine)
        |> add_engine(engine, parser)
        |> Igniter.add_task("deps.get")
      else
        {:error, issue} -> Igniter.add_issue(igniter, issue)
      end
    end

    # A project that already has one parser keeps it, unless `--parser` names another.
    defp parsers(igniter) do
      installed = Enum.filter(@parsers, fn {parser, _label} -> Deps.has_dep?(igniter, :"mdex_#{parser}") end)

      if igniter.args.options[:parser] || installed == [], do: @parsers, else: installed
    end

    defp engines("native"), do: @engines
    defp engines("pure"), do: List.keydelete(@engines, "syntect", 0)

    defp choose(igniter, option, question, [default | _] = choices) do
      options = igniter.args.options

      cond do
        value = options[option] ->
          if List.keymember?(choices, value, 0),
            do: {:ok, value},
            else:
              {:error, "--#{String.replace(to_string(option), "_", "-")} must be one of #{Enum.map_join(choices, ", ", &elem(&1, 0))}, got: #{value}"}

        options[:yes] ->
          {:ok, elem(default, 0)}

        true ->
          {value, _label} = Igniter.Util.IO.select(question, choices, default: default, display: &elem(&1, 1))
          {:ok, value}
      end
    end

    defp add_parser(igniter, "native", _engine) do
      igniter
      |> add_dep({:mdex_native, "~> 0.5"})
      |> Config.configure("config.exs", :mdex, [:parser], MDExNative)
    end

    defp add_parser(igniter, "pure", engine) do
      igniter
      |> add_dep({:mdex_pure, if(engine == "lumis", do: "~> 0.1.3", else: "~> 0.1")})
      |> Config.configure("config.exs", :mdex, [:parser], MDExPure)
    end

    defp add_engine(igniter, "none", _parser), do: igniter

    defp add_engine(igniter, "lumis", parser) do
      igniter
      |> enable_lumis(parser)
      |> add_dep({:lumis_wasm_bundle_common, "~> 0.1"})
      |> Igniter.add_notice("""
      Pass the engine to highlight code blocks:

          MDEx.to_html!(markdown,
            syntax_highlight: [
              engine: :lumis,
              opts: [
                formatter:
                  {:html_multi_themes, themes: [light: "github_light", dark: "github_dark"], default_theme: "light-dark()"}
              ]
            ]
          )

      Set `color-scheme: light dark` in the CSS of the page to use the dark theme.
      Languages outside the common bundle need their own package: https://docs.lumis.sh/reference/languages
      """)
    end

    defp add_engine(igniter, "makeup", _parser) do
      igniter
      |> add_dep({:makeup, "~> 1.2"})
      |> add_dep({:makeup_elixir, "~> 1.0"})
      |> Igniter.add_notice("""
      Pass the engine to highlight code blocks:

          MDEx.to_html!(markdown, syntax_highlight: [engine: :makeup])

      Makeup needs a stylesheet, and a lexer package for each language other than Elixir: https://mdex.hexdocs.pm/makeup.html
      """)
    end

    defp add_engine(igniter, "syntect", "native") do
      igniter
      |> Config.configure("config.exs", :mdex_native, [:syntax_highlighter], :syntect)
      |> Igniter.add_notice("""
      Pass the engine to highlight code blocks:

          MDEx.to_html!(markdown, syntax_highlight: [engine: :syntect, opts: [theme: "Catppuccin Macchiato"]])
      """)
    end

    defp enable_lumis(igniter, "native"), do: Config.configure(igniter, "config.exs", :mdex_native, [:syntax_highlighter], :lumis)
    defp enable_lumis(igniter, "pure"), do: add_dep(igniter, {:lumis, "~> 0.10.14"})

    defp add_dep(igniter, dep), do: Deps.add_dep(igniter, dep, yes?: igniter.args.options[:yes])
  end
end
