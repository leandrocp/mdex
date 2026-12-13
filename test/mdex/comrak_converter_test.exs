defmodule MDEx.ComrakConverterTest do
  use ExUnit.Case

  @nodes [
    Sourcepos,
    FrontMatter,
    BlockQuote,
    List,
    ListItem,
    DescriptionList,
    DescriptionItem,
    DescriptionTerm,
    DescriptionDetails,
    CodeBlock,
    HtmlBlock,
    Paragraph,
    Heading,
    ThematicBreak,
    FootnoteDefinition,
    FootnoteReference,
    Table,
    TableRow,
    TableCell,
    Text,
    TaskItem,
    SoftBreak,
    LineBreak,
    Code,
    HtmlInline,
    Raw,
    Emph,
    Strong,
    Strikethrough,
    Highlight,
    Insert,
    Superscript,
    Link,
    Image,
    ShortCode,
    Math,
    MultilineBlockQuote,
    Escaped,
    WikiLink,
    Underline,
    Subscript,
    SpoileredText,
    Subtext,
    EscapedTag,
    Alert,
    Callout,
    CalloutTitle,
    CommentInline,
    MultilineComment,
    BlockId,
    LinkReferenceDefinition,
    GridTable,
    GridTableRow,
    GridTableCell,
    GridTableColumn,
    MathBlock,
    BlockDirective,
    HeexBlock,
    HeexInline
  ]

  test "native nodes have the same fields as mdex nodes" do
    for suffix <- @nodes do
      mdex_fields = fields(Module.concat(MDEx, suffix))
      native_fields = fields(Module.concat(MDExNative.Comrak, suffix))

      assert native_fields == mdex_fields, "field mismatch for #{inspect(suffix)}"
    end
  end

  test "native document keeps only Comrak AST fields" do
    assert fields(MDExNative.Comrak.Document) == [:nodes, :sourcepos]
    assert fields(MDExNative.Comrak.Document) -- fields(MDEx.Document) == []
  end

  test "Obsidian nodes survive parsing, JSON, native conversion, traversal, and rendering" do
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

    native = MDEx.ComrakConverter.from_mdex(document)
    assert MDEx.ComrakConverter.to_mdex(native).nodes == document.nodes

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

  test "a parse time of zero, nil, or a generous limit leaves the output unchanged" do
    html = MDEx.to_html!(@slow_markdown)

    for parse_time <- [0, 60_000, nil] do
      assert MDEx.to_html!(@slow_markdown, budget: [parse_time: parse_time]) == html
    end
  end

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

  test "a parse memory of zero, nil, or a generous limit leaves the output unchanged" do
    html = MDEx.to_html!(@slow_markdown)

    for parse_memory <- [0, 1_000_000_000, nil] do
      assert MDEx.to_html!(@slow_markdown, budget: [parse_memory: parse_memory]) == html
    end
  end

  test "grid tables, math blocks, and block IDs survive parsing, JSON, native conversion, traversal, and rendering" do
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

    native = MDEx.ComrakConverter.from_mdex(document)
    assert MDEx.ComrakConverter.to_mdex(native).nodes == document.nodes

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

  test "link reference definitions survive parsing, JSON, native conversion, and rendering" do
    markdown = "[Foo  Bar]: /u \"T\"\n\n> [a\\]b]: /v\n\n[foo bar] [a\\]b]\n"
    options = [parse: [leave_link_reference_definitions: true]]
    document = MDEx.parse_document!(markdown, options)

    assert [
             %MDEx.LinkReferenceDefinition{label: "Foo Bar", url: "/u", title: "T"},
             %MDEx.BlockQuote{nodes: [%MDEx.LinkReferenceDefinition{label: "a\\]b", url: "/v", title: ""}]},
             %MDEx.Paragraph{nodes: [%MDEx.Link{url: "/u", title: "T"}, _, %MDEx.Link{url: "/v", title: ""}]}
           ] = document.nodes

    assert [%MDEx.BlockQuote{nodes: []}, %MDEx.Paragraph{}] = MDEx.parse_document!(markdown).nodes

    native = MDEx.ComrakConverter.from_mdex(document)
    assert MDEx.ComrakConverter.to_mdex(native).nodes == document.nodes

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

  test "converts native document structs to mdex structs" do
    document = %MDExNative.Comrak.Document{
      nodes: [
        %MDExNative.Comrak.Heading{
          nodes: [%MDExNative.Comrak.Text{literal: "Hello"}],
          level: 1
        }
      ]
    }

    assert %MDEx.Document{nodes: [%MDEx.Heading{nodes: [%MDEx.Text{literal: "Hello"}]}]} =
             MDEx.ComrakConverter.to_mdex(document)
  end

  test "preserves escaped character children through MDEx conversion" do
    options = [parse: [escaped_char_spans: true], render: [escaped_char_spans: true]]

    native_document = MDExNative.Comrak.parse_document!(~S(\*escaped\*), options)
    mdex_document = MDEx.ComrakConverter.to_mdex(native_document)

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
           } = mdex_document

    rebuilt = MDEx.ComrakConverter.from_mdex(mdex_document)

    assert MDExNative.Comrak.document_to_commonmark!(rebuilt, options) == "\\*escaped\\*\n"

    assert MDExNative.Comrak.document_to_html!(rebuilt, options) ==
             "<p><span data-escaped-char>*</span>escaped<span data-escaped-char>*</span></p>\n"
  end

  test "defaults missing attrs to nil" do
    native_code =
      %MDExNative.Comrak.Code{literal: "elixir"}
      |> Map.delete(:attrs)

    assert %MDEx.Code{literal: "elixir", attrs: nil} =
             MDEx.ComrakConverter.to_mdex(native_code)
  end

  test "rebuilds structs when source and target fields differ" do
    native_code =
      %MDExNative.Comrak.Code{literal: "elixir"}
      |> Map.delete(:attrs)
      |> Map.put(:future_field, true)

    assert %MDEx.Code{literal: "elixir", attrs: nil} =
             MDEx.ComrakConverter.to_mdex(native_code)
  end

  test "converts mdex document structs to native structs" do
    document = %MDEx.Document{
      nodes: [
        %MDEx.Paragraph{
          nodes: [%MDEx.Code{literal: "elixir"}]
        }
      ]
    }

    native_document = MDEx.ComrakConverter.from_mdex(document)

    assert %MDExNative.Comrak.Document{
             nodes: [
               %MDExNative.Comrak.Paragraph{nodes: [%MDExNative.Comrak.Code{literal: "elixir"}]}
             ]
           } = native_document

    assert native_document |> Map.from_struct() |> Map.keys() |> Enum.sort() == [
             :nodes,
             :sourcepos
           ]
  end

  test "a highlighter the parser package was built without returns MDEx.SyntaxHighlightError" do
    markdown = "```elixir\n1\n```"
    options = [syntax_highlight: [engine: :syntect]]

    assert {:error, %MDEx.SyntaxHighlightError{message: "Syntect is not enabled." <> _}} = MDEx.to_html(markdown, options)

    assert_raise MDEx.SyntaxHighlightError, fn ->
      MDEx.to_html!(markdown, options)
    end
  end

  test "raises on non-convertible structs" do
    assert_raise ArgumentError, "cannot convert URI", fn ->
      MDEx.ComrakConverter.to_mdex(%URI{path: "/"})
    end
  end

  test "round-trips every struct MDExNative.Comrak defines" do
    natives = native_structs()
    refute Enum.empty?(natives)

    for module <- natives do
      ["MDExNative", "Comrak", suffix] = Module.split(module)
      native = module.__struct__()
      mdex = MDEx.ComrakConverter.to_mdex(native)

      assert mdex.__struct__ == Module.concat(MDEx, suffix)
      assert MDEx.ComrakConverter.from_mdex(mdex) == native
    end
  end

  defp native_structs do
    for module <- Application.spec(:mdex_native, :modules),
        match?(["MDExNative", "Comrak", _suffix], Module.split(module)),
        Code.ensure_loaded?(module) and function_exported?(module, :__struct__, 0),
        do: module
  end

  defp fields(module) do
    module.__struct__()
    |> Map.from_struct()
    |> Map.keys()
    |> Enum.sort()
  end
end
