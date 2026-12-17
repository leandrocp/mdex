defmodule MDEx.ParserTest do
  use ExUnit.Case

  alias MDEx.ParserTest.Tracked

  @tag :tmp_dir
  test "MDEx uses the parser key of each call, else the installed mdex_native or mdex_pure", %{tmp_dir: tmp_dir} do
    ebin = compile_lib(tmp_dir)

    stub = fn name ->
      "defmodule #{name}, do: (def validate_options(_), do: {:ok, %{parser: #{name}}}; def markdown_to_html(_, %{parser: p}), do: {:ok, \"#{name}/\#{inspect(p)}\"})"
    end

    old = fn name -> "defmodule #{name}, do: (def markdown_to_html(_, _), do: {:ok, \"old\"})" end

    old_message = ["MDExNative does not export validate_options/1", ~s({:mdex_native, "~> 0.4.1"}), "mix deps.update mdex_native"]

    key = fn parser -> "Application.put_env(:mdex, :parser, #{parser})" end
    call = "IO.puts(MDEx.to_html!(\"x\"))"

    calls =
      "1..50 |> Task.async_stream(fn _ -> MDEx.to_html!(\"x\") end, max_concurrency: 50) |> Enum.uniq() |> Enum.each(fn {:ok, html} -> IO.puts(html) end)"

    third = [stub.("MDExNative"), stub.("MDExPure"), stub.("Third"), stub.("Other")]

    cases = [
      {"both", [], [stub.("MDExNative"), stub.("MDExPure"), calls, call], {0, ["MDExNative/MDExNative", "MDExNative/MDExNative"]}, true},
      {"native", [], [stub.("MDExNative"), calls, call], {0, ["MDExNative/MDExNative", "MDExNative/MDExNative"]}, false},
      {"pure", [], [stub.("MDExPure"), calls, call], {0, ["MDExPure/MDExPure", "MDExPure/MDExPure"]}, false},
      {"none", [], [calls], {1, "MDEx needs a parser"}, false},
      {"key", [], third ++ [key.("Third"), calls, call], {0, ["Third/Third", "Third/Third"]}, false},
      {"key change", [], third ++ [key.("Third"), call, key.("Other"), call], {0, ["Third/Third", "Other/Other"]}, false},
      {"key after detection", [], third ++ [call, key.("Third"), call, "Application.delete_env(:mdex, :parser)", call],
       {0, ["MDExNative/MDExNative", "Third/Third", "MDExNative/MDExNative"]}, true},
      {"app env", ["--erl", "-mdex parser 'Elixir.Third'"], third ++ [call], {0, ["Third/Third"]}, false},
      {"missing app env", ["--erl", "-mdex parser 'Elixir.Missing'"], [call], {1, ["Missing is not available", "deps of its mix.exs"], "mdex_native"},
       false},
      {"old native", [], [old.("MDExNative"), call], {1, old_message}, false},
      {"old native and pure", [], [old.("MDExNative"), stub.("MDExPure"), call], {1, old_message}, true},
      {"old key", [], [old.("Third"), key.("Third"), call], {1, ["Third does not implement MDEx.Parser"], "mdex_native"}, false},
      {"missing key", [], [key.("Missing"), call], {1, ["Missing is not available", "deps of its mix.exs"], "mdex_native"}, false}
    ]

    for {name, erl, script, expected, warned} <- cases do
      {output, status} = System.cmd("elixir", code_path(ebin) ++ erl ++ ["-e", Enum.join(script, "\n")], stderr_to_stdout: true)
      {warnings, lines} = output |> String.split("\n", trim: true) |> Enum.split_with(&(&1 =~ "MDEx uses mdex_native"))

      case expected do
        {0, expected_lines} -> assert {status, lines} == {0, expected_lines}, "#{name}: #{output}"
        {1, messages} -> assert status == 1 and Enum.all?(List.wrap(messages), &(output =~ &1)), "#{name}: #{output}"
        {1, messages, absent} -> assert status == 1 and Enum.all?(messages, &(output =~ &1)) and not (output =~ absent), "#{name}: #{output}"
      end

      assert length(warnings) == if(warned, do: 1, else: 0), "#{name}: #{output}"
    end
  end

  defmodule CompileEnvTracer do
    @spec trace(tuple(), Macro.Env.t()) :: :ok
    def trace({:compile_env, :mdex, [:parser], _return}, %Macro.Env{module: module}) do
      send(self(), {:compile_env, module})
      :ok
    end

    def trace(_event, _env), do: :ok
  end

  test "a module with ~MD tracks the parser key and every file of the parser's ebin" do
    source = """
    defmodule MDEx.ParserTest.Tracked do
      import MDEx.Sigil
      def page, do: ~MD[# Page]HTML
      def help, do: ~MD[# Help]HTML
      def resources, do: @external_resource
    end
    """

    tracers = Code.get_compiler_option(:tracers)
    Code.put_compiler_option(:tracers, [CompileEnvTracer | tracers])

    try do
      Code.compile_string(source)
    after
      Code.put_compiler_option(:tracers, tracers)
    end

    ebin = MDEx.ParserChoice.parser() |> :code.which() |> List.to_string() |> Path.dirname()
    expected = ebin |> Path.join("*") |> Path.wildcard() |> Enum.sort()

    assert_received {:compile_env, Tracked}
    assert Enum.sort(Tracked.resources()) == expected
    assert Path.join(ebin, "#{Application.get_application(MDEx.ParserChoice.parser())}.app") in expected
  end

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
