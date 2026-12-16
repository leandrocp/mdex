defmodule MDEx.MixProject do
  use Mix.Project

  @source_url "https://github.com/leandrocp/mdex"
  @version "0.15.2"

  def project do
    [
      app: :mdex,
      version: @version,
      elixir: "~> 1.15",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      package: package(),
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
        examples
        guides
        mix.exs
        docs.exs
        README.md
        LICENSE.md
        CHANGELOG.md
        usage-rules.md
      ]
    ]
  end

  defp deps do
    [
      mdex_native_dep(),
      {:nimble_options, "~> 1.0"},
      {:nimble_parsec, "~> 1.0"},
      {:jason, "~> 1.0"},
      {:phoenix_live_view, "~> 0.20.0 or ~> 1.0", optional: true},
      {:lumis_wasm_elixir, "~> 0.26", only: [:dev, :test]},
      {:lumis_wasm_rust, "~> 0.26", only: [:dev, :test]},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:floki, "~> 0.35", only: :test},
      {:stream_data, "~> 1.0", only: :test}
    ]
  end

  defp mdex_native_dep do
    if path = System.get_env("MDEX_NATIVE_PATH") do
      {:mdex_native, path: path}
    else
      {:mdex_native, ">= 0.4.0"}
    end
  end

  defp aliases do
    [
      setup: ["deps.get", "compile"],
      docs: &build_docs/1,
      "gen.samples": "mdex.generate_samples"
    ]
  end

  defp build_docs(_) do
    Mix.Task.run("compile")
    ex_doc = Path.join(Mix.path_for(:escripts), "ex_doc")

    if not File.exists?(ex_doc) do
      raise "cannot build docs because the ex_doc escript is not installed, " <>
              "make sure to run `mix escript.install hex ex_doc` before"
    end

    args = ["MDEx", @version, Mix.Project.compile_path()]

    opts =
      ~w[--main MDEx --source-ref v#{@version} --source-url #{@source_url} --config docs.exs]

    System.cmd(ex_doc, args ++ opts)
  end
end
