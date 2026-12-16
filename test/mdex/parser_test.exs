defmodule MDEx.ParserTest do
  use ExUnit.Case

  @tag :tmp_dir
  test "MDEx compiles when the configured parser is not compiled yet", %{tmp_dir: tmp_dir} do
    assert {output, 0} = compile_lib(tmp_dir, MDEx.NotCompiledParser, [], Path.wildcard("lib/**/*.ex"))
    assert output =~ "parser: MDEx.NotCompiledParser"
  end

  @tag :tmp_dir
  test "MDEx uses the configured parser, else the installed mdex_native or mdex_pure", %{tmp_dir: tmp_dir} do
    cases = [
      {"config", MDExPure, [], {0, MDExPure, false}},
      {"both", nil, [], {0, MDExNative, true}},
      {"native", nil, [:mdex_pure], {0, MDExNative, false}},
      {"pure", nil, [:mdex_native], {0, MDExPure, false}},
      {"none", nil, [:mdex_native, :mdex_pure], {1, nil, false}}
    ]

    cases
    |> Task.async_stream(
      fn {name, configured, removed, expected} ->
        {output, status} = compile_lib(Path.join(tmp_dir, name), configured, removed, ["lib/mdex/parser_choice.ex"])
        {name, output, status, expected}
      end,
      timeout: :infinity,
      max_concurrency: 2
    )
    |> Enum.each(fn {:ok, {name, output, status, {expected_status, parser, warned}}} ->
      assert status == expected_status, "#{name}: #{output}"
      assert output =~ "and MDEx uses mdex_native" == warned, "#{name}: #{output}"

      if parser,
        do: assert(output =~ "parser: #{inspect(parser)}", "#{name}: #{output}"),
        else: assert(output =~ "MDEx needs a parser", "#{name}: #{output}")
    end)
  end

  @spec compile_lib(Path.t(), module() | nil, [atom()], [Path.t()]) :: {String.t(), non_neg_integer()}
  defp compile_lib(out_dir, configured, removed_apps, files) do
    File.mkdir_p!(out_dir)
    removed = Enum.map([:mdex | removed_apps], &Path.join(List.to_string(:code.lib_dir(&1)), "ebin"))
    paths = Enum.reject(:code.get_path(), &(Path.expand(List.to_string(&1)) in removed))

    script = """
    if #{inspect(configured)}, do: Application.put_env(:mdex, :parser, #{inspect(configured)})
    {:ok, _, _} = Kernel.ParallelCompiler.compile_to_path(#{inspect(files)}, #{inspect(out_dir)})
    IO.puts("parser: " <> inspect(MDEx.ParserChoice.parser()))
    """

    args = Enum.flat_map(paths, &["-pa", List.to_string(&1)]) ++ ["-e", script]
    System.cmd("elixir", args, cd: File.cwd!(), stderr_to_stdout: true)
  end

  test "Obsidian nodes survive parsing, JSON, traversal, and rendering" do
    markdown = "> [!Custom|meta]- **Title**\n> A %%hidden%% ![[page|label]]\n\n%%\nblock comment\n%%\n"
    options = [extension: [ofm_callouts: true, ofm_comments: true, wikilinks_title_after_pipe: true]]
    document = MDEx.parse_document!(markdown, options)

    assert [%MDEx.Callout{callout_type: "custom", metadata: "meta", fold: :collapsed} = callout, %MDEx.MultilineComment{closed: true}] =
             document.nodes

    assert [%MDEx.CalloutTitle{} = title, %MDEx.Paragraph{}] = callout.nodes
    assert [%MDEx.CommentInline{literal: "hidden"}] = document[MDEx.CommentInline]
    assert [%MDEx.WikiLink{embed: true, url: "page"}] = document[MDEx.WikiLink]
    assert Enum.any?(callout, &match?(%MDEx.Text{literal: "Title"}, &1))
    assert Enum.any?(title, &match?(%MDEx.Strong{}, &1))
    assert MDEx.Document.fragment?(callout)
    assert MDEx.Document.fragment?(%MDEx.CommentInline{})
    assert Enum.to_list(%MDEx.CommentInline{literal: "hidden"}) == [%MDEx.CommentInline{literal: "hidden"}]

    json = MDEx.to_json!(document)
    decoded = MDEx.parse_document!({:json, json}, options)
    assert decoded.nodes == document.nodes
    assert MDEx.to_xml!(decoded) =~ ~s(fold="collapsed")
    assert MDEx.to_xml!(decoded) =~ ~s(embed="true")
    assert MDEx.to_markdown!(decoded) =~ "![[page|label]]"
    assert MDEx.to_markdown!(%MDEx.Document{nodes: [callout]}, options) =~ "> [!custom|meta]- **Title**"

    html = MDEx.to_html!(markdown, options)
    assert html =~ ~s(data-callout-fold="collapsed")
    assert html =~ "<strong>Title</strong>"
    refute html =~ "hidden"
    refute html =~ "block comment"
    assert MDEx.to_html!(document) == html
    assert MDEx.to_html!(decoded) == html

    assert MDEx.to_html!("![[page]] [[page]]", extension: [wikilinks_title_after_pipe: true, wikilinks_ignore_embeds: true]) ==
             ~s(<p>![[page]] <a href="page" data-wikilink="true">page</a></p>)
  end

  # Takes well over a millisecond to parse even in a release build, and holds far more than 1 KB.
  @slow_markdown String.duplicate("a *b* [c](d) ", 50_000)

  @tag :budget
  test "the budget reaches every native parse; non-bang functions return the error" do
    budget = [budget: [parse_time: 1]]
    document = MDEx.new([markdown: @slow_markdown] ++ budget)

    for function <- [:parse_document, :to_html, :to_xml, :to_json, :to_delta, :to_slack] do
      assert {:error, %MDEx.ParseTimeExceededError{parse_time: 1}} =
               apply(MDEx, function, [@slow_markdown, budget])

      assert_raise MDEx.ParseTimeExceededError, fn ->
        apply(MDEx, :"#{function}!", [@slow_markdown, budget])
      end
    end

    for function <- [:to_html, :to_xml, :to_json, :to_delta, :to_slack, :to_markdown] do
      assert {:error, %MDEx.ParseTimeExceededError{}} = apply(MDEx, function, [document])
    end

    assert {%MDEx.Document{halted: true}, %MDEx.ParseTimeExceededError{}} = MDEx.Document.run(document)

    assert_raise MDEx.ParseTimeExceededError, fn ->
      [@slow_markdown] |> MDEx.stream(budget) |> Enum.to_list()
    end
  end

  @tag :budget
  test "a parse time of zero, nil, or a generous limit leaves the output unchanged" do
    html = MDEx.to_html!(@slow_markdown)

    for parse_time <- [0, 60_000, nil] do
      assert MDEx.to_html!(@slow_markdown, budget: [parse_time: parse_time]) == html
    end
  end

  @tag :budget
  test "the memory budget reaches every native parse; non-bang functions return the error" do
    budget = [budget: [parse_memory: 1_000]]
    document = MDEx.new([markdown: @slow_markdown] ++ budget)

    for function <- [:parse_document, :to_html, :to_xml, :to_json, :to_delta, :to_slack] do
      assert {:error, %MDEx.ParseMemoryExceededError{parse_memory: 1_000}} =
               apply(MDEx, function, [@slow_markdown, budget])

      assert_raise MDEx.ParseMemoryExceededError, fn ->
        apply(MDEx, :"#{function}!", [@slow_markdown, budget])
      end
    end

    for function <- [:to_html, :to_xml, :to_json, :to_delta, :to_slack, :to_markdown] do
      assert {:error, %MDEx.ParseMemoryExceededError{}} = apply(MDEx, function, [document])
    end

    assert {%MDEx.Document{halted: true}, %MDEx.ParseMemoryExceededError{}} = MDEx.Document.run(document)

    assert_raise MDEx.ParseMemoryExceededError, fn ->
      [@slow_markdown] |> MDEx.stream(budget) |> Enum.to_list()
    end
  end

  @tag :budget
  test "a parse memory of zero, nil, or a generous limit leaves the output unchanged" do
    html = MDEx.to_html!(@slow_markdown)

    for parse_memory <- [0, 1_000_000_000, nil] do
      assert MDEx.to_html!(@slow_markdown, budget: [parse_memory: parse_memory]) == html
    end
  end

  test "grid tables, math blocks, and block IDs survive parsing, JSON, traversal, and rendering" do
    markdown = "+-----+-----+\n| a   | *b* |\n+:====+====:+\n| c   | 中  |\n+-----+-----+\n\n$$\nx^2\n$$\n\nPara ^blk\n"
    options = [extension: [grid_table: true, math_dollars: true, math_dollars_block: true, ofm_block_ids: true], render: [grid_table_widths: true]]
    document = MDEx.parse_document!(markdown, options)

    assert [
             %MDEx.GridTable{
               columns: [
                 %MDEx.GridTableColumn{alignment: :left, width: 5},
                 %MDEx.GridTableColumn{alignment: :right, width: 5}
               ]
             } = table,
             %MDEx.MathBlock{literal: "x^2\n", closed: true},
             %MDEx.Paragraph{nodes: [%MDEx.Text{literal: "Para "}, %MDEx.BlockId{name: "blk"}]}
           ] = document.nodes

    assert [
             %MDEx.GridTableRow{section: :head},
             %MDEx.GridTableRow{section: :body, nodes: [_, %MDEx.GridTableCell{column: 1, colspan: 1, rowspan: 1}]}
           ] =
             table.nodes

    assert Enum.any?(table, &match?(%MDEx.Emph{}, &1))
    assert MDEx.Document.fragment?(table)
    assert Enum.to_list(%MDEx.BlockId{name: "blk"}) == [%MDEx.BlockId{name: "blk"}]

    decoded = MDEx.parse_document!({:json, MDEx.to_json!(document)}, options)
    assert decoded.nodes == document.nodes
    assert MDEx.to_xml!(decoded) =~ ~s(<grid_table alignments="left right" widths="5 5">)
    assert MDEx.to_markdown!(decoded) == String.trim_trailing(markdown)

    html = MDEx.to_html!(markdown, options)
    assert html =~ ~s(<col style="width:50%" />)
    assert html =~ ~s(<th align="right"><em>b</em></th>)
    assert html =~ ~s(<div data-math-style="display">\nx^2\n</div>)
    assert html =~ ~s(<p id="^blk">Para </p>)
    assert MDEx.to_html!(document) == html
    assert MDEx.to_html!(decoded) == html
  end

  test "link reference definitions survive parsing, JSON, and rendering" do
    markdown = "[Foo  Bar]: /u \"T\"\n\n> [a\\]b]: /v\n\n[foo bar] [a\\]b]\n"
    options = [parse: [leave_link_reference_definitions: true]]
    document = MDEx.parse_document!(markdown, options)

    assert [
             %MDEx.LinkReferenceDefinition{label: "Foo Bar", url: "/u", title: "T"},
             %MDEx.BlockQuote{nodes: [%MDEx.LinkReferenceDefinition{label: "a\\]b", url: "/v", title: ""}]},
             %MDEx.Paragraph{nodes: [%MDEx.Link{url: "/u", title: "T"}, _, %MDEx.Link{url: "/v", title: ""}]}
           ] = document.nodes

    assert [%MDEx.BlockQuote{nodes: []}, %MDEx.Paragraph{}] = MDEx.parse_document!(markdown).nodes

    decoded = MDEx.parse_document!({:json, MDEx.to_json!(document)}, options)
    assert decoded.nodes == document.nodes
    assert MDEx.to_xml!(decoded) =~ ~s(<link_reference_definition label="Foo Bar" destination="/u" title="T" />)
    assert MDEx.to_markdown!(decoded) == "[Foo Bar]: /u \"T\"\n\n> [a\\]b]: /v\n\n[foo bar](/u \"T\") [a\\]b](/v)"
    assert MDEx.to_html!(document) == MDEx.to_html!(markdown)
  end

  test "render: [attributes: true] renders parsed attributes on headings and code blocks" do
    markdown = "# Hi {#x .y}\n\n```text {.z}\nx\n```\n"
    options = [extension: [header_attributes: true, fenced_code_attributes: true], syntax_highlight: nil]

    assert MDEx.to_html!(markdown, Keyword.put(options, :render, unsafe: true, attributes: true)) ==
             ~s(<h1 id="x" class="y">Hi</h1>\n<pre class="z"><code class="language-text">x\n</code></pre>)

    assert MDEx.to_html!(markdown, Keyword.put(options, :render, unsafe: true)) ==
             ~s(<h1>Hi</h1>\n<pre><code class="language-text">x\n</code></pre>)
  end

  test "preserves escaped character children through the parser" do
    options = [parse: [escaped_char_spans: true], render: [escaped_char_spans: true]]
    document = MDEx.parse_document!(~S(\*escaped\*), options)

    assert %MDEx.Document{
             nodes: [
               %MDEx.Paragraph{
                 nodes: [
                   %MDEx.Escaped{nodes: [%MDEx.Text{literal: "*"}]},
                   %MDEx.Text{literal: "escaped"},
                   %MDEx.Escaped{nodes: [%MDEx.Text{literal: "*"}]}
                 ]
               }
             ]
           } = document

    assert MDEx.to_markdown!(document) == "\\*escaped\\*"
    assert MDEx.to_html!(document) == "<p><span data-escaped-char>*</span>escaped<span data-escaped-char>*</span></p>"
  end

  @tag :syntax_highlight
  test "a highlighter the parser package was built without returns MDEx.SyntaxHighlightError" do
    markdown = "```elixir\n1\n```"
    options = [syntax_highlight: [engine: :syntect]]

    assert {:error, %MDEx.SyntaxHighlightError{message: "Syntect is not enabled." <> _}} = MDEx.to_html(markdown, options)

    assert_raise MDEx.SyntaxHighlightError, fn ->
      MDEx.to_html!(markdown, options)
    end
  end
end
