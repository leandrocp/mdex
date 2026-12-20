defmodule MDEx.ParserChoiceTest do
  use ExUnit.Case

  @call "IO.puts(MDEx.to_html!(\"x\"))"

  @calls "1..50 |> Task.async_stream(fn _ -> MDEx.to_html!(\"x\") end, max_concurrency: 50) |> Enum.uniq() |> Enum.each(fn {:ok, html} -> IO.puts(html) end)"

  @guarded "try do\n  MDEx.to_html!(\"x\")\nrescue\n  e -> IO.puts(Exception.message(e))\nend\nIO.inspect(:persistent_term.get({MDEx.ParserChoice, :installed}, :none))"

  @old_native [
    "MDExNative does not export validate_options/1, so it does not implement MDEx.Parser.",
    "MDEx 0.16 needs mdex_native 0.5.0 or later. Set it in your deps:",
    ~s(    {:mdex_native, "~> 0.5"}),
    "and run `mix deps.update mdex_native`.",
    ":none"
  ]

  setup_all do
    dir = Path.join(System.tmp_dir!(), "mdex_parser_test_#{System.unique_integer([:positive])}")
    File.mkdir_p!(dir)
    on_exit(fn -> File.rm_rf!(dir) end)
    %{ebin: compile_lib(dir)}
  end

  describe "the parser MDEx calls" do
    test "is mdex_native, with one warning, when mdex_native and mdex_pure are both installed", %{ebin: ebin} do
      assert run(ebin, [], [stub("MDExNative"), stub("MDExPure"), @calls, @call]) ==
               {0, ["MDExNative/MDExNative", "MDExNative/MDExNative"], 1}
    end

    test "is mdex_native when it is the only parser installed", %{ebin: ebin} do
      assert run(ebin, [], [stub("MDExNative"), @calls, @call]) == {0, ["MDExNative/MDExNative", "MDExNative/MDExNative"], 0}
    end

    test "is mdex_pure when it is the only parser installed", %{ebin: ebin} do
      assert run(ebin, [], [stub("MDExPure"), @calls, @call]) == {0, ["MDExPure/MDExPure", "MDExPure/MDExPure"], 0}
    end

    test "is missing, and MDEx raises that it needs a parser, when none is installed", %{ebin: ebin} do
      {output, status} = System.cmd("elixir", code_path(ebin) ++ ["-e", @calls], stderr_to_stdout: true)

      assert status == 1 and output =~ "MDEx needs a parser", output
      refute output =~ "MDEx uses mdex_native"
    end

    test "is the module set in the :parser key", %{ebin: ebin} do
      assert run(ebin, [], third() ++ [key("Third"), @calls, @call]) == {0, ["Third/Third", "Third/Third"], 0}
    end

    test "follows a change of the :parser key", %{ebin: ebin} do
      assert run(ebin, [], third() ++ [key("Third"), @call, key("Other"), @call]) == {0, ["Third/Third", "Other/Other"], 0}
    end

    test "follows a :parser key set after detection and deleted again", %{ebin: ebin} do
      script = third() ++ [@call, key("Third"), @call, "Application.delete_env(:mdex, :parser)", @call]

      assert run(ebin, [], script) == {0, ["MDExNative/MDExNative", "Third/Third", "MDExNative/MDExNative"], 1}
    end

    test "is the module set in the :parser key of the boot application environment", %{ebin: ebin} do
      assert run(ebin, ["--erl", "-mdex parser 'Elixir.Third'"], third() ++ [@call]) == {0, ["Third/Third"], 0}
    end

    test "is refused with the mdex_native upgrade to make when mdex_native is older than 0.5", %{ebin: ebin} do
      assert run(ebin, [], [old("MDExNative"), @guarded]) == {0, @old_native, 0}
    end

    test "is refused with the mdex_native upgrade to make when an old mdex_native is installed next to mdex_pure", %{ebin: ebin} do
      assert run(ebin, [], [old("MDExNative"), stub("MDExPure"), @guarded]) == {0, @old_native, 1}
    end
  end

  @spec run(Path.t(), [String.t()], [String.t()]) :: {non_neg_integer(), [String.t()], non_neg_integer()}
  defp run(ebin, erl, script) do
    {output, status} = System.cmd("elixir", code_path(ebin) ++ erl ++ ["-e", Enum.join(script, "\n")], stderr_to_stdout: true)
    {warnings, lines} = output |> String.split("\n", trim: true) |> Enum.split_with(&(&1 =~ "MDEx uses mdex_native"))
    {status, lines, length(warnings)}
  end

  @spec stub(String.t()) :: String.t()
  defp stub(name) do
    "defmodule #{name}, do: (def validate_options(_), do: {:ok, %{parser: #{name}}}; def to_html(_, %{parser: p}), do: {:ok, \"#{name}/\#{inspect(p)}\"})"
  end

  @spec old(String.t()) :: String.t()
  defp old(name), do: "defmodule #{name}, do: (def to_html(_, _), do: {:ok, \"old\"})"

  @spec key(String.t()) :: String.t()
  defp key(parser), do: "Application.put_env(:mdex, :parser, #{parser})"

  @spec third() :: [String.t()]
  defp third, do: [stub("MDExNative"), stub("MDExPure"), stub("Third"), stub("Other")]

  @spec compile_lib(Path.t()) :: Path.t()
  defp compile_lib(out_dir) do
    script = "{:ok, _, _} = Kernel.ParallelCompiler.compile_to_path(Path.wildcard(\"lib/**/*.ex\"), #{inspect(out_dir)})"
    assert {_output, 0} = System.cmd("elixir", code_path(nil) ++ ["-e", script], stderr_to_stdout: true)
    File.cp!(Path.join([Mix.Project.app_path(), "ebin", "mdex.app"]), Path.join(out_dir, "mdex.app"))
    out_dir
  end

  @spec code_path(Path.t() | nil) :: [String.t()]
  defp code_path(ebin) do
    app_ebin = Path.join(Mix.Project.app_path(), "ebin")

    :code.get_path()
    |> Enum.map(&List.to_string/1)
    |> Enum.reject(&(Path.expand(&1) == app_ebin or String.ends_with?(&1, ["/mdex_native/ebin", "/mdex_pure/ebin"])))
    |> Kernel.++(List.wrap(ebin))
    |> Enum.flat_map(&["-pa", &1])
  end
end
