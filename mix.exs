defmodule MDEx.MixProject do
  use Mix.Project

  @source_url "https://github.com/leandrocp/mdex"
  @version "0.16.1"

  def project do
    [
      app: :mdex,
      version: @version,
      elixir: "~> 1.16",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      package: package(),
      docs: docs(),
      deps: deps(),
      aliases: aliases(),
      name: "MDEx",
      homepage_url: "https://github.com/leandrocp/mdex",
      description: "Fast and extensible Markdown for Elixir"
    ]
  end

  def application do
    [
      extra_applications: [:logger]
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_env), do: ["lib"]

  def cli do
    [
      preferred_envs: [
        docs: :docs,
        "hex.publish": :docs
      ]
    ]
  end

  defp package do
    [
      maintainers: ["Leandro Pereira"],
      licenses: ["MIT"],
      links: %{
        GitHub: @source_url,
        Changelog: "https://hexdocs.pm/mdex/changelog.html",
        Site: "https://mdelixir.dev",
        comrak: "https://crates.io/crates/comrak",
        ammonia: "https://crates.io/crates/ammonia",
        lumis: "https://lumis.sh"
      },
      files: ~w[
        lib/mdex.ex
        lib/mdex
        lib/mix
        examples
        guides
        mix.exs
        README.md
        LICENSE.md
        CHANGELOG.md
        usage-rules.md
      ]
    ]
  end

  defp docs do
    [
      main: "MDEx",
      logo: "assets/images/mdex_icon.png",
      source_ref: "v#{@version}",
      source_url: @source_url,
      extras: [
        "CHANGELOG.md",
        "examples/gfm.livemd",
        "examples/syntax_highlight.livemd",
        "examples/lumis.livemd",
        "examples/syntect.livemd",
        "examples/makeup.livemd",
        "examples/light_dark_theme.livemd",
        "examples/custom_theme.livemd",
        "examples/code_block_decorators.livemd",
        "examples/mermaid.livemd",
        "examples/frontmatter.livemd",
        "examples/highlight_words.livemd",
        "examples/liquid.livemd",
        "examples/phoenix_live_view_heex.livemd",
        "examples/sigil_md.livemd",
        "examples/codefence_renderers.livemd",
        {"guides/streaming.md", title: "Streaming"},
        {"guides/plugins.md", title: "Plugins"},
        {"guides/heex.md", title: "HEEx Integration"},
        {"guides/compilation.md", title: "Compilation"},
        {"guides/earmark_to_mdex.livemd", title: "Earmark to MDEx Migration"},
        {"guides/safety.md", title: "Safety"},
        {"guides/code_block_decorators.md", title: "Code Block Decorators"}
      ],
      groups_for_modules: [
        "Document Nodes": [
          MDEx.Alert,
          MDEx.BlockId,
          MDEx.LinkReferenceDefinition,
          MDEx.BlockQuote,
          MDEx.Callout,
          MDEx.CalloutTitle,
          MDEx.Code,
          MDEx.CodeBlock,
          MDEx.CommentInline,
          MDEx.DescriptionDetails,
          MDEx.DescriptionItem,
          MDEx.DescriptionList,
          MDEx.DescriptionTerm,
          MDEx.Emph,
          MDEx.Escaped,
          MDEx.EscapedTag,
          MDEx.FootnoteDefinition,
          MDEx.FootnoteReference,
          MDEx.FrontMatter,
          MDEx.GridTable,
          MDEx.GridTableCell,
          MDEx.GridTableRow,
          MDEx.Heading,
          MDEx.Highlight,
          MDEx.HtmlBlock,
          MDEx.HtmlInline,
          MDEx.Image,
          MDEx.LineBreak,
          MDEx.Link,
          MDEx.List,
          MDEx.ListItem,
          MDEx.Math,
          MDEx.MathBlock,
          MDEx.MultilineBlockQuote,
          MDEx.MultilineComment,
          MDEx.Paragraph,
          MDEx.Raw,
          MDEx.ShortCode,
          MDEx.SoftBreak,
          MDEx.SpoileredText,
          MDEx.Strikethrough,
          MDEx.Strong,
          MDEx.Subscript,
          MDEx.Subtext,
          MDEx.Superscript,
          MDEx.Table,
          MDEx.TableCell,
          MDEx.TableRow,
          MDEx.TaskItem,
          MDEx.Text,
          MDEx.ThematicBreak,
          MDEx.Underline,
          MDEx.WikiLink,
          MDEx.HeexBlock,
          MDEx.HeexInline
        ]
      ],
      groups_for_extras: [
        Examples: [
          "examples/gfm.livemd",
          "examples/syntax_highlight.livemd",
          "examples/lumis.livemd",
          "examples/syntect.livemd",
          "examples/makeup.livemd",
          "examples/light_dark_theme.livemd",
          "examples/custom_theme.livemd",
          "examples/code_block_decorators.livemd",
          "examples/mermaid.livemd",
          "examples/frontmatter.livemd",
          "examples/highlight_words.livemd",
          "examples/liquid.livemd",
          "examples/phoenix_live_view_heex.livemd",
          "examples/sigil_md.livemd",
          "examples/codefence_renderers.livemd"
        ],
        Guides: [
          "guides/streaming.md",
          "guides/plugins.md",
          "guides/heex.md",
          "guides/compilation.md",
          "guides/earmark_to_mdex.livemd",
          "guides/safety.md",
          "guides/code_block_decorators.md"
        ]
      ],
      skip_undefined_reference_warnings_on: ["CHANGELOG.md"]
    ]
  end

  defp deps do
    [
      mdex_core_dep(),
      mdex_native_dep(),
      mdex_pure_dep(),
      {:nimble_options, "~> 1.0"},
      {:nimble_parsec, "~> 1.0"},
      {:jason, "~> 1.0"},
      {:phoenix_live_view, "~> 0.20.0 or ~> 1.0", optional: true},
      {:igniter, "~> 0.5", optional: true},
      {:lumis, github: "leandrocp/lumis", branch: "main", subdir: "packages/elixir/lumis", only: :test},
      {:lumis_queries, "~> 0.26", only: [:prod, :test]},
      {:lumis_wasm_elixir, "~> 0.26", only: [:dev, :test]},
      {:lumis_wasm_rust, "~> 0.26", only: [:dev, :test]},
      {:makeup, "~> 1.2", only: [:dev, :test, :docs]},
      {:makeup_elixir, "~> 1.0", only: [:dev, :test, :docs]},
      {:ex_doc, ">= 0.0.0", only: :docs},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:floki, "~> 0.35", only: :test},
      {:stream_data, "~> 1.0", only: :test}
    ]
  end

  defp mdex_core_dep do
    if path = System.get_env("MDEX_CORE_PATH") do
      {:mdex_core, path: path}
    else
      {:mdex_core, github: "leandrocp/mdex_core", branch: "light-dark-fallback", override: true}
    end
  end

  defp mdex_native_dep do
    if path = System.get_env("MDEX_NATIVE_PATH") do
      {:mdex_native, path: path, only: [:dev, :test]}
    else
      {:mdex_native, github: "leandrocp/mdex_native", branch: "light-dark-fallback", only: [:dev, :test]}
    end
  end

  defp mdex_pure_dep do
    if path = System.get_env("MDEX_PURE_PATH") do
      {:mdex_pure, path: path, only: :test}
    else
      {:mdex_pure, github: "leandrocp/mdex_pure", branch: "light-dark-fallback", only: :test}
    end
  end

  defp aliases do
    [
      setup: ["deps.get", "compile"],
      "gen.samples": "mdex.generate_samples"
    ]
  end
end
