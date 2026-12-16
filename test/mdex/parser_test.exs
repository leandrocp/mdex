defmodule MDEx.ParserTest do
  use ExUnit.Case

  defmodule StubParser do
    @behaviour MDEx.Parser
    defstruct []

    @impl true
    @spec validate_options(MDEx.Parser.options_input()) :: {:ok, %__MODULE__{}}
    def validate_options(_options), do: {:ok, %__MODULE__{}}

    @impl true
    @spec parse_document(String.t(), %__MODULE__{}) :: {:ok, MDEx.Parser.document()}
    def parse_document(markdown, %__MODULE__{}),
      do: {:ok, %{nodes: [%MDEx.Paragraph{nodes: [%MDEx.Text{literal: "stub " <> markdown}]}], sourcepos: %MDEx.Sourcepos{}}}

    @impl true
    @spec markdown_to_html(String.t(), %__MODULE__{}) :: {:ok, String.t()}
    def markdown_to_html(markdown, %__MODULE__{}), do: {:ok, "<stub>" <> markdown <> "</stub>"}

    @impl true
    @spec markdown_to_xml(String.t(), %__MODULE__{}) :: {:ok, String.t()}
    def markdown_to_xml(markdown, %__MODULE__{}), do: {:ok, "<stub>" <> markdown <> "</stub>"}

    @impl true
    @spec document_to_html(MDEx.Parser.document(), %__MODULE__{}) :: {:ok, String.t()}
    def document_to_html(document, %__MODULE__{}), do: {:ok, "<stub>" <> text(document) <> "</stub>"}

    @impl true
    @spec document_to_xml(MDEx.Parser.document(), %__MODULE__{}) :: {:ok, String.t()}
    def document_to_xml(document, %__MODULE__{}), do: {:ok, "<stub>" <> text(document) <> "</stub>"}

    @impl true
    @spec document_to_commonmark(MDEx.Parser.document(), %__MODULE__{}) :: {:ok, String.t()}
    def document_to_commonmark(document, %__MODULE__{}), do: {:ok, text(document)}

    @impl true
    @spec anchorize(String.t()) :: String.t()
    def anchorize(text), do: text

    @impl true
    @spec dangerous_url?(String.t()) :: boolean()
    def dangerous_url?(_url), do: false

    @impl true
    @spec safe_html(String.t(), MDEx.Parser.safe_html_options()) :: String.t()
    def safe_html(html, _options), do: html

    @spec text(MDEx.Parser.document() | MDEx.Parser.md_node()) :: String.t()
    defp text(%MDEx.Text{literal: literal}), do: literal
    defp text(%{nodes: nodes}), do: Enum.map_join(nodes, &text/1)
    defp text(_node), do: ""
  end

  defmodule StubModule do
    use MDEx, parser: MDEx.ParserTest.StubParser

    @spec help() :: String.t()
    def help, do: ~MD[# Help]HTML
  end

  defmodule DefaultParserModule do
    parser = Application.compile_env(:mdex, :parser, MDExNative)
    use MDEx, parser: parser
  end

  @tag :tmp_dir
  test "MDEx compiles with no parser installed and none configured", %{tmp_dir: tmp_dir} do
    script = """
    {:ok, _, _} = Kernel.ParallelCompiler.compile_to_path(Path.wildcard("lib/**/*.ex"), #{inspect(tmp_dir)})
    """

    assert {_output, 0} = System.cmd("elixir", code_path_without_parsers(tmp_dir) ++ ["-e", script], stderr_to_stdout: true)
  end

  test "MDEx uses the configured parser, else the installed mdex_native or mdex_pure" do
    stub = fn name -> "defmodule #{name}, do: (def validate_options(_), do: {:ok, %{}}; def markdown_to_html(_, _), do: {:ok, #{inspect(name)}})" end

    cases = [
      {"config", [stub.("MDExNative"), stub.("MDExPure"), stub.("Third"), "Application.put_env(:mdex, :parser, Third)"], {0, "Third", false}},
      {"both", [stub.("MDExNative"), stub.("MDExPure")], {0, "MDExNative", true}},
      {"native", [stub.("MDExNative")], {0, "MDExNative", false}},
      {"pure", [stub.("MDExPure")], {0, "MDExPure", false}},
      {"none", [], {1, "MDEx needs a parser", false}}
    ]

    for {name, setup, {expected_status, expected_output, warned}} <- cases do
      calls = [
        "1..50 |> Task.async_stream(fn _ -> MDEx.to_html!(\"x\") end, max_concurrency: 50) |> Enum.uniq() |> Enum.each(fn {:ok, html} -> IO.puts(html) end)",
        "IO.puts(MDEx.to_html!(\"x\"))"
      ]

      script = Enum.join(setup ++ calls, "\n")
      {output, status} = System.cmd("elixir", code_path_without_parsers(nil) ++ ["-e", script], stderr_to_stdout: true)

      assert status == expected_status, "#{name}: #{output}"
      lines = String.split(output, "\n")
      assert if(status == 0, do: Enum.count(lines, &(&1 == expected_output)) == 2, else: output =~ expected_output), "#{name}: #{output}"
      assert length(String.split(output, "MDEx uses mdex_native")) == if(warned, do: 2, else: 1), "#{name}: #{output}"
    end
  end

  test "Application.put_env/3 changes the parser of the next call" do
    previous = Application.get_env(:mdex, :parser)
    Application.put_env(:mdex, :parser, StubParser)

    try do
      assert MDEx.to_html!("x") == "<stub>x</stub>"
    after
      if previous, do: Application.put_env(:mdex, :parser, previous), else: Application.delete_env(:mdex, :parser)
    end

    refute MDEx.to_html!("x") == "<stub>x</stub>"
  end

  test "use MDEx, parser: renders the module's sigils and documents with that parser" do
    assert MDEx.to_html!("x") == "<p>x</p>"
    assert StubModule.help() == "<stub># Help</stub>"
    assert StubModule.to_html!("x") == "<stub>x</stub>"
    assert StubModule.to_markdown!(StubModule.parse_document!("x")) == "stub x"
    assert {:ok, %MDEx.Text{literal: "stub x"}} = StubModule.parse_fragment("x")

    document = StubModule.new(markdown: "x") |> MDEx.Document.put_options(extension: [strikethrough: true])
    assert document.parser == StubParser
    assert MDEx.to_html!(document) == "<stub>x</stub>"
    assert MDEx.to_html!(MDEx.Document.run(document)) == "<stub>stub x</stub>"
    assert MDEx.to_html!(%MDEx.Paragraph{nodes: [%MDEx.Text{literal: "y"}]}) == "<p>y</p>"
    assert StubModule.to_html!(%MDEx.Paragraph{nodes: [%MDEx.Text{literal: "y"}]}) == "<stub>y</stub>"
    assert MDEx.to_html!("x") == "<p>x</p>"
    assert [{0, %MDEx.Document{parser: StubParser}}] = Enum.to_list(StubModule.stream(["x"]))

    for function <- [:to_html!, :to_xml!, :to_json!, :to_markdown!, :to_slack!, :to_delta!] do
      assert inspect(apply(StubModule, function, [MDEx.new(markdown: "x")])) =~ "stub", "#{function}"
    end
  end

  test "use MDEx, parser: needs no installed or configured parser" do
    script = ~S'''
    defmodule Third do
      defstruct []
      def validate_options(_), do: {:ok, %Third{}}
      def parse_document(markdown, %Third{}), do: {:ok, %{nodes: [%MDEx.Text{literal: markdown}], sourcepos: %MDEx.Sourcepos{}}}
      def markdown_to_html(markdown, %Third{}), do: {:ok, "third " <> markdown}
      def document_to_html(%{nodes: [%MDEx.Text{literal: text}]}, %Third{}), do: {:ok, "third " <> text}
    end

    defmodule Page do
      use MDEx, parser: Third
      def page, do: ~MD[# Page]HTML
    end

    IO.puts(Page.page())
    IO.puts(Page.to_html!("x"))
    IO.puts(Page.to_html!(Page.parse_document!("y")))
    IO.puts(Page.to_html!(%MDEx.Text{literal: "z"}))
    '''

    {output, status} = System.cmd("elixir", code_path_without_parsers(nil) ++ ["-e", script], stderr_to_stdout: true)

    assert {status, String.split(output, "\n", trim: true)} == {0, ["third # Page", "third x", "third y", "third z"]}
  end

  test "the functions of use MDEx, parser: return the same as MDEx's on the same parser" do
    plugin = fn document -> MDEx.Document.append_steps(document, empty: fn document -> %{document | nodes: []} end) end

    sources = [
      "~~a~~ [x](javascript:x) <b>c</b>",
      "# Hi\n\n- a\n- b",
      MDEx.parse_document!("**b**"),
      %MDEx.Paragraph{nodes: [%MDEx.Text{literal: "y"}]},
      123
    ]

    options = [
      [],
      [render: [unsafe: true]],
      [extension: [strikethrough: false]],
      [custom_converters: %{}],
      [plugins: [plugin]],
      [markdown: "z"],
      [document: "z"]
    ]

    functions =
      [:to_html, :to_html!, :to_xml, :to_xml!, :to_json, :to_json!, :to_markdown, :to_markdown!, :to_slack, :to_slack!] ++
        [:to_delta, :to_delta!, :parse_document, :parse_document!, :parse_fragment, :parse_fragment!]

    for function <- functions, source <- sources, option <- options do
      assert call(DefaultParserModule, function, [source, option]) == call(MDEx, function, [source, option]),
             "#{function}(#{inspect(source)}, #{inspect(option)})"
    end

    json = MDEx.to_json!("# Hi")
    assert call(DefaultParserModule, :parse_document, [{:json, json}, []]) == call(MDEx, :parse_document, [{:json, json}, []])
    assert call(DefaultParserModule, :new, [[markdown: "# Hi"]]) == call(MDEx, :new, [[markdown: "# Hi"]])
    assert call(DefaultParserModule, :stream, [["# H", "i\n\nx"]]) == call(MDEx, :stream, [["# H", "i\n\nx"]])
  end

  @spec call(module(), atom(), [MDEx.source() | keyword() | [String.t()] | {:json, String.t()} | integer()]) ::
          {:ok, MDEx.Document.t() | String.t() | list() | MDEx.Document.md_node()} | {:error, Exception.t()} | {:raised, module()} | nil
  defp call(module, function, args) do
    {result, _warnings} =
      ExUnit.CaptureIO.with_io(:stderr, fn ->
        try do
          module |> apply(function, args) |> then(&if(match?(%Stream{}, &1), do: Enum.to_list(&1), else: &1)) |> normalize()
        rescue
          error -> {:raised, error.__struct__}
        end
      end)

    result
  end

  @spec normalize(result) :: result when result: var
  defp normalize(%MDEx.Document{} = document), do: %{document | parser: nil}
  defp normalize(%{document: %MDEx.Document{} = document} = error), do: %{error | document: normalize(document)}
  defp normalize(tuple) when is_tuple(tuple), do: tuple |> Tuple.to_list() |> Enum.map(&normalize/1) |> List.to_tuple()
  defp normalize(list) when is_list(list), do: Enum.map(list, &normalize/1)
  defp normalize(other), do: other

  @spec code_path_without_parsers(Path.t() | nil) :: [String.t()]
  defp code_path_without_parsers(out_dir) do
    removed = Enum.reject([Path.join(Mix.Project.app_path(), "ebin"), out_dir], &is_nil/1)

    :code.get_path()
    |> Enum.map(&List.to_string/1)
    |> Enum.reject(&(Path.expand(&1) in removed or String.ends_with?(&1, ["/mdex_native/ebin", "/mdex_pure/ebin"])))
    |> Enum.flat_map(&["-pa", &1])
    |> then(&if(out_dir, do: &1, else: &1 ++ ["-pa", Path.join(Mix.Project.app_path(), "ebin")]))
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
