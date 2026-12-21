defmodule MDEx.ParserTest do
  use ExUnit.Case

  alias MDEx.ParserTest.Tracked

  defmodule CompileEnvTracer do
    @spec trace(tuple(), Macro.Env.t()) :: :ok
    def trace({:compile_env, :mdex, [:parser], _return}, %Macro.Env{module: module}) do
      send(self(), {:compile_env, module})
      :ok
    end

    def trace(_event, _env), do: :ok
  end

  test "a module with ~MD reads the :parser compile env" do
    compile_tracked(MDEx.ParserTest.TrackedEnv)

    assert_received {:compile_env, MDEx.ParserTest.TrackedEnv}
  end

  test "a module with ~MD lists every file of the parser's ebin as an external resource" do
    compile_tracked(Tracked)

    ebin = MDEx.ParserChoice.parser() |> :code.which() |> List.to_string() |> Path.dirname()
    expected = ebin |> Path.join("*") |> Path.wildcard() |> Enum.sort()

    assert Enum.sort(Tracked.resources()) == expected
    assert Path.join(ebin, "#{Application.get_application(MDEx.ParserChoice.parser())}.app") in expected
  end

  @spec compile_tracked(module()) :: [{module(), binary()}]
  defp compile_tracked(module) do
    source = """
    defmodule #{inspect(module)} do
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
  end

  @obsidian_markdown "> [!Custom|meta]- **Title**\n> A %%hidden%% ![[page|label]]\n\n%%\nblock comment\n%%\n"
  @obsidian_options [extension: [ofm_callouts: true, ofm_comments: true, wikilinks_title_after_pipe: true]]

  describe "Obsidian nodes" do
    setup do
      document = MDEx.parse_document!(@obsidian_markdown, @obsidian_options)
      [callout | _] = document.nodes
      %{document: document, callout: callout, decoded: MDEx.parse_document!({:json, MDEx.to_json!(document)}, @obsidian_options)}
    end

    test "parse into a callout, its title, a multiline comment, an inline comment and an embedded wiki-link", %{document: document} do
      assert [%MDEx.Callout{callout_type: "custom", metadata: "meta", fold: :collapsed} = callout, %MDEx.MultilineComment{closed: true}] =
               document.nodes

      assert [%MDEx.CalloutTitle{}, %MDEx.Paragraph{}] = callout.nodes
      assert [%MDEx.CommentInline{literal: "hidden"}] = document[MDEx.CommentInline]
      assert [%MDEx.WikiLink{embed: true, url: "page"}] = document[MDEx.WikiLink]
    end

    test "enumerate the nodes they hold", %{callout: callout} do
      [title | _] = callout.nodes

      assert Enum.any?(callout, &match?(%MDEx.Text{literal: "Title"}, &1))
      assert Enum.any?(title, &match?(%MDEx.Strong{}, &1))
    end

    test "are fragments", %{callout: callout} do
      assert MDEx.Document.fragment?(callout)
      assert MDEx.Document.fragment?(%MDEx.CommentInline{})
    end

    test "an inline comment enumerates as itself" do
      assert Enum.to_list(%MDEx.CommentInline{literal: "hidden"}) == [%MDEx.CommentInline{literal: "hidden"}]
    end

    test "survive a JSON round trip", %{document: document, decoded: decoded} do
      assert decoded.nodes == document.nodes
    end

    test "write the fold of a callout and the embed of a wiki-link to XML", %{decoded: decoded} do
      assert MDEx.to_xml!(decoded) =~ ~s(fold="collapsed")
      assert MDEx.to_xml!(decoded) =~ ~s(embed="true")
    end

    test "write an embedded wiki-link to Markdown", %{decoded: decoded} do
      assert MDEx.to_markdown!(decoded) =~ "![[page|label]]"
    end

    test "write a callout to Markdown with its type, metadata and fold", %{callout: callout} do
      assert MDEx.to_markdown!(%MDEx.Document{nodes: [callout]}, @obsidian_options) =~ "> [!custom|meta]- **Title**"
    end

    test "render the fold and title of a callout to HTML and drop comments" do
      html = MDEx.to_html!(@obsidian_markdown, @obsidian_options)

      assert html =~ ~s(data-callout-fold="collapsed")
      assert html =~ "<strong>Title</strong>"
      refute html =~ "hidden"
      refute html =~ "block comment"
    end

    test "render to the HTML of their Markdown from a parsed or a JSON-decoded document", %{document: document, decoded: decoded} do
      html = MDEx.to_html!(@obsidian_markdown, @obsidian_options)

      assert MDEx.to_html!(document) == html
      assert MDEx.to_html!(decoded) == html
    end

    test "wikilinks_ignore_embeds leaves an embedded wiki-link as text" do
      assert MDEx.to_html!("![[page]] [[page]]", extension: [wikilinks_title_after_pipe: true, wikilinks_ignore_embeds: true]) ==
               ~s(<p>![[page]] <a href="page" data-wikilink="true">page</a></p>)
    end
  end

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

  @grid_markdown "+-----+-----+\n| a   | *b* |\n+:====+====:+\n| c   | 中  |\n+-----+-----+\n\n$$\nx^2\n$$\n\nPara ^blk\n"
  @grid_options [extension: [grid_table: true, math_dollars: true, math_dollars_block: true, ofm_block_ids: true], render: [grid_table_widths: true]]

  describe "grid tables, math blocks and block IDs" do
    setup do
      document = MDEx.parse_document!(@grid_markdown, @grid_options)
      [table | _] = document.nodes
      %{document: document, table: table, decoded: MDEx.parse_document!({:json, MDEx.to_json!(document)}, @grid_options)}
    end

    test "parse into their nodes, with grid table columns, sections and cells", %{document: document} do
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
    end

    test "a grid table enumerates the nodes in its cells", %{table: table} do
      assert Enum.any?(table, &match?(%MDEx.Emph{}, &1))
    end

    test "a grid table is a fragment", %{table: table} do
      assert MDEx.Document.fragment?(table)
    end

    test "a block ID enumerates as itself" do
      assert Enum.to_list(%MDEx.BlockId{name: "blk"}) == [%MDEx.BlockId{name: "blk"}]
    end

    test "survive a JSON round trip", %{document: document, decoded: decoded} do
      assert decoded.nodes == document.nodes
    end

    test "write grid table alignments and widths to XML", %{decoded: decoded} do
      assert MDEx.to_xml!(decoded) =~ ~s(<grid_table alignments="left right" widths="5 5">)
    end

    test "write back the Markdown they were parsed from", %{decoded: decoded} do
      assert MDEx.to_markdown!(decoded) == String.trim_trailing(@grid_markdown)
    end

    test "render grid table widths and alignments, display math and block IDs to HTML" do
      html = MDEx.to_html!(@grid_markdown, @grid_options)

      assert html =~ ~s(<col style="width:50%" />)
      assert html =~ ~s(<th align="right"><em>b</em></th>)
      assert html =~ ~s(<div data-math-style="display">\nx^2\n</div>)
      assert html =~ ~s(<p id="^blk">Para </p>)
    end

    test "render to the HTML of their Markdown from a parsed or a JSON-decoded document", %{document: document, decoded: decoded} do
      html = MDEx.to_html!(@grid_markdown, @grid_options)

      assert MDEx.to_html!(document) == html
      assert MDEx.to_html!(decoded) == html
    end
  end

  @link_reference_markdown "[Foo  Bar]: /u \"T\"\n\n> [a\\]b]: /v\n\n[foo bar] [a\\]b]\n"
  @link_reference_options [parse: [leave_link_reference_definitions: true]]

  describe "link reference definitions" do
    setup do
      document = MDEx.parse_document!(@link_reference_markdown, @link_reference_options)
      %{document: document, decoded: MDEx.parse_document!({:json, MDEx.to_json!(document)}, @link_reference_options)}
    end

    test "stay in the document with leave_link_reference_definitions", %{document: document} do
      assert [
               %MDEx.LinkReferenceDefinition{label: "Foo Bar", url: "/u", title: "T"},
               %MDEx.BlockQuote{nodes: [%MDEx.LinkReferenceDefinition{label: "a\\]b", url: "/v", title: ""}]},
               %MDEx.Paragraph{nodes: [%MDEx.Link{url: "/u", title: "T"}, _, %MDEx.Link{url: "/v", title: ""}]}
             ] = document.nodes
    end

    test "leave the document without leave_link_reference_definitions" do
      assert [%MDEx.BlockQuote{nodes: []}, %MDEx.Paragraph{}] = MDEx.parse_document!(@link_reference_markdown).nodes
    end

    test "survive a JSON round trip", %{document: document, decoded: decoded} do
      assert decoded.nodes == document.nodes
    end

    test "write their label, destination and title to XML", %{decoded: decoded} do
      assert MDEx.to_xml!(decoded) =~ ~s(<link_reference_definition label="Foo Bar" destination="/u" title="T" />)
    end

    test "write to Markdown next to the links they resolve", %{decoded: decoded} do
      assert MDEx.to_markdown!(decoded) == "[Foo Bar]: /u \"T\"\n\n> [a\\]b]: /v\n\n[foo bar](/u \"T\") [a\\]b](/v)"
    end

    test "render nothing to HTML", %{document: document} do
      assert MDEx.to_html!(document) == MDEx.to_html!(@link_reference_markdown)
    end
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
