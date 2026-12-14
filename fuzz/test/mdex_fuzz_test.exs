defmodule MDExFuzzTest do
  # Coverage-guided fuzz targets run nightly by .github/workflows/fuzz.yml.
  # `mix test` in this directory replays their seeds and saved failures in test/fixtures/fuzz.
  # To fuzz one locally: MIX_ENV=test mix fuzz test/mdex_fuzz_test.exs:<line> --max-time 60000
  use ExUnit.Case, async: true
  use ExFuzz

  alias MDEx.FragmentParser

  @moduletag timeout: 2_000

  @known_errors [MDEx.InvalidInputError, MDEx.DecodeError, MDExNative.InvalidInputError]

  @flags [
    extension: ~w(alerts autolink block_directive cjk_friendly_emphasis description_lists footnotes greentext grid_table highlight
         inline_footnotes insert math_code math_dollars multiline_block_quotes phoenix_heex shortcodes spoiler
         strikethrough subscript subtext superscript table tagfilter tasklist underline wikilinks_title_after_pipe)a,
    parse: ~w(ignore_setext relaxed_autolinks relaxed_tasklist_matching smart)a,
    render: ~w(escape experimental_minimize_commonmark full_info_string github_pre_lang hardbreaks sourcepos unsafe)a
  ]

  @all_off Map.new(@flags, fn {group, flags} -> {group, Map.new(flags, &{&1, false})} end)
  @all_on Map.new(@flags, fn {group, flags} -> {group, Map.new(flags, &{&1, true})} end)

  fuzz "every entry point returns ok or a declared error",
       source <- binary(),
       flags <- fixed_map(for {group, flags} <- @flags, do: {group, fixed_map(for flag <- flags, do: {flag, boolean()})}),
       seeds: [
         {"# Hi *there*", @all_off},
         {"| a | b |\n|---|---|\n| 1 | 2 |", @all_on},
         {"- [ ] task\n- [x] done\n\n> [!NOTE]\n> alert", @all_on},
         {"Footnote[^1]\n\n[^1]: here", @all_on},
         {"<div>raw</div> https://x.y $x$", @all_on}
       ] do
    options = for {group, flags} <- flags, do: {group, Map.to_list(flags)}

    for fun <- [&MDEx.to_html/2, &MDEx.to_xml/2, &MDEx.to_json/2, &MDEx.to_delta/2, &MDEx.to_slack/2] do
      assert_returns(fun.(source, options))
    end

    with {:ok, document} <- MDEx.parse_document(source, options) do
      for fun <- [&MDEx.to_markdown/2, &MDEx.to_html/2, &MDEx.to_xml/2, &MDEx.to_json/2] do
        assert_returns(fun.(document, options))
      end
    end
  end

  fuzz "parse_document({:json, _}) returns ok or a declared error",
       json <- string(),
       seeds: [
         ~s({"nodes":[],"node_type":"MDEx.Document"}),
         ~s({"nodes":[{"nodes":[{"literal":"hi","node_type":"MDEx.Text"}],"level":1,"setext":false,"node_type":"MDEx.Heading"}],"node_type":"MDEx.Document"})
       ] do
    with {:ok, document} <- assert_returns(MDEx.parse_document({:json, json})) do
      assert_returns(MDEx.to_html(document))
    end
  end

  fuzz "auto_close matches explicit fragment completion",
       source <- string(),
       seeds: ["**bold", "[link](http", "```ex\ncode", "<div>\n*a", "- [ ] item **x", "| a |\n|--", "1 <"] do
    expected = source |> FragmentParser.complete(preserve_pending_html: true) |> MDEx.parse_document!()

    assert MDEx.parse_document!(source, auto_close: true).nodes == expected.nodes
  end

  fuzz "streaming converges to the one-shot AST",
       source <- string(),
       chunk_size <- integer(1..24),
       seeds: [{"# a\n\nb *c*\n\n- d\n- e\n", 3}, {"```\nx\n```\n\n> q", 1}] do
    actual =
      source
      |> :binary.bin_to_list()
      |> Enum.chunk_every(chunk_size)
      |> Enum.map(&:binary.list_to_bin/1)
      |> MDEx.stream()
      |> Map.new()
      |> Enum.sort()
      |> Enum.flat_map(fn {_id, document} -> document.nodes end)

    assert actual == MDEx.parse_document!(source).nodes
  end

  defp assert_returns({:ok, _} = result), do: result
  defp assert_returns({:error, %struct{}} = result) when struct in @known_errors, do: result
  defp assert_returns(other), do: flunk("expected {:ok, _} or a declared MDEx error, got: #{inspect(other)}")
end
