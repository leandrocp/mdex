defmodule Mix.Tasks.Mdex.InstallTest do
  use ExUnit.Case

  import Igniter.Test

  defp install(argv, opts \\ []), do: opts |> test_project() |> Igniter.compose_task("mdex.install", argv)

  defp content(igniter, path), do: igniter.rewrite |> Rewrite.source!(path) |> Rewrite.Source.get(:content)

  # The packages the installer adds to a new project, sorted.
  defp deps(igniter) do
    {:ok, deps} =
      ~r/defp deps do\s+(\[.*?\])\s+end/s |> Regex.run(content(igniter, "mix.exs"), capture: :all_but_first) |> hd() |> Code.string_to_quoted()

    deps |> Enum.map(&elem(&1, 0)) |> Enum.sort()
  end

  defp mix_exs(deps) do
    """
    defmodule Test.MixProject do
      use Mix.Project

      def project, do: [app: :test, version: "0.1.0", deps: deps()]

      defp deps do
        #{deps}
      end
    end
    """
  end

  test "--yes installs mdex_native without a highlighter" do
    igniter = install(["--yes"])

    assert deps(igniter) == [:mdex_native]
    assert content(igniter, "config/config.exs") == "import Config\nconfig :mdex, parser: MDExNative\n"
  end

  test "fetches the packages it adds" do
    assert_has_task(install(["--yes"]), "deps.get", [])
  end

  test "native with lumis adds the common bundle and compiles Lumis into mdex_native" do
    igniter = install(["--parser", "native", "--syntax-highlighter-engine", "lumis"])

    assert deps(igniter) == [:lumis_wasm_bundle_common, :mdex_native]
    assert content(igniter, "config/config.exs") =~ "config :mdex_native, syntax_highlighter: :lumis"
  end

  test "native with syntect compiles Syntect into mdex_native" do
    igniter = install(["--parser", "native", "--syntax-highlighter-engine", "syntect"])

    assert deps(igniter) == [:mdex_native]
    assert content(igniter, "config/config.exs") =~ "config :mdex_native, syntax_highlighter: :syntect"
  end

  test "native with makeup adds makeup and its Elixir lexer" do
    igniter = install(["--parser", "native", "--syntax-highlighter-engine", "makeup"])

    assert deps(igniter) == [:makeup, :makeup_elixir, :mdex_native]
    refute content(igniter, "config/config.exs") =~ "syntax_highlighter"
  end

  test "pure with lumis adds lumis and the common bundle" do
    igniter = install(["--parser", "pure", "--syntax-highlighter-engine", "lumis"])

    assert deps(igniter) == [:lumis, :lumis_wasm_bundle_common, :mdex_pure]
    assert content(igniter, "config/config.exs") == "import Config\nconfig :mdex, parser: MDExPure\n"
  end

  test "pure with lumis requires the versions that highlight together" do
    mix_exs = content(install(["--parser", "pure", "--syntax-highlighter-engine", "lumis"]), "mix.exs")

    assert mix_exs =~ ~s({:mdex_pure, "~> 0.1.3"})
    assert mix_exs =~ ~s({:lumis, "~> 0.10.14"})
  end

  test "pure rejects syntect" do
    ["--parser", "pure", "--syntax-highlighter-engine", "syntect"]
    |> install()
    |> assert_has_issue("--syntax-highlighter-engine must be one of none, lumis, makeup, got: syntect")
  end

  test "keeps the parser the project already has" do
    igniter = install(["--yes"], files: %{"mix.exs" => mix_exs(~s([{:mdex_pure, "~> 0.1"}]))})

    assert_unchanged(igniter, "mix.exs")
    assert content(igniter, "config/config.exs") =~ "config :mdex, parser: MDExPure"
  end

  test "--yes replaces a parser version that MDEx does not support" do
    igniter = install(["--yes"], files: %{"mix.exs" => mix_exs(~s([{:mdex_native, "~> 0.4"}]))})

    assert content(igniter, "mix.exs") =~ ~s({:mdex_native, "~> 0.5"})
  end

  test "--parser replaces the configured parser" do
    igniter =
      install(["--yes", "--parser", "native"],
        files: %{
          "mix.exs" => mix_exs(~s([{:mdex_pure, "~> 0.1"}])),
          "config/config.exs" => "import Config\nconfig :mdex, parser: MDExPure\n"
        }
      )

    assert content(igniter, "config/config.exs") == "import Config\nconfig :mdex, parser: MDExNative\n"
  end

  describe "without options" do
    setup do
      shell = Mix.shell()
      Mix.shell(Mix.Shell.Process)
      on_exit(fn -> Mix.shell(shell) end)
    end

    test "uses the answers" do
      send(self(), {:mix_shell_input, :prompt, "1"})
      send(self(), {:mix_shell_input, :prompt, "2"})

      assert deps(install([])) == [:makeup, :makeup_elixir, :mdex_pure]
    end

    test "offers syntect only with mdex_native" do
      send(self(), {:mix_shell_input, :prompt, "1"})
      send(self(), {:mix_shell_input, :prompt, "0"})
      install([])

      assert_received {:mix_shell, :prompt, ["Which syntax highlighter engine" <> choices]}
      refute choices =~ "Syntect"
    end
  end
end
