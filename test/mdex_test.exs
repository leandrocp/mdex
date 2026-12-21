defmodule MDExTest do
  # Capturing stderr must not race with test-file compilation.
  use ExUnit.Case, async: false
  alias MDEx.Document
  alias MDEx.Heading
  alias MDEx.Text
  import ExUnit.CaptureIO

  doctest MDEx,
    import: true,
    except: [
      :moduledoc,
      safe_html: 2,
      to_json: 1,
      to_json: 2,
      to_json!: 1,
      to_json!: 2,
      to_heex: 1,
      to_heex: 2,
      parse_document: 1,
      parse_document: 2,
      parse_document!: 1,
      parse_document!: 2,
      traverse_and_update: 2,
      traverse_and_update: 3,
      source: 0
    ]

  defp assert_output(input, expected, opts \\ []) do
    assert {:ok, html} = MDEx.to_html(input, opts)
    # IO.puts(html)
    assert html == String.trim(expected)
  end

  @spec document_with_nested_document() :: Document.t()
  defp document_with_nested_document do
    heading = %MDEx.Heading{level: 1, nodes: [%MDEx.Text{literal: "Title"}]}
    %{MDEx.new() | nodes: [heading, MDEx.parse_document!("A *nested* paragraph")]}
  end

  @spec document_with_replaced_node() :: Document.t()
  defp document_with_replaced_node do
    "# Intro\n\n```include\nsnippet\n```\n"
    |> MDEx.parse_document!()
    |> MDEx.traverse_and_update(fn
      %MDEx.CodeBlock{info: "include"} -> MDEx.parse_document!("**included** text")
      node -> node
    end)
  end

  describe "option handling" do
    @tag :syntax_highlight
    test "inline syntax highlighting" do
      assert_output(
        ~S"""
        ```elixir
        {:mdex, "~> 0.1"}
        ```
        """,
        ~S"""
        <pre class="lumis" style="color: #abb2bf; background-color: #282c34;"><code class="language-elixir" translate="no" tabindex="0"><span class="l-line" data-line="1"><span style="color: #c678dd;">{</span><span style="color: #e06c75;">:mdex</span><span style="color: #abb2bf;">,</span> <span style="color: #98c379;">&quot;~&gt; 0.1&quot;</span><span style="color: #c678dd;">}</span></span></code></pre>
        """,
        syntax_highlight: [formatter: {:html_inline, theme: "onedark"}]
      )
    end

    @tag :syntax_highlight
    test "linked syntax highlighting" do
      assert_output(
        ~S"""
        ```elixir
        {:mdex, "~> 0.1"}
        ```
        """,
        ~S"""
        <pre class="lumis"><code class="language-elixir" translate="no" tabindex="0"><span class="l-line" data-line="1"><span class="l-punctuation-bracket">{</span><span class="l-string-special-symbol">:mdex</span><span class="l-punctuation-delimiter">,</span> <span class="l-string">&quot;~&gt; 0.1&quot;</span><span class="l-punctuation-bracket">}</span></span></code></pre>
        """,
        syntax_highlight: [formatter: {:html_linked, []}]
      )
    end

    test "syntax highlighting can be disabled with nil" do
      assert_output(
        ~S"""
        ```elixir
        {:mdex, "~> 0.1"}
        ```
        """,
        ~S"""
        <pre><code class="language-elixir">{:mdex, &quot;~&gt; 0.1&quot;}
        </code></pre>
        """,
        syntax_highlight: nil
      )
    end

    test "syntax highlighting can be disabled with false" do
      assert_output(
        ~S"""
        ```elixir
        {:mdex, "~> 0.1"}
        ```
        """,
        ~S"""
        <pre><code class="language-elixir">{:mdex, &quot;~&gt; 0.1&quot;}
        </code></pre>
        """,
        syntax_highlight: false
      )
    end

    @tag :syntax_highlight
    test "custom syntax highlight theme" do
      assert_output(
        ~S"""
        ```elixir
        {:mdex, "~> 0.1"}
        ```
        """,
        ~S"""
        <pre class="lumis" style="color: #f8f8f2; background-color: #282a36;"><code class="language-elixir" translate="no" tabindex="0"><span class="l-line" data-line="1"><span style="color: #f8f8f2;">{</span><span style="color: #bd93f9;">:mdex</span><span style="color: #f8f8f2;">,</span> <span style="color: #f1fa8c;">&quot;~&gt; 0.1&quot;</span><span style="color: #f8f8f2;">}</span></span></code></pre>
        """,
        syntax_highlight: [formatter: {:html_inline, theme: "Dracula"}]
      )
    end

    test "sanitize nil (disabled)" do
      assert MDEx.to_html!("<script>hello</script>", render: [unsafe: true], sanitize: nil) == "<script>hello</script>"
    end

    test "sanitize false (disabled)" do
      assert MDEx.to_html!("<script>hello</script>", render: [unsafe: true], sanitize: false) == "<script>hello</script>"
    end

    @tag :sanitize
    test "sanitize with default options" do
      default_options = MDEx.Document.default_sanitize_options()
      assert MDEx.to_html!("<h1>test</h1>", render: [unsafe: true], sanitize: default_options) == "<h1>test</h1>"
    end

    test "sanitize with invalid value" do
      assert_raise NimbleOptions.ValidationError, ~r/:sanitize option/, fn ->
        MDEx.to_html!("# test", sanitize: :bogus)
      end
    end

    test "unsafe_" do
      assert MDEx.to_html!("<script>hello</script>", render: [unsafe_: true]) == "<script>hello</script>"
    end

    test "LaTeX-style math delimiters" do
      assert MDEx.to_html!(~S"Inline \(1 + 2\) and display \[x = y\]", extension: [math_latex: true]) ==
               ~S'<p>Inline <span data-math-style="inline">1 + 2</span> and display <span data-math-style="display">x = y</span></p>'
    end

    test "semantic alert HTML" do
      assert MDEx.to_html!("> [!note]\n> Something of note",
               extension: [alerts: true],
               render: [alert_style: :semantic]
             ) ==
               "<aside class=\"admonition note\">\n" <>
                 "<p class=\"admonition-title\">Note</p>\n" <>
                 "<p>Something of note</p>\n" <>
                 "</aside>"
    end

    test "grid table column widths in ch" do
      assert MDEx.to_html!("+---+------+\n| a | b    |\n+---+------+\n",
               extension: [grid_table: true],
               render: [grid_table_widths: true, grid_table_width_unit: :ch]
             ) =~ ~s(<colgroup>\n<col style="width:3ch" />\n<col style="width:6ch" />\n</colgroup>)
    end
  end

  describe "to_html" do
    test "preserves curly braces in code by default" do
      assert MDEx.to_html!(~S|Inline `%{}`.|) == "<p>Inline <code>%{}</code>.</p>"

      assert MDEx.to_html!(~S"""
             ```elixir
             %{}
             ```
             """) == "<pre><code class=\"language-elixir\">%{}\n</code></pre>"
    end

    test "wrap fragment in root document" do
      assert MDEx.to_html(%MDEx.Paragraph{nodes: [%MDEx.Text{literal: "mdex"}]}) == {:ok, "<p>mdex</p>"}
    end

    test "incomplete document struct" do
      assert MDEx.to_html!(%MDEx.Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.Code{num_backticks: 1, literal: "lang = :elixir"}]}]}) ==
               "<p><code>lang = :elixir</code></p>"
    end

    test "link built with struct defaults" do
      link = %MDEx.Link{url: "https://elixir-lang.org", nodes: [%MDEx.Text{literal: "Elixir"}]}

      assert MDEx.to_html!(%Document{nodes: [%MDEx.Paragraph{nodes: [link]}]}) ==
               ~s(<p><a href="https://elixir-lang.org">Elixir</a></p>)
    end

    test "image built with struct defaults" do
      image = %MDEx.Image{url: "https://elixir-lang.org/logo.png", nodes: [%MDEx.Text{literal: "logo"}]}

      assert MDEx.to_html!(%Document{nodes: [%MDEx.Paragraph{nodes: [image]}]}) ==
               ~s(<p><img src="https://elixir-lang.org/logo.png" alt="logo" /></p>)
    end

    test "to_html/1 renders a nested document in place of it" do
      assert MDEx.to_html(document_with_nested_document()) == {:ok, "<h1>Title</h1>\n<p>A <em>nested</em> paragraph</p>"}
    end

    test "to_markdown/1 renders a nested document in place of it" do
      assert MDEx.to_markdown(document_with_nested_document()) == {:ok, "# Title\n\nA *nested* paragraph"}
    end

    test "to_xml/1 renders a nested document in place of it" do
      assert MDEx.to_xml(document_with_nested_document()) ==
               {:ok,
                "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<!DOCTYPE document SYSTEM \"CommonMark.dtd\">\n<document xmlns=\"http://commonmark.org/xml/1.0\">\n  <heading level=\"1\">\n    <text xml:space=\"preserve\">Title</text>\n  </heading>\n  <document xmlns=\"http://commonmark.org/xml/1.0\">\n    <paragraph>\n      <text xml:space=\"preserve\">A </text>\n      <emph>\n        <text xml:space=\"preserve\">nested</text>\n      </emph>\n      <text xml:space=\"preserve\"> paragraph</text>\n    </paragraph>\n  </document>\n</document>"}
    end

    test "to_html/1 renders a document that traverse_and_update/2 put in place of a node" do
      assert MDEx.to_html(document_with_replaced_node()) == {:ok, "<h1>Intro</h1>\n<p><strong>included</strong> text</p>"}
    end

    test "to_markdown/1 renders a document that traverse_and_update/2 put in place of a node" do
      assert MDEx.to_markdown(document_with_replaced_node()) == {:ok, "# Intro\n\n**included** text"}
    end

    test "to_xml/1 renders a document that traverse_and_update/2 put in place of a node" do
      assert MDEx.to_xml(document_with_replaced_node()) ==
               {:ok,
                "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<!DOCTYPE document SYSTEM \"CommonMark.dtd\">\n<document xmlns=\"http://commonmark.org/xml/1.0\">\n  <heading level=\"1\">\n    <text xml:space=\"preserve\">Intro</text>\n  </heading>\n  <document xmlns=\"http://commonmark.org/xml/1.0\">\n    <paragraph>\n      <strong>\n        <text xml:space=\"preserve\">included</text>\n      </strong>\n      <text xml:space=\"preserve\"> text</text>\n    </paragraph>\n  </document>\n</document>"}
    end

    test "deprecated :document option still works" do
      warning =
        capture_io(:stderr, fn ->
          assert {:ok, "<h1>Hello</h1>"} = MDEx.to_html(MDEx.new(), document: "# Hello")
        end)

      assert warning =~ "option :document is deprecated"
    end
  end

  describe "HEEx fragments" do
    test "renders bare HEEx nodes as HTML" do
      for node <- [
            %MDEx.HeexBlock{literal: ~s(<.icon name="hero-x-mark" />), node: "component"},
            %MDEx.HeexInline{literal: "{@name}"}
          ] do
        assert MDEx.to_html(node, render: [unsafe: true]) == {:ok, node.literal}
      end
    end

    for formatter <- [:to_html, :to_xml, :to_json, :to_delta, :to_slack] do
      test "#{formatter} wraps bare and list HEEx fragments in a document" do
        for node <- [
              %MDEx.HeexBlock{literal: ~s(<.icon name="hero-x-mark" />), node: "component"},
              %MDEx.HeexInline{literal: "{@name}"}
            ] do
          options = [render: [unsafe: true]]

          assert {:ok, expected} = apply(MDEx, unquote(formatter), [%Document{nodes: [node]}, options])
          assert apply(MDEx, unquote(formatter), [node, options]) == {:ok, expected}
          assert apply(MDEx, unquote(formatter), [[node], options]) == {:ok, expected}
        end
      end
    end
  end

  describe "to_html error handling" do
    test "invalid document" do
      assert {:error, %MDEx.DecodeError{}} = MDEx.to_html(%Document{nodes: nil})
      assert {:error, %MDEx.DecodeError{}} = MDEx.to_html(%Document{nodes: [nil]})
      assert {:error, %MDEx.DecodeError{}} = MDEx.to_html(%Document{nodes: [%MDEx.Text{literal: nil}]})
    end

    test "invalid input" do
      assert {:error, %MDEx.InvalidInputError{}} = MDEx.to_html(nil)
      assert {:error, %MDEx.InvalidInputError{}} = MDEx.to_html([])
    end
  end

  describe "to_heex" do
    test "markdown input" do
      assert {:ok, %Phoenix.LiveView.Rendered{}} = MDEx.to_heex("# Hello")
      assert "<h1>Hello</h1>" = MDEx.to_heex!("# Hello") |> MDEx.to_html!()
    end

    test "html tuple input" do
      assert {:ok, %Phoenix.LiveView.Rendered{}} = MDEx.to_heex({:html, "<p>Hello</p>"})
      assert "<p>Hello</p>" = MDEx.to_heex!({:html, "<p>Hello</p>"}) |> MDEx.to_html!()
    end

    test "document input" do
      doc = %MDEx.Document{nodes: [%MDEx.Heading{nodes: [%MDEx.Text{literal: "Hello"}], level: 1}]}
      assert {:ok, %Phoenix.LiveView.Rendered{}} = MDEx.to_heex(doc)
      assert "<h1>Hello</h1>" = MDEx.to_heex!(doc) |> MDEx.to_html!()
    end

    test "with assigns" do
      assert "<p>Hello User</p>" = MDEx.to_heex!("Hello {@name}", assigns: %{name: "User"}) |> MDEx.to_html!()
    end

    test "with keyword list assigns" do
      assert "<p>Hello User</p>" = MDEx.to_heex!("Hello {@name}", assigns: [name: "User"]) |> MDEx.to_html!()

      assert "<p>Hello User</p>" =
               MDEx.new(markdown: "Hello {@name}", assigns: [name: "Doc"])
               |> MDEx.to_heex!(assigns: [name: "User"])
               |> MDEx.to_html!()
    end

    test "with Document.assign" do
      import Phoenix.Component

      assert "<a href=\"https://elixir-lang.org\">Elixir</a>" =
               MDEx.new(markdown: ~s[<.link href={@url}>{@title}</.link>])
               |> MDEx.Document.assign(:url, "https://elixir-lang.org")
               |> MDEx.Document.assign(:title, "Elixir")
               |> MDEx.to_heex!()
               |> MDEx.to_html!()
    end

    test "Document.assign merged with to_heex assigns, to_heex wins" do
      import Phoenix.Component

      assert "<a href=\"https://hex.pm\">Hex</a>" =
               MDEx.new(markdown: ~s[<.link href={@url}>{@title}</.link>])
               |> MDEx.Document.assign(:url, "https://elixir-lang.org")
               |> MDEx.Document.assign(:title, "Elixir")
               |> MDEx.to_heex!(assigns: %{url: "https://hex.pm", title: "Hex"})
               |> MDEx.to_html!()
    end

    test "with component" do
      import Phoenix.Component

      assert "<a href=\"https://elixir-lang.org\">hello</a>" =
               MDEx.to_heex!({:html, ~s[<.link href="https://elixir-lang.org">hello</.link>]}) |> MDEx.to_html!()
    end

    @tag :syntax_highlight
    test "mixed content" do
      import Phoenix.Component

      html =
        MDEx.to_heex!(
          ~S"""
          # Hello World

          <.link href="/">Regular anchor link</.link>

          ```elixir
          IO.puts("Hello")
          ```

          <.link navigate="/?sort=asc" replace={false}>
            Sort By Price
          </.link>

          ```rust
          let result = ammonia::clean("<b><img src='' onerror=alert('hex')>I'm not trying to XSS you</b>");
          ```
          """,
          syntax_highlight: [formatter: :html_inline]
        )
        |> MDEx.to_html!()

      assert html ==
               String.trim("""
               <h1>Hello World</h1>
               <a href="/">Regular anchor link</a>
               <pre class="lumis" style="color: #abb2bf; background-color: #282c34;"><code class="language-elixir" translate="no" tabindex="0"><span class="l-line" data-line="1"><span style="color: #e5c07b;">IO</span><span style="color: #56b6c2;">.</span><span style="color: #61afef;">puts</span><span style="color: #c678dd;">(</span><span style="color: #98c379;">&quot;Hello&quot;</span><span style="color: #c678dd;">)</span></span></code></pre>
               <a href="/?sort=asc" data-phx-link="redirect" data-phx-link-state="push">
                 Sort By Price
               </a>
               <pre class="lumis" style="color: #abb2bf; background-color: #282c34;"><code class="language-rust" translate="no" tabindex="0"><span class="l-line" data-line="1"><span style="color: #c678dd;">let</span> <span style="color: #e06c75;">result</span> <span style="color: #abb2bf;">=</span> <span style="color: #e5c07b;">ammonia</span><span style="color: #abb2bf;">::</span><span style="color: #61afef;">clean</span><span style="color: #d19a66;">(</span><span style="color: #98c379;">&quot;&lt;b&gt;&lt;img src=&#39;&#39; onerror=alert(&#39;hex&#39;)&gt;I&#39;m not trying to XSS you&lt;/b&gt;&quot;</span><span style="color: #d19a66;">)</span><span style="color: #abb2bf;">;</span></span></code></pre>
               """)
    end
  end

  describe "new" do
    test "with options" do
      assert %MDEx.Document{
               nodes: [
                 %MDEx.Heading{
                   nodes: [
                     %MDEx.Text{literal: "new"}
                   ],
                   level: 1,
                   setext: false
                 }
               ],
               options: options
             } =
               MDEx.new(markdown: "# new", render: [escape: true])
               |> MDEx.Document.run()

      assert get_in(options, [:render, :escape])
    end
  end

  describe "syntax highlighting" do
    test "disabled by default" do
      expected =
        String.trim(~S"""
        <pre><code class="language-elixir">{:mdex, &quot;~&gt; 0.1&quot;}
        </code></pre>
        """)

      assert {:ok, expected} ==
               MDEx.to_html(~S"""
               ```elixir
               {:mdex, "~> 0.1"}
               ```
               """)

      assert {:ok, expected} ==
               MDEx.to_html(
                 ~S"""
                 ```elixir
                 {:mdex, "~> 0.1"}
                 ```
                 """,
                 []
               )
    end

    test "can be disabled" do
      assert_output(
        ~S"""
        ```elixir
        {:mdex, "~> 0.1"}
        ```
        """,
        ~S"""
        <pre><code class="language-elixir">{:mdex, &quot;~&gt; 0.1&quot;}
        </code></pre>
        """,
        syntax_highlight: nil
      )
    end

    @tag :syntax_highlight
    test "with invalid lang" do
      assert_output(
        ~S"""
        ```invalid
        {:mdex, "~> 0.1"}
        ```
        """,
        ~s"""
        <pre class="lumis" style="color: #abb2bf; background-color: #282c34;"><code class="language-plaintext" translate="no" tabindex="0"><span class="l-line" data-line="1">{:mdex, &quot;~&gt; 0.1&quot;}</span></code></pre>
        """,
        syntax_highlight: [formatter: :html_inline]
      )
    end

    @tag :syntax_highlight
    test "without lang" do
      assert_output(
        ~S"""
        ```
        {:mdex, "~> 0.1"}
        ```
        """,
        ~s"""
        <pre class="lumis" style="color: #abb2bf; background-color: #282c34;"><code class="language-plaintext" translate="no" tabindex="0"><span class="l-line" data-line="1">{:mdex, &quot;~&gt; 0.1&quot;}</span></code></pre>
        """,
        syntax_highlight: [formatter: :html_inline]
      )
    end
  end

  describe "syntax highlighting - html_inline" do
    @tag :syntax_highlight
    test "default options" do
      assert_output(
        ~S"""
        ```elixir
        {:mdex, "~> 0.1"}
        ```
        """,
        ~S"""
        <pre class="lumis" style="color: #abb2bf; background-color: #282c34;"><code class="language-elixir" translate="no" tabindex="0"><span class="l-line" data-line="1"><span style="color: #c678dd;">{</span><span style="color: #e06c75;">:mdex</span><span style="color: #abb2bf;">,</span> <span style="color: #98c379;">&quot;~&gt; 0.1&quot;</span><span style="color: #c678dd;">}</span></span></code></pre>
        """,
        syntax_highlight: [formatter: :html_inline]
      )
    end

    @tag :syntax_highlight
    test "built-in theme" do
      assert_output(
        ~S"""
        ```elixir
        {:mdex, "~> 0.1"}
        ```
        """,
        ~S"""
        <pre class="lumis" style="color: #cdd6f4; background-color: #1e1e2e;"><code class="language-elixir" translate="no" tabindex="0"><span class="l-line" data-line="1"><span style="color: #9399b2;">{</span><span style="color: #f2cdcd;">:mdex</span><span style="color: #9399b2;">,</span> <span style="color: #a6e3a1;">&quot;~&gt; 0.1&quot;</span><span style="color: #9399b2;">}</span></span></code></pre>
        """,
        syntax_highlight: [formatter: {:html_inline, theme: "catppuccin_mocha"}]
      )
    end

    @tag :syntax_highlight
    test "with pre_class" do
      {:ok, html} =
        MDEx.to_html(
          ~S"""
          ```elixir
          :ok
          ```
          """,
          syntax_highlight: [formatter: {:html_inline, theme: "onedark", pre_class: "my-code-block"}]
        )

      assert html =~ ~s(<pre class="lumis my-code-block")
    end

    @tag :syntax_highlight
    test "with engine and opts" do
      {:ok, html} =
        MDEx.to_html(
          ~S"""
          ```elixir
          :ok
          ```
          """,
          syntax_highlight: [
            engine: :lumis,
            opts: [formatter: {:html_inline, theme: "github_light", pre_class: "code-block-example"}]
          ]
        )

      assert html =~ ~s(<pre class="lumis code-block-example")
    end

    @tag :syntax_highlight
    test "with italic" do
      {:ok, html} =
        MDEx.to_html(
          ~S"""
          ```elixir
          # A comment styled in italic by the theme.
          defmodule Test do
          end
          ```
          """,
          syntax_highlight: [formatter: {:html_inline, theme: "catppuccin_mocha", italic: true}]
        )

      assert html =~ ~s(font-style: italic)
    end

    @tag :syntax_highlight
    test "with include_highlights" do
      {:ok, html} =
        MDEx.to_html(
          ~S"""
          ```elixir
          :atom
          ```
          """,
          syntax_highlight: [formatter: {:html_inline, theme: "onedark", include_highlights: true}]
        )

      assert html =~ ~s(data-highlight=)
    end

    @tag :syntax_highlight
    test "with highlight_lines" do
      {:ok, html} =
        MDEx.to_html(
          ~S"""
          ```elixir
          line1
          line2
          line3
          ```
          """,
          syntax_highlight: [
            formatter: {:html_inline, theme: "github_dark", highlight_lines: %{lines: [2], style: :theme}}
          ]
        )

      assert html =~
               ~s(<span class="l-line" style="display: inline-block; width: 100%; min-height: 1lh; vertical-align: top; background-color: #484f58;" data-line="2">)

      refute html =~ ~s(style="display: inline-block; width: 100%; min-height: 1lh; vertical-align: top; background-color: #484f58;" data-line="1")
      refute html =~ ~s(style="display: inline-block; width: 100%; min-height: 1lh; vertical-align: top; background-color: #484f58;" data-line="3")
    end

    @tag :syntax_highlight
    test "with highlight_lines custom style" do
      {:ok, html} =
        MDEx.to_html(
          ~S"""
          ```elixir
          line1
          line2
          ```
          """,
          syntax_highlight: [
            formatter: {:html_inline, theme: "onedark", highlight_lines: %{lines: [1], style: "background-color: yellow;", class: "hl"}}
          ]
        )

      assert html =~
               ~s(<span class="l-line hl" style="display: inline-block; width: 100%; min-height: 1lh; vertical-align: top; background-color: yellow;" data-line="1">)

      refute html =~
               ~s(class="l-line hl" style="display: inline-block; width: 100%; min-height: 1lh; vertical-align: top; background-color: yellow;" data-line="2")
    end
  end

  describe "syntax highlighting - html_linked" do
    @tag :syntax_highlight
    test "default options" do
      assert_output(
        ~S"""
        ```elixir
        {:mdex, "~> 0.1"}
        ```
        """,
        ~S"""
        <pre class="lumis"><code class="language-elixir" translate="no" tabindex="0"><span class="l-line" data-line="1"><span class="l-punctuation-bracket">{</span><span class="l-string-special-symbol">:mdex</span><span class="l-punctuation-delimiter">,</span> <span class="l-string">&quot;~&gt; 0.1&quot;</span><span class="l-punctuation-bracket">}</span></span></code></pre>
        """,
        syntax_highlight: [formatter: :html_linked]
      )
    end

    @tag :syntax_highlight
    test "with pre_class" do
      {:ok, html} =
        MDEx.to_html(
          ~S"""
          ```elixir
          :ok
          ```
          """,
          syntax_highlight: [formatter: {:html_linked, pre_class: "linked-code"}]
        )

      assert html =~ ~s(<pre class="lumis linked-code")
    end

    @tag :syntax_highlight
    test "with highlight_lines" do
      {:ok, html} =
        MDEx.to_html(
          ~S"""
          ```elixir
          line1
          line2
          line3
          ```
          """,
          syntax_highlight: [
            formatter: {:html_linked, highlight_lines: %{lines: [2], class: "hl-line"}}
          ]
        )

      assert html =~ ~s(<span class="l-line hl-line" data-line="2">)
      refute html =~ ~s(class="l-line hl-line" data-line="1")
      refute html =~ ~s(class="l-line hl-line" data-line="3")
    end

    @tag :syntax_highlight
    test "with highlight_lines range" do
      {:ok, html} =
        MDEx.to_html(
          ~S"""
          ```elixir
          line1
          line2
          line3
          ```
          """,
          syntax_highlight: [
            formatter: {:html_linked, highlight_lines: %{lines: [1..2], class: "selected"}}
          ]
        )

      assert html =~ ~s(<span class="l-line selected" data-line="1">)
      assert html =~ ~s(<span class="l-line selected" data-line="2">)
      refute html =~ ~s(class="l-line selected" data-line="3")
    end
  end

  describe "syntax highlighting - html_multi_themes" do
    @tag :syntax_highlight
    test "with themes" do
      {:ok, html} =
        MDEx.to_html(
          ~S"""
          ```elixir
          {:mdex, "~> 0.1"}
          ```
          """,
          syntax_highlight: [formatter: {:html_multi_themes, themes: [light: "github_light", dark: "github_dark"]}]
        )

      assert html =~ ~s(--lumis-light:#1f2328)
      assert html =~ ~s(--lumis-dark:#e6edf3)
    end

    @tag :syntax_highlight
    test "preserves generated pre attributes" do
      {:ok, html} =
        MDEx.to_html(
          ~S"""
          ```elixir
          IO.puts(:hello)
          ```
          """,
          syntax_highlight: [
            formatter: {:html_multi_themes, themes: [light: "catppuccin_latte", dark: "catppuccin_mocha"], default_theme: "light-dark()"}
          ]
        )

      assert html =~
               ~r'<pre class="lumis lumis-themes (?:catppuccin_latte catppuccin_mocha|catppuccin_mocha catppuccin_latte)" style="color: light-dark\(#4c4f69, #cdd6f4\); background-color: light-dark\(#eff1f5, #1e1e2e\);">'
    end

    @tag :syntax_highlight
    test "with default_theme" do
      {:ok, html} =
        MDEx.to_html(
          ~S"""
          ```elixir
          :ok
          ```
          """,
          syntax_highlight: [
            formatter: {:html_multi_themes, themes: [light: "github_light", dark: "github_dark"], default_theme: "dark"}
          ]
        )

      assert html =~ ~s(--lumis-light:)
      assert html =~ ~s(color:#)
    end

    @tag :syntax_highlight
    test "with css_variable_prefix" do
      {:ok, html} =
        MDEx.to_html(
          ~S"""
          ```elixir
          :ok
          ```
          """,
          syntax_highlight: [
            formatter: {:html_multi_themes, themes: [light: "github_light", dark: "github_dark"], css_variable_prefix: "--my-prefix"}
          ]
        )

      assert html =~ ~s(--my-prefix-light:)
      assert html =~ ~s(--my-prefix-dark:)
    end

    @tag :syntax_highlight
    test "with pre_class" do
      {:ok, html} =
        MDEx.to_html(
          ~S"""
          ```elixir
          :ok
          ```
          """,
          syntax_highlight: [
            formatter: {:html_multi_themes, themes: [light: "github_light", dark: "github_dark"], pre_class: "multi-theme-code"}
          ]
        )

      assert html =~ ~s(<pre class="lumis lumis-themes multi-theme-code)
    end

    @tag :syntax_highlight
    test "with italic" do
      {:ok, html} =
        MDEx.to_html(
          ~S"""
          ```elixir
          defmodule Test do
          end
          ```
          """,
          syntax_highlight: [
            formatter: {:html_multi_themes, themes: [light: "github_light", dark: "github_dark"], italic: true}
          ]
        )

      assert html =~ ~s(font-style:)
    end

    @tag :syntax_highlight
    test "with include_highlights" do
      {:ok, html} =
        MDEx.to_html(
          ~S"""
          ```elixir
          :atom
          ```
          """,
          syntax_highlight: [
            formatter: {:html_multi_themes, themes: [light: "github_light", dark: "github_dark"], include_highlights: true}
          ]
        )

      assert html =~ ~s(data-highlight=)
    end

    @tag :syntax_highlight
    test "with highlight_lines" do
      {:ok, html} =
        MDEx.to_html(
          ~S"""
          ```elixir
          line1
          line2
          line3
          ```
          """,
          syntax_highlight: [
            formatter: {:html_multi_themes, themes: [light: "github_light", dark: "github_dark"], highlight_lines: %{lines: [2], style: :theme}}
          ]
        )

      assert html =~
               ~s(<span class="l-line" style="display: inline-block; width: 100%; min-height: 1lh; vertical-align: top; background-color: #3b4252;" data-line="2">)

      refute html =~
               ~s(<span class="l-line" style="display: inline-block; width: 100%; min-height: 1lh; vertical-align: top; background-color: #3b4252;" data-line="1">)

      refute html =~
               ~s(<span class="l-line" style="display: inline-block; width: 100%; min-height: 1lh; vertical-align: top; background-color: #3b4252;" data-line="3">)
    end
  end

  describe "syntax highlighting - inline code" do
    @tag :syntax_highlight
    test "highlights a {:lang} suffix and removes it" do
      assert_output(
        ~S"""
        Add `{:mdex, "~> 0.1"}{:elixir}` to deps.
        """,
        ~S"""
        <p>Add <code class="lumis" style="color: #abb2bf; background-color: #282c34;"><span style="color: #c678dd;">{</span><span style="color: #e06c75;">:mdex</span><span style="color: #abb2bf;">,</span> <span style="color: #98c379;">&quot;~&gt; 0.1&quot;</span><span style="color: #c678dd;">}</span></code> to deps.</p>
        """,
        syntax_highlight: [formatter: :html_inline]
      )
    end

    @tag :syntax_highlight
    test "reads the language from attributes and keeps them" do
      assert_output(
        ~S"""
        `{:mdex, "~> 0.1"}`{#dep .language-elixir}
        """,
        ~S"""
        <p><code class="lumis language-elixir" id="dep"><span class="l-punctuation-bracket">{</span><span class="l-string-special-symbol">:mdex</span><span class="l-punctuation-delimiter">,</span> <span class="l-string">&quot;~&gt; 0.1&quot;</span><span class="l-punctuation-bracket">}</span></code></p>
        """,
        render: [unsafe: true],
        syntax_highlight: [formatter: :html_linked]
      )
    end

    @tag :syntax_highlight
    test "puts every theme on the code with html_multi_themes" do
      {:ok, html} =
        MDEx.to_html("`:ok{:elixir}`",
          syntax_highlight: [formatter: {:html_multi_themes, themes: [light: "github_light", dark: "github_dark"]}]
        )

      assert html =~
               ~s(<p><code class="lumis lumis-themes github_dark github_light" style="--lumis-dark:#e6edf3; --lumis-dark-bg:#0d1117; --lumis-light:#1f2328; --lumis-light-bg:#ffffff;"><span )

      refute html =~ "<pre"
    end

    @tag :syntax_highlight
    test "renders an unknown language as plain text without the suffix" do
      assert_output(
        "`<x>{:notalang}`",
        ~s(<p><code class="lumis" style="color: #abb2bf; background-color: #282c34;">&lt;x&gt;</code></p>\n),
        syntax_highlight: [formatter: :html_inline]
      )
    end

    @tag :syntax_highlight
    test "leaves unmarked, nohighlight, and disabled inline code alone" do
      assert_output(
        "`:ok` `{:ok}` `:ok{:elixir}`{.nohighlight}",
        "<p><code>:ok</code> <code>{:ok}</code> <code>:ok{:elixir}</code></p>\n",
        syntax_highlight: [formatter: :html_inline]
      )

      assert_output(
        "`:ok{:elixir}`",
        "<p><code>:ok{:elixir}</code></p>\n",
        syntax_highlight: [inline_code: false, formatter: :html_inline]
      )
    end
  end

  test "render emoji shortcodes" do
    assert_output(":rocket:", "<p>🚀</p>\n", extension: [shortcodes: true])
  end

  describe "parse_document" do
    test "markdown" do
      assert %MDEx.Document{
               nodes: [%MDEx.Heading{level: 1, setext: false, nodes: [%MDEx.Text{literal: "Test"}]}]
             } = MDEx.parse_document!("# Test")

      assert %MDEx.Document{
               nodes: [
                 %MDEx.HtmlBlock{
                   nodes: [],
                   block_type: 1,
                   literal: "<script type=\"module\">\n  mermaid.initialize({ startOnLoad: true })\n</script>\n"
                 }
               ]
             } =
               MDEx.parse_document!("""
               <script type="module">
                 mermaid.initialize({ startOnLoad: true })
               </script>
               """)
    end

    test "node attributes" do
      markdown = ~S"""
      # Heading {#title .primary data-level=1}

      ```elixir {#sample .wide data-ratio=100%}
      :ok
      ```

      `code`{.language-elixir}

      [link](https://example.com){#docs .external rel=nofollow} ![image](image.png){width=100%}
      """

      assert %MDEx.Document{
               nodes: [
                 %MDEx.Heading{
                   attrs: %MDEx.Attributes{
                     id: "title",
                     classes: ["primary"],
                     pairs: [{"data-level", "1"}]
                   }
                 },
                 %MDEx.CodeBlock{
                   info: "elixir",
                   attrs: %MDEx.Attributes{
                     id: "sample",
                     classes: ["wide"],
                     pairs: [{"data-ratio", "100%"}]
                   }
                 },
                 %MDEx.Paragraph{
                   nodes: [%MDEx.Code{attrs: %MDEx.Attributes{classes: ["language-elixir"]}}]
                 },
                 %MDEx.Paragraph{
                   nodes: [
                     %MDEx.Link{
                       attrs: %MDEx.Attributes{
                         id: "docs",
                         classes: ["external"],
                         pairs: [{"rel", "nofollow"}]
                       }
                     },
                     _,
                     %MDEx.Image{attrs: %MDEx.Attributes{pairs: [{"width", "100%"}]}}
                   ]
                 }
               ]
             } =
               MDEx.parse_document!(markdown,
                 extension: [
                   header_attributes: true,
                   fenced_code_attributes: true,
                   inline_code_attributes: true,
                   link_attributes: true
                 ]
               )
    end

    test "json" do
      json = MDEx.to_json!("# Test")

      assert %MDEx.Document{
               nodes: [%MDEx.Heading{level: 1, setext: false, nodes: [%MDEx.Text{literal: "Test"}]}]
             } = MDEx.parse_document!({:json, json})
    end

    test "JSON with node attributes" do
      document =
        MDEx.parse_document!("# Test {#title .primary data-level=1}",
          extension: [header_attributes: true]
        )

      assert %MDEx.Document{
               nodes: [
                 %MDEx.Heading{
                   attrs: %MDEx.Attributes{
                     id: "title",
                     classes: ["primary"],
                     pairs: [{"data-level", "1"}]
                   }
                 }
               ]
             } = MDEx.parse_document!({:json, MDEx.to_json!(document)})
    end
  end

  test "parse_fragment" do
    assert MDEx.parse_fragment!("test") == %MDEx.Text{literal: "test", sourcepos: %MDEx.Sourcepos{start: {1, 1}, end: {1, 4}}}
    assert MDEx.parse_fragment!("`elixir`") == %MDEx.Code{literal: "elixir", num_backticks: 1, sourcepos: %MDEx.Sourcepos{start: {1, 1}, end: {1, 8}}}

    assert MDEx.parse_fragment!("# Test") == %MDEx.Heading{
             level: 1,
             nodes: [%MDEx.Text{literal: "Test", sourcepos: %MDEx.Sourcepos{start: {1, 3}, end: {1, 6}}}],
             setext: false,
             closed: false,
             sourcepos: %MDEx.Sourcepos{start: {1, 1}, end: {1, 6}}
           }

    assert MDEx.parse_fragment!("- Test") == %MDEx.List{
             bullet_char: "-",
             delimiter: :period,
             list_type: :bullet,
             marker_offset: 0,
             is_task_list: false,
             nodes: [
               %MDEx.ListItem{
                 nodes: [
                   %MDEx.Paragraph{
                     nodes: [%MDEx.Text{literal: "Test", sourcepos: %MDEx.Sourcepos{start: {1, 3}, end: {1, 6}}}],
                     sourcepos: %MDEx.Sourcepos{start: {1, 3}, end: {1, 6}}
                   }
                 ],
                 bullet_char: "-",
                 delimiter: :period,
                 list_type: :bullet,
                 marker_offset: 0,
                 padding: 2,
                 start: 1,
                 tight: false,
                 is_task_list: false,
                 sourcepos: %MDEx.Sourcepos{start: {1, 1}, end: {1, 6}}
               }
             ],
             padding: 2,
             start: 1,
             tight: true,
             sourcepos: %MDEx.Sourcepos{start: {1, 1}, end: {1, 6}}
           }
  end

  describe "security" do
    test "omit raw html by default" do
      assert MDEx.to_html!("<h1>test</h1>") == "<!-- raw HTML omitted -->"
    end

    test "escape raw html" do
      assert MDEx.to_html!("<h1>test</h1>", render: [escape: true]) == "&lt;h1&gt;test&lt;/h1&gt;"
    end

    test "render raw html" do
      assert MDEx.to_html!("<h1>test</h1>", render: [unsafe: true]) == "<h1>test</h1>"
    end

    # https://github.com/leandrocp/mdex/issues/263
    test "preserve html entities with unsafe render" do
      assert MDEx.to_html!("<b>test</b> &lt;b&gt;test2&lt;/b&gt;", render: [unsafe: true]) ==
               "<p><b>test</b> &lt;b&gt;test2&lt;/b&gt;</p>"
    end

    @tag :sanitize
    test "sanitize unsafe raw html keeps a heading" do
      assert MDEx.to_html!("<h1>test</h1>", render: [unsafe: true], sanitize: MDEx.Document.default_sanitize_options()) == "<h1>test</h1>"
    end

    @tag :sanitize
    test "sanitize unsafe raw html adds rel to a link" do
      assert MDEx.to_html!("<a href=https://elixir-lang.org/>Elixir</a>",
               render: [unsafe: true],
               sanitize: MDEx.Document.default_sanitize_options()
             ) ==
               "<p><a href=\"https://elixir-lang.org/\" rel=\"noopener noreferrer\">Elixir</a></p>"
    end

    @tag :sanitize
    test "sanitize unsafe raw html removes a script inside a link" do
      assert MDEx.to_html!("<a href=https://elixir-lang.org/><script>attack</script></a>",
               render: [unsafe: true],
               sanitize: MDEx.Document.default_sanitize_options()
             ) ==
               "<p><a href=\"https://elixir-lang.org/\" rel=\"noopener noreferrer\"></a></p>"
    end

    @clean_html ~s|<pre class="p" style="color: red"><code class="language-elixir" tabindex="0">x</code></pre><span class="s" data-line="1">s</span><script>x</script>|

    @tag :sanitize
    test "to_html/2 with sanitize: :clean gives the HTML of MDEx.Options.clean_sanitize_options/0" do
      assert MDEx.to_html!(@clean_html, render: [unsafe: true], sanitize: :clean) ==
               MDEx.to_html!(@clean_html, render: [unsafe: true], sanitize: MDEx.Options.clean_sanitize_options())
    end

    @tag :sanitize
    test "to_html/2 with sanitize: :clean strips class, style, tabindex and data-line from pre, code and span" do
      assert MDEx.to_html!(@clean_html, render: [unsafe: true], sanitize: :clean) == "<pre><code>x</code></pre><span>s</span>"
    end

    @tag :sanitize
    test "new/1 with sanitize: :clean renders what to_html/2 with sanitize: :clean renders" do
      assert MDEx.new(markdown: @clean_html, render: [unsafe: true], sanitize: :clean) |> MDEx.to_html!() ==
               MDEx.to_html!(@clean_html, render: [unsafe: true], sanitize: :clean)
    end

    @tag :sanitize
    test "to_html/2 with sanitize: :default renders what sanitize: :clean renders" do
      assert MDEx.to_html!(@clean_html, render: [unsafe: true], sanitize: :default) ==
               MDEx.to_html!(@clean_html, render: [unsafe: true], sanitize: :clean)
    end

    @tag :sanitize
    test "safe_html/2 with sanitize: :default renders what sanitize: :clean renders" do
      assert MDEx.safe_html(@clean_html, sanitize: :default, escape: [content: false]) ==
               MDEx.safe_html(@clean_html, sanitize: :clean, escape: [content: false])
    end

    @tag :sanitize
    test "safe_html/2 with sanitize: :clean gives the HTML of MDEx.Options.clean_sanitize_options/0" do
      assert MDEx.safe_html(@clean_html, sanitize: :clean, escape: [content: false]) ==
               MDEx.safe_html(@clean_html, sanitize: MDEx.Options.clean_sanitize_options(), escape: [content: false])
    end

    @tag :sanitize
    test "safe_html/2 with sanitize: :clean strips attributes that the default sanitize options keep" do
      refute MDEx.safe_html(@clean_html, sanitize: :clean, escape: [content: false]) ==
               MDEx.safe_html(@clean_html, escape: [content: false])
    end

    @tag :sanitize
    test "to_html/2 takes sanitize: as a map" do
      assert MDEx.to_html!("<h1>a</h1><p>b</p>", render: [unsafe: true], sanitize: %{rm_tags: ["h1"]}) == "a<p>b</p>"
    end

    @tag :sanitize
    test "safe_html/2 takes sanitize: as a map" do
      assert MDEx.safe_html("<h1>a</h1>b", sanitize: %{rm_tags: ["h1"]}, escape: [content: false]) == "ab"
    end

    @sanitize_input ~s"""
    <h1 class="abc xyz" e="f" f="g" data-val="1" x-val="2" data-x="3">
    <strong>te<!-- :) -->st</strong> <a id="elixir" href="https://elixir-lang.org/"></a>
    </h1>
    """

    @tag :sanitize
    test "range of sanitize specifications with the default options" do
      assert MDEx.to_html!(@sanitize_input, render: [unsafe: true], sanitize: MDEx.Document.default_sanitize_options()) <> "\n" == ~s"""
             <h1>
             <strong>test</strong> <a href="https://elixir-lang.org/" rel="noopener noreferrer"></a>
             </h1>
             """
    end

    @tag :sanitize
    test "range of sanitize specifications with every option set" do
      assert MDEx.to_html!(@sanitize_input,
               render: [unsafe: true],
               sanitize: [
                 tags: ["h1"],
                 add_tags: ["a", "strong"],
                 rm_tags: ["strong"],
                 add_clean_content_tags: ["script"],
                 add_tag_attributes: %{"h1" => ["data-val"]},
                 add_tag_attribute_values: %{"h1" => %{"data-x" => ["3"]}},
                 generic_attribute_prefixes: ["x-"],
                 generic_attributes: ["id"],
                 allowed_classes: %{"h1" => ["xyz"]},
                 set_tag_attribute_values: %{"h1" => %{"hello" => "world"}},
                 set_tag_attribute_value: %{"h1" => %{"ola" => "mundo"}},
                 rm_set_tag_attribute_value: %{"h1" => "hello"},
                 strip_comments: false,
                 link_rel: "no",
                 id_prefix: "user-content-"
               ]
             ) <> "\n" == ~s"""
             <h1 class="xyz" data-val="1" x-val="2" data-x="3" ola="mundo">
             te<!-- :) -->st <a id="user-content-elixir" href="https://elixir-lang.org/" rel="no"></a>
             </h1>
             """
    end

    @tag :sanitize
    test "range of sanitize specifications with url_relative rewrite_with_root" do
      assert MDEx.to_html!(
               ~s"""
               <p>
               <a href="">empty</a>
               <a href="/">root</a>
               <a href="https://host/">elsewhere</a>
               </p>
               """,
               render: [unsafe: true],
               sanitize: [
                 link_rel: nil,
                 url_relative: {:rewrite_with_root, {"https://example/root/", "index.html"}}
               ]
             ) <> "\n" == ~s"""
             <p>
             <a href="https://example/root/index.html">empty</a>
             <a href="https://example/root/">root</a>
             <a href="https://host/">elsewhere</a>
             </p>
             """
    end

    # https://github.com/leandrocp/mdex/issues/416
    @tag :sanitize
    test "partial sanitize options apply on top of the defaults" do
      input = ~s"""
      [link](https://elixir-lang.org) *em*

      <div class="note" style="color: red">note</div>

      ```elixir
      :ok
      ```
      """

      options = [render: [unsafe: true], syntax_highlight: [formatter: :html_linked]]
      defaults = MDEx.Document.default_sanitize_options()
      html = MDEx.to_html!(input, options ++ [sanitize: [rm_tags: ["em"]]])

      assert html == MDEx.to_html!(input, options ++ [sanitize: Keyword.put(defaults, :rm_tags, ["em"])])
      assert html =~ ~s(<a href="https://elixir-lang.org" rel="noopener noreferrer">link</a> em)
      assert html =~ ~s(<div class="note" style="color:red">note</div>)
      assert html =~ ~s(<code class="language-elixir" translate="no" tabindex="0">)
    end

    @tag :sanitize
    test "empty sanitize options give the defaults" do
      input = ~s"""
      [link](https://elixir-lang.org) *em*

      <div class="note" style="color: red">note</div>

      ```elixir
      :ok
      ```
      """

      options = [render: [unsafe: true], syntax_highlight: [formatter: :html_linked]]

      assert MDEx.to_html!(input, options ++ [sanitize: []]) ==
               MDEx.to_html!(input, options ++ [sanitize: MDEx.Document.default_sanitize_options()])
    end

    @tag :sanitize
    test "default sanitize options keep highlighted line layout" do
      input = ~S"""
      ```elixir highlight_lines="1"
      :ok
      ```
      """

      options = [
        render: [github_pre_lang: true, full_info_string: true],
        syntax_highlight: [formatter: :html_inline]
      ]

      html = MDEx.to_html!(input, options ++ [sanitize: []])

      assert html =~
               ~s(<code class="language-elixir" translate="no" tabindex="0" style="display:block;width:fit-content;min-width:100%;overflow-wrap:anywhere">)

      assert html =~
               ~s(<span class="l-line" style="display:inline-block;width:100%;min-height:1lh;vertical-align:top;background-color:#3b4252" data-line="1">)
    end

    @tag :sanitize
    test "sanitize filter_style_properties: nil gives the unsanitized highlighted line layout" do
      input = ~S"""
      ```elixir highlight_lines="1"
      :ok
      ```
      """

      options = [
        render: [github_pre_lang: true, full_info_string: true],
        syntax_highlight: [formatter: :html_inline]
      ]

      assert MDEx.to_html!(input, options ++ [sanitize: [filter_style_properties: nil]]) ==
               MDEx.to_html!(input, options)
    end

    @tag :sanitize
    test "explicit nil sanitize option overrides the default" do
      assert MDEx.to_html!("[link](https://elixir-lang.org)", sanitize: [link_rel: nil]) ==
               ~s(<p><a href="https://elixir-lang.org">link</a></p>)
    end

    @tag :sanitize
    test "allowed_classes filters class on tags the defaults allow it on" do
      assert MDEx.to_html!(~s(<code class="language-elixir other" translate="no">:ok</code>),
               render: [unsafe: true],
               sanitize: [allowed_classes: %{"code" => ["language-elixir"]}]
             ) == ~s(<p><code class="language-elixir" translate="no">:ok</code></p>)
    end

    @tag :sanitize
    test "allowed rel attribute with link_rel nil" do
      assert MDEx.to_html!(~s(<a href="https://elixir-lang.org" rel="nofollow">link</a>),
               render: [unsafe: true],
               sanitize: [add_tag_attributes: %{"a" => ["rel"]}, link_rel: nil]
             ) == ~s(<p><a href="https://elixir-lang.org" rel="nofollow">link</a></p>)
    end

    @tag :sanitize
    test "conflicting sanitization rules" do
      assert_output(
        ~S"""
        <pre><code>example</code></pre>
        """,
        ~S"""
        <pre>example</pre>
        """,
        render: [unsafe: true],
        sanitize: [
          add_tags: ["code"],
          rm_tags: ["code"]
        ]
      )
    end

    test "encode curly braces in inline code" do
      assert_output(
        ~S"""
        `{:mdex, "~> 0.1"}`
        """,
        ~S"""
        <p><code>{:mdex, &quot;~&gt; 0.1&quot;}</code></p>
        """
      )
    end

    @tag :sanitize
    test "encode curly braces in inline code with sanitize enabled" do
      assert_output(
        ~S"""
        `{:mdex, "~> 0.1"}`

        ```elixir
        {:mdex, "~> 0.1"}
        ```
        """,
        ~S"""
        <p><code>{:mdex, "~&gt; 0.1"}</code></p>
        <pre><code class="language-elixir">{:mdex, "~&gt; 0.1"}
        </code></pre>
        """,
        sanitize: MDEx.Document.default_sanitize_options()
      )
    end

    test "preserve curly braces outside inline code" do
      assert_output(
        ~S"""
        # {Title} `{:code}`

        - Elixir {:ex}

        ```elixir
        {:ok, "code"}
        ```
        """,
        ~S"""
        <h1>{Title} <code>{:code}</code></h1>
        <ul>
        <li>Elixir {:ex}</li>
        </ul>
        <pre><code class="language-elixir">{:ok, &quot;code&quot;}
        </code></pre>
        """
      )
    end
  end

  describe "invalid options" do
    defmodule RaisingStepPlugin do
      def attach(document), do: MDEx.Document.append_steps(document, boom: fn _document -> raise ArgumentError, "from a step" end)
    end

    test "to_xml/2 with Markdown renders a :document option that is an MDEx.Document" do
      document = MDEx.parse_document!("## Other *x*")

      assert MDEx.to_xml("# Hi", document: document) == MDEx.to_xml(document)
    end

    @tag :syntax_highlight
    test "to_html/2 returns a ValidationError for Lumis opts the parser does not know" do
      assert {:error, %NimbleOptions.ValidationError{key: :syntax_highlight} = error} =
               MDEx.to_html("```elixir\na\n```", syntax_highlight: [engine: :lumis, opts: [nope: 1]])

      assert Exception.message(error) =~ "unknown option :nope"
    end

    @tag :syntax_highlight
    test "to_html!/2 raises the error to_html/2 returns for Lumis opts the parser does not know" do
      assert {:error, error} = MDEx.to_html("```elixir\na\n```", syntax_highlight: [engine: :lumis, opts: [nope: 1]])

      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn ->
        MDEx.to_html!("```elixir\na\n```", syntax_highlight: [engine: :lumis, opts: [nope: 1]])
      end
    end

    test "an exception raised by a plugin step keeps raising" do
      assert_raise ArgumentError, "from a step", fn -> MDEx.to_html("# Hi", plugins: [RaisingStepPlugin]) end
    end
  end

  describe "invalid options for to_html with Markdown" do
    test "to_html/2 returns a ValidationError for an unknown :extension option" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_html("# Hi", extension: [nope: true])
      assert Exception.message(error) =~ ~r/unknown options \[:nope\]/
    end

    test "to_html!/2 raises the error to_html/2 returns for an unknown :extension option" do
      assert {:error, error} = MDEx.to_html("# Hi", extension: [nope: true])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_html!("# Hi", extension: [nope: true]) end
    end

    test "to_html/2 returns a ValidationError for a :render option of the wrong type" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_html("# Hi", render: [unsafe: 1])
      assert Exception.message(error) =~ ~r/expected boolean, got: 1/
    end

    test "to_html!/2 raises the error to_html/2 returns for a :render option of the wrong type" do
      assert {:error, error} = MDEx.to_html("# Hi", render: [unsafe: 1])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_html!("# Hi", render: [unsafe: 1]) end
    end

    test "to_html/2 returns a ValidationError for options that are an atom" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_html("# Hi", :x)
      assert Exception.message(error) =~ "expected options to be a keyword list, got: :x"
    end

    test "to_html!/2 raises the error to_html/2 returns for options that are an atom" do
      assert {:error, error} = MDEx.to_html("# Hi", :x)
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_html!("# Hi", :x) end
    end

    test "to_html/2 returns a ValidationError for options that are a list of integers" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_html("# Hi", [1])
      assert Exception.message(error) =~ "expected options to be a keyword list, got: [1]"
    end

    test "to_html!/2 raises the error to_html/2 returns for options that are a list of integers" do
      assert {:error, error} = MDEx.to_html("# Hi", [1])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_html!("# Hi", [1]) end
    end

    test "to_html/2 returns a ValidationError for an improper options list" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_html("# Hi", [{:extension, []} | :x])
      assert Exception.message(error) =~ "expected options to be a keyword list, got: [{:extension, []} | :x]"
    end

    test "to_html!/2 raises the error to_html/2 returns for an improper options list" do
      assert {:error, error} = MDEx.to_html("# Hi", [{:extension, []} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_html!("# Hi", [{:extension, []} | :x]) end
    end

    test "to_html/2 returns a ValidationError for an improper :extension list" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_html("# Hi", extension: [{:table, true} | :x])
      assert Exception.message(error) =~ "expected a keyword list for :extension, got: [{:table, true} | :x]"
    end

    test "to_html!/2 raises the error to_html/2 returns for an improper :extension list" do
      assert {:error, error} = MDEx.to_html("# Hi", extension: [{:table, true} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_html!("# Hi", extension: [{:table, true} | :x]) end
    end

    test "to_html/2 returns a ValidationError for an improper :render list" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_html("# Hi", render: [{:unsafe, true} | :x])
      assert Exception.message(error) =~ "expected a keyword list for :render, got: [{:unsafe, true} | :x]"
    end

    test "to_html!/2 raises the error to_html/2 returns for an improper :render list" do
      assert {:error, error} = MDEx.to_html("# Hi", render: [{:unsafe, true} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_html!("# Hi", render: [{:unsafe, true} | :x]) end
    end

    test "to_html/2 returns a ValidationError for an improper :sanitize list" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_html("# Hi", sanitize: [{:add_tags, []} | :x])
      assert Exception.message(error) =~ "expected a keyword list for :sanitize, got: [{:add_tags, []} | :x]"
    end

    test "to_html!/2 raises the error to_html/2 returns for an improper :sanitize list" do
      assert {:error, error} = MDEx.to_html("# Hi", sanitize: [{:add_tags, []} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_html!("# Hi", sanitize: [{:add_tags, []} | :x]) end
    end

    test "to_html/2 returns a ValidationError for an :extension option that is an atom" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_html("# Hi", extension: :x)
      assert Exception.message(error) =~ "invalid value for :extension option: expected keyword list, got: :x"
    end

    test "to_html!/2 raises the error to_html/2 returns for an :extension option that is an atom" do
      assert {:error, error} = MDEx.to_html("# Hi", extension: :x)
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_html!("# Hi", extension: :x) end
    end

    test "to_html/2 returns a ValidationError for an :extension option that is a map" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_html("# Hi", extension: %{table: true})
      assert Exception.message(error) =~ "invalid value for :extension option: expected keyword list, got: %{table: true}"
    end

    test "to_html!/2 raises the error to_html/2 returns for an :extension option that is a map" do
      assert {:error, error} = MDEx.to_html("# Hi", extension: %{table: true})
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_html!("# Hi", extension: %{table: true}) end
    end

    test "to_html/2 returns a ValidationError for an unknown top-level option" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_html("# Hi", unknown_top: 1)
      assert Exception.message(error) =~ "unknown option :unknown_top"
    end

    test "to_html!/2 raises the error to_html/2 returns for an unknown top-level option" do
      assert {:error, error} = MDEx.to_html("# Hi", unknown_top: 1)
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_html!("# Hi", unknown_top: 1) end
    end

    test "to_html/2 returns a ValidationError for a misspelled top-level option" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_html("# Hi", rendr: [unsafe: true])
      assert Exception.message(error) =~ "unknown option :rendr. Did you mean :render?"
    end

    test "to_html!/2 raises the error to_html/2 returns for a misspelled top-level option" do
      assert {:error, error} = MDEx.to_html("# Hi", rendr: [unsafe: true])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_html!("# Hi", rendr: [unsafe: true]) end
    end

    test "to_html/2 returns a ValidationError for a plugin that is not available" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_html("# Hi", plugins: [:not_a_module])
      assert Exception.message(error) =~ "plugin :not_a_module is not available: :nofile"
    end

    test "to_html!/2 raises the error to_html/2 returns for a plugin that is not available" do
      assert {:error, error} = MDEx.to_html("# Hi", plugins: [:not_a_module])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_html!("# Hi", plugins: [:not_a_module]) end
    end
  end

  describe "invalid options for to_xml with Markdown" do
    test "to_xml/2 returns a ValidationError for an unknown :extension option" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_xml("# Hi", extension: [nope: true])
      assert Exception.message(error) =~ ~r/unknown options \[:nope\]/
    end

    test "to_xml!/2 raises the error to_xml/2 returns for an unknown :extension option" do
      assert {:error, error} = MDEx.to_xml("# Hi", extension: [nope: true])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_xml!("# Hi", extension: [nope: true]) end
    end

    test "to_xml/2 returns a ValidationError for a :render option of the wrong type" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_xml("# Hi", render: [unsafe: 1])
      assert Exception.message(error) =~ ~r/expected boolean, got: 1/
    end

    test "to_xml!/2 raises the error to_xml/2 returns for a :render option of the wrong type" do
      assert {:error, error} = MDEx.to_xml("# Hi", render: [unsafe: 1])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_xml!("# Hi", render: [unsafe: 1]) end
    end

    test "to_xml/2 returns a ValidationError for options that are an atom" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_xml("# Hi", :x)
      assert Exception.message(error) =~ "expected options to be a keyword list, got: :x"
    end

    test "to_xml!/2 raises the error to_xml/2 returns for options that are an atom" do
      assert {:error, error} = MDEx.to_xml("# Hi", :x)
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_xml!("# Hi", :x) end
    end

    test "to_xml/2 returns a ValidationError for options that are a list of integers" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_xml("# Hi", [1])
      assert Exception.message(error) =~ "expected options to be a keyword list, got: [1]"
    end

    test "to_xml!/2 raises the error to_xml/2 returns for options that are a list of integers" do
      assert {:error, error} = MDEx.to_xml("# Hi", [1])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_xml!("# Hi", [1]) end
    end

    test "to_xml/2 returns a ValidationError for an improper options list" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_xml("# Hi", [{:extension, []} | :x])
      assert Exception.message(error) =~ "expected options to be a keyword list, got: [{:extension, []} | :x]"
    end

    test "to_xml!/2 raises the error to_xml/2 returns for an improper options list" do
      assert {:error, error} = MDEx.to_xml("# Hi", [{:extension, []} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_xml!("# Hi", [{:extension, []} | :x]) end
    end

    test "to_xml/2 returns a ValidationError for an improper :extension list" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_xml("# Hi", extension: [{:table, true} | :x])
      assert Exception.message(error) =~ "expected a keyword list for :extension, got: [{:table, true} | :x]"
    end

    test "to_xml!/2 raises the error to_xml/2 returns for an improper :extension list" do
      assert {:error, error} = MDEx.to_xml("# Hi", extension: [{:table, true} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_xml!("# Hi", extension: [{:table, true} | :x]) end
    end

    test "to_xml/2 returns a ValidationError for an improper :render list" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_xml("# Hi", render: [{:unsafe, true} | :x])
      assert Exception.message(error) =~ "expected a keyword list for :render, got: [{:unsafe, true} | :x]"
    end

    test "to_xml!/2 raises the error to_xml/2 returns for an improper :render list" do
      assert {:error, error} = MDEx.to_xml("# Hi", render: [{:unsafe, true} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_xml!("# Hi", render: [{:unsafe, true} | :x]) end
    end

    test "to_xml/2 returns a ValidationError for an improper :sanitize list" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_xml("# Hi", sanitize: [{:add_tags, []} | :x])
      assert Exception.message(error) =~ "expected a keyword list for :sanitize, got: [{:add_tags, []} | :x]"
    end

    test "to_xml!/2 raises the error to_xml/2 returns for an improper :sanitize list" do
      assert {:error, error} = MDEx.to_xml("# Hi", sanitize: [{:add_tags, []} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_xml!("# Hi", sanitize: [{:add_tags, []} | :x]) end
    end

    test "to_xml/2 returns a ValidationError for an :extension option that is an atom" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_xml("# Hi", extension: :x)
      assert Exception.message(error) =~ "invalid value for :extension option: expected keyword list, got: :x"
    end

    test "to_xml!/2 raises the error to_xml/2 returns for an :extension option that is an atom" do
      assert {:error, error} = MDEx.to_xml("# Hi", extension: :x)
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_xml!("# Hi", extension: :x) end
    end

    test "to_xml/2 returns a ValidationError for an :extension option that is a map" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_xml("# Hi", extension: %{table: true})
      assert Exception.message(error) =~ "invalid value for :extension option: expected keyword list, got: %{table: true}"
    end

    test "to_xml!/2 raises the error to_xml/2 returns for an :extension option that is a map" do
      assert {:error, error} = MDEx.to_xml("# Hi", extension: %{table: true})
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_xml!("# Hi", extension: %{table: true}) end
    end

    test "to_xml/2 returns a ValidationError for an unknown top-level option" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_xml("# Hi", unknown_top: 1)
      assert Exception.message(error) =~ "unknown option :unknown_top"
    end

    test "to_xml!/2 raises the error to_xml/2 returns for an unknown top-level option" do
      assert {:error, error} = MDEx.to_xml("# Hi", unknown_top: 1)
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_xml!("# Hi", unknown_top: 1) end
    end

    test "to_xml/2 returns a ValidationError for a misspelled top-level option" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_xml("# Hi", rendr: [unsafe: true])
      assert Exception.message(error) =~ "unknown option :rendr. Did you mean :render?"
    end

    test "to_xml!/2 raises the error to_xml/2 returns for a misspelled top-level option" do
      assert {:error, error} = MDEx.to_xml("# Hi", rendr: [unsafe: true])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_xml!("# Hi", rendr: [unsafe: true]) end
    end

    test "to_xml/2 returns a ValidationError for a plugin that is not available" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_xml("# Hi", plugins: [:not_a_module])
      assert Exception.message(error) =~ "plugin :not_a_module is not available: :nofile"
    end

    test "to_xml!/2 raises the error to_xml/2 returns for a plugin that is not available" do
      assert {:error, error} = MDEx.to_xml("# Hi", plugins: [:not_a_module])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_xml!("# Hi", plugins: [:not_a_module]) end
    end
  end

  describe "invalid options for to_json with Markdown" do
    test "to_json/2 returns a ValidationError for an unknown :extension option" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_json("# Hi", extension: [nope: true])
      assert Exception.message(error) =~ ~r/unknown options \[:nope\]/
    end

    test "to_json!/2 raises the error to_json/2 returns for an unknown :extension option" do
      assert {:error, error} = MDEx.to_json("# Hi", extension: [nope: true])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_json!("# Hi", extension: [nope: true]) end
    end

    test "to_json/2 returns a ValidationError for a :render option of the wrong type" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_json("# Hi", render: [unsafe: 1])
      assert Exception.message(error) =~ ~r/expected boolean, got: 1/
    end

    test "to_json!/2 raises the error to_json/2 returns for a :render option of the wrong type" do
      assert {:error, error} = MDEx.to_json("# Hi", render: [unsafe: 1])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_json!("# Hi", render: [unsafe: 1]) end
    end

    test "to_json/2 returns a ValidationError for options that are an atom" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_json("# Hi", :x)
      assert Exception.message(error) =~ "expected options to be a keyword list, got: :x"
    end

    test "to_json!/2 raises the error to_json/2 returns for options that are an atom" do
      assert {:error, error} = MDEx.to_json("# Hi", :x)
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_json!("# Hi", :x) end
    end

    test "to_json/2 returns a ValidationError for options that are a list of integers" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_json("# Hi", [1])
      assert Exception.message(error) =~ "expected options to be a keyword list, got: [1]"
    end

    test "to_json!/2 raises the error to_json/2 returns for options that are a list of integers" do
      assert {:error, error} = MDEx.to_json("# Hi", [1])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_json!("# Hi", [1]) end
    end

    test "to_json/2 returns a ValidationError for an improper options list" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_json("# Hi", [{:extension, []} | :x])
      assert Exception.message(error) =~ "expected options to be a keyword list, got: [{:extension, []} | :x]"
    end

    test "to_json!/2 raises the error to_json/2 returns for an improper options list" do
      assert {:error, error} = MDEx.to_json("# Hi", [{:extension, []} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_json!("# Hi", [{:extension, []} | :x]) end
    end

    test "to_json/2 returns a ValidationError for an improper :extension list" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_json("# Hi", extension: [{:table, true} | :x])
      assert Exception.message(error) =~ "expected a keyword list for :extension, got: [{:table, true} | :x]"
    end

    test "to_json!/2 raises the error to_json/2 returns for an improper :extension list" do
      assert {:error, error} = MDEx.to_json("# Hi", extension: [{:table, true} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_json!("# Hi", extension: [{:table, true} | :x]) end
    end

    test "to_json/2 returns a ValidationError for an improper :render list" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_json("# Hi", render: [{:unsafe, true} | :x])
      assert Exception.message(error) =~ "expected a keyword list for :render, got: [{:unsafe, true} | :x]"
    end

    test "to_json!/2 raises the error to_json/2 returns for an improper :render list" do
      assert {:error, error} = MDEx.to_json("# Hi", render: [{:unsafe, true} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_json!("# Hi", render: [{:unsafe, true} | :x]) end
    end

    test "to_json/2 returns a ValidationError for an improper :sanitize list" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_json("# Hi", sanitize: [{:add_tags, []} | :x])
      assert Exception.message(error) =~ "expected a keyword list for :sanitize, got: [{:add_tags, []} | :x]"
    end

    test "to_json!/2 raises the error to_json/2 returns for an improper :sanitize list" do
      assert {:error, error} = MDEx.to_json("# Hi", sanitize: [{:add_tags, []} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_json!("# Hi", sanitize: [{:add_tags, []} | :x]) end
    end

    test "to_json/2 returns a ValidationError for an :extension option that is an atom" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_json("# Hi", extension: :x)
      assert Exception.message(error) =~ "invalid value for :extension option: expected keyword list, got: :x"
    end

    test "to_json!/2 raises the error to_json/2 returns for an :extension option that is an atom" do
      assert {:error, error} = MDEx.to_json("# Hi", extension: :x)
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_json!("# Hi", extension: :x) end
    end

    test "to_json/2 returns a ValidationError for an :extension option that is a map" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_json("# Hi", extension: %{table: true})
      assert Exception.message(error) =~ "invalid value for :extension option: expected keyword list, got: %{table: true}"
    end

    test "to_json!/2 raises the error to_json/2 returns for an :extension option that is a map" do
      assert {:error, error} = MDEx.to_json("# Hi", extension: %{table: true})
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_json!("# Hi", extension: %{table: true}) end
    end

    test "to_json/2 returns a ValidationError for an unknown top-level option" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_json("# Hi", unknown_top: 1)
      assert Exception.message(error) =~ "unknown option :unknown_top"
    end

    test "to_json!/2 raises the error to_json/2 returns for an unknown top-level option" do
      assert {:error, error} = MDEx.to_json("# Hi", unknown_top: 1)
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_json!("# Hi", unknown_top: 1) end
    end

    test "to_json/2 returns a ValidationError for a misspelled top-level option" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_json("# Hi", rendr: [unsafe: true])
      assert Exception.message(error) =~ "unknown option :rendr. Did you mean :render?"
    end

    test "to_json!/2 raises the error to_json/2 returns for a misspelled top-level option" do
      assert {:error, error} = MDEx.to_json("# Hi", rendr: [unsafe: true])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_json!("# Hi", rendr: [unsafe: true]) end
    end

    test "to_json/2 returns a ValidationError for a plugin that is not available" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_json("# Hi", plugins: [:not_a_module])
      assert Exception.message(error) =~ "plugin :not_a_module is not available: :nofile"
    end

    test "to_json!/2 raises the error to_json/2 returns for a plugin that is not available" do
      assert {:error, error} = MDEx.to_json("# Hi", plugins: [:not_a_module])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_json!("# Hi", plugins: [:not_a_module]) end
    end
  end

  describe "invalid options for to_delta with Markdown" do
    test "to_delta/2 returns a ValidationError for an unknown :extension option" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_delta("# Hi", extension: [nope: true])
      assert Exception.message(error) =~ ~r/unknown options \[:nope\]/
    end

    test "to_delta!/2 raises the error to_delta/2 returns for an unknown :extension option" do
      assert {:error, error} = MDEx.to_delta("# Hi", extension: [nope: true])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_delta!("# Hi", extension: [nope: true]) end
    end

    test "to_delta/2 returns a ValidationError for a :render option of the wrong type" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_delta("# Hi", render: [unsafe: 1])
      assert Exception.message(error) =~ ~r/expected boolean, got: 1/
    end

    test "to_delta!/2 raises the error to_delta/2 returns for a :render option of the wrong type" do
      assert {:error, error} = MDEx.to_delta("# Hi", render: [unsafe: 1])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_delta!("# Hi", render: [unsafe: 1]) end
    end

    test "to_delta/2 returns a ValidationError for options that are an atom" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_delta("# Hi", :x)
      assert Exception.message(error) =~ "expected options to be a keyword list, got: :x"
    end

    test "to_delta!/2 raises the error to_delta/2 returns for options that are an atom" do
      assert {:error, error} = MDEx.to_delta("# Hi", :x)
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_delta!("# Hi", :x) end
    end

    test "to_delta/2 returns a ValidationError for options that are a list of integers" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_delta("# Hi", [1])
      assert Exception.message(error) =~ "expected options to be a keyword list, got: [1]"
    end

    test "to_delta!/2 raises the error to_delta/2 returns for options that are a list of integers" do
      assert {:error, error} = MDEx.to_delta("# Hi", [1])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_delta!("# Hi", [1]) end
    end

    test "to_delta/2 returns a ValidationError for an improper options list" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_delta("# Hi", [{:extension, []} | :x])
      assert Exception.message(error) =~ "expected options to be a keyword list, got: [{:extension, []} | :x]"
    end

    test "to_delta!/2 raises the error to_delta/2 returns for an improper options list" do
      assert {:error, error} = MDEx.to_delta("# Hi", [{:extension, []} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_delta!("# Hi", [{:extension, []} | :x]) end
    end

    test "to_delta/2 returns a ValidationError for an improper :extension list" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_delta("# Hi", extension: [{:table, true} | :x])
      assert Exception.message(error) =~ "expected a keyword list for :extension, got: [{:table, true} | :x]"
    end

    test "to_delta!/2 raises the error to_delta/2 returns for an improper :extension list" do
      assert {:error, error} = MDEx.to_delta("# Hi", extension: [{:table, true} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_delta!("# Hi", extension: [{:table, true} | :x]) end
    end

    test "to_delta/2 returns a ValidationError for an improper :render list" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_delta("# Hi", render: [{:unsafe, true} | :x])
      assert Exception.message(error) =~ "expected a keyword list for :render, got: [{:unsafe, true} | :x]"
    end

    test "to_delta!/2 raises the error to_delta/2 returns for an improper :render list" do
      assert {:error, error} = MDEx.to_delta("# Hi", render: [{:unsafe, true} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_delta!("# Hi", render: [{:unsafe, true} | :x]) end
    end

    test "to_delta/2 returns a ValidationError for an improper :sanitize list" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_delta("# Hi", sanitize: [{:add_tags, []} | :x])
      assert Exception.message(error) =~ "expected a keyword list for :sanitize, got: [{:add_tags, []} | :x]"
    end

    test "to_delta!/2 raises the error to_delta/2 returns for an improper :sanitize list" do
      assert {:error, error} = MDEx.to_delta("# Hi", sanitize: [{:add_tags, []} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_delta!("# Hi", sanitize: [{:add_tags, []} | :x]) end
    end

    test "to_delta/2 returns a ValidationError for an :extension option that is an atom" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_delta("# Hi", extension: :x)
      assert Exception.message(error) =~ "invalid value for :extension option: expected keyword list, got: :x"
    end

    test "to_delta!/2 raises the error to_delta/2 returns for an :extension option that is an atom" do
      assert {:error, error} = MDEx.to_delta("# Hi", extension: :x)
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_delta!("# Hi", extension: :x) end
    end

    test "to_delta/2 returns a ValidationError for an :extension option that is a map" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_delta("# Hi", extension: %{table: true})
      assert Exception.message(error) =~ "invalid value for :extension option: expected keyword list, got: %{table: true}"
    end

    test "to_delta!/2 raises the error to_delta/2 returns for an :extension option that is a map" do
      assert {:error, error} = MDEx.to_delta("# Hi", extension: %{table: true})
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_delta!("# Hi", extension: %{table: true}) end
    end

    test "to_delta/2 returns a ValidationError for an unknown top-level option" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_delta("# Hi", unknown_top: 1)
      assert Exception.message(error) =~ "unknown option :unknown_top"
    end

    test "to_delta!/2 raises the error to_delta/2 returns for an unknown top-level option" do
      assert {:error, error} = MDEx.to_delta("# Hi", unknown_top: 1)
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_delta!("# Hi", unknown_top: 1) end
    end

    test "to_delta/2 returns a ValidationError for a misspelled top-level option" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_delta("# Hi", rendr: [unsafe: true])
      assert Exception.message(error) =~ "unknown option :rendr. Did you mean :render?"
    end

    test "to_delta!/2 raises the error to_delta/2 returns for a misspelled top-level option" do
      assert {:error, error} = MDEx.to_delta("# Hi", rendr: [unsafe: true])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_delta!("# Hi", rendr: [unsafe: true]) end
    end

    test "to_delta/2 returns a ValidationError for a plugin that is not available" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_delta("# Hi", plugins: [:not_a_module])
      assert Exception.message(error) =~ "plugin :not_a_module is not available: :nofile"
    end

    test "to_delta!/2 raises the error to_delta/2 returns for a plugin that is not available" do
      assert {:error, error} = MDEx.to_delta("# Hi", plugins: [:not_a_module])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_delta!("# Hi", plugins: [:not_a_module]) end
    end
  end

  describe "invalid options for to_slack with Markdown" do
    test "to_slack/2 returns a ValidationError for an unknown :extension option" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_slack("# Hi", extension: [nope: true])
      assert Exception.message(error) =~ ~r/unknown options \[:nope\]/
    end

    test "to_slack!/2 raises the error to_slack/2 returns for an unknown :extension option" do
      assert {:error, error} = MDEx.to_slack("# Hi", extension: [nope: true])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_slack!("# Hi", extension: [nope: true]) end
    end

    test "to_slack/2 returns a ValidationError for a :render option of the wrong type" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_slack("# Hi", render: [unsafe: 1])
      assert Exception.message(error) =~ ~r/expected boolean, got: 1/
    end

    test "to_slack!/2 raises the error to_slack/2 returns for a :render option of the wrong type" do
      assert {:error, error} = MDEx.to_slack("# Hi", render: [unsafe: 1])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_slack!("# Hi", render: [unsafe: 1]) end
    end

    test "to_slack/2 returns a ValidationError for options that are an atom" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_slack("# Hi", :x)
      assert Exception.message(error) =~ "expected options to be a keyword list, got: :x"
    end

    test "to_slack!/2 raises the error to_slack/2 returns for options that are an atom" do
      assert {:error, error} = MDEx.to_slack("# Hi", :x)
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_slack!("# Hi", :x) end
    end

    test "to_slack/2 returns a ValidationError for options that are a list of integers" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_slack("# Hi", [1])
      assert Exception.message(error) =~ "expected options to be a keyword list, got: [1]"
    end

    test "to_slack!/2 raises the error to_slack/2 returns for options that are a list of integers" do
      assert {:error, error} = MDEx.to_slack("# Hi", [1])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_slack!("# Hi", [1]) end
    end

    test "to_slack/2 returns a ValidationError for an improper options list" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_slack("# Hi", [{:extension, []} | :x])
      assert Exception.message(error) =~ "expected options to be a keyword list, got: [{:extension, []} | :x]"
    end

    test "to_slack!/2 raises the error to_slack/2 returns for an improper options list" do
      assert {:error, error} = MDEx.to_slack("# Hi", [{:extension, []} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_slack!("# Hi", [{:extension, []} | :x]) end
    end

    test "to_slack/2 returns a ValidationError for an improper :extension list" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_slack("# Hi", extension: [{:table, true} | :x])
      assert Exception.message(error) =~ "expected a keyword list for :extension, got: [{:table, true} | :x]"
    end

    test "to_slack!/2 raises the error to_slack/2 returns for an improper :extension list" do
      assert {:error, error} = MDEx.to_slack("# Hi", extension: [{:table, true} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_slack!("# Hi", extension: [{:table, true} | :x]) end
    end

    test "to_slack/2 returns a ValidationError for an improper :render list" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_slack("# Hi", render: [{:unsafe, true} | :x])
      assert Exception.message(error) =~ "expected a keyword list for :render, got: [{:unsafe, true} | :x]"
    end

    test "to_slack!/2 raises the error to_slack/2 returns for an improper :render list" do
      assert {:error, error} = MDEx.to_slack("# Hi", render: [{:unsafe, true} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_slack!("# Hi", render: [{:unsafe, true} | :x]) end
    end

    test "to_slack/2 returns a ValidationError for an improper :sanitize list" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_slack("# Hi", sanitize: [{:add_tags, []} | :x])
      assert Exception.message(error) =~ "expected a keyword list for :sanitize, got: [{:add_tags, []} | :x]"
    end

    test "to_slack!/2 raises the error to_slack/2 returns for an improper :sanitize list" do
      assert {:error, error} = MDEx.to_slack("# Hi", sanitize: [{:add_tags, []} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_slack!("# Hi", sanitize: [{:add_tags, []} | :x]) end
    end

    test "to_slack/2 returns a ValidationError for an :extension option that is an atom" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_slack("# Hi", extension: :x)
      assert Exception.message(error) =~ "invalid value for :extension option: expected keyword list, got: :x"
    end

    test "to_slack!/2 raises the error to_slack/2 returns for an :extension option that is an atom" do
      assert {:error, error} = MDEx.to_slack("# Hi", extension: :x)
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_slack!("# Hi", extension: :x) end
    end

    test "to_slack/2 returns a ValidationError for an :extension option that is a map" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_slack("# Hi", extension: %{table: true})
      assert Exception.message(error) =~ "invalid value for :extension option: expected keyword list, got: %{table: true}"
    end

    test "to_slack!/2 raises the error to_slack/2 returns for an :extension option that is a map" do
      assert {:error, error} = MDEx.to_slack("# Hi", extension: %{table: true})
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_slack!("# Hi", extension: %{table: true}) end
    end

    test "to_slack/2 returns a ValidationError for an unknown top-level option" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_slack("# Hi", unknown_top: 1)
      assert Exception.message(error) =~ "unknown option :unknown_top"
    end

    test "to_slack!/2 raises the error to_slack/2 returns for an unknown top-level option" do
      assert {:error, error} = MDEx.to_slack("# Hi", unknown_top: 1)
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_slack!("# Hi", unknown_top: 1) end
    end

    test "to_slack/2 returns a ValidationError for a misspelled top-level option" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_slack("# Hi", rendr: [unsafe: true])
      assert Exception.message(error) =~ "unknown option :rendr. Did you mean :render?"
    end

    test "to_slack!/2 raises the error to_slack/2 returns for a misspelled top-level option" do
      assert {:error, error} = MDEx.to_slack("# Hi", rendr: [unsafe: true])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_slack!("# Hi", rendr: [unsafe: true]) end
    end

    test "to_slack/2 returns a ValidationError for a plugin that is not available" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_slack("# Hi", plugins: [:not_a_module])
      assert Exception.message(error) =~ "plugin :not_a_module is not available: :nofile"
    end

    test "to_slack!/2 raises the error to_slack/2 returns for a plugin that is not available" do
      assert {:error, error} = MDEx.to_slack("# Hi", plugins: [:not_a_module])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_slack!("# Hi", plugins: [:not_a_module]) end
    end
  end

  describe "invalid options for parse_document with Markdown" do
    test "parse_document/2 returns a ValidationError for an unknown :extension option" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.parse_document("# Hi", extension: [nope: true])
      assert Exception.message(error) =~ ~r/unknown options \[:nope\]/
    end

    test "parse_document!/2 raises the error parse_document/2 returns for an unknown :extension option" do
      assert {:error, error} = MDEx.parse_document("# Hi", extension: [nope: true])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.parse_document!("# Hi", extension: [nope: true]) end
    end

    test "parse_document/2 returns a ValidationError for a :render option of the wrong type" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.parse_document("# Hi", render: [unsafe: 1])
      assert Exception.message(error) =~ ~r/expected boolean, got: 1/
    end

    test "parse_document!/2 raises the error parse_document/2 returns for a :render option of the wrong type" do
      assert {:error, error} = MDEx.parse_document("# Hi", render: [unsafe: 1])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.parse_document!("# Hi", render: [unsafe: 1]) end
    end

    test "parse_document/2 returns a ValidationError for options that are an atom" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.parse_document("# Hi", :x)
      assert Exception.message(error) =~ "expected options to be a keyword list, got: :x"
    end

    test "parse_document!/2 raises the error parse_document/2 returns for options that are an atom" do
      assert {:error, error} = MDEx.parse_document("# Hi", :x)
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.parse_document!("# Hi", :x) end
    end

    test "parse_document/2 returns a ValidationError for options that are a list of integers" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.parse_document("# Hi", [1])
      assert Exception.message(error) =~ "expected options to be a keyword list, got: [1]"
    end

    test "parse_document!/2 raises the error parse_document/2 returns for options that are a list of integers" do
      assert {:error, error} = MDEx.parse_document("# Hi", [1])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.parse_document!("# Hi", [1]) end
    end

    test "parse_document/2 returns a ValidationError for an improper options list" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.parse_document("# Hi", [{:extension, []} | :x])
      assert Exception.message(error) =~ "expected options to be a keyword list, got: [{:extension, []} | :x]"
    end

    test "parse_document!/2 raises the error parse_document/2 returns for an improper options list" do
      assert {:error, error} = MDEx.parse_document("# Hi", [{:extension, []} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.parse_document!("# Hi", [{:extension, []} | :x]) end
    end

    test "parse_document/2 returns a ValidationError for an improper :extension list" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.parse_document("# Hi", extension: [{:table, true} | :x])
      assert Exception.message(error) =~ "expected a keyword list for :extension, got: [{:table, true} | :x]"
    end

    test "parse_document!/2 raises the error parse_document/2 returns for an improper :extension list" do
      assert {:error, error} = MDEx.parse_document("# Hi", extension: [{:table, true} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.parse_document!("# Hi", extension: [{:table, true} | :x]) end
    end

    test "parse_document/2 returns a ValidationError for an improper :render list" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.parse_document("# Hi", render: [{:unsafe, true} | :x])
      assert Exception.message(error) =~ "expected a keyword list for :render, got: [{:unsafe, true} | :x]"
    end

    test "parse_document!/2 raises the error parse_document/2 returns for an improper :render list" do
      assert {:error, error} = MDEx.parse_document("# Hi", render: [{:unsafe, true} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.parse_document!("# Hi", render: [{:unsafe, true} | :x]) end
    end

    test "parse_document/2 returns a ValidationError for an improper :sanitize list" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.parse_document("# Hi", sanitize: [{:add_tags, []} | :x])
      assert Exception.message(error) =~ "expected a keyword list for :sanitize, got: [{:add_tags, []} | :x]"
    end

    test "parse_document!/2 raises the error parse_document/2 returns for an improper :sanitize list" do
      assert {:error, error} = MDEx.parse_document("# Hi", sanitize: [{:add_tags, []} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.parse_document!("# Hi", sanitize: [{:add_tags, []} | :x]) end
    end

    test "parse_document/2 returns a ValidationError for an :extension option that is an atom" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.parse_document("# Hi", extension: :x)
      assert Exception.message(error) =~ "invalid value for :extension option: expected keyword list, got: :x"
    end

    test "parse_document!/2 raises the error parse_document/2 returns for an :extension option that is an atom" do
      assert {:error, error} = MDEx.parse_document("# Hi", extension: :x)
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.parse_document!("# Hi", extension: :x) end
    end

    test "parse_document/2 returns a ValidationError for an :extension option that is a map" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.parse_document("# Hi", extension: %{table: true})
      assert Exception.message(error) =~ "invalid value for :extension option: expected keyword list, got: %{table: true}"
    end

    test "parse_document!/2 raises the error parse_document/2 returns for an :extension option that is a map" do
      assert {:error, error} = MDEx.parse_document("# Hi", extension: %{table: true})
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.parse_document!("# Hi", extension: %{table: true}) end
    end

    test "parse_document/2 returns a ValidationError for an unknown top-level option" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.parse_document("# Hi", unknown_top: 1)
      assert Exception.message(error) =~ "unknown option :unknown_top"
    end

    test "parse_document!/2 raises the error parse_document/2 returns for an unknown top-level option" do
      assert {:error, error} = MDEx.parse_document("# Hi", unknown_top: 1)
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.parse_document!("# Hi", unknown_top: 1) end
    end

    test "parse_document/2 returns a ValidationError for a misspelled top-level option" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.parse_document("# Hi", rendr: [unsafe: true])
      assert Exception.message(error) =~ "unknown option :rendr. Did you mean :render?"
    end

    test "parse_document!/2 raises the error parse_document/2 returns for a misspelled top-level option" do
      assert {:error, error} = MDEx.parse_document("# Hi", rendr: [unsafe: true])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.parse_document!("# Hi", rendr: [unsafe: true]) end
    end

    test "parse_document/2 returns a ValidationError for a plugin that is not available" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.parse_document("# Hi", plugins: [:not_a_module])
      assert Exception.message(error) =~ "plugin :not_a_module is not available: :nofile"
    end

    test "parse_document!/2 raises the error parse_document/2 returns for a plugin that is not available" do
      assert {:error, error} = MDEx.parse_document("# Hi", plugins: [:not_a_module])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.parse_document!("# Hi", plugins: [:not_a_module]) end
    end
  end

  describe "invalid options for parse_fragment with Markdown" do
    test "parse_fragment/2 returns a ValidationError for an unknown :extension option" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.parse_fragment("# Hi", extension: [nope: true])
      assert Exception.message(error) =~ ~r/unknown options \[:nope\]/
    end

    test "parse_fragment!/2 raises the error parse_fragment/2 returns for an unknown :extension option" do
      assert {:error, error} = MDEx.parse_fragment("# Hi", extension: [nope: true])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.parse_fragment!("# Hi", extension: [nope: true]) end
    end

    test "parse_fragment/2 returns a ValidationError for a :render option of the wrong type" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.parse_fragment("# Hi", render: [unsafe: 1])
      assert Exception.message(error) =~ ~r/expected boolean, got: 1/
    end

    test "parse_fragment!/2 raises the error parse_fragment/2 returns for a :render option of the wrong type" do
      assert {:error, error} = MDEx.parse_fragment("# Hi", render: [unsafe: 1])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.parse_fragment!("# Hi", render: [unsafe: 1]) end
    end

    test "parse_fragment/2 returns a ValidationError for options that are an atom" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.parse_fragment("# Hi", :x)
      assert Exception.message(error) =~ "expected options to be a keyword list, got: :x"
    end

    test "parse_fragment!/2 raises the error parse_fragment/2 returns for options that are an atom" do
      assert {:error, error} = MDEx.parse_fragment("# Hi", :x)
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.parse_fragment!("# Hi", :x) end
    end

    test "parse_fragment/2 returns a ValidationError for options that are a list of integers" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.parse_fragment("# Hi", [1])
      assert Exception.message(error) =~ "expected options to be a keyword list, got: [1]"
    end

    test "parse_fragment!/2 raises the error parse_fragment/2 returns for options that are a list of integers" do
      assert {:error, error} = MDEx.parse_fragment("# Hi", [1])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.parse_fragment!("# Hi", [1]) end
    end

    test "parse_fragment/2 returns a ValidationError for an improper options list" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.parse_fragment("# Hi", [{:extension, []} | :x])
      assert Exception.message(error) =~ "expected options to be a keyword list, got: [{:extension, []} | :x]"
    end

    test "parse_fragment!/2 raises the error parse_fragment/2 returns for an improper options list" do
      assert {:error, error} = MDEx.parse_fragment("# Hi", [{:extension, []} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.parse_fragment!("# Hi", [{:extension, []} | :x]) end
    end

    test "parse_fragment/2 returns a ValidationError for an improper :extension list" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.parse_fragment("# Hi", extension: [{:table, true} | :x])
      assert Exception.message(error) =~ "expected a keyword list for :extension, got: [{:table, true} | :x]"
    end

    test "parse_fragment!/2 raises the error parse_fragment/2 returns for an improper :extension list" do
      assert {:error, error} = MDEx.parse_fragment("# Hi", extension: [{:table, true} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.parse_fragment!("# Hi", extension: [{:table, true} | :x]) end
    end

    test "parse_fragment/2 returns a ValidationError for an improper :render list" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.parse_fragment("# Hi", render: [{:unsafe, true} | :x])
      assert Exception.message(error) =~ "expected a keyword list for :render, got: [{:unsafe, true} | :x]"
    end

    test "parse_fragment!/2 raises the error parse_fragment/2 returns for an improper :render list" do
      assert {:error, error} = MDEx.parse_fragment("# Hi", render: [{:unsafe, true} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.parse_fragment!("# Hi", render: [{:unsafe, true} | :x]) end
    end

    test "parse_fragment/2 returns a ValidationError for an improper :sanitize list" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.parse_fragment("# Hi", sanitize: [{:add_tags, []} | :x])
      assert Exception.message(error) =~ "expected a keyword list for :sanitize, got: [{:add_tags, []} | :x]"
    end

    test "parse_fragment!/2 raises the error parse_fragment/2 returns for an improper :sanitize list" do
      assert {:error, error} = MDEx.parse_fragment("# Hi", sanitize: [{:add_tags, []} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.parse_fragment!("# Hi", sanitize: [{:add_tags, []} | :x]) end
    end

    test "parse_fragment/2 returns a ValidationError for an :extension option that is an atom" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.parse_fragment("# Hi", extension: :x)
      assert Exception.message(error) =~ "invalid value for :extension option: expected keyword list, got: :x"
    end

    test "parse_fragment!/2 raises the error parse_fragment/2 returns for an :extension option that is an atom" do
      assert {:error, error} = MDEx.parse_fragment("# Hi", extension: :x)
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.parse_fragment!("# Hi", extension: :x) end
    end

    test "parse_fragment/2 returns a ValidationError for an :extension option that is a map" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.parse_fragment("# Hi", extension: %{table: true})
      assert Exception.message(error) =~ "invalid value for :extension option: expected keyword list, got: %{table: true}"
    end

    test "parse_fragment!/2 raises the error parse_fragment/2 returns for an :extension option that is a map" do
      assert {:error, error} = MDEx.parse_fragment("# Hi", extension: %{table: true})
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.parse_fragment!("# Hi", extension: %{table: true}) end
    end

    test "parse_fragment/2 returns a ValidationError for an unknown top-level option" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.parse_fragment("# Hi", unknown_top: 1)
      assert Exception.message(error) =~ "unknown option :unknown_top"
    end

    test "parse_fragment!/2 raises the error parse_fragment/2 returns for an unknown top-level option" do
      assert {:error, error} = MDEx.parse_fragment("# Hi", unknown_top: 1)
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.parse_fragment!("# Hi", unknown_top: 1) end
    end

    test "parse_fragment/2 returns a ValidationError for a misspelled top-level option" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.parse_fragment("# Hi", rendr: [unsafe: true])
      assert Exception.message(error) =~ "unknown option :rendr. Did you mean :render?"
    end

    test "parse_fragment!/2 raises the error parse_fragment/2 returns for a misspelled top-level option" do
      assert {:error, error} = MDEx.parse_fragment("# Hi", rendr: [unsafe: true])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.parse_fragment!("# Hi", rendr: [unsafe: true]) end
    end

    test "parse_fragment/2 returns a ValidationError for a plugin that is not available" do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.parse_fragment("# Hi", plugins: [:not_a_module])
      assert Exception.message(error) =~ "plugin :not_a_module is not available: :nofile"
    end

    test "parse_fragment!/2 raises the error parse_fragment/2 returns for a plugin that is not available" do
      assert {:error, error} = MDEx.parse_fragment("# Hi", plugins: [:not_a_module])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.parse_fragment!("# Hi", plugins: [:not_a_module]) end
    end
  end

  describe "invalid options for to_html with a document" do
    setup do
      %{document: MDEx.parse_document!("# Hi")}
    end

    test "to_html/2 returns a ValidationError for an unknown :extension option", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_html(document, extension: [nope: true])
      assert Exception.message(error) =~ ~r/unknown options \[:nope\]/
    end

    test "to_html!/2 raises the error to_html/2 returns for an unknown :extension option", %{document: document} do
      assert {:error, error} = MDEx.to_html(document, extension: [nope: true])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_html!(document, extension: [nope: true]) end
    end

    test "to_html/2 returns a ValidationError for a :render option of the wrong type", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_html(document, render: [unsafe: 1])
      assert Exception.message(error) =~ ~r/expected boolean, got: 1/
    end

    test "to_html!/2 raises the error to_html/2 returns for a :render option of the wrong type", %{document: document} do
      assert {:error, error} = MDEx.to_html(document, render: [unsafe: 1])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_html!(document, render: [unsafe: 1]) end
    end

    test "to_html/2 returns a ValidationError for options that are an atom", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_html(document, :x)
      assert Exception.message(error) =~ "expected options to be a keyword list, got: :x"
    end

    test "to_html!/2 raises the error to_html/2 returns for options that are an atom", %{document: document} do
      assert {:error, error} = MDEx.to_html(document, :x)
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_html!(document, :x) end
    end

    test "to_html/2 returns a ValidationError for options that are a list of integers", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_html(document, [1])
      assert Exception.message(error) =~ "expected options to be a keyword list, got: [1]"
    end

    test "to_html!/2 raises the error to_html/2 returns for options that are a list of integers", %{document: document} do
      assert {:error, error} = MDEx.to_html(document, [1])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_html!(document, [1]) end
    end

    test "to_html/2 returns a ValidationError for an improper options list", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_html(document, [{:extension, []} | :x])
      assert Exception.message(error) =~ "expected options to be a keyword list, got: [{:extension, []} | :x]"
    end

    test "to_html!/2 raises the error to_html/2 returns for an improper options list", %{document: document} do
      assert {:error, error} = MDEx.to_html(document, [{:extension, []} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_html!(document, [{:extension, []} | :x]) end
    end

    test "to_html/2 returns a ValidationError for an improper :extension list", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_html(document, extension: [{:table, true} | :x])
      assert Exception.message(error) =~ "expected a keyword list for :extension, got: [{:table, true} | :x]"
    end

    test "to_html!/2 raises the error to_html/2 returns for an improper :extension list", %{document: document} do
      assert {:error, error} = MDEx.to_html(document, extension: [{:table, true} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_html!(document, extension: [{:table, true} | :x]) end
    end

    test "to_html/2 returns a ValidationError for an improper :render list", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_html(document, render: [{:unsafe, true} | :x])
      assert Exception.message(error) =~ "expected a keyword list for :render, got: [{:unsafe, true} | :x]"
    end

    test "to_html!/2 raises the error to_html/2 returns for an improper :render list", %{document: document} do
      assert {:error, error} = MDEx.to_html(document, render: [{:unsafe, true} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_html!(document, render: [{:unsafe, true} | :x]) end
    end

    test "to_html/2 returns a ValidationError for an improper :sanitize list", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_html(document, sanitize: [{:add_tags, []} | :x])
      assert Exception.message(error) =~ "expected a keyword list for :sanitize, got: [{:add_tags, []} | :x]"
    end

    test "to_html!/2 raises the error to_html/2 returns for an improper :sanitize list", %{document: document} do
      assert {:error, error} = MDEx.to_html(document, sanitize: [{:add_tags, []} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_html!(document, sanitize: [{:add_tags, []} | :x]) end
    end

    test "to_html/2 returns a ValidationError for an :extension option that is an atom", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_html(document, extension: :x)
      assert Exception.message(error) =~ "invalid value for :extension option: expected keyword list, got: :x"
    end

    test "to_html!/2 raises the error to_html/2 returns for an :extension option that is an atom", %{document: document} do
      assert {:error, error} = MDEx.to_html(document, extension: :x)
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_html!(document, extension: :x) end
    end

    test "to_html/2 returns a ValidationError for an :extension option that is a map", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_html(document, extension: %{table: true})
      assert Exception.message(error) =~ "invalid value for :extension option: expected keyword list, got: %{table: true}"
    end

    test "to_html!/2 raises the error to_html/2 returns for an :extension option that is a map", %{document: document} do
      assert {:error, error} = MDEx.to_html(document, extension: %{table: true})
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_html!(document, extension: %{table: true}) end
    end

    test "to_html/2 returns a ValidationError for an unknown top-level option", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_html(document, unknown_top: 1)
      assert Exception.message(error) =~ "unknown option :unknown_top"
    end

    test "to_html!/2 raises the error to_html/2 returns for an unknown top-level option", %{document: document} do
      assert {:error, error} = MDEx.to_html(document, unknown_top: 1)
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_html!(document, unknown_top: 1) end
    end

    test "to_html/2 returns a ValidationError for a misspelled top-level option", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_html(document, rendr: [unsafe: true])
      assert Exception.message(error) =~ "unknown option :rendr. Did you mean :render?"
    end

    test "to_html!/2 raises the error to_html/2 returns for a misspelled top-level option", %{document: document} do
      assert {:error, error} = MDEx.to_html(document, rendr: [unsafe: true])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_html!(document, rendr: [unsafe: true]) end
    end

    test "to_html/2 returns a ValidationError for a plugin that is not available", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_html(document, plugins: [:not_a_module])
      assert Exception.message(error) =~ "plugin :not_a_module is not available: :nofile"
    end

    test "to_html!/2 raises the error to_html/2 returns for a plugin that is not available", %{document: document} do
      assert {:error, error} = MDEx.to_html(document, plugins: [:not_a_module])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_html!(document, plugins: [:not_a_module]) end
    end
  end

  describe "invalid options for to_xml with a document" do
    setup do
      %{document: MDEx.parse_document!("# Hi")}
    end

    test "to_xml/2 returns a ValidationError for an unknown :extension option", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_xml(document, extension: [nope: true])
      assert Exception.message(error) =~ ~r/unknown options \[:nope\]/
    end

    test "to_xml!/2 raises the error to_xml/2 returns for an unknown :extension option", %{document: document} do
      assert {:error, error} = MDEx.to_xml(document, extension: [nope: true])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_xml!(document, extension: [nope: true]) end
    end

    test "to_xml/2 returns a ValidationError for a :render option of the wrong type", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_xml(document, render: [unsafe: 1])
      assert Exception.message(error) =~ ~r/expected boolean, got: 1/
    end

    test "to_xml!/2 raises the error to_xml/2 returns for a :render option of the wrong type", %{document: document} do
      assert {:error, error} = MDEx.to_xml(document, render: [unsafe: 1])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_xml!(document, render: [unsafe: 1]) end
    end

    test "to_xml/2 returns a ValidationError for options that are an atom", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_xml(document, :x)
      assert Exception.message(error) =~ "expected options to be a keyword list, got: :x"
    end

    test "to_xml!/2 raises the error to_xml/2 returns for options that are an atom", %{document: document} do
      assert {:error, error} = MDEx.to_xml(document, :x)
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_xml!(document, :x) end
    end

    test "to_xml/2 returns a ValidationError for options that are a list of integers", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_xml(document, [1])
      assert Exception.message(error) =~ "expected options to be a keyword list, got: [1]"
    end

    test "to_xml!/2 raises the error to_xml/2 returns for options that are a list of integers", %{document: document} do
      assert {:error, error} = MDEx.to_xml(document, [1])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_xml!(document, [1]) end
    end

    test "to_xml/2 returns a ValidationError for an improper options list", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_xml(document, [{:extension, []} | :x])
      assert Exception.message(error) =~ "expected options to be a keyword list, got: [{:extension, []} | :x]"
    end

    test "to_xml!/2 raises the error to_xml/2 returns for an improper options list", %{document: document} do
      assert {:error, error} = MDEx.to_xml(document, [{:extension, []} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_xml!(document, [{:extension, []} | :x]) end
    end

    test "to_xml/2 returns a ValidationError for an improper :extension list", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_xml(document, extension: [{:table, true} | :x])
      assert Exception.message(error) =~ "expected a keyword list for :extension, got: [{:table, true} | :x]"
    end

    test "to_xml!/2 raises the error to_xml/2 returns for an improper :extension list", %{document: document} do
      assert {:error, error} = MDEx.to_xml(document, extension: [{:table, true} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_xml!(document, extension: [{:table, true} | :x]) end
    end

    test "to_xml/2 returns a ValidationError for an improper :render list", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_xml(document, render: [{:unsafe, true} | :x])
      assert Exception.message(error) =~ "expected a keyword list for :render, got: [{:unsafe, true} | :x]"
    end

    test "to_xml!/2 raises the error to_xml/2 returns for an improper :render list", %{document: document} do
      assert {:error, error} = MDEx.to_xml(document, render: [{:unsafe, true} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_xml!(document, render: [{:unsafe, true} | :x]) end
    end

    test "to_xml/2 returns a ValidationError for an improper :sanitize list", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_xml(document, sanitize: [{:add_tags, []} | :x])
      assert Exception.message(error) =~ "expected a keyword list for :sanitize, got: [{:add_tags, []} | :x]"
    end

    test "to_xml!/2 raises the error to_xml/2 returns for an improper :sanitize list", %{document: document} do
      assert {:error, error} = MDEx.to_xml(document, sanitize: [{:add_tags, []} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_xml!(document, sanitize: [{:add_tags, []} | :x]) end
    end

    test "to_xml/2 returns a ValidationError for an :extension option that is an atom", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_xml(document, extension: :x)
      assert Exception.message(error) =~ "invalid value for :extension option: expected keyword list, got: :x"
    end

    test "to_xml!/2 raises the error to_xml/2 returns for an :extension option that is an atom", %{document: document} do
      assert {:error, error} = MDEx.to_xml(document, extension: :x)
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_xml!(document, extension: :x) end
    end

    test "to_xml/2 returns a ValidationError for an :extension option that is a map", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_xml(document, extension: %{table: true})
      assert Exception.message(error) =~ "invalid value for :extension option: expected keyword list, got: %{table: true}"
    end

    test "to_xml!/2 raises the error to_xml/2 returns for an :extension option that is a map", %{document: document} do
      assert {:error, error} = MDEx.to_xml(document, extension: %{table: true})
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_xml!(document, extension: %{table: true}) end
    end

    test "to_xml/2 returns a ValidationError for an unknown top-level option", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_xml(document, unknown_top: 1)
      assert Exception.message(error) =~ "unknown option :unknown_top"
    end

    test "to_xml!/2 raises the error to_xml/2 returns for an unknown top-level option", %{document: document} do
      assert {:error, error} = MDEx.to_xml(document, unknown_top: 1)
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_xml!(document, unknown_top: 1) end
    end

    test "to_xml/2 returns a ValidationError for a misspelled top-level option", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_xml(document, rendr: [unsafe: true])
      assert Exception.message(error) =~ "unknown option :rendr. Did you mean :render?"
    end

    test "to_xml!/2 raises the error to_xml/2 returns for a misspelled top-level option", %{document: document} do
      assert {:error, error} = MDEx.to_xml(document, rendr: [unsafe: true])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_xml!(document, rendr: [unsafe: true]) end
    end

    test "to_xml/2 returns a ValidationError for a plugin that is not available", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_xml(document, plugins: [:not_a_module])
      assert Exception.message(error) =~ "plugin :not_a_module is not available: :nofile"
    end

    test "to_xml!/2 raises the error to_xml/2 returns for a plugin that is not available", %{document: document} do
      assert {:error, error} = MDEx.to_xml(document, plugins: [:not_a_module])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_xml!(document, plugins: [:not_a_module]) end
    end
  end

  describe "invalid options for to_json with a document" do
    setup do
      %{document: MDEx.parse_document!("# Hi")}
    end

    test "to_json/2 returns a ValidationError for an unknown :extension option", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_json(document, extension: [nope: true])
      assert Exception.message(error) =~ ~r/unknown options \[:nope\]/
    end

    test "to_json!/2 raises the error to_json/2 returns for an unknown :extension option", %{document: document} do
      assert {:error, error} = MDEx.to_json(document, extension: [nope: true])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_json!(document, extension: [nope: true]) end
    end

    test "to_json/2 returns a ValidationError for a :render option of the wrong type", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_json(document, render: [unsafe: 1])
      assert Exception.message(error) =~ ~r/expected boolean, got: 1/
    end

    test "to_json!/2 raises the error to_json/2 returns for a :render option of the wrong type", %{document: document} do
      assert {:error, error} = MDEx.to_json(document, render: [unsafe: 1])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_json!(document, render: [unsafe: 1]) end
    end

    test "to_json/2 returns a ValidationError for options that are an atom", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_json(document, :x)
      assert Exception.message(error) =~ "expected options to be a keyword list, got: :x"
    end

    test "to_json!/2 raises the error to_json/2 returns for options that are an atom", %{document: document} do
      assert {:error, error} = MDEx.to_json(document, :x)
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_json!(document, :x) end
    end

    test "to_json/2 returns a ValidationError for options that are a list of integers", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_json(document, [1])
      assert Exception.message(error) =~ "expected options to be a keyword list, got: [1]"
    end

    test "to_json!/2 raises the error to_json/2 returns for options that are a list of integers", %{document: document} do
      assert {:error, error} = MDEx.to_json(document, [1])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_json!(document, [1]) end
    end

    test "to_json/2 returns a ValidationError for an improper options list", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_json(document, [{:extension, []} | :x])
      assert Exception.message(error) =~ "expected options to be a keyword list, got: [{:extension, []} | :x]"
    end

    test "to_json!/2 raises the error to_json/2 returns for an improper options list", %{document: document} do
      assert {:error, error} = MDEx.to_json(document, [{:extension, []} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_json!(document, [{:extension, []} | :x]) end
    end

    test "to_json/2 returns a ValidationError for an improper :extension list", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_json(document, extension: [{:table, true} | :x])
      assert Exception.message(error) =~ "expected a keyword list for :extension, got: [{:table, true} | :x]"
    end

    test "to_json!/2 raises the error to_json/2 returns for an improper :extension list", %{document: document} do
      assert {:error, error} = MDEx.to_json(document, extension: [{:table, true} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_json!(document, extension: [{:table, true} | :x]) end
    end

    test "to_json/2 returns a ValidationError for an improper :render list", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_json(document, render: [{:unsafe, true} | :x])
      assert Exception.message(error) =~ "expected a keyword list for :render, got: [{:unsafe, true} | :x]"
    end

    test "to_json!/2 raises the error to_json/2 returns for an improper :render list", %{document: document} do
      assert {:error, error} = MDEx.to_json(document, render: [{:unsafe, true} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_json!(document, render: [{:unsafe, true} | :x]) end
    end

    test "to_json/2 returns a ValidationError for an improper :sanitize list", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_json(document, sanitize: [{:add_tags, []} | :x])
      assert Exception.message(error) =~ "expected a keyword list for :sanitize, got: [{:add_tags, []} | :x]"
    end

    test "to_json!/2 raises the error to_json/2 returns for an improper :sanitize list", %{document: document} do
      assert {:error, error} = MDEx.to_json(document, sanitize: [{:add_tags, []} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_json!(document, sanitize: [{:add_tags, []} | :x]) end
    end

    test "to_json/2 returns a ValidationError for an :extension option that is an atom", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_json(document, extension: :x)
      assert Exception.message(error) =~ "invalid value for :extension option: expected keyword list, got: :x"
    end

    test "to_json!/2 raises the error to_json/2 returns for an :extension option that is an atom", %{document: document} do
      assert {:error, error} = MDEx.to_json(document, extension: :x)
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_json!(document, extension: :x) end
    end

    test "to_json/2 returns a ValidationError for an :extension option that is a map", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_json(document, extension: %{table: true})
      assert Exception.message(error) =~ "invalid value for :extension option: expected keyword list, got: %{table: true}"
    end

    test "to_json!/2 raises the error to_json/2 returns for an :extension option that is a map", %{document: document} do
      assert {:error, error} = MDEx.to_json(document, extension: %{table: true})
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_json!(document, extension: %{table: true}) end
    end

    test "to_json/2 returns a ValidationError for an unknown top-level option", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_json(document, unknown_top: 1)
      assert Exception.message(error) =~ "unknown option :unknown_top"
    end

    test "to_json!/2 raises the error to_json/2 returns for an unknown top-level option", %{document: document} do
      assert {:error, error} = MDEx.to_json(document, unknown_top: 1)
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_json!(document, unknown_top: 1) end
    end

    test "to_json/2 returns a ValidationError for a misspelled top-level option", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_json(document, rendr: [unsafe: true])
      assert Exception.message(error) =~ "unknown option :rendr. Did you mean :render?"
    end

    test "to_json!/2 raises the error to_json/2 returns for a misspelled top-level option", %{document: document} do
      assert {:error, error} = MDEx.to_json(document, rendr: [unsafe: true])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_json!(document, rendr: [unsafe: true]) end
    end

    test "to_json/2 returns a ValidationError for a plugin that is not available", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_json(document, plugins: [:not_a_module])
      assert Exception.message(error) =~ "plugin :not_a_module is not available: :nofile"
    end

    test "to_json!/2 raises the error to_json/2 returns for a plugin that is not available", %{document: document} do
      assert {:error, error} = MDEx.to_json(document, plugins: [:not_a_module])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_json!(document, plugins: [:not_a_module]) end
    end
  end

  describe "invalid options for to_delta with a document" do
    setup do
      %{document: MDEx.parse_document!("# Hi")}
    end

    test "to_delta/2 returns a ValidationError for an unknown :extension option", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_delta(document, extension: [nope: true])
      assert Exception.message(error) =~ ~r/unknown options \[:nope\]/
    end

    test "to_delta!/2 raises the error to_delta/2 returns for an unknown :extension option", %{document: document} do
      assert {:error, error} = MDEx.to_delta(document, extension: [nope: true])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_delta!(document, extension: [nope: true]) end
    end

    test "to_delta/2 returns a ValidationError for a :render option of the wrong type", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_delta(document, render: [unsafe: 1])
      assert Exception.message(error) =~ ~r/expected boolean, got: 1/
    end

    test "to_delta!/2 raises the error to_delta/2 returns for a :render option of the wrong type", %{document: document} do
      assert {:error, error} = MDEx.to_delta(document, render: [unsafe: 1])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_delta!(document, render: [unsafe: 1]) end
    end

    test "to_delta/2 returns a ValidationError for options that are an atom", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_delta(document, :x)
      assert Exception.message(error) =~ "expected options to be a keyword list, got: :x"
    end

    test "to_delta!/2 raises the error to_delta/2 returns for options that are an atom", %{document: document} do
      assert {:error, error} = MDEx.to_delta(document, :x)
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_delta!(document, :x) end
    end

    test "to_delta/2 returns a ValidationError for options that are a list of integers", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_delta(document, [1])
      assert Exception.message(error) =~ "expected options to be a keyword list, got: [1]"
    end

    test "to_delta!/2 raises the error to_delta/2 returns for options that are a list of integers", %{document: document} do
      assert {:error, error} = MDEx.to_delta(document, [1])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_delta!(document, [1]) end
    end

    test "to_delta/2 returns a ValidationError for an improper options list", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_delta(document, [{:extension, []} | :x])
      assert Exception.message(error) =~ "expected options to be a keyword list, got: [{:extension, []} | :x]"
    end

    test "to_delta!/2 raises the error to_delta/2 returns for an improper options list", %{document: document} do
      assert {:error, error} = MDEx.to_delta(document, [{:extension, []} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_delta!(document, [{:extension, []} | :x]) end
    end

    test "to_delta/2 returns a ValidationError for an improper :extension list", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_delta(document, extension: [{:table, true} | :x])
      assert Exception.message(error) =~ "expected a keyword list for :extension, got: [{:table, true} | :x]"
    end

    test "to_delta!/2 raises the error to_delta/2 returns for an improper :extension list", %{document: document} do
      assert {:error, error} = MDEx.to_delta(document, extension: [{:table, true} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_delta!(document, extension: [{:table, true} | :x]) end
    end

    test "to_delta/2 returns a ValidationError for an improper :render list", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_delta(document, render: [{:unsafe, true} | :x])
      assert Exception.message(error) =~ "expected a keyword list for :render, got: [{:unsafe, true} | :x]"
    end

    test "to_delta!/2 raises the error to_delta/2 returns for an improper :render list", %{document: document} do
      assert {:error, error} = MDEx.to_delta(document, render: [{:unsafe, true} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_delta!(document, render: [{:unsafe, true} | :x]) end
    end

    test "to_delta/2 returns a ValidationError for an improper :sanitize list", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_delta(document, sanitize: [{:add_tags, []} | :x])
      assert Exception.message(error) =~ "expected a keyword list for :sanitize, got: [{:add_tags, []} | :x]"
    end

    test "to_delta!/2 raises the error to_delta/2 returns for an improper :sanitize list", %{document: document} do
      assert {:error, error} = MDEx.to_delta(document, sanitize: [{:add_tags, []} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_delta!(document, sanitize: [{:add_tags, []} | :x]) end
    end

    test "to_delta/2 returns a ValidationError for an :extension option that is an atom", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_delta(document, extension: :x)
      assert Exception.message(error) =~ "invalid value for :extension option: expected keyword list, got: :x"
    end

    test "to_delta!/2 raises the error to_delta/2 returns for an :extension option that is an atom", %{document: document} do
      assert {:error, error} = MDEx.to_delta(document, extension: :x)
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_delta!(document, extension: :x) end
    end

    test "to_delta/2 returns a ValidationError for an :extension option that is a map", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_delta(document, extension: %{table: true})
      assert Exception.message(error) =~ "invalid value for :extension option: expected keyword list, got: %{table: true}"
    end

    test "to_delta!/2 raises the error to_delta/2 returns for an :extension option that is a map", %{document: document} do
      assert {:error, error} = MDEx.to_delta(document, extension: %{table: true})
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_delta!(document, extension: %{table: true}) end
    end

    test "to_delta/2 returns a ValidationError for an unknown top-level option", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_delta(document, unknown_top: 1)
      assert Exception.message(error) =~ "unknown option :unknown_top"
    end

    test "to_delta!/2 raises the error to_delta/2 returns for an unknown top-level option", %{document: document} do
      assert {:error, error} = MDEx.to_delta(document, unknown_top: 1)
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_delta!(document, unknown_top: 1) end
    end

    test "to_delta/2 returns a ValidationError for a misspelled top-level option", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_delta(document, rendr: [unsafe: true])
      assert Exception.message(error) =~ "unknown option :rendr. Did you mean :render?"
    end

    test "to_delta!/2 raises the error to_delta/2 returns for a misspelled top-level option", %{document: document} do
      assert {:error, error} = MDEx.to_delta(document, rendr: [unsafe: true])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_delta!(document, rendr: [unsafe: true]) end
    end

    test "to_delta/2 returns a ValidationError for a plugin that is not available", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_delta(document, plugins: [:not_a_module])
      assert Exception.message(error) =~ "plugin :not_a_module is not available: :nofile"
    end

    test "to_delta!/2 raises the error to_delta/2 returns for a plugin that is not available", %{document: document} do
      assert {:error, error} = MDEx.to_delta(document, plugins: [:not_a_module])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_delta!(document, plugins: [:not_a_module]) end
    end
  end

  describe "invalid options for to_slack with a document" do
    setup do
      %{document: MDEx.parse_document!("# Hi")}
    end

    test "to_slack/2 returns a ValidationError for an unknown :extension option", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_slack(document, extension: [nope: true])
      assert Exception.message(error) =~ ~r/unknown options \[:nope\]/
    end

    test "to_slack!/2 raises the error to_slack/2 returns for an unknown :extension option", %{document: document} do
      assert {:error, error} = MDEx.to_slack(document, extension: [nope: true])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_slack!(document, extension: [nope: true]) end
    end

    test "to_slack/2 returns a ValidationError for a :render option of the wrong type", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_slack(document, render: [unsafe: 1])
      assert Exception.message(error) =~ ~r/expected boolean, got: 1/
    end

    test "to_slack!/2 raises the error to_slack/2 returns for a :render option of the wrong type", %{document: document} do
      assert {:error, error} = MDEx.to_slack(document, render: [unsafe: 1])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_slack!(document, render: [unsafe: 1]) end
    end

    test "to_slack/2 returns a ValidationError for options that are an atom", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_slack(document, :x)
      assert Exception.message(error) =~ "expected options to be a keyword list, got: :x"
    end

    test "to_slack!/2 raises the error to_slack/2 returns for options that are an atom", %{document: document} do
      assert {:error, error} = MDEx.to_slack(document, :x)
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_slack!(document, :x) end
    end

    test "to_slack/2 returns a ValidationError for options that are a list of integers", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_slack(document, [1])
      assert Exception.message(error) =~ "expected options to be a keyword list, got: [1]"
    end

    test "to_slack!/2 raises the error to_slack/2 returns for options that are a list of integers", %{document: document} do
      assert {:error, error} = MDEx.to_slack(document, [1])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_slack!(document, [1]) end
    end

    test "to_slack/2 returns a ValidationError for an improper options list", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_slack(document, [{:extension, []} | :x])
      assert Exception.message(error) =~ "expected options to be a keyword list, got: [{:extension, []} | :x]"
    end

    test "to_slack!/2 raises the error to_slack/2 returns for an improper options list", %{document: document} do
      assert {:error, error} = MDEx.to_slack(document, [{:extension, []} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_slack!(document, [{:extension, []} | :x]) end
    end

    test "to_slack/2 returns a ValidationError for an improper :extension list", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_slack(document, extension: [{:table, true} | :x])
      assert Exception.message(error) =~ "expected a keyword list for :extension, got: [{:table, true} | :x]"
    end

    test "to_slack!/2 raises the error to_slack/2 returns for an improper :extension list", %{document: document} do
      assert {:error, error} = MDEx.to_slack(document, extension: [{:table, true} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_slack!(document, extension: [{:table, true} | :x]) end
    end

    test "to_slack/2 returns a ValidationError for an improper :render list", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_slack(document, render: [{:unsafe, true} | :x])
      assert Exception.message(error) =~ "expected a keyword list for :render, got: [{:unsafe, true} | :x]"
    end

    test "to_slack!/2 raises the error to_slack/2 returns for an improper :render list", %{document: document} do
      assert {:error, error} = MDEx.to_slack(document, render: [{:unsafe, true} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_slack!(document, render: [{:unsafe, true} | :x]) end
    end

    test "to_slack/2 returns a ValidationError for an improper :sanitize list", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_slack(document, sanitize: [{:add_tags, []} | :x])
      assert Exception.message(error) =~ "expected a keyword list for :sanitize, got: [{:add_tags, []} | :x]"
    end

    test "to_slack!/2 raises the error to_slack/2 returns for an improper :sanitize list", %{document: document} do
      assert {:error, error} = MDEx.to_slack(document, sanitize: [{:add_tags, []} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_slack!(document, sanitize: [{:add_tags, []} | :x]) end
    end

    test "to_slack/2 returns a ValidationError for an :extension option that is an atom", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_slack(document, extension: :x)
      assert Exception.message(error) =~ "invalid value for :extension option: expected keyword list, got: :x"
    end

    test "to_slack!/2 raises the error to_slack/2 returns for an :extension option that is an atom", %{document: document} do
      assert {:error, error} = MDEx.to_slack(document, extension: :x)
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_slack!(document, extension: :x) end
    end

    test "to_slack/2 returns a ValidationError for an :extension option that is a map", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_slack(document, extension: %{table: true})
      assert Exception.message(error) =~ "invalid value for :extension option: expected keyword list, got: %{table: true}"
    end

    test "to_slack!/2 raises the error to_slack/2 returns for an :extension option that is a map", %{document: document} do
      assert {:error, error} = MDEx.to_slack(document, extension: %{table: true})
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_slack!(document, extension: %{table: true}) end
    end

    test "to_slack/2 returns a ValidationError for an unknown top-level option", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_slack(document, unknown_top: 1)
      assert Exception.message(error) =~ "unknown option :unknown_top"
    end

    test "to_slack!/2 raises the error to_slack/2 returns for an unknown top-level option", %{document: document} do
      assert {:error, error} = MDEx.to_slack(document, unknown_top: 1)
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_slack!(document, unknown_top: 1) end
    end

    test "to_slack/2 returns a ValidationError for a misspelled top-level option", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_slack(document, rendr: [unsafe: true])
      assert Exception.message(error) =~ "unknown option :rendr. Did you mean :render?"
    end

    test "to_slack!/2 raises the error to_slack/2 returns for a misspelled top-level option", %{document: document} do
      assert {:error, error} = MDEx.to_slack(document, rendr: [unsafe: true])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_slack!(document, rendr: [unsafe: true]) end
    end

    test "to_slack/2 returns a ValidationError for a plugin that is not available", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_slack(document, plugins: [:not_a_module])
      assert Exception.message(error) =~ "plugin :not_a_module is not available: :nofile"
    end

    test "to_slack!/2 raises the error to_slack/2 returns for a plugin that is not available", %{document: document} do
      assert {:error, error} = MDEx.to_slack(document, plugins: [:not_a_module])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_slack!(document, plugins: [:not_a_module]) end
    end
  end

  describe "invalid options for to_markdown with a document" do
    setup do
      %{document: MDEx.parse_document!("# Hi")}
    end

    test "to_markdown/2 returns a ValidationError for an unknown :extension option", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_markdown(document, extension: [nope: true])
      assert Exception.message(error) =~ ~r/unknown options \[:nope\]/
    end

    test "to_markdown!/2 raises the error to_markdown/2 returns for an unknown :extension option", %{document: document} do
      assert {:error, error} = MDEx.to_markdown(document, extension: [nope: true])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_markdown!(document, extension: [nope: true]) end
    end

    test "to_markdown/2 returns a ValidationError for a :render option of the wrong type", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_markdown(document, render: [unsafe: 1])
      assert Exception.message(error) =~ ~r/expected boolean, got: 1/
    end

    test "to_markdown!/2 raises the error to_markdown/2 returns for a :render option of the wrong type", %{document: document} do
      assert {:error, error} = MDEx.to_markdown(document, render: [unsafe: 1])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_markdown!(document, render: [unsafe: 1]) end
    end

    test "to_markdown/2 returns a ValidationError for options that are an atom", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_markdown(document, :x)
      assert Exception.message(error) =~ "expected options to be a keyword list, got: :x"
    end

    test "to_markdown!/2 raises the error to_markdown/2 returns for options that are an atom", %{document: document} do
      assert {:error, error} = MDEx.to_markdown(document, :x)
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_markdown!(document, :x) end
    end

    test "to_markdown/2 returns a ValidationError for options that are a list of integers", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_markdown(document, [1])
      assert Exception.message(error) =~ "expected options to be a keyword list, got: [1]"
    end

    test "to_markdown!/2 raises the error to_markdown/2 returns for options that are a list of integers", %{document: document} do
      assert {:error, error} = MDEx.to_markdown(document, [1])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_markdown!(document, [1]) end
    end

    test "to_markdown/2 returns a ValidationError for an improper options list", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_markdown(document, [{:extension, []} | :x])
      assert Exception.message(error) =~ "expected options to be a keyword list, got: [{:extension, []} | :x]"
    end

    test "to_markdown!/2 raises the error to_markdown/2 returns for an improper options list", %{document: document} do
      assert {:error, error} = MDEx.to_markdown(document, [{:extension, []} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_markdown!(document, [{:extension, []} | :x]) end
    end

    test "to_markdown/2 returns a ValidationError for an improper :extension list", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_markdown(document, extension: [{:table, true} | :x])
      assert Exception.message(error) =~ "expected a keyword list for :extension, got: [{:table, true} | :x]"
    end

    test "to_markdown!/2 raises the error to_markdown/2 returns for an improper :extension list", %{document: document} do
      assert {:error, error} = MDEx.to_markdown(document, extension: [{:table, true} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_markdown!(document, extension: [{:table, true} | :x]) end
    end

    test "to_markdown/2 returns a ValidationError for an improper :render list", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_markdown(document, render: [{:unsafe, true} | :x])
      assert Exception.message(error) =~ "expected a keyword list for :render, got: [{:unsafe, true} | :x]"
    end

    test "to_markdown!/2 raises the error to_markdown/2 returns for an improper :render list", %{document: document} do
      assert {:error, error} = MDEx.to_markdown(document, render: [{:unsafe, true} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_markdown!(document, render: [{:unsafe, true} | :x]) end
    end

    test "to_markdown/2 returns a ValidationError for an improper :sanitize list", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_markdown(document, sanitize: [{:add_tags, []} | :x])
      assert Exception.message(error) =~ "expected a keyword list for :sanitize, got: [{:add_tags, []} | :x]"
    end

    test "to_markdown!/2 raises the error to_markdown/2 returns for an improper :sanitize list", %{document: document} do
      assert {:error, error} = MDEx.to_markdown(document, sanitize: [{:add_tags, []} | :x])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_markdown!(document, sanitize: [{:add_tags, []} | :x]) end
    end

    test "to_markdown/2 returns a ValidationError for an :extension option that is an atom", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_markdown(document, extension: :x)
      assert Exception.message(error) =~ "invalid value for :extension option: expected keyword list, got: :x"
    end

    test "to_markdown!/2 raises the error to_markdown/2 returns for an :extension option that is an atom", %{document: document} do
      assert {:error, error} = MDEx.to_markdown(document, extension: :x)
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_markdown!(document, extension: :x) end
    end

    test "to_markdown/2 returns a ValidationError for an :extension option that is a map", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_markdown(document, extension: %{table: true})
      assert Exception.message(error) =~ "invalid value for :extension option: expected keyword list, got: %{table: true}"
    end

    test "to_markdown!/2 raises the error to_markdown/2 returns for an :extension option that is a map", %{document: document} do
      assert {:error, error} = MDEx.to_markdown(document, extension: %{table: true})
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_markdown!(document, extension: %{table: true}) end
    end

    test "to_markdown/2 returns a ValidationError for an unknown top-level option", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_markdown(document, unknown_top: 1)
      assert Exception.message(error) =~ "unknown option :unknown_top"
    end

    test "to_markdown!/2 raises the error to_markdown/2 returns for an unknown top-level option", %{document: document} do
      assert {:error, error} = MDEx.to_markdown(document, unknown_top: 1)
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_markdown!(document, unknown_top: 1) end
    end

    test "to_markdown/2 returns a ValidationError for a misspelled top-level option", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_markdown(document, rendr: [unsafe: true])
      assert Exception.message(error) =~ "unknown option :rendr. Did you mean :render?"
    end

    test "to_markdown!/2 raises the error to_markdown/2 returns for a misspelled top-level option", %{document: document} do
      assert {:error, error} = MDEx.to_markdown(document, rendr: [unsafe: true])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_markdown!(document, rendr: [unsafe: true]) end
    end

    test "to_markdown/2 returns a ValidationError for a plugin that is not available", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{} = error} = MDEx.to_markdown(document, plugins: [:not_a_module])
      assert Exception.message(error) =~ "plugin :not_a_module is not available: :nofile"
    end

    test "to_markdown!/2 raises the error to_markdown/2 returns for a plugin that is not available", %{document: document} do
      assert {:error, error} = MDEx.to_markdown(document, plugins: [:not_a_module])
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_markdown!(document, plugins: [:not_a_module]) end
    end
  end

  describe "a :document option of the wrong type" do
    setup do
      %{document: MDEx.parse_document!("# Hi")}
    end

    test "to_html/2 with Markdown returns a ValidationError for document: an MDEx.Document", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{key: :document} = error} = MDEx.to_html("# Hi", document: document)
      assert Exception.message(error) =~ "invalid value for :document option: expected string"
    end

    test "to_html!/2 with Markdown raises the error to_html/2 returns for document: an MDEx.Document", %{document: document} do
      assert {:error, error} = MDEx.to_html("# Hi", document: document)
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_html!("# Hi", document: document) end
    end

    test "to_xml/2 with Markdown returns a ValidationError for document: :x" do
      assert {:error, %NimbleOptions.ValidationError{key: :document} = error} = MDEx.to_xml("# Hi", document: :x)
      assert Exception.message(error) =~ "invalid value for :document option: expected string"
    end

    test "to_xml!/2 with Markdown raises the error to_xml/2 returns for document: :x" do
      assert {:error, error} = MDEx.to_xml("# Hi", document: :x)
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_xml!("# Hi", document: :x) end
    end

    test "parse_document/2 with Markdown returns a ValidationError for document: :x" do
      assert {:error, %NimbleOptions.ValidationError{key: :document} = error} = MDEx.parse_document("# Hi", document: :x)
      assert Exception.message(error) =~ "invalid value for :document option: expected string"
    end

    test "parse_document!/2 with Markdown raises the error parse_document/2 returns for document: :x" do
      assert {:error, error} = MDEx.parse_document("# Hi", document: :x)
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.parse_document!("# Hi", document: :x) end
    end

    test "to_html/2 with a document returns a ValidationError for document: :x", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{key: :document} = error} = MDEx.to_html(document, document: :x)
      assert Exception.message(error) =~ "invalid value for :document option: expected string"
    end

    test "to_html!/2 with a document raises the error to_html/2 returns for document: :x", %{document: document} do
      assert {:error, error} = MDEx.to_html(document, document: :x)
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_html!(document, document: :x) end
    end

    test "to_xml/2 with a document returns a ValidationError for document: :x", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{key: :document} = error} = MDEx.to_xml(document, document: :x)
      assert Exception.message(error) =~ "invalid value for :document option: expected string"
    end

    test "to_xml!/2 with a document raises the error to_xml/2 returns for document: :x", %{document: document} do
      assert {:error, error} = MDEx.to_xml(document, document: :x)
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_xml!(document, document: :x) end
    end

    test "to_json/2 with a document returns a ValidationError for document: :x", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{key: :document} = error} = MDEx.to_json(document, document: :x)
      assert Exception.message(error) =~ "invalid value for :document option: expected string"
    end

    test "to_json!/2 with a document raises the error to_json/2 returns for document: :x", %{document: document} do
      assert {:error, error} = MDEx.to_json(document, document: :x)
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_json!(document, document: :x) end
    end

    test "to_delta/2 with a document returns a ValidationError for document: :x", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{key: :document} = error} = MDEx.to_delta(document, document: :x)
      assert Exception.message(error) =~ "invalid value for :document option: expected string"
    end

    test "to_delta!/2 with a document raises the error to_delta/2 returns for document: :x", %{document: document} do
      assert {:error, error} = MDEx.to_delta(document, document: :x)
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_delta!(document, document: :x) end
    end

    test "to_slack/2 with a document returns a ValidationError for document: :x", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{key: :document} = error} = MDEx.to_slack(document, document: :x)
      assert Exception.message(error) =~ "invalid value for :document option: expected string"
    end

    test "to_slack!/2 with a document raises the error to_slack/2 returns for document: :x", %{document: document} do
      assert {:error, error} = MDEx.to_slack(document, document: :x)
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_slack!(document, document: :x) end
    end

    test "to_markdown/2 with a document returns a ValidationError for document: :x", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{key: :document} = error} = MDEx.to_markdown(document, document: :x)
      assert Exception.message(error) =~ "invalid value for :document option: expected string"
    end

    test "to_markdown!/2 with a document raises the error to_markdown/2 returns for document: :x", %{document: document} do
      assert {:error, error} = MDEx.to_markdown(document, document: :x)
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_markdown!(document, document: :x) end
    end
  end

  describe "options that are not keyword lists" do
    test "Document.put_options/2 raises a ValidationError for options that are an atom" do
      assert_raise NimbleOptions.ValidationError, "expected options to be a keyword list, got: :x", fn ->
        MDEx.Document.put_options(MDEx.new(), :x)
      end
    end

    test "Document.put_options/2 raises a ValidationError for an improper options list" do
      assert_raise NimbleOptions.ValidationError, "expected options to be a keyword list, got: [{:extension, []} | :x]", fn ->
        MDEx.Document.put_options(MDEx.new(), [{:extension, []} | :x])
      end
    end

    test "new/1 raises a ValidationError for options that are an atom" do
      assert_raise NimbleOptions.ValidationError, "expected options to be a keyword list, got: :x", fn -> MDEx.new(:x) end
    end

    test "new/1 raises a ValidationError for an improper options list" do
      assert_raise NimbleOptions.ValidationError, "expected options to be a keyword list, got: [{:extension, []} | :x]", fn ->
        MDEx.new([{:extension, []} | :x])
      end
    end

    test "safe_html/2 raises a ValidationError for options that are an atom" do
      assert_raise NimbleOptions.ValidationError, "expected options to be a keyword list, got: :x", fn -> MDEx.safe_html("<b>x</b>", :x) end
    end

    test "safe_html/2 raises a ValidationError for an improper options list" do
      assert_raise NimbleOptions.ValidationError, "expected options to be a keyword list, got: [{:extension, []} | :x]", fn ->
        MDEx.safe_html("<b>x</b>", [{:extension, []} | :x])
      end
    end

    test "new/1 raises a ValidationError for an improper :extension list" do
      assert_raise NimbleOptions.ValidationError, "expected a keyword list for :extension, got: [{:x, true} | :x]", fn ->
        MDEx.new([{:extension, [{:x, true} | :x]}])
      end
    end

    test "new/1 raises a ValidationError for an improper :parse list" do
      assert_raise NimbleOptions.ValidationError, "expected a keyword list for :parse, got: [{:x, true} | :x]", fn ->
        MDEx.new([{:parse, [{:x, true} | :x]}])
      end
    end

    test "new/1 raises a ValidationError for an improper :render list" do
      assert_raise NimbleOptions.ValidationError, "expected a keyword list for :render, got: [{:x, true} | :x]", fn ->
        MDEx.new([{:render, [{:x, true} | :x]}])
      end
    end

    test "new/1 raises a ValidationError for an improper :sanitize list" do
      assert_raise NimbleOptions.ValidationError, "expected a keyword list for :sanitize, got: [{:x, true} | :x]", fn ->
        MDEx.new([{:sanitize, [{:x, true} | :x]}])
      end
    end

    test "parse_document/2 with JSON returns a ValidationError for an improper :extension list" do
      assert {:error, %NimbleOptions.ValidationError{key: :extension, message: "expected a keyword list for :extension, got: [{:x, true} | :x]"}} =
               MDEx.parse_document({:json, ~s({"node_type": "MDEx.Document", "nodes": []})}, [{:extension, [{:x, true} | :x]}])
    end

    test "parse_document/2 with JSON returns a ValidationError for an improper :parse list" do
      assert {:error, %NimbleOptions.ValidationError{key: :parse, message: "expected a keyword list for :parse, got: [{:x, true} | :x]"}} =
               MDEx.parse_document({:json, ~s({"node_type": "MDEx.Document", "nodes": []})}, [{:parse, [{:x, true} | :x]}])
    end

    test "parse_document/2 with JSON returns a ValidationError for an improper :render list" do
      assert {:error, %NimbleOptions.ValidationError{key: :render, message: "expected a keyword list for :render, got: [{:x, true} | :x]"}} =
               MDEx.parse_document({:json, ~s({"node_type": "MDEx.Document", "nodes": []})}, [{:render, [{:x, true} | :x]}])
    end

    test "parse_document/2 with JSON returns a ValidationError for an improper :sanitize list" do
      assert {:error, %NimbleOptions.ValidationError{key: :sanitize, message: "expected a keyword list for :sanitize, got: [{:x, true} | :x]"}} =
               MDEx.parse_document({:json, ~s({"node_type": "MDEx.Document", "nodes": []})}, [{:sanitize, [{:x, true} | :x]}])
    end
  end

  describe "a source of the wrong type" do
    test "parse_document/2 returns an InvalidInputError for 123" do
      assert {:error, %MDEx.InvalidInputError{reason: :invalid_type, found: 123}} = MDEx.parse_document(123, [])
    end

    test "parse_document!/2 raises the error parse_document/2 returns for 123" do
      assert {:error, error} = MDEx.parse_document(123, [])
      assert_raise MDEx.InvalidInputError, Exception.message(error), fn -> MDEx.parse_document!(123, []) end
    end

    test "parse_document/2 returns a ValidationError for 123 with options that are an atom" do
      assert {:error, %NimbleOptions.ValidationError{}} = MDEx.parse_document(123, :x)
    end

    test "parse_document/2 returns for 123 with an unknown option the ValidationError it returns for valid Markdown" do
      result = MDEx.parse_document(123, nope: 1)

      assert result == MDEx.parse_document("x", nope: 1)
      assert {:error, %NimbleOptions.ValidationError{}} = result
    end

    test "parse_document/2 returns for 123 with an unknown :render option the ValidationError it returns for valid Markdown" do
      result = MDEx.parse_document(123, render: [nope: 1])

      assert result == MDEx.parse_document("x", render: [nope: 1])
      assert {:error, %NimbleOptions.ValidationError{}} = result
    end

    test "parse_document/2 returns for 123 with an unknown :extension option the ValidationError it returns for valid Markdown" do
      result = MDEx.parse_document(123, extension: [nope: true])

      assert result == MDEx.parse_document("x", extension: [nope: true])
      assert {:error, %NimbleOptions.ValidationError{}} = result
    end

    test "parse_document/2 returns for 123 with a :render option of the wrong type the ValidationError it returns for valid Markdown" do
      result = MDEx.parse_document(123, render: [unsafe: 1])

      assert result == MDEx.parse_document("x", render: [unsafe: 1])
      assert {:error, %NimbleOptions.ValidationError{}} = result
    end

    test "parse_document/2 returns for 123 with an :extension option that is an atom the ValidationError it returns for valid Markdown" do
      result = MDEx.parse_document(123, extension: :x)

      assert result == MDEx.parse_document("x", extension: :x)
      assert {:error, %NimbleOptions.ValidationError{}} = result
    end

    test "parse_fragment/2 returns an InvalidInputError for nil" do
      assert {:error, %MDEx.InvalidInputError{reason: :invalid_type, found: nil}} = MDEx.parse_fragment(nil, [])
    end

    test "parse_fragment!/2 raises the error parse_fragment/2 returns for nil" do
      assert {:error, error} = MDEx.parse_fragment(nil, [])
      assert_raise MDEx.InvalidInputError, Exception.message(error), fn -> MDEx.parse_fragment!(nil, []) end
    end

    test "parse_fragment/2 returns a ValidationError for nil with options that are an atom" do
      assert {:error, %NimbleOptions.ValidationError{}} = MDEx.parse_fragment(nil, :x)
    end

    test "parse_fragment/2 returns for nil with an unknown option the ValidationError it returns for valid Markdown" do
      result = MDEx.parse_fragment(nil, nope: 1)

      assert result == MDEx.parse_fragment("x", nope: 1)
      assert {:error, %NimbleOptions.ValidationError{}} = result
    end

    test "parse_fragment/2 returns for nil with an unknown :render option the ValidationError it returns for valid Markdown" do
      result = MDEx.parse_fragment(nil, render: [nope: 1])

      assert result == MDEx.parse_fragment("x", render: [nope: 1])
      assert {:error, %NimbleOptions.ValidationError{}} = result
    end

    test "parse_fragment/2 returns for nil with an unknown :extension option the ValidationError it returns for valid Markdown" do
      result = MDEx.parse_fragment(nil, extension: [nope: true])

      assert result == MDEx.parse_fragment("x", extension: [nope: true])
      assert {:error, %NimbleOptions.ValidationError{}} = result
    end

    test "parse_fragment/2 returns for nil with a :render option of the wrong type the ValidationError it returns for valid Markdown" do
      result = MDEx.parse_fragment(nil, render: [unsafe: 1])

      assert result == MDEx.parse_fragment("x", render: [unsafe: 1])
      assert {:error, %NimbleOptions.ValidationError{}} = result
    end

    test "parse_fragment/2 returns for nil with an :extension option that is an atom the ValidationError it returns for valid Markdown" do
      result = MDEx.parse_fragment(nil, extension: :x)

      assert result == MDEx.parse_fragment("x", extension: :x)
      assert {:error, %NimbleOptions.ValidationError{}} = result
    end

    test "to_markdown/2 returns an InvalidInputError for a string" do
      assert {:error, %MDEx.InvalidInputError{reason: :invalid_type, found: "# Hi"}} = MDEx.to_markdown("# Hi", [])
    end

    test "to_markdown!/2 raises the error to_markdown/2 returns for a string" do
      assert {:error, error} = MDEx.to_markdown("# Hi", [])
      assert_raise MDEx.InvalidInputError, Exception.message(error), fn -> MDEx.to_markdown!("# Hi", []) end
    end

    test "to_markdown/2 returns a ValidationError for a string with options that are an atom" do
      assert {:error, %NimbleOptions.ValidationError{}} = MDEx.to_markdown("# Hi", :x)
    end

    test "to_markdown/2 returns for a string with an unknown option the ValidationError it returns for a document" do
      result = MDEx.to_markdown("# Hi", nope: 1)

      assert result == MDEx.to_markdown(MDEx.parse_document!("x"), nope: 1)
      assert {:error, %NimbleOptions.ValidationError{}} = result
    end

    test "to_markdown/2 returns for a string with an unknown :render option the ValidationError it returns for a document" do
      result = MDEx.to_markdown("# Hi", render: [nope: 1])

      assert result == MDEx.to_markdown(MDEx.parse_document!("x"), render: [nope: 1])
      assert {:error, %NimbleOptions.ValidationError{}} = result
    end

    test "to_markdown/2 returns for a string with an unknown :extension option the ValidationError it returns for a document" do
      result = MDEx.to_markdown("# Hi", extension: [nope: true])

      assert result == MDEx.to_markdown(MDEx.parse_document!("x"), extension: [nope: true])
      assert {:error, %NimbleOptions.ValidationError{}} = result
    end

    test "to_markdown/2 returns for a string with a :render option of the wrong type the ValidationError it returns for a document" do
      result = MDEx.to_markdown("# Hi", render: [unsafe: 1])

      assert result == MDEx.to_markdown(MDEx.parse_document!("x"), render: [unsafe: 1])
      assert {:error, %NimbleOptions.ValidationError{}} = result
    end

    test "to_markdown/2 returns for a string with an :extension option that is an atom the ValidationError it returns for a document" do
      result = MDEx.to_markdown("# Hi", extension: :x)

      assert result == MDEx.to_markdown(MDEx.parse_document!("x"), extension: :x)
      assert {:error, %NimbleOptions.ValidationError{}} = result
    end

    test "to_html/2 returns an InvalidInputError for 123" do
      assert {:error, %MDEx.InvalidInputError{reason: :invalid_type, found: 123}} = MDEx.to_html(123, [])
    end

    test "to_html!/2 raises the error to_html/2 returns for 123" do
      assert {:error, error} = MDEx.to_html(123, [])
      assert_raise MDEx.InvalidInputError, Exception.message(error), fn -> MDEx.to_html!(123, []) end
    end

    test "to_html/2 returns a ValidationError for 123 with options that are an atom" do
      assert {:error, %NimbleOptions.ValidationError{}} = MDEx.to_html(123, :x)
    end

    test "to_html/2 returns for 123 with an unknown option the ValidationError it returns for valid Markdown" do
      result = MDEx.to_html(123, nope: 1)

      assert result == MDEx.to_html("x", nope: 1)
      assert {:error, %NimbleOptions.ValidationError{}} = result
    end

    test "to_html/2 returns for 123 with an unknown :render option the ValidationError it returns for valid Markdown" do
      result = MDEx.to_html(123, render: [nope: 1])

      assert result == MDEx.to_html("x", render: [nope: 1])
      assert {:error, %NimbleOptions.ValidationError{}} = result
    end

    test "to_html/2 returns for 123 with an unknown :extension option the ValidationError it returns for valid Markdown" do
      result = MDEx.to_html(123, extension: [nope: true])

      assert result == MDEx.to_html("x", extension: [nope: true])
      assert {:error, %NimbleOptions.ValidationError{}} = result
    end

    test "to_html/2 returns for 123 with a :render option of the wrong type the ValidationError it returns for valid Markdown" do
      result = MDEx.to_html(123, render: [unsafe: 1])

      assert result == MDEx.to_html("x", render: [unsafe: 1])
      assert {:error, %NimbleOptions.ValidationError{}} = result
    end

    test "to_html/2 returns for 123 with an :extension option that is an atom the ValidationError it returns for valid Markdown" do
      result = MDEx.to_html(123, extension: :x)

      assert result == MDEx.to_html("x", extension: :x)
      assert {:error, %NimbleOptions.ValidationError{}} = result
    end

    test "to_xml/2 returns an InvalidInputError for :x" do
      assert {:error, %MDEx.InvalidInputError{reason: :invalid_type, found: :x}} = MDEx.to_xml(:x, [])
    end

    test "to_xml!/2 raises the error to_xml/2 returns for :x" do
      assert {:error, error} = MDEx.to_xml(:x, [])
      assert_raise MDEx.InvalidInputError, Exception.message(error), fn -> MDEx.to_xml!(:x, []) end
    end

    test "to_xml/2 returns a ValidationError for :x with options that are an atom" do
      assert {:error, %NimbleOptions.ValidationError{}} = MDEx.to_xml(:x, :x)
    end

    test "to_xml/2 returns for :x with an unknown option the ValidationError it returns for valid Markdown" do
      result = MDEx.to_xml(:x, nope: 1)

      assert result == MDEx.to_xml("x", nope: 1)
      assert {:error, %NimbleOptions.ValidationError{}} = result
    end

    test "to_xml/2 returns for :x with an unknown :render option the ValidationError it returns for valid Markdown" do
      result = MDEx.to_xml(:x, render: [nope: 1])

      assert result == MDEx.to_xml("x", render: [nope: 1])
      assert {:error, %NimbleOptions.ValidationError{}} = result
    end

    test "to_xml/2 returns for :x with an unknown :extension option the ValidationError it returns for valid Markdown" do
      result = MDEx.to_xml(:x, extension: [nope: true])

      assert result == MDEx.to_xml("x", extension: [nope: true])
      assert {:error, %NimbleOptions.ValidationError{}} = result
    end

    test "to_xml/2 returns for :x with a :render option of the wrong type the ValidationError it returns for valid Markdown" do
      result = MDEx.to_xml(:x, render: [unsafe: 1])

      assert result == MDEx.to_xml("x", render: [unsafe: 1])
      assert {:error, %NimbleOptions.ValidationError{}} = result
    end

    test "to_xml/2 returns for :x with an :extension option that is an atom the ValidationError it returns for valid Markdown" do
      result = MDEx.to_xml(:x, extension: :x)

      assert result == MDEx.to_xml("x", extension: :x)
      assert {:error, %NimbleOptions.ValidationError{}} = result
    end

    test "to_json/2 returns an InvalidInputError for 1.5" do
      assert {:error, %MDEx.InvalidInputError{reason: :invalid_type, found: 1.5}} = MDEx.to_json(1.5, [])
    end

    test "to_json!/2 raises the error to_json/2 returns for 1.5" do
      assert {:error, error} = MDEx.to_json(1.5, [])
      assert_raise MDEx.InvalidInputError, Exception.message(error), fn -> MDEx.to_json!(1.5, []) end
    end

    test "to_json/2 returns a ValidationError for 1.5 with options that are an atom" do
      assert {:error, %NimbleOptions.ValidationError{}} = MDEx.to_json(1.5, :x)
    end

    test "to_json/2 returns for 1.5 with an unknown option the ValidationError it returns for valid Markdown" do
      result = MDEx.to_json(1.5, nope: 1)

      assert result == MDEx.to_json("x", nope: 1)
      assert {:error, %NimbleOptions.ValidationError{}} = result
    end

    test "to_json/2 returns for 1.5 with an unknown :render option the ValidationError it returns for valid Markdown" do
      result = MDEx.to_json(1.5, render: [nope: 1])

      assert result == MDEx.to_json("x", render: [nope: 1])
      assert {:error, %NimbleOptions.ValidationError{}} = result
    end

    test "to_json/2 returns for 1.5 with an unknown :extension option the ValidationError it returns for valid Markdown" do
      result = MDEx.to_json(1.5, extension: [nope: true])

      assert result == MDEx.to_json("x", extension: [nope: true])
      assert {:error, %NimbleOptions.ValidationError{}} = result
    end

    test "to_json/2 returns for 1.5 with a :render option of the wrong type the ValidationError it returns for valid Markdown" do
      result = MDEx.to_json(1.5, render: [unsafe: 1])

      assert result == MDEx.to_json("x", render: [unsafe: 1])
      assert {:error, %NimbleOptions.ValidationError{}} = result
    end

    test "to_json/2 returns for 1.5 with an :extension option that is an atom the ValidationError it returns for valid Markdown" do
      result = MDEx.to_json(1.5, extension: :x)

      assert result == MDEx.to_json("x", extension: :x)
      assert {:error, %NimbleOptions.ValidationError{}} = result
    end

    test "to_delta/2 returns an InvalidInputError for []" do
      assert {:error, %MDEx.InvalidInputError{reason: :invalid_type, found: []}} = MDEx.to_delta([], [])
    end

    test "to_delta!/2 raises the error to_delta/2 returns for []" do
      assert {:error, error} = MDEx.to_delta([], [])
      assert_raise MDEx.InvalidInputError, Exception.message(error), fn -> MDEx.to_delta!([], []) end
    end

    test "to_delta/2 returns a ValidationError for [] with options that are an atom" do
      assert {:error, %NimbleOptions.ValidationError{}} = MDEx.to_delta([], :x)
    end

    test "to_delta/2 returns for [] with an unknown option the ValidationError it returns for valid Markdown" do
      result = MDEx.to_delta([], nope: 1)

      assert result == MDEx.to_delta("x", nope: 1)
      assert {:error, %NimbleOptions.ValidationError{}} = result
    end

    test "to_delta/2 returns for [] with an unknown :render option the ValidationError it returns for valid Markdown" do
      result = MDEx.to_delta([], render: [nope: 1])

      assert result == MDEx.to_delta("x", render: [nope: 1])
      assert {:error, %NimbleOptions.ValidationError{}} = result
    end

    test "to_delta/2 returns for [] with an unknown :extension option the ValidationError it returns for valid Markdown" do
      result = MDEx.to_delta([], extension: [nope: true])

      assert result == MDEx.to_delta("x", extension: [nope: true])
      assert {:error, %NimbleOptions.ValidationError{}} = result
    end

    test "to_delta/2 returns for [] with a :render option of the wrong type the ValidationError it returns for valid Markdown" do
      result = MDEx.to_delta([], render: [unsafe: 1])

      assert result == MDEx.to_delta("x", render: [unsafe: 1])
      assert {:error, %NimbleOptions.ValidationError{}} = result
    end

    test "to_delta/2 returns for [] with an :extension option that is an atom the ValidationError it returns for valid Markdown" do
      result = MDEx.to_delta([], extension: :x)

      assert result == MDEx.to_delta("x", extension: :x)
      assert {:error, %NimbleOptions.ValidationError{}} = result
    end

    test "to_slack/2 returns an InvalidInputError for {:x}" do
      assert {:error, %MDEx.InvalidInputError{reason: :invalid_type, found: {:x}}} = MDEx.to_slack({:x}, [])
    end

    test "to_slack!/2 raises the error to_slack/2 returns for {:x}" do
      assert {:error, error} = MDEx.to_slack({:x}, [])
      assert_raise MDEx.InvalidInputError, Exception.message(error), fn -> MDEx.to_slack!({:x}, []) end
    end

    test "to_slack/2 returns a ValidationError for {:x} with options that are an atom" do
      assert {:error, %NimbleOptions.ValidationError{}} = MDEx.to_slack({:x}, :x)
    end

    test "to_slack/2 returns for {:x} with an unknown option the ValidationError it returns for valid Markdown" do
      result = MDEx.to_slack({:x}, nope: 1)

      assert result == MDEx.to_slack("x", nope: 1)
      assert {:error, %NimbleOptions.ValidationError{}} = result
    end

    test "to_slack/2 returns for {:x} with an unknown :render option the ValidationError it returns for valid Markdown" do
      result = MDEx.to_slack({:x}, render: [nope: 1])

      assert result == MDEx.to_slack("x", render: [nope: 1])
      assert {:error, %NimbleOptions.ValidationError{}} = result
    end

    test "to_slack/2 returns for {:x} with an unknown :extension option the ValidationError it returns for valid Markdown" do
      result = MDEx.to_slack({:x}, extension: [nope: true])

      assert result == MDEx.to_slack("x", extension: [nope: true])
      assert {:error, %NimbleOptions.ValidationError{}} = result
    end

    test "to_slack/2 returns for {:x} with a :render option of the wrong type the ValidationError it returns for valid Markdown" do
      result = MDEx.to_slack({:x}, render: [unsafe: 1])

      assert result == MDEx.to_slack("x", render: [unsafe: 1])
      assert {:error, %NimbleOptions.ValidationError{}} = result
    end

    test "to_slack/2 returns for {:x} with an :extension option that is an atom the ValidationError it returns for valid Markdown" do
      result = MDEx.to_slack({:x}, extension: :x)

      assert result == MDEx.to_slack("x", extension: :x)
      assert {:error, %NimbleOptions.ValidationError{}} = result
    end
  end

  describe "safe html" do
    @tag :sanitize
    test "sanitize" do
      assert MDEx.safe_html("<span>tag</span><script>console.log('hello')</script>",
               sanitize: MDEx.Document.default_sanitize_options(),
               escape: [content: false, curly_braces_in_code: false]
             ) == "<span>tag</span>"
    end

    @tag :sanitize
    test "sanitize nil uses the default options" do
      assert MDEx.safe_html("<script>x</script><b>y</b>",
               sanitize: nil,
               escape: [content: false, curly_braces_in_code: false]
             ) == "<b>y</b>"
    end

    test "sanitize false skips sanitization" do
      assert MDEx.safe_html("<script>x</script><b>y</b>",
               sanitize: false,
               escape: [content: false, curly_braces_in_code: false]
             ) == "<script>x</script><b>y</b>"
    end

    @parser_html "<script>x</script><b>y</b><code>{a}</code>"

    test "sanitize false with escape: [] gives what the parser gives" do
      assert MDEx.safe_html(@parser_html, sanitize: false, escape: []) ==
               MDEx.ParserChoice.parser().safe_html(@parser_html, sanitize: false, escape: [content: true, curly_braces_in_code: true])
    end

    test "sanitize false with escape: [content: false] gives what the parser gives" do
      assert MDEx.safe_html(@parser_html, sanitize: false, escape: [content: false]) ==
               MDEx.ParserChoice.parser().safe_html(@parser_html, sanitize: false, escape: [curly_braces_in_code: true, content: false])
    end

    test "sanitize false with escape: [content: false, curly_braces_in_code: false] gives what the parser gives" do
      assert MDEx.safe_html(@parser_html, sanitize: false, escape: [content: false, curly_braces_in_code: false]) ==
               MDEx.ParserChoice.parser().safe_html(@parser_html, sanitize: false, escape: [content: false, curly_braces_in_code: false])
    end

    @tag :sanitize
    test "sanitize nil with escape: [] gives what the parser gives with sanitize: nil" do
      assert MDEx.safe_html(@parser_html, sanitize: nil, escape: []) ==
               MDEx.ParserChoice.parser().safe_html(@parser_html, sanitize: nil, escape: [content: true, curly_braces_in_code: true])
    end

    @tag :sanitize
    test "sanitize nil with escape: [content: false] gives what the parser gives with sanitize: nil" do
      assert MDEx.safe_html(@parser_html, sanitize: nil, escape: [content: false]) ==
               MDEx.ParserChoice.parser().safe_html(@parser_html, sanitize: nil, escape: [curly_braces_in_code: true, content: false])
    end

    @tag :sanitize
    test "no sanitize with escape: [] gives what the parser gives with sanitize: nil" do
      assert MDEx.safe_html(@parser_html, escape: []) ==
               MDEx.ParserChoice.parser().safe_html(@parser_html, sanitize: nil, escape: [content: true, curly_braces_in_code: true])
    end

    @tag :sanitize
    test "no sanitize with escape: [content: false] gives what the parser gives with sanitize: nil" do
      assert MDEx.safe_html(@parser_html, escape: [content: false]) ==
               MDEx.ParserChoice.parser().safe_html(@parser_html, sanitize: nil, escape: [curly_braces_in_code: true, content: false])
    end

    test "sanitize with invalid value" do
      for sanitize <- [true, [:default]] do
        assert_raise NimbleOptions.ValidationError, ~r/:sanitize option/, fn ->
          MDEx.safe_html("<span>tag</span>", sanitize: sanitize)
        end
      end
    end

    @tag :sanitize
    test "partial sanitize options apply on top of the defaults" do
      assert MDEx.safe_html(~s(<a href="https://elixir-lang.org">link</a><code class="language-elixir other">:ok</code>),
               sanitize: [allowed_classes: %{"code" => ["language-elixir"]}],
               escape: [content: false, curly_braces_in_code: false]
             ) == ~s(<a href="https://elixir-lang.org" rel="noopener noreferrer">link</a><code class="language-elixir">:ok</code>)
    end

    test "escape tags" do
      assert MDEx.safe_html("<span>content</span>",
               sanitize: false,
               escape: [content: true, curly_braces_in_code: false]
             ) == "&lt;span&gt;content&lt;&#x2f;span&gt;"
    end

    test "escape curly braces in code tags" do
      assert MDEx.safe_html("<h1>{test}</h1><code>{:foo}</code>",
               sanitize: false,
               escape: [content: false, curly_braces_in_code: true]
             ) == "<h1>{test}</h1><code>&lbrace;:foo&rbrace;</code>"
    end

    test "raises on an unknown top-level option with its key" do
      error = assert_raise NimbleOptions.ValidationError, fn -> MDEx.safe_html("<b>x</b>", sanitize: false, escape_content: false) end

      assert {error.key, Exception.message(error)} == {:escape_content, "unknown option :escape_content"}
    end

    test "raises on an unknown option inside escape: with its key" do
      error = assert_raise NimbleOptions.ValidationError, fn -> MDEx.safe_html("<b>x</b>", sanitize: false, escape: [unknown: true]) end

      assert {error.key, Exception.message(error)} == {:unknown, "unknown option :unknown"}
    end

    test "raises when escape: is false" do
      error = assert_raise NimbleOptions.ValidationError, fn -> MDEx.safe_html("<b>x</b>", sanitize: false, escape: false) end

      assert {error.key, Exception.message(error)} == {nil, "expected options to be a keyword list, got: false"}
    end

    test "raises when escape: is true" do
      error = assert_raise NimbleOptions.ValidationError, fn -> MDEx.safe_html("<b>x</b>", sanitize: false, escape: true) end

      assert {error.key, Exception.message(error)} == {nil, "expected options to be a keyword list, got: true"}
    end

    test "raises when escape: is a list of atoms" do
      error = assert_raise NimbleOptions.ValidationError, fn -> MDEx.safe_html("<b>x</b>", sanitize: false, escape: [:curly_braces_in_code]) end

      assert {error.key, Exception.message(error)} == {nil, "expected options to be a keyword list, got: [:curly_braces_in_code]"}
    end

    test "the parser raises for an unknown top-level option with its key" do
      parser_error =
        assert_raise NimbleOptions.ValidationError, fn -> MDEx.ParserChoice.parser().safe_html("<b>x</b>", sanitize: false, escape_content: false) end

      assert {parser_error.key, Exception.message(parser_error)} == {:escape_content, "unknown option :escape_content"}
    end

    test "the parser raises for an unknown option inside escape: with its key" do
      parser_error =
        assert_raise NimbleOptions.ValidationError, fn ->
          MDEx.ParserChoice.parser().safe_html("<b>x</b>", sanitize: false, escape: [unknown: true])
        end

      assert {parser_error.key, Exception.message(parser_error)} == {:unknown, "unknown option :unknown"}
    end

    test "the parser raises when escape: is false" do
      parser_error =
        assert_raise NimbleOptions.ValidationError, fn -> MDEx.ParserChoice.parser().safe_html("<b>x</b>", sanitize: false, escape: false) end

      assert {parser_error.key, Exception.message(parser_error)} == {nil, "expected options to be a keyword list, got: false"}
    end

    test "the parser raises when escape: is true" do
      parser_error =
        assert_raise NimbleOptions.ValidationError, fn -> MDEx.ParserChoice.parser().safe_html("<b>x</b>", sanitize: false, escape: true) end

      assert {parser_error.key, Exception.message(parser_error)} == {nil, "expected options to be a keyword list, got: true"}
    end

    test "the parser raises when escape: is a list of atoms" do
      parser_error =
        assert_raise NimbleOptions.ValidationError, fn ->
          MDEx.ParserChoice.parser().safe_html("<b>x</b>", sanitize: false, escape: [:curly_braces_in_code])
        end

      assert {parser_error.key, Exception.message(parser_error)} == {nil, "expected options to be a keyword list, got: [:curly_braces_in_code]"}
    end

    @tag :sanitize
    test "enable all by default" do
      assert MDEx.safe_html(
               ~s|<span>{:example} <code class="lang-ex" data-foo="{:val}">{:ok, 'foo'}</code></span><script>console.log('hello')</script>|
             ) ==
               "&lt;span&gt;{:example} &lt;code class=&quot;lang-ex&quot;&gt;&lbrace;:ok, &#x27;foo&#x27;&rbrace;&lt;&#x2f;code&gt;&lt;&#x2f;span&gt;"
    end
  end

  describe "to_markdown" do
    test "to_markdown/1 renders a heading" do
      assert MDEx.to_markdown(%MDEx.Heading{level: 1, nodes: [%MDEx.Text{literal: "Hi"}]}) == {:ok, "# Hi"}
    end

    test "to_markdown/1 renders a list of nodes" do
      assert MDEx.to_markdown([%MDEx.Heading{level: 1, nodes: [%MDEx.Text{literal: "Hi"}]}, %MDEx.Paragraph{nodes: [%MDEx.Text{literal: "text"}]}]) ==
               {:ok, "# Hi\n\ntext"}
    end

    test "to_markdown/1 renders a text node" do
      assert MDEx.to_markdown(%MDEx.Text{literal: "a"}) == {:ok, "a"}
    end

    test "to_markdown!/1 renders a heading" do
      assert MDEx.to_markdown!(%MDEx.Heading{level: 1, nodes: [%MDEx.Text{literal: "Hi"}]}) == "# Hi"
    end

    test "to_markdown!/1 renders a list of nodes" do
      assert MDEx.to_markdown!([%MDEx.Heading{level: 1, nodes: [%MDEx.Text{literal: "Hi"}]}, %MDEx.Paragraph{nodes: [%MDEx.Text{literal: "text"}]}]) ==
               "# Hi\n\ntext"
    end

    test "to_markdown!/1 renders a text node" do
      assert MDEx.to_markdown!(%MDEx.Text{literal: "a"}) == "a"
    end

    test "the parser's to_markdown/2 renders a heading" do
      assert MDEx.ParserChoice.parser().to_markdown(%MDEx.Heading{level: 1, nodes: [%MDEx.Text{literal: "Hi"}]}, []) == {:ok, "# Hi"}
    end

    test "the parser's to_markdown/2 renders a list of nodes" do
      assert MDEx.ParserChoice.parser().to_markdown(
               [%MDEx.Heading{level: 1, nodes: [%MDEx.Text{literal: "Hi"}]}, %MDEx.Paragraph{nodes: [%MDEx.Text{literal: "text"}]}],
               []
             ) == {:ok, "# Hi\n\ntext"}
    end

    test "the parser's to_markdown/2 renders a text node" do
      assert MDEx.ParserChoice.parser().to_markdown(%MDEx.Text{literal: "a"}, []) == {:ok, "a"}
    end

    test "to_markdown/1 returns an InvalidInputError for an empty list" do
      assert {:error, %MDEx.InvalidInputError{reason: :invalid_type, found: []}} = MDEx.to_markdown([])
    end

    test "to_html returns InvalidInputError for a list whose first element is a list of nodes" do
      source = [[%MDEx.Text{literal: "a"}]]

      assert {:error, %MDEx.InvalidInputError{reason: :invalid_type, found: ^source}} = MDEx.to_html(source)
    end

    test "document to markdown with default options" do
      assert MDEx.to_markdown!(%Document{nodes: [%Heading{nodes: [%Text{literal: "Test"}]}]}) == "# Test"
    end

    test "keeps the indentation of a leading indented code block" do
      assert MDEx.to_markdown!(MDEx.parse_document!("    a\n    b\n")) == "    a\n    b"
    end

    test "keeps trailing Unicode whitespace" do
      assert MDEx.to_markdown!(MDEx.parse_document!("a\u00A0")) == "a\u00A0"
    end

    test "keeps an empty block quote with greentext" do
      opts = [extension: [greentext: true]]
      markdown = "> " |> MDEx.parse_document!(opts) |> MDEx.to_markdown!(opts)

      assert MDEx.to_html!(markdown, opts) == "<blockquote>\n</blockquote>"
    end
  end

  describe "url rewriter" do
    test "image_url_rewrite with {@url}" do
      assert_output(
        ~S"""
        ![alt text](http://unsafe.com/image.png)
        """,
        ~S"""
        <p><img src="https://safe.example.com?url=http://unsafe.com/image.png" alt="alt text" /></p>
        """,
        extension: [image_url_rewriter: "https://safe.example.com?url={@url}"]
      )
    end

    test "image_url_rewrite without {@url}" do
      assert_output(
        ~S"""
        ![alt text](http://unsafe.com/image.png)
        """,
        ~S"""
        <p><img src="https://other.example.com/other.png" alt="alt text" /></p>
        """,
        extension: [image_url_rewriter: "https://other.example.com/other.png"]
      )
    end

    test "link_url_rewrite with {@url}" do
      assert_output(
        ~S"""
        [my link](http://unsafe.example.com/bad)
        """,
        ~S"""
        <p><a href="https://safe.example.com/norefer?url=http://unsafe.example.com/bad">my link</a></p>
        """,
        extension: [link_url_rewriter: "https://safe.example.com/norefer?url={@url}"]
      )
    end

    test "link_url_rewrite without {@url}" do
      assert_output(
        ~S"""
        [my link](http://unsafe.example.com/bad)
        """,
        ~S"""
        <p><a href="https://other.example.com">my link</a></p>
        """,
        extension: [link_url_rewriter: "https://other.example.com"]
      )
    end
  end

  describe "html_inline: code block decorators" do
    @tag :syntax_highlight
    test "pre_class" do
      assert_output(
        ~S"""
        ```elixir pre_class="custom-class another-class"
        @lang :elixir
        ```
        """,
        ~S"""
        <pre class="lumis custom-class another-class" style="color: #abb2bf; background-color: #282c34;"><code class="language-elixir" translate="no" tabindex="0"><span class="l-line" data-line="1"><span style="color: #56b6c2;"><span style="color: #d19a66;">@<span style="color: #61afef;"><span style="color: #d19a66;">lang <span style="color: #e06c75;">:elixir</span></span></span></span></span></span></code></pre>
        """,
        syntax_highlight: [formatter: :html_inline],
        render: [github_pre_lang: true, full_info_string: true]
      )
    end

    @tag :syntax_highlight
    test "theme" do
      assert_output(
        ~S"""
        ```elixir theme=dracula
        :hello
        ```
        """,
        ~S"""
        <pre class="lumis" style="color: #f8f8f2; background-color: #282a36;"><code class="language-elixir" translate="no" tabindex="0"><span class="l-line" data-line="1"><span style="color: #bd93f9;">:hello</span></span></code></pre>
        """,
        syntax_highlight: [formatter: :html_inline],
        render: [github_pre_lang: true, full_info_string: true]
      )
    end

    @tag :syntax_highlight
    test "include_highlights" do
      assert_output(
        ~S"""
        ```elixir include_highlights
        defmodule Example do
        end
        ```
        """,
        ~S"""
        <pre class="lumis" style="color: #abb2bf; background-color: #282c34;"><code class="language-elixir" translate="no" tabindex="0"><span class="l-line" data-line="1"><span data-highlight="keyword.function" style="color: #c678dd;">defmodule</span> <span data-highlight="module" style="color: #e5c07b;">Example</span> <span data-highlight="keyword.function" style="color: #c678dd;">do</span></span>
        <span class="l-line" data-line="2"><span data-highlight="keyword" style="color: #c678dd;">end</span></span></code></pre>
        """,
        syntax_highlight: [formatter: :html_inline],
        render: [github_pre_lang: true, full_info_string: true]
      )
    end

    @tag :syntax_highlight
    test "highlight_lines single line" do
      assert_output(
        ~S"""
        ```elixir highlight_lines="2"
        defmodule Example do
          def hello, do: :world
        end
        ```
        """,
        ~S"""
        <pre class="lumis" style="color: #abb2bf; background-color: #282c34;"><code class="language-elixir" translate="no" tabindex="0" style="display: block; width: fit-content; min-width: 100%; overflow-wrap: anywhere;"><span class="l-line" data-line="1"><span style="color: #c678dd;">defmodule</span> <span style="color: #e5c07b;">Example</span> <span style="color: #c678dd;">do</span></span>
        <span class="l-line" style="display: inline-block; width: 100%; min-height: 1lh; vertical-align: top; background-color: #3b4252;" data-line="2">  <span style="color: #c678dd;">def</span> <span style="color: #61afef;">hello</span><span style="color: #abb2bf;">,</span> <span style="color: #e06c75;">do: :world</span></span>
        <span class="l-line" data-line="3"><span style="color: #c678dd;">end</span></span></code></pre>
        """,
        syntax_highlight: [formatter: :html_inline],
        render: [github_pre_lang: true, full_info_string: true]
      )
    end

    @tag :syntax_highlight
    test "highlight_lines range" do
      assert_output(
        ~S"""
        ```elixir highlight_lines="2-3"
        defmodule Example do
          def hello do
            :world
          end
        end
        ```
        """,
        ~S"""
        <pre class="lumis" style="color: #abb2bf; background-color: #282c34;"><code class="language-elixir" translate="no" tabindex="0" style="display: block; width: fit-content; min-width: 100%; overflow-wrap: anywhere;"><span class="l-line" data-line="1"><span style="color: #c678dd;">defmodule</span> <span style="color: #e5c07b;">Example</span> <span style="color: #c678dd;">do</span></span>
        <span class="l-line" style="display: inline-block; width: 100%; min-height: 1lh; vertical-align: top; background-color: #3b4252;" data-line="2">  <span style="color: #c678dd;">def</span> <span style="color: #61afef;">hello</span> <span style="color: #c678dd;">do</span></span>
        <span class="l-line" style="display: inline-block; width: 100%; min-height: 1lh; vertical-align: top; background-color: #3b4252;" data-line="3">    <span style="color: #e06c75;">:world</span></span>
        <span class="l-line" data-line="4">  <span style="color: #c678dd;">end</span></span>
        <span class="l-line" data-line="5"><span style="color: #c678dd;">end</span></span></code></pre>
        """,
        syntax_highlight: [formatter: :html_inline],
        render: [github_pre_lang: true, full_info_string: true]
      )
    end

    @tag :syntax_highlight
    test "highlight_lines_style custom" do
      assert_output(
        ~S"""
        ```elixir highlight_lines="2" highlight_lines_style="background-color: yellow; font-weight: bold;"
        def hello do
          :world
        end
        ```
        """,
        ~S"""
        <pre class="lumis" style="color: #abb2bf; background-color: #282c34;"><code class="language-elixir" translate="no" tabindex="0" style="display: block; width: fit-content; min-width: 100%; overflow-wrap: anywhere;"><span class="l-line" data-line="1"><span style="color: #c678dd;">def</span> <span style="color: #61afef;">hello</span> <span style="color: #c678dd;">do</span></span>
        <span class="l-line" style="display: inline-block; width: 100%; min-height: 1lh; vertical-align: top; background-color: yellow; font-weight: bold;" data-line="2">  <span style="color: #e06c75;">:world</span></span>
        <span class="l-line" data-line="3"><span style="color: #c678dd;">end</span></span></code></pre>
        """,
        syntax_highlight: [formatter: :html_inline],
        render: [github_pre_lang: true, full_info_string: true]
      )
    end

    @tag :syntax_highlight
    test "highlight_lines_style theme" do
      assert_output(
        ~S"""
        ```elixir highlight_lines="1" highlight_lines_style=theme
        :hello
        ```
        """,
        ~S"""
        <pre class="lumis" style="color: #abb2bf; background-color: #282c34;"><code class="language-elixir" translate="no" tabindex="0" style="display: block; width: fit-content; min-width: 100%; overflow-wrap: anywhere;"><span class="l-line" style="display: inline-block; width: 100%; min-height: 1lh; vertical-align: top; background-color: #282c34;" data-line="1"><span style="color: #e06c75;">:hello</span></span></code></pre>
        """,
        syntax_highlight: [formatter: :html_inline],
        render: [github_pre_lang: true, full_info_string: true]
      )
    end

    @tag :syntax_highlight
    test "highlight_lines_class" do
      assert_output(
        ~S"""
        ```elixir highlight_lines="2" highlight_lines_class="focus-line"
        def hello do
          :world
        end
        ```
        """,
        ~S"""
        <pre class="lumis" style="color: #abb2bf; background-color: #282c34;"><code class="language-elixir" translate="no" tabindex="0" style="display: block; width: fit-content; min-width: 100%; overflow-wrap: anywhere;"><span class="l-line" data-line="1"><span style="color: #c678dd;">def</span> <span style="color: #61afef;">hello</span> <span style="color: #c678dd;">do</span></span>
        <span class="l-line focus-line" style="display: inline-block; width: 100%; min-height: 1lh; vertical-align: top; background-color: #3b4252;" data-line="2">  <span style="color: #e06c75;">:world</span></span>
        <span class="l-line" data-line="3"><span style="color: #c678dd;">end</span></span></code></pre>
        """,
        syntax_highlight: [formatter: :html_inline],
        render: [github_pre_lang: true, full_info_string: true]
      )
    end

    @tag :syntax_highlight
    test "all combined" do
      assert_output(
        ~S"""
        ```elixir pre_class="my-code" theme=dracula include_highlights highlight_lines="2-3" highlight_lines_style="background-color: #44475a;" highlight_lines_class="hl"
        defmodule Example do
          def hello do
            :world
          end
        end
        ```
        """,
        ~S"""
        <pre class="lumis my-code" style="color: #f8f8f2; background-color: #282a36;"><code class="language-elixir" translate="no" tabindex="0" style="display: block; width: fit-content; min-width: 100%; overflow-wrap: anywhere;"><span class="l-line" data-line="1"><span data-highlight="keyword.function" style="color: #8be9fd;">defmodule</span> <span data-highlight="module" style="color: #ffb86c;">Example</span> <span data-highlight="keyword.function" style="color: #8be9fd;">do</span></span>
        <span class="l-line hl" style="display: inline-block; width: 100%; min-height: 1lh; vertical-align: top; background-color: #44475a;" data-line="2">  <span data-highlight="keyword.function" style="color: #8be9fd;">def</span> <span data-highlight="function" style="color: #50fa7b;">hello</span> <span data-highlight="keyword" style="color: #ff79c6;">do</span></span>
        <span class="l-line hl" style="display: inline-block; width: 100%; min-height: 1lh; vertical-align: top; background-color: #44475a;" data-line="3">    <span data-highlight="string.special.symbol" style="color: #bd93f9;">:world</span></span>
        <span class="l-line" data-line="4">  <span data-highlight="keyword" style="color: #ff79c6;">end</span></span>
        <span class="l-line" data-line="5"><span data-highlight="keyword" style="color: #ff79c6;">end</span></span></code></pre>
        """,
        syntax_highlight: [formatter: :html_inline],
        render: [github_pre_lang: true, full_info_string: true]
      )
    end

    @tag :syntax_highlight
    test "an unmatched quote does not drop the other decorators" do
      assert_output(
        ~S"""
        ```elixir title=Don't theme=dracula
        :hello
        ```
        """,
        ~S"""
        <pre class="lumis" style="color: #f8f8f2; background-color: #282a36;"><code class="language-elixir" translate="no" tabindex="0"><span class="l-line" data-line="1"><span style="color: #bd93f9;">:hello</span></span></code></pre>
        """,
        syntax_highlight: [formatter: :html_inline],
        render: [github_pre_lang: true, full_info_string: true]
      )
    end

    @tag :syntax_highlight
    test "include_highlights=false turns off the formatter option" do
      assert_output(
        ~S"""
        ```elixir include_highlights=false
        :hello
        ```
        """,
        ~S"""
        <pre class="lumis" style="color: #abb2bf; background-color: #282c34;"><code class="language-elixir" translate="no" tabindex="0"><span class="l-line" data-line="1"><span style="color: #e06c75;">:hello</span></span></code></pre>
        """,
        syntax_highlight: [formatter: {:html_inline, include_highlights: true}],
        render: [github_pre_lang: true, full_info_string: true]
      )
    end
  end

  describe "html_linked: code block decorators" do
    @tag :syntax_highlight
    test "pre_class" do
      assert_output(
        ~S"""
        ```elixir pre_class="custom-class another-class"
        @lang :elixir
        ```
        """,
        ~S"""
        <pre class="lumis custom-class another-class"><code class="language-elixir" translate="no" tabindex="0"><span class="l-line" data-line="1"><span class="l-operator"><span class="l-constant">@<span class="l-function-call"><span class="l-constant">lang <span class="l-string-special-symbol">:elixir</span></span></span></span></span></span></code></pre>
        """,
        syntax_highlight: [formatter: :html_inline],
        render: [github_pre_lang: true, full_info_string: true],
        syntax_highlight: [formatter: :html_linked]
      )
    end

    @tag :syntax_highlight
    test "highlight_lines single line" do
      assert_output(
        ~S"""
        ```elixir highlight_lines="2"
        defmodule Example do
          def hello, do: :world
        end
        ```
        """,
        ~S"""
        <pre class="lumis"><code class="language-elixir" translate="no" tabindex="0"><span class="l-line" data-line="1"><span class="l-keyword-function">defmodule</span> <span class="l-module">Example</span> <span class="l-keyword-function">do</span></span>
        <span class="l-line highlighted" data-line="2">  <span class="l-keyword-function">def</span> <span class="l-function">hello</span><span class="l-punctuation-delimiter">,</span> <span class="l-string-special-symbol">do: :world</span></span>
        <span class="l-line" data-line="3"><span class="l-keyword">end</span></span></code></pre>
        """,
        syntax_highlight: [formatter: :html_inline],
        render: [github_pre_lang: true, full_info_string: true],
        syntax_highlight: [formatter: :html_linked]
      )
    end

    @tag :syntax_highlight
    test "highlight_lines range" do
      assert_output(
        ~S"""
        ```elixir highlight_lines="2-3"
        defmodule Example do
          def hello do
            :world
          end
        end
        ```
        """,
        ~S"""
        <pre class="lumis"><code class="language-elixir" translate="no" tabindex="0"><span class="l-line" data-line="1"><span class="l-keyword-function">defmodule</span> <span class="l-module">Example</span> <span class="l-keyword-function">do</span></span>
        <span class="l-line highlighted" data-line="2">  <span class="l-keyword-function">def</span> <span class="l-function">hello</span> <span class="l-keyword">do</span></span>
        <span class="l-line highlighted" data-line="3">    <span class="l-string-special-symbol">:world</span></span>
        <span class="l-line" data-line="4">  <span class="l-keyword">end</span></span>
        <span class="l-line" data-line="5"><span class="l-keyword">end</span></span></code></pre>
        """,
        syntax_highlight: [formatter: :html_inline],
        render: [github_pre_lang: true, full_info_string: true],
        syntax_highlight: [formatter: :html_linked]
      )
    end

    @tag :syntax_highlight
    test "highlight_lines_class" do
      assert_output(
        ~S"""
        ```elixir highlight_lines="2" highlight_lines_class="focus-line"
        def hello do
          :world
        end
        ```
        """,
        ~S"""
        <pre class="lumis"><code class="language-elixir" translate="no" tabindex="0"><span class="l-line" data-line="1"><span class="l-keyword-function">def</span> <span class="l-function">hello</span> <span class="l-keyword">do</span></span>
        <span class="l-line focus-line" data-line="2">  <span class="l-string-special-symbol">:world</span></span>
        <span class="l-line" data-line="3"><span class="l-keyword">end</span></span></code></pre>
        """,
        syntax_highlight: [formatter: :html_inline],
        render: [github_pre_lang: true, full_info_string: true],
        syntax_highlight: [formatter: :html_linked]
      )
    end

    @tag :syntax_highlight
    test "all combined" do
      assert_output(
        ~S"""
        ```elixir pre_class="my-code" highlight_lines="2-3" highlight_lines_class="focus"
        defmodule Example do
          def hello do
            :world
          end
        end
        ```
        """,
        ~S"""
        <pre class="lumis my-code"><code class="language-elixir" translate="no" tabindex="0"><span class="l-line" data-line="1"><span class="l-keyword-function">defmodule</span> <span class="l-module">Example</span> <span class="l-keyword-function">do</span></span>
        <span class="l-line focus" data-line="2">  <span class="l-keyword-function">def</span> <span class="l-function">hello</span> <span class="l-keyword">do</span></span>
        <span class="l-line focus" data-line="3">    <span class="l-string-special-symbol">:world</span></span>
        <span class="l-line" data-line="4">  <span class="l-keyword">end</span></span>
        <span class="l-line" data-line="5"><span class="l-keyword">end</span></span></code></pre>
        """,
        syntax_highlight: [formatter: :html_inline],
        render: [github_pre_lang: true, full_info_string: true],
        syntax_highlight: [formatter: :html_linked]
      )
    end
  end

  describe "to_xml" do
    test "converts document to xml" do
      assert {:ok, xml} = MDEx.to_xml("# Hello")

      assert xml =~ ~s(<document xmlns="http://commonmark.org/xml/1.0">)
      assert xml =~ ~s(<heading level="1">)
      assert xml =~ ~s(<text xml:space="preserve">Hello</text>)
    end

    test "converts document to xml!" do
      assert xml = MDEx.to_xml!("# Hello")

      assert xml =~ ~s(<document xmlns="http://commonmark.org/xml/1.0">)
    end

    test "converts fragment to xml" do
      frag = %MDEx.Paragraph{nodes: [%MDEx.Text{literal: "test"}]}

      assert {:ok, xml} = MDEx.to_xml(frag)

      assert xml =~ ~s(<paragraph>)
    end

    test "raises on invalid document" do
      assert_raise MDEx.DecodeError, fn ->
        MDEx.to_xml!(%MDEx.Document{nodes: nil})
      end
    end

    test "returns error on erlang error" do
      assert {:error, %MDEx.DecodeError{}} = MDEx.to_xml(%MDEx.Document{nodes: nil})
    end
  end

  @heading %MDEx.Heading{
    level: 1,
    nodes: [%MDEx.Text{literal: "Hi", sourcepos: %MDEx.Sourcepos{start: {1, 3}, end: {1, 4}}}],
    sourcepos: %MDEx.Sourcepos{start: {1, 1}, end: {1, 4}}
  }
  @sourcepos %MDEx.Sourcepos{start: {1, 1}, end: {1, 4}}
  @document_map %{nodes: [@heading], sourcepos: @sourcepos, options: [render: [unsafe: true]], steps: :x, foo: 1}
  @map_document %MDEx.Document{nodes: [@heading], sourcepos: @sourcepos}

  @spec step_plugin(pid()) :: (MDEx.Document.t() -> MDEx.Document.t())
  defp step_plugin(test_pid) do
    fn document -> MDEx.Document.append_steps(document, ping: fn document -> send(test_pid, :step_ran) && document end) end
  end

  describe "render a parser's document map" do
    test "to_html renders the map as an MDEx.Document of its :nodes and :sourcepos without options" do
      assert {:ok, result} = MDEx.to_html(@document_map, [])
      assert MDEx.to_html(@map_document, []) == {:ok, result}
    end

    test "to_html! returns what to_html returns for the map without options" do
      assert {:ok, result} = MDEx.to_html(@document_map, [])
      assert MDEx.to_html!(@document_map, []) == result
    end

    test "to_html renders the map as an MDEx.Document of its :nodes and :sourcepos with render: [sourcepos: true]" do
      assert {:ok, result} = MDEx.to_html(@document_map, render: [sourcepos: true])
      assert MDEx.to_html(@map_document, render: [sourcepos: true]) == {:ok, result}
    end

    test "to_html! returns what to_html returns for the map with render: [sourcepos: true]" do
      assert {:ok, result} = MDEx.to_html(@document_map, render: [sourcepos: true])
      assert MDEx.to_html!(@document_map, render: [sourcepos: true]) == result
    end

    test "to_xml renders the map as an MDEx.Document of its :nodes and :sourcepos without options" do
      assert {:ok, result} = MDEx.to_xml(@document_map, [])
      assert MDEx.to_xml(@map_document, []) == {:ok, result}
    end

    test "to_xml! returns what to_xml returns for the map without options" do
      assert {:ok, result} = MDEx.to_xml(@document_map, [])
      assert MDEx.to_xml!(@document_map, []) == result
    end

    test "to_xml renders the map as an MDEx.Document of its :nodes and :sourcepos with render: [sourcepos: true]" do
      assert {:ok, result} = MDEx.to_xml(@document_map, render: [sourcepos: true])
      assert MDEx.to_xml(@map_document, render: [sourcepos: true]) == {:ok, result}
    end

    test "to_xml! returns what to_xml returns for the map with render: [sourcepos: true]" do
      assert {:ok, result} = MDEx.to_xml(@document_map, render: [sourcepos: true])
      assert MDEx.to_xml!(@document_map, render: [sourcepos: true]) == result
    end

    test "to_markdown renders the map as an MDEx.Document of its :nodes and :sourcepos without options" do
      assert {:ok, result} = MDEx.to_markdown(@document_map, [])
      assert MDEx.to_markdown(@map_document, []) == {:ok, result}
    end

    test "to_markdown! returns what to_markdown returns for the map without options" do
      assert {:ok, result} = MDEx.to_markdown(@document_map, [])
      assert MDEx.to_markdown!(@document_map, []) == result
    end

    test "to_markdown renders the map as an MDEx.Document of its :nodes and :sourcepos with render: [sourcepos: true]" do
      assert {:ok, result} = MDEx.to_markdown(@document_map, render: [sourcepos: true])
      assert MDEx.to_markdown(@map_document, render: [sourcepos: true]) == {:ok, result}
    end

    test "to_markdown! returns what to_markdown returns for the map with render: [sourcepos: true]" do
      assert {:ok, result} = MDEx.to_markdown(@document_map, render: [sourcepos: true])
      assert MDEx.to_markdown!(@document_map, render: [sourcepos: true]) == result
    end

    test "to_json renders the map as an MDEx.Document of its :nodes and :sourcepos without options" do
      assert {:ok, result} = MDEx.to_json(@document_map, [])
      assert MDEx.to_json(@map_document, []) == {:ok, result}
    end

    test "to_json! returns what to_json returns for the map without options" do
      assert {:ok, result} = MDEx.to_json(@document_map, [])
      assert MDEx.to_json!(@document_map, []) == result
    end

    test "to_json renders the map as an MDEx.Document of its :nodes and :sourcepos with render: [sourcepos: true]" do
      assert {:ok, result} = MDEx.to_json(@document_map, render: [sourcepos: true])
      assert MDEx.to_json(@map_document, render: [sourcepos: true]) == {:ok, result}
    end

    test "to_json! returns what to_json returns for the map with render: [sourcepos: true]" do
      assert {:ok, result} = MDEx.to_json(@document_map, render: [sourcepos: true])
      assert MDEx.to_json!(@document_map, render: [sourcepos: true]) == result
    end

    test "to_delta renders the map as an MDEx.Document of its :nodes and :sourcepos without options" do
      assert {:ok, result} = MDEx.to_delta(@document_map, [])
      assert MDEx.to_delta(@map_document, []) == {:ok, result}
    end

    test "to_delta! returns what to_delta returns for the map without options" do
      assert {:ok, result} = MDEx.to_delta(@document_map, [])
      assert MDEx.to_delta!(@document_map, []) == result
    end

    test "to_delta renders the map as an MDEx.Document of its :nodes and :sourcepos with render: [sourcepos: true]" do
      assert {:ok, result} = MDEx.to_delta(@document_map, render: [sourcepos: true])
      assert MDEx.to_delta(@map_document, render: [sourcepos: true]) == {:ok, result}
    end

    test "to_delta! returns what to_delta returns for the map with render: [sourcepos: true]" do
      assert {:ok, result} = MDEx.to_delta(@document_map, render: [sourcepos: true])
      assert MDEx.to_delta!(@document_map, render: [sourcepos: true]) == result
    end

    test "to_slack renders the map as an MDEx.Document of its :nodes and :sourcepos without options" do
      assert {:ok, result} = MDEx.to_slack(@document_map, [])
      assert MDEx.to_slack(@map_document, []) == {:ok, result}
    end

    test "to_slack! returns what to_slack returns for the map without options" do
      assert {:ok, result} = MDEx.to_slack(@document_map, [])
      assert MDEx.to_slack!(@document_map, []) == result
    end

    test "to_slack renders the map as an MDEx.Document of its :nodes and :sourcepos with render: [sourcepos: true]" do
      assert {:ok, result} = MDEx.to_slack(@document_map, render: [sourcepos: true])
      assert MDEx.to_slack(@map_document, render: [sourcepos: true]) == {:ok, result}
    end

    test "to_slack! returns what to_slack returns for the map with render: [sourcepos: true]" do
      assert {:ok, result} = MDEx.to_slack(@document_map, render: [sourcepos: true])
      assert MDEx.to_slack!(@document_map, render: [sourcepos: true]) == result
    end

    test "to_xml! writes the map's :sourcepos on the document element" do
      assert MDEx.to_xml!(@document_map, render: [sourcepos: true]) =~ ~s(<document sourcepos="1:1-1:4")
    end

    test "to_html! runs the steps a plugin appends to the map's document" do
      assert MDEx.to_html!(@document_map,
               plugins: [
                 fn document ->
                   MDEx.Document.append_steps(document,
                     up:
                       &MDEx.traverse_and_update(&1, fn
                         %MDEx.Text{} = text -> %{text | literal: "Up"}
                         node -> node
                       end)
                   )
                 end
               ]
             ) == "<h1>Up</h1>"
    end

    test "to_html renders a map with empty :nodes" do
      assert {:ok, _result} = MDEx.to_html(%{nodes: [], sourcepos: @sourcepos}, [])
    end

    test "to_xml renders a map with empty :nodes" do
      assert {:ok, _result} = MDEx.to_xml(%{nodes: [], sourcepos: @sourcepos}, [])
    end

    test "to_markdown renders a map with empty :nodes" do
      assert {:ok, _result} = MDEx.to_markdown(%{nodes: [], sourcepos: @sourcepos}, [])
    end

    test "to_json renders a map with empty :nodes" do
      assert {:ok, _result} = MDEx.to_json(%{nodes: [], sourcepos: @sourcepos}, [])
    end

    test "to_delta renders a map with empty :nodes" do
      assert {:ok, _result} = MDEx.to_delta(%{nodes: [], sourcepos: @sourcepos}, [])
    end

    test "to_slack renders a map with empty :nodes" do
      assert {:ok, _result} = MDEx.to_slack(%{nodes: [], sourcepos: @sourcepos}, [])
    end

    test "to_html/1 renders a map with empty :nodes as an empty string" do
      assert MDEx.to_html(%{nodes: [], sourcepos: @sourcepos}) == {:ok, ""}
    end

    test "to_html runs a plugin step for a map with :nodes and :sourcepos" do
      assert {:ok, _html} = MDEx.to_html(%{nodes: [], sourcepos: @sourcepos}, plugins: [step_plugin(self())])
      assert_received :step_ran
    end
  end

  describe "render a document map of another shape" do
    test "to_html returns a DecodeError with the map as given for a map without :sourcepos" do
      map = %{nodes: [@heading]}
      assert MDEx.to_html(map, []) == {:error, %MDEx.DecodeError{document: map, error: nil}}
    end

    test "to_html! raises a DecodeError for a map without :sourcepos" do
      assert_raise MDEx.DecodeError, fn -> MDEx.to_html!(%{nodes: [@heading]}, []) end
    end

    test "the parser's to_html returns a DecodeError with the map for a map without :sourcepos" do
      map = %{nodes: [@heading]}
      assert {:error, %MDEx.DecodeError{document: ^map}} = MDEx.ParserChoice.parser().to_html(map, [])
    end

    test "to_xml returns a DecodeError with the map as given for a map without :sourcepos" do
      map = %{nodes: [@heading]}
      assert MDEx.to_xml(map, []) == {:error, %MDEx.DecodeError{document: map, error: nil}}
    end

    test "to_xml! raises a DecodeError for a map without :sourcepos" do
      assert_raise MDEx.DecodeError, fn -> MDEx.to_xml!(%{nodes: [@heading]}, []) end
    end

    test "the parser's to_xml returns a DecodeError with the map for a map without :sourcepos" do
      map = %{nodes: [@heading]}
      assert {:error, %MDEx.DecodeError{document: ^map}} = MDEx.ParserChoice.parser().to_xml(map, [])
    end

    test "to_markdown returns a DecodeError with the map as given for a map without :sourcepos" do
      map = %{nodes: [@heading]}
      assert MDEx.to_markdown(map, []) == {:error, %MDEx.DecodeError{document: map, error: nil}}
    end

    test "to_markdown! raises a DecodeError for a map without :sourcepos" do
      assert_raise MDEx.DecodeError, fn -> MDEx.to_markdown!(%{nodes: [@heading]}, []) end
    end

    test "the parser's to_markdown returns a DecodeError with the map for a map without :sourcepos" do
      map = %{nodes: [@heading]}
      assert {:error, %MDEx.DecodeError{document: ^map}} = MDEx.ParserChoice.parser().to_markdown(map, [])
    end

    test "to_json returns a DecodeError with the map as given for a map without :sourcepos" do
      map = %{nodes: [@heading]}
      assert MDEx.to_json(map, []) == {:error, %MDEx.DecodeError{document: map, error: nil}}
    end

    test "to_json! raises a DecodeError for a map without :sourcepos" do
      assert_raise MDEx.DecodeError, fn -> MDEx.to_json!(%{nodes: [@heading]}, []) end
    end

    test "to_delta returns a DecodeError with the map as given for a map without :sourcepos" do
      map = %{nodes: [@heading]}
      assert MDEx.to_delta(map, []) == {:error, %MDEx.DecodeError{document: map, error: nil}}
    end

    test "to_delta! raises a DecodeError for a map without :sourcepos" do
      assert_raise MDEx.DecodeError, fn -> MDEx.to_delta!(%{nodes: [@heading]}, []) end
    end

    test "to_slack returns a DecodeError with the map as given for a map without :sourcepos" do
      map = %{nodes: [@heading]}
      assert MDEx.to_slack(map, []) == {:error, %MDEx.DecodeError{document: map, error: nil}}
    end

    test "to_slack! raises a DecodeError for a map without :sourcepos" do
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!(%{nodes: [@heading]}, []) end
    end

    test "to_html returns a DecodeError with the map as given for a map with a nil :sourcepos" do
      map = %{nodes: [@heading], sourcepos: nil}
      assert MDEx.to_html(map, []) == {:error, %MDEx.DecodeError{document: map, error: nil}}
    end

    test "to_html! raises a DecodeError for a map with a nil :sourcepos" do
      assert_raise MDEx.DecodeError, fn -> MDEx.to_html!(%{nodes: [@heading], sourcepos: nil}, []) end
    end

    test "the parser's to_html returns a DecodeError with the map for a map with a nil :sourcepos" do
      map = %{nodes: [@heading], sourcepos: nil}
      assert {:error, %MDEx.DecodeError{document: ^map}} = MDEx.ParserChoice.parser().to_html(map, [])
    end

    test "to_xml returns a DecodeError with the map as given for a map with a nil :sourcepos" do
      map = %{nodes: [@heading], sourcepos: nil}
      assert MDEx.to_xml(map, []) == {:error, %MDEx.DecodeError{document: map, error: nil}}
    end

    test "to_xml! raises a DecodeError for a map with a nil :sourcepos" do
      assert_raise MDEx.DecodeError, fn -> MDEx.to_xml!(%{nodes: [@heading], sourcepos: nil}, []) end
    end

    test "the parser's to_xml returns a DecodeError with the map for a map with a nil :sourcepos" do
      map = %{nodes: [@heading], sourcepos: nil}
      assert {:error, %MDEx.DecodeError{document: ^map}} = MDEx.ParserChoice.parser().to_xml(map, [])
    end

    test "to_markdown returns a DecodeError with the map as given for a map with a nil :sourcepos" do
      map = %{nodes: [@heading], sourcepos: nil}
      assert MDEx.to_markdown(map, []) == {:error, %MDEx.DecodeError{document: map, error: nil}}
    end

    test "to_markdown! raises a DecodeError for a map with a nil :sourcepos" do
      assert_raise MDEx.DecodeError, fn -> MDEx.to_markdown!(%{nodes: [@heading], sourcepos: nil}, []) end
    end

    test "the parser's to_markdown returns a DecodeError with the map for a map with a nil :sourcepos" do
      map = %{nodes: [@heading], sourcepos: nil}
      assert {:error, %MDEx.DecodeError{document: ^map}} = MDEx.ParserChoice.parser().to_markdown(map, [])
    end

    test "to_json returns a DecodeError with the map as given for a map with a nil :sourcepos" do
      map = %{nodes: [@heading], sourcepos: nil}
      assert MDEx.to_json(map, []) == {:error, %MDEx.DecodeError{document: map, error: nil}}
    end

    test "to_json! raises a DecodeError for a map with a nil :sourcepos" do
      assert_raise MDEx.DecodeError, fn -> MDEx.to_json!(%{nodes: [@heading], sourcepos: nil}, []) end
    end

    test "to_delta returns a DecodeError with the map as given for a map with a nil :sourcepos" do
      map = %{nodes: [@heading], sourcepos: nil}
      assert MDEx.to_delta(map, []) == {:error, %MDEx.DecodeError{document: map, error: nil}}
    end

    test "to_delta! raises a DecodeError for a map with a nil :sourcepos" do
      assert_raise MDEx.DecodeError, fn -> MDEx.to_delta!(%{nodes: [@heading], sourcepos: nil}, []) end
    end

    test "to_slack returns a DecodeError with the map as given for a map with a nil :sourcepos" do
      map = %{nodes: [@heading], sourcepos: nil}
      assert MDEx.to_slack(map, []) == {:error, %MDEx.DecodeError{document: map, error: nil}}
    end

    test "to_slack! raises a DecodeError for a map with a nil :sourcepos" do
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!(%{nodes: [@heading], sourcepos: nil}, []) end
    end

    test "to_html returns a DecodeError with the map as given for a map with a tuple :sourcepos" do
      map = %{nodes: [@heading], sourcepos: {1, 1}}
      assert MDEx.to_html(map, []) == {:error, %MDEx.DecodeError{document: map, error: nil}}
    end

    test "to_html! raises a DecodeError for a map with a tuple :sourcepos" do
      assert_raise MDEx.DecodeError, fn -> MDEx.to_html!(%{nodes: [@heading], sourcepos: {1, 1}}, []) end
    end

    test "the parser's to_html returns a DecodeError with the map for a map with a tuple :sourcepos" do
      map = %{nodes: [@heading], sourcepos: {1, 1}}
      assert {:error, %MDEx.DecodeError{document: ^map}} = MDEx.ParserChoice.parser().to_html(map, [])
    end

    test "to_xml returns a DecodeError with the map as given for a map with a tuple :sourcepos" do
      map = %{nodes: [@heading], sourcepos: {1, 1}}
      assert MDEx.to_xml(map, []) == {:error, %MDEx.DecodeError{document: map, error: nil}}
    end

    test "to_xml! raises a DecodeError for a map with a tuple :sourcepos" do
      assert_raise MDEx.DecodeError, fn -> MDEx.to_xml!(%{nodes: [@heading], sourcepos: {1, 1}}, []) end
    end

    test "the parser's to_xml returns a DecodeError with the map for a map with a tuple :sourcepos" do
      map = %{nodes: [@heading], sourcepos: {1, 1}}
      assert {:error, %MDEx.DecodeError{document: ^map}} = MDEx.ParserChoice.parser().to_xml(map, [])
    end

    test "to_markdown returns a DecodeError with the map as given for a map with a tuple :sourcepos" do
      map = %{nodes: [@heading], sourcepos: {1, 1}}
      assert MDEx.to_markdown(map, []) == {:error, %MDEx.DecodeError{document: map, error: nil}}
    end

    test "to_markdown! raises a DecodeError for a map with a tuple :sourcepos" do
      assert_raise MDEx.DecodeError, fn -> MDEx.to_markdown!(%{nodes: [@heading], sourcepos: {1, 1}}, []) end
    end

    test "the parser's to_markdown returns a DecodeError with the map for a map with a tuple :sourcepos" do
      map = %{nodes: [@heading], sourcepos: {1, 1}}
      assert {:error, %MDEx.DecodeError{document: ^map}} = MDEx.ParserChoice.parser().to_markdown(map, [])
    end

    test "to_json returns a DecodeError with the map as given for a map with a tuple :sourcepos" do
      map = %{nodes: [@heading], sourcepos: {1, 1}}
      assert MDEx.to_json(map, []) == {:error, %MDEx.DecodeError{document: map, error: nil}}
    end

    test "to_json! raises a DecodeError for a map with a tuple :sourcepos" do
      assert_raise MDEx.DecodeError, fn -> MDEx.to_json!(%{nodes: [@heading], sourcepos: {1, 1}}, []) end
    end

    test "to_delta returns a DecodeError with the map as given for a map with a tuple :sourcepos" do
      map = %{nodes: [@heading], sourcepos: {1, 1}}
      assert MDEx.to_delta(map, []) == {:error, %MDEx.DecodeError{document: map, error: nil}}
    end

    test "to_delta! raises a DecodeError for a map with a tuple :sourcepos" do
      assert_raise MDEx.DecodeError, fn -> MDEx.to_delta!(%{nodes: [@heading], sourcepos: {1, 1}}, []) end
    end

    test "to_slack returns a DecodeError with the map as given for a map with a tuple :sourcepos" do
      map = %{nodes: [@heading], sourcepos: {1, 1}}
      assert MDEx.to_slack(map, []) == {:error, %MDEx.DecodeError{document: map, error: nil}}
    end

    test "to_slack! raises a DecodeError for a map with a tuple :sourcepos" do
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!(%{nodes: [@heading], sourcepos: {1, 1}}, []) end
    end

    test "to_html returns a DecodeError with the map as given for a map with an atom :nodes" do
      map = %{nodes: :x, sourcepos: @sourcepos}
      assert MDEx.to_html(map, []) == {:error, %MDEx.DecodeError{document: map, error: nil}}
    end

    test "to_html! raises a DecodeError for a map with an atom :nodes" do
      assert_raise MDEx.DecodeError, fn -> MDEx.to_html!(%{nodes: :x, sourcepos: @sourcepos}, []) end
    end

    test "the parser's to_html returns a DecodeError with the map for a map with an atom :nodes" do
      map = %{nodes: :x, sourcepos: @sourcepos}
      assert {:error, %MDEx.DecodeError{document: ^map}} = MDEx.ParserChoice.parser().to_html(map, [])
    end

    test "to_xml returns a DecodeError with the map as given for a map with an atom :nodes" do
      map = %{nodes: :x, sourcepos: @sourcepos}
      assert MDEx.to_xml(map, []) == {:error, %MDEx.DecodeError{document: map, error: nil}}
    end

    test "to_xml! raises a DecodeError for a map with an atom :nodes" do
      assert_raise MDEx.DecodeError, fn -> MDEx.to_xml!(%{nodes: :x, sourcepos: @sourcepos}, []) end
    end

    test "the parser's to_xml returns a DecodeError with the map for a map with an atom :nodes" do
      map = %{nodes: :x, sourcepos: @sourcepos}
      assert {:error, %MDEx.DecodeError{document: ^map}} = MDEx.ParserChoice.parser().to_xml(map, [])
    end

    test "to_markdown returns a DecodeError with the map as given for a map with an atom :nodes" do
      map = %{nodes: :x, sourcepos: @sourcepos}
      assert MDEx.to_markdown(map, []) == {:error, %MDEx.DecodeError{document: map, error: nil}}
    end

    test "to_markdown! raises a DecodeError for a map with an atom :nodes" do
      assert_raise MDEx.DecodeError, fn -> MDEx.to_markdown!(%{nodes: :x, sourcepos: @sourcepos}, []) end
    end

    test "the parser's to_markdown returns a DecodeError with the map for a map with an atom :nodes" do
      map = %{nodes: :x, sourcepos: @sourcepos}
      assert {:error, %MDEx.DecodeError{document: ^map}} = MDEx.ParserChoice.parser().to_markdown(map, [])
    end

    test "to_json returns a DecodeError with the map as given for a map with an atom :nodes" do
      map = %{nodes: :x, sourcepos: @sourcepos}
      assert MDEx.to_json(map, []) == {:error, %MDEx.DecodeError{document: map, error: nil}}
    end

    test "to_json! raises a DecodeError for a map with an atom :nodes" do
      assert_raise MDEx.DecodeError, fn -> MDEx.to_json!(%{nodes: :x, sourcepos: @sourcepos}, []) end
    end

    test "to_delta returns a DecodeError with the map as given for a map with an atom :nodes" do
      map = %{nodes: :x, sourcepos: @sourcepos}
      assert MDEx.to_delta(map, []) == {:error, %MDEx.DecodeError{document: map, error: nil}}
    end

    test "to_delta! raises a DecodeError for a map with an atom :nodes" do
      assert_raise MDEx.DecodeError, fn -> MDEx.to_delta!(%{nodes: :x, sourcepos: @sourcepos}, []) end
    end

    test "to_slack returns a DecodeError with the map as given for a map with an atom :nodes" do
      map = %{nodes: :x, sourcepos: @sourcepos}
      assert MDEx.to_slack(map, []) == {:error, %MDEx.DecodeError{document: map, error: nil}}
    end

    test "to_slack! raises a DecodeError for a map with an atom :nodes" do
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!(%{nodes: :x, sourcepos: @sourcepos}, []) end
    end

    test "to_html returns a DecodeError with the map as given for a map with string keys" do
      map = %{"nodes" => [@heading], "sourcepos" => @sourcepos}
      assert MDEx.to_html(map, []) == {:error, %MDEx.DecodeError{document: map, error: nil}}
    end

    test "to_html! raises a DecodeError for a map with string keys" do
      assert_raise MDEx.DecodeError, fn -> MDEx.to_html!(%{"nodes" => [@heading], "sourcepos" => @sourcepos}, []) end
    end

    test "the parser's to_html returns a DecodeError with the map for a map with string keys" do
      map = %{"nodes" => [@heading], "sourcepos" => @sourcepos}
      assert {:error, %MDEx.DecodeError{document: ^map}} = MDEx.ParserChoice.parser().to_html(map, [])
    end

    test "to_xml returns a DecodeError with the map as given for a map with string keys" do
      map = %{"nodes" => [@heading], "sourcepos" => @sourcepos}
      assert MDEx.to_xml(map, []) == {:error, %MDEx.DecodeError{document: map, error: nil}}
    end

    test "to_xml! raises a DecodeError for a map with string keys" do
      assert_raise MDEx.DecodeError, fn -> MDEx.to_xml!(%{"nodes" => [@heading], "sourcepos" => @sourcepos}, []) end
    end

    test "the parser's to_xml returns a DecodeError with the map for a map with string keys" do
      map = %{"nodes" => [@heading], "sourcepos" => @sourcepos}
      assert {:error, %MDEx.DecodeError{document: ^map}} = MDEx.ParserChoice.parser().to_xml(map, [])
    end

    test "to_markdown returns a DecodeError with the map as given for a map with string keys" do
      map = %{"nodes" => [@heading], "sourcepos" => @sourcepos}
      assert MDEx.to_markdown(map, []) == {:error, %MDEx.DecodeError{document: map, error: nil}}
    end

    test "to_markdown! raises a DecodeError for a map with string keys" do
      assert_raise MDEx.DecodeError, fn -> MDEx.to_markdown!(%{"nodes" => [@heading], "sourcepos" => @sourcepos}, []) end
    end

    test "the parser's to_markdown returns a DecodeError with the map for a map with string keys" do
      map = %{"nodes" => [@heading], "sourcepos" => @sourcepos}
      assert {:error, %MDEx.DecodeError{document: ^map}} = MDEx.ParserChoice.parser().to_markdown(map, [])
    end

    test "to_json returns a DecodeError with the map as given for a map with string keys" do
      map = %{"nodes" => [@heading], "sourcepos" => @sourcepos}
      assert MDEx.to_json(map, []) == {:error, %MDEx.DecodeError{document: map, error: nil}}
    end

    test "to_json! raises a DecodeError for a map with string keys" do
      assert_raise MDEx.DecodeError, fn -> MDEx.to_json!(%{"nodes" => [@heading], "sourcepos" => @sourcepos}, []) end
    end

    test "to_delta returns a DecodeError with the map as given for a map with string keys" do
      map = %{"nodes" => [@heading], "sourcepos" => @sourcepos}
      assert MDEx.to_delta(map, []) == {:error, %MDEx.DecodeError{document: map, error: nil}}
    end

    test "to_delta! raises a DecodeError for a map with string keys" do
      assert_raise MDEx.DecodeError, fn -> MDEx.to_delta!(%{"nodes" => [@heading], "sourcepos" => @sourcepos}, []) end
    end

    test "to_slack returns a DecodeError with the map as given for a map with string keys" do
      map = %{"nodes" => [@heading], "sourcepos" => @sourcepos}
      assert MDEx.to_slack(map, []) == {:error, %MDEx.DecodeError{document: map, error: nil}}
    end

    test "to_slack! raises a DecodeError for a map with string keys" do
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!(%{"nodes" => [@heading], "sourcepos" => @sourcepos}, []) end
    end

    test "to_html returns a DecodeError with the map as given for a map with only an unknown key" do
      map = %{invalid: "input"}
      assert MDEx.to_html(map, []) == {:error, %MDEx.DecodeError{document: map, error: nil}}
    end

    test "to_html! raises a DecodeError for a map with only an unknown key" do
      assert_raise MDEx.DecodeError, fn -> MDEx.to_html!(%{invalid: "input"}, []) end
    end

    test "the parser's to_html returns a DecodeError with the map for a map with only an unknown key" do
      map = %{invalid: "input"}
      assert {:error, %MDEx.DecodeError{document: ^map}} = MDEx.ParserChoice.parser().to_html(map, [])
    end

    test "to_xml returns a DecodeError with the map as given for a map with only an unknown key" do
      map = %{invalid: "input"}
      assert MDEx.to_xml(map, []) == {:error, %MDEx.DecodeError{document: map, error: nil}}
    end

    test "to_xml! raises a DecodeError for a map with only an unknown key" do
      assert_raise MDEx.DecodeError, fn -> MDEx.to_xml!(%{invalid: "input"}, []) end
    end

    test "the parser's to_xml returns a DecodeError with the map for a map with only an unknown key" do
      map = %{invalid: "input"}
      assert {:error, %MDEx.DecodeError{document: ^map}} = MDEx.ParserChoice.parser().to_xml(map, [])
    end

    test "to_markdown returns a DecodeError with the map as given for a map with only an unknown key" do
      map = %{invalid: "input"}
      assert MDEx.to_markdown(map, []) == {:error, %MDEx.DecodeError{document: map, error: nil}}
    end

    test "to_markdown! raises a DecodeError for a map with only an unknown key" do
      assert_raise MDEx.DecodeError, fn -> MDEx.to_markdown!(%{invalid: "input"}, []) end
    end

    test "the parser's to_markdown returns a DecodeError with the map for a map with only an unknown key" do
      map = %{invalid: "input"}
      assert {:error, %MDEx.DecodeError{document: ^map}} = MDEx.ParserChoice.parser().to_markdown(map, [])
    end

    test "to_json returns a DecodeError with the map as given for a map with only an unknown key" do
      map = %{invalid: "input"}
      assert MDEx.to_json(map, []) == {:error, %MDEx.DecodeError{document: map, error: nil}}
    end

    test "to_json! raises a DecodeError for a map with only an unknown key" do
      assert_raise MDEx.DecodeError, fn -> MDEx.to_json!(%{invalid: "input"}, []) end
    end

    test "to_delta returns a DecodeError with the map as given for a map with only an unknown key" do
      map = %{invalid: "input"}
      assert MDEx.to_delta(map, []) == {:error, %MDEx.DecodeError{document: map, error: nil}}
    end

    test "to_delta! raises a DecodeError for a map with only an unknown key" do
      assert_raise MDEx.DecodeError, fn -> MDEx.to_delta!(%{invalid: "input"}, []) end
    end

    test "to_slack returns a DecodeError with the map as given for a map with only an unknown key" do
      map = %{invalid: "input"}
      assert MDEx.to_slack(map, []) == {:error, %MDEx.DecodeError{document: map, error: nil}}
    end

    test "to_slack! raises a DecodeError for a map with only an unknown key" do
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!(%{invalid: "input"}, []) end
    end

    test "to_html returns a DecodeError with the map as given for a map that is empty" do
      map = %{}
      assert MDEx.to_html(map, []) == {:error, %MDEx.DecodeError{document: map, error: nil}}
    end

    test "to_html! raises a DecodeError for a map that is empty" do
      assert_raise MDEx.DecodeError, fn -> MDEx.to_html!(%{}, []) end
    end

    test "the parser's to_html returns a DecodeError with the map for a map that is empty" do
      map = %{}
      assert {:error, %MDEx.DecodeError{document: ^map}} = MDEx.ParserChoice.parser().to_html(map, [])
    end

    test "to_xml returns a DecodeError with the map as given for a map that is empty" do
      map = %{}
      assert MDEx.to_xml(map, []) == {:error, %MDEx.DecodeError{document: map, error: nil}}
    end

    test "to_xml! raises a DecodeError for a map that is empty" do
      assert_raise MDEx.DecodeError, fn -> MDEx.to_xml!(%{}, []) end
    end

    test "the parser's to_xml returns a DecodeError with the map for a map that is empty" do
      map = %{}
      assert {:error, %MDEx.DecodeError{document: ^map}} = MDEx.ParserChoice.parser().to_xml(map, [])
    end

    test "to_markdown returns a DecodeError with the map as given for a map that is empty" do
      map = %{}
      assert MDEx.to_markdown(map, []) == {:error, %MDEx.DecodeError{document: map, error: nil}}
    end

    test "to_markdown! raises a DecodeError for a map that is empty" do
      assert_raise MDEx.DecodeError, fn -> MDEx.to_markdown!(%{}, []) end
    end

    test "the parser's to_markdown returns a DecodeError with the map for a map that is empty" do
      map = %{}
      assert {:error, %MDEx.DecodeError{document: ^map}} = MDEx.ParserChoice.parser().to_markdown(map, [])
    end

    test "to_json returns a DecodeError with the map as given for a map that is empty" do
      map = %{}
      assert MDEx.to_json(map, []) == {:error, %MDEx.DecodeError{document: map, error: nil}}
    end

    test "to_json! raises a DecodeError for a map that is empty" do
      assert_raise MDEx.DecodeError, fn -> MDEx.to_json!(%{}, []) end
    end

    test "to_delta returns a DecodeError with the map as given for a map that is empty" do
      map = %{}
      assert MDEx.to_delta(map, []) == {:error, %MDEx.DecodeError{document: map, error: nil}}
    end

    test "to_delta! raises a DecodeError for a map that is empty" do
      assert_raise MDEx.DecodeError, fn -> MDEx.to_delta!(%{}, []) end
    end

    test "to_slack returns a DecodeError with the map as given for a map that is empty" do
      map = %{}
      assert MDEx.to_slack(map, []) == {:error, %MDEx.DecodeError{document: map, error: nil}}
    end

    test "to_slack! raises a DecodeError for a map that is empty" do
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!(%{}, []) end
    end

    test "to_html returns an InvalidInputError for a struct that is not a document" do
      assert {:error, %MDEx.InvalidInputError{reason: :invalid_type}} = MDEx.to_html(%URI{})
    end

    test "to_html runs no plugin step for an empty map" do
      assert {:error, %MDEx.DecodeError{document: %{}}} = MDEx.to_html(%{}, plugins: [step_plugin(self())])
      refute_received :step_ran
    end

    test "to_xml runs no plugin step for an empty map" do
      assert {:error, %MDEx.DecodeError{document: %{}}} = MDEx.to_xml(%{}, plugins: [step_plugin(self())])
      refute_received :step_ran
    end

    test "to_markdown runs no plugin step for an empty map" do
      assert {:error, %MDEx.DecodeError{document: %{}}} = MDEx.to_markdown(%{}, plugins: [step_plugin(self())])
      refute_received :step_ran
    end

    test "to_json runs no plugin step for an empty map" do
      assert {:error, %MDEx.DecodeError{document: %{}}} = MDEx.to_json(%{}, plugins: [step_plugin(self())])
      refute_received :step_ran
    end

    test "to_delta runs no plugin step for an empty map" do
      assert {:error, %MDEx.DecodeError{document: %{}}} = MDEx.to_delta(%{}, plugins: [step_plugin(self())])
      refute_received :step_ran
    end

    test "to_slack runs no plugin step for an empty map" do
      assert {:error, %MDEx.DecodeError{document: %{}}} = MDEx.to_slack(%{}, plugins: [step_plugin(self())])
      refute_received :step_ran
    end
  end

  @grid_table_options [extension: [grid_table: true]]

  @spec nested_document([module(), ...]) :: Document.t()
  defp nested_document(modules) do
    paragraph = %MDEx.Paragraph{nodes: [%MDEx.Text{literal: "x"}]}

    node =
      modules
      |> Enum.reverse()
      |> Enum.reduce([paragraph], fn module, nodes -> [struct(module, nodes: nodes)] end)
      |> hd()

    %Document{nodes: [node]}
  end

  @spec improper_heading_list() :: nonempty_improper_list(Heading.t(), :x)
  defp improper_heading_list, do: [%Heading{level: 1, nodes: [%Text{literal: "a"}]} | :x]

  @spec document_with_improper_nodes() :: Document.t()
  defp document_with_improper_nodes, do: %Document{nodes: improper_heading_list()}

  @spec document_with_improper_paragraph_nodes() :: Document.t()
  defp document_with_improper_paragraph_nodes, do: %Document{nodes: [%MDEx.Paragraph{nodes: [%Text{literal: "a"} | :x]}]}

  @spec table_cell(String.t()) :: MDEx.TableCell.t()
  defp table_cell(literal), do: %MDEx.TableCell{nodes: [%Text{literal: literal}]}

  @spec table_rows() :: [MDEx.TableRow.t(), ...]
  defp table_rows do
    [%MDEx.TableRow{header: true, nodes: [table_cell("a"), table_cell("b")]}, %MDEx.TableRow{nodes: [table_cell("c"), table_cell("d")]}]
  end

  @spec grid_cell(String.t(), non_neg_integer()) :: MDEx.GridTableCell.t()
  defp grid_cell(literal, column), do: %MDEx.GridTableCell{column: column, nodes: [%MDEx.Paragraph{nodes: [%Text{literal: literal}]}]}

  @spec spanning_grid_cell(non_neg_integer(), non_neg_integer(), non_neg_integer()) :: MDEx.GridTableCell.t()
  defp spanning_grid_cell(column, colspan, rowspan) do
    %MDEx.GridTableCell{column: column, colspan: colspan, rowspan: rowspan, nodes: [%MDEx.Paragraph{nodes: [%MDEx.Text{literal: "x"}]}]}
  end

  @spec grid_document([:none | :left | :center | :right], [{:head | :body | :foot, [MDEx.GridTableCell.t()]}]) :: Document.t()
  defp grid_document(alignments, rows) do
    %Document{
      nodes: [
        %MDEx.GridTable{
          columns: Enum.map(alignments, &%MDEx.GridTableColumn{alignment: &1}),
          nodes: Enum.map(rows, fn {section, cells} -> %MDEx.GridTableRow{section: section, nodes: cells} end)
        }
      ]
    }
  end

  describe "hand-built documents" do
    test "to_html returns DecodeError for a TableCell outside a TableRow" do
      document = nested_document([MDEx.TableCell])
      assert {:error, %MDEx.DecodeError{document: ^document}} = MDEx.to_html(document, [])
    end

    test "to_html returns DecodeError for a TableRow outside a Table" do
      document = nested_document([MDEx.TableRow, MDEx.TableCell])
      assert {:error, %MDEx.DecodeError{document: ^document}} = MDEx.to_html(document, [])
    end

    test "to_html returns DecodeError for a TableCell directly in a Table" do
      document = nested_document([MDEx.Table, MDEx.TableCell])
      assert {:error, %MDEx.DecodeError{document: ^document}} = MDEx.to_html(document, [])
    end

    test "to_html renders a TableCell in a TableRow in a Table" do
      document = nested_document([MDEx.Table, MDEx.TableRow, MDEx.TableCell])
      assert {:ok, _} = MDEx.to_html(document, [])
    end

    test "to_html returns DecodeError for a GridTableCell outside a GridTable" do
      document = nested_document([MDEx.GridTableCell])
      assert {:error, %MDEx.DecodeError{document: ^document}} = MDEx.to_html(document, [])
    end

    test "to_html returns DecodeError for a GridTableCell directly in a GridTable" do
      document = nested_document([MDEx.GridTable, MDEx.GridTableCell])
      assert {:error, %MDEx.DecodeError{document: ^document}} = MDEx.to_html(document, [])
    end

    test "to_html returns DecodeError for a GridTableCell in a Paragraph in a GridTable" do
      document = nested_document([MDEx.GridTable, MDEx.Paragraph, MDEx.GridTableCell])
      assert {:error, %MDEx.DecodeError{document: ^document}} = MDEx.to_html(document, [])
    end

    test "to_html renders a GridTableCell in a GridTableRow in a GridTable" do
      document = nested_document([MDEx.GridTable, MDEx.GridTableRow, MDEx.GridTableCell])
      assert {:ok, _} = MDEx.to_html(document, [])
    end

    test "to_xml returns DecodeError for a TableCell outside a TableRow" do
      document = nested_document([MDEx.TableCell])
      assert {:error, %MDEx.DecodeError{document: ^document}} = MDEx.to_xml(document, [])
    end

    test "to_xml renders a TableRow outside a Table" do
      document = nested_document([MDEx.TableRow, MDEx.TableCell])
      assert {:ok, _} = MDEx.to_xml(document, [])
    end

    test "to_xml renders a TableCell in a TableRow in a Table" do
      document = nested_document([MDEx.Table, MDEx.TableRow, MDEx.TableCell])
      assert {:ok, _} = MDEx.to_xml(document, [])
    end

    test "to_markdown returns DecodeError for a ListItem outside a List" do
      document = nested_document([MDEx.ListItem])
      assert {:error, %MDEx.DecodeError{document: ^document}} = MDEx.to_markdown(document, [])
    end

    test "to_markdown renders a ListItem in a List" do
      document = nested_document([MDEx.List, MDEx.ListItem])
      assert {:ok, _} = MDEx.to_markdown(document, [])
    end

    test "to_markdown returns DecodeError for DescriptionDetails outside a DescriptionItem" do
      document = nested_document([MDEx.DescriptionDetails])
      assert {:error, %MDEx.DecodeError{document: ^document}} = MDEx.to_markdown(document, [])
    end

    test "to_markdown returns DecodeError for a DescriptionItem outside a DescriptionList" do
      document = nested_document([MDEx.DescriptionItem, MDEx.DescriptionDetails])
      assert {:error, %MDEx.DecodeError{document: ^document}} = MDEx.to_markdown(document, [])
    end

    test "to_markdown renders DescriptionDetails in a DescriptionItem in a DescriptionList" do
      document = nested_document([MDEx.DescriptionList, MDEx.DescriptionItem, MDEx.DescriptionDetails])
      assert {:ok, _} = MDEx.to_markdown(document, [])
    end

    test "to_markdown renders a ListItem in Escaped" do
      document = nested_document([MDEx.Escaped, MDEx.ListItem])
      assert {:ok, _} = MDEx.to_markdown(document, [])
    end

    test "to_markdown renders a ListItem in Escaped in a Heading" do
      document = nested_document([MDEx.Heading, MDEx.Escaped, MDEx.ListItem])
      assert {:ok, _} = MDEx.to_markdown(document, [])
    end

    test "to_html returns DecodeError for an improper list fragment" do
      assert {:error, %MDEx.DecodeError{}} = MDEx.to_html(improper_heading_list(), [])
    end

    test "to_html returns DecodeError for a document with improper nodes" do
      assert {:error, %MDEx.DecodeError{}} = MDEx.to_html(document_with_improper_nodes(), [])
    end

    test "to_html returns DecodeError for a paragraph with improper nodes" do
      assert {:error, %MDEx.DecodeError{}} = MDEx.to_html(document_with_improper_paragraph_nodes(), [])
    end

    test "to_xml returns DecodeError for an improper list fragment" do
      assert {:error, %MDEx.DecodeError{}} = MDEx.to_xml(improper_heading_list(), [])
    end

    test "to_xml returns DecodeError for a document with improper nodes" do
      assert {:error, %MDEx.DecodeError{}} = MDEx.to_xml(document_with_improper_nodes(), [])
    end

    test "to_xml returns DecodeError for a paragraph with improper nodes" do
      assert {:error, %MDEx.DecodeError{}} = MDEx.to_xml(document_with_improper_paragraph_nodes(), [])
    end

    test "to_markdown returns DecodeError for an improper list fragment" do
      assert {:error, %MDEx.DecodeError{}} = MDEx.to_markdown(improper_heading_list(), [])
    end

    test "to_markdown returns DecodeError for a document with improper nodes" do
      assert {:error, %MDEx.DecodeError{}} = MDEx.to_markdown(document_with_improper_nodes(), [])
    end

    test "to_markdown returns DecodeError for a paragraph with improper nodes" do
      assert {:error, %MDEx.DecodeError{}} = MDEx.to_markdown(document_with_improper_paragraph_nodes(), [])
    end

    test "to_html renders a table without alignments" do
      assert MDEx.to_html(%MDEx.Table{nodes: table_rows()}) ==
               {:ok,
                "<table>\n<thead>\n<tr>\n<th>a</th>\n<th>b</th>\n</tr>\n</thead>\n<tbody>\n<tr>\n<td>c</td>\n<td>d</td>\n</tr>\n</tbody>\n</table>"}
    end

    test "to_html renders a table with fewer alignments than cells" do
      assert MDEx.to_html(%MDEx.Table{alignments: [:center], num_columns: 1, nodes: table_rows()}) ==
               {:ok,
                "<table>\n<thead>\n<tr>\n<th align=\"center\">a</th>\n<th>b</th>\n</tr>\n</thead>\n<tbody>\n<tr>\n<td align=\"center\">c</td>\n<td>d</td>\n</tr>\n</tbody>\n</table>"}
    end

    test "to_html renders a table with more alignments than cells" do
      assert MDEx.to_html(%MDEx.Table{alignments: [:left, :right, :center], num_columns: 3, nodes: table_rows()}) ==
               {:ok,
                "<table>\n<thead>\n<tr>\n<th align=\"left\">a</th>\n<th align=\"right\">b</th>\n</tr>\n</thead>\n<tbody>\n<tr>\n<td align=\"left\">c</td>\n<td align=\"right\">d</td>\n</tr>\n</tbody>\n</table>"}
    end

    test "to_xml renders a table with fewer alignments than cells" do
      assert {:ok, xml} = MDEx.to_xml(%MDEx.Table{alignments: [:center], num_columns: 1, nodes: table_rows()})

      assert xml =~
               "<table_header>\n      <table_cell align=\"center\">\n        <text xml:space=\"preserve\">a</text>\n      </table_cell>\n      <table_cell>\n"
    end

    test "to_xml renders a table without alignments" do
      assert {:ok, xml} = MDEx.to_xml(%MDEx.Table{nodes: table_rows()})
      refute xml =~ "align="
    end

    test "to_html renders a grid table without columns" do
      assert MDEx.to_html(%MDEx.GridTable{nodes: [%MDEx.GridTableRow{nodes: [grid_cell("a", 0)]}]}) ==
               {:ok, "<table>\n<tbody>\n<tr>\n<td>a</td>\n</tr>\n</tbody>\n</table>"}
    end

    test "to_html renders a grid table with fewer columns than cells" do
      assert MDEx.to_html(%MDEx.GridTable{
               columns: [%MDEx.GridTableColumn{}],
               nodes: [%MDEx.GridTableRow{nodes: [grid_cell("a", 0), grid_cell("b", 1)]}]
             }) ==
               {:ok, "<table>\n<tbody>\n<tr>\n<td>a</td>\n<td>b</td>\n</tr>\n</tbody>\n</table>"}
    end

    test "to_markdown returns DecodeError for a grid table cell with colspan 0" do
      document = grid_document([:none, :none], [{:body, [spanning_grid_cell(1, 0, 1)]}])
      assert {:error, %MDEx.DecodeError{}} = MDEx.to_markdown(document, @grid_table_options)
    end

    test "to_markdown returns DecodeError for a grid table cell with rowspan 0" do
      document = grid_document([:none], [{:body, [spanning_grid_cell(0, 1, 0)]}])
      assert {:error, %MDEx.DecodeError{}} = MDEx.to_markdown(document, @grid_table_options)
    end

    test "to_markdown returns DecodeError for a grid table cell spanning past the last column" do
      document = grid_document([:none, :none], [{:body, [spanning_grid_cell(1, 2, 1)]}])
      assert {:error, %MDEx.DecodeError{}} = MDEx.to_markdown(document, @grid_table_options)
    end

    test "to_markdown returns DecodeError for a grid table cell spanning past the last row" do
      document = grid_document([:none], [{:body, [spanning_grid_cell(0, 1, 2)]}])
      assert {:error, %MDEx.DecodeError{}} = MDEx.to_markdown(document, @grid_table_options)
    end

    test "to_markdown returns DecodeError for a grid table cell in a grid table without columns" do
      document = grid_document([], [{:body, [spanning_grid_cell(0, 1, 1)]}])
      assert {:error, %MDEx.DecodeError{}} = MDEx.to_markdown(document, @grid_table_options)
    end

    test "to_markdown returns DecodeError for a grid table body leaving an aligned column without cells" do
      document = grid_document([:none, :left], [{:body, [spanning_grid_cell(0, 1, 1)]}])
      assert {:error, %MDEx.DecodeError{}} = MDEx.to_markdown(document, @grid_table_options)
    end

    test "to_markdown returns DecodeError for a grid table head and body leaving an aligned column without cells" do
      document = grid_document([:none, :left], [{:head, [spanning_grid_cell(0, 1, 1)]}, {:body, [spanning_grid_cell(0, 1, 1)]}])
      assert {:error, %MDEx.DecodeError{}} = MDEx.to_markdown(document, @grid_table_options)
    end

    test "to_markdown returns DecodeError for a grid table body and foot leaving an aligned column without cells" do
      document = grid_document([:none, :right], [{:body, [spanning_grid_cell(0, 1, 1)]}, {:foot, [spanning_grid_cell(0, 1, 1)]}])
      assert {:error, %MDEx.DecodeError{}} = MDEx.to_markdown(document, @grid_table_options)
    end

    test "to_markdown renders a grid table whose body cell spans the column its head leaves empty" do
      document = grid_document([:none, :left], [{:head, [spanning_grid_cell(0, 1, 1)]}, {:body, [spanning_grid_cell(0, 2, 1)]}])

      assert MDEx.to_markdown(document, @grid_table_options) ==
               {:ok, "+--+    \n| x|    \n+==+:==+\n| x    |\n+------+"}
    end
  end

  describe "to_json" do
    test "converts fragment to json" do
      frag = %MDEx.Paragraph{nodes: [%MDEx.Text{literal: "test"}]}

      assert {:ok, json} = MDEx.to_json(frag)

      assert %{
               "node_type" => "MDEx.Document",
               "nodes" => [
                 %{
                   "node_type" => "MDEx.Paragraph",
                   "nodes" => [%{"literal" => "test", "node_type" => "MDEx.Text"}]
                 }
               ]
             } = Jason.decode!(json)
    end
  end

  describe "plugins" do
    test "to_slack attaches each plugin and runs each step once for Markdown" do
      assert MDEx.to_slack("hi", plugins: [bang_plugin(self())]) == {:ok, "hi!\n"}
      assert_received :attached
      assert_received :step_ran
      refute_received :attached
      refute_received :step_ran
    end

    test "to_slack! attaches each plugin and runs each step once for Markdown" do
      assert MDEx.to_slack!("hi", plugins: [bang_plugin(self())]) == "hi!\n"
      assert_received :attached
      assert_received :step_ran
      refute_received :attached
      refute_received :step_ran
    end

    test "to_delta attaches each plugin and runs each step once for Markdown" do
      assert MDEx.to_delta("hi", plugins: [bang_plugin(self())]) == {:ok, [%{"insert" => "hi!"}, %{"insert" => "\n"}]}
      assert_received :attached
      assert_received :step_ran
      refute_received :attached
      refute_received :step_ran
    end

    test "to_delta! attaches each plugin and runs each step once for Markdown" do
      assert MDEx.to_delta!("hi", plugins: [bang_plugin(self())]) == [%{"insert" => "hi!"}, %{"insert" => "\n"}]
      assert_received :attached
      assert_received :step_ran
      refute_received :attached
      refute_received :step_ran
    end

    test "to_xml attaches each plugin and runs each step once for Markdown" do
      assert MDEx.to_xml("hi", plugins: [bang_plugin(self())]) == {:ok, bang_xml()}
      assert_received :attached
      assert_received :step_ran
      refute_received :attached
      refute_received :step_ran
    end

    test "to_xml! attaches each plugin and runs each step once for Markdown" do
      assert MDEx.to_xml!("hi", plugins: [bang_plugin(self())]) == bang_xml()
      assert_received :attached
      assert_received :step_ran
      refute_received :attached
      refute_received :step_ran
    end

    test "to_slack attaches each plugin and runs each step once for a parsed document" do
      assert MDEx.to_slack(MDEx.parse_document!("hi"), plugins: [bang_plugin(self())]) == {:ok, "hi!\n"}
      assert_received :attached
      assert_received :step_ran
      refute_received :attached
      refute_received :step_ran
    end

    test "to_slack! attaches each plugin and runs each step once for a parsed document" do
      assert MDEx.to_slack!(MDEx.parse_document!("hi"), plugins: [bang_plugin(self())]) == "hi!\n"
      assert_received :attached
      assert_received :step_ran
      refute_received :attached
      refute_received :step_ran
    end

    test "to_delta attaches each plugin and runs each step once for a parsed document" do
      assert MDEx.to_delta(MDEx.parse_document!("hi"), plugins: [bang_plugin(self())]) == {:ok, [%{"insert" => "hi!"}, %{"insert" => "\n"}]}
      assert_received :attached
      assert_received :step_ran
      refute_received :attached
      refute_received :step_ran
    end

    test "to_delta! attaches each plugin and runs each step once for a parsed document" do
      assert MDEx.to_delta!(MDEx.parse_document!("hi"), plugins: [bang_plugin(self())]) == [%{"insert" => "hi!"}, %{"insert" => "\n"}]
      assert_received :attached
      assert_received :step_ran
      refute_received :attached
      refute_received :step_ran
    end

    test "to_xml attaches each plugin and runs each step once for a parsed document" do
      assert MDEx.to_xml(MDEx.parse_document!("hi"), plugins: [bang_plugin(self())]) == {:ok, bang_xml()}
      assert_received :attached
      assert_received :step_ran
      refute_received :attached
      refute_received :step_ran
    end

    test "to_xml! attaches each plugin and runs each step once for a parsed document" do
      assert MDEx.to_xml!(MDEx.parse_document!("hi"), plugins: [bang_plugin(self())]) == bang_xml()
      assert_received :attached
      assert_received :step_ran
      refute_received :attached
      refute_received :step_ran
    end
  end

  describe "anchorize" do
    test "converts text to anchor" do
      assert MDEx.anchorize("Hello World") == "hello-world"
    end

    test "anchorize drops invalid UTF-8 between valid characters" do
      assert MDEx.anchorize("a" <> <<255>> <> "b c") == "ab-c"
    end

    test "anchorize of only invalid UTF-8" do
      assert MDEx.anchorize(<<255>>) == "-1"
    end

    test "dangerous_url? of a javascript: url followed by invalid UTF-8" do
      assert MDEx.dangerous_url?("javascript:" <> <<255>>)
    end

    test "dangerous_url? of only invalid UTF-8" do
      refute MDEx.dangerous_url?(<<255>>)
    end

    test "dangerous_url? of invalid UTF-8 before a data: url" do
      refute MDEx.dangerous_url?(<<255>> <> "data:text/html")
    end
  end

  describe "parse_document error handling" do
    test "returns error on invalid json" do
      assert {:error, %MDEx.DecodeError{}} = MDEx.parse_document({:json, "invalid"})
    end

    test "returns error on valid json that is not a document" do
      for json <- [
            ~s({"nodes":[],"node_type":"MDEx.Document","not_an_mdex_key":1}),
            ~s({"nodes":[]}),
            ~s([]),
            ~s({"nodes":1,"node_type":"MDEx.Document"}),
            ~s({"nodes":[],"node_type":"String"}),
            ~s({"nodes":[],"node_type":1}),
            ~s({"nodes":[{"nodes":[],"list_type":"zzz","node_type":"MDEx.List"}],"node_type":"MDEx.Document"})
          ] do
        assert {:error, %MDEx.DecodeError{error: %_{}}} = MDEx.parse_document({:json, json}), json
      end
    end

    test "parse_document/2 returns an error for invalid UTF-8 with no options" do
      assert {:error, %MDEx.InvalidInputError{reason: :invalid_utf8, found: <<255, ?a>>}} = MDEx.parse_document(<<255, ?a>>, [])
    end

    test "parse_document/2 returns an error for invalid UTF-8 with auto_close: true" do
      assert {:error, %MDEx.InvalidInputError{reason: :invalid_utf8, found: <<255, ?a>>}} = MDEx.parse_document(<<255, ?a>>, auto_close: true)
    end

    test "to_html/2 returns an error for invalid UTF-8 with no options" do
      assert {:error, %MDEx.InvalidInputError{reason: :invalid_utf8, found: <<255, ?a>>}} = MDEx.to_html(<<255, ?a>>, [])
    end

    test "to_html/2 returns an error for invalid UTF-8 with auto_close: true" do
      assert {:error, %MDEx.InvalidInputError{reason: :invalid_utf8, found: <<255, ?a>>}} = MDEx.to_html(<<255, ?a>>, auto_close: true)
    end

    test "to_xml/2 returns an error for invalid UTF-8 with no options" do
      assert {:error, %MDEx.InvalidInputError{reason: :invalid_utf8, found: <<255, ?a>>}} = MDEx.to_xml(<<255, ?a>>, [])
    end

    test "to_xml/2 returns an error for invalid UTF-8 with auto_close: true" do
      assert {:error, %MDEx.InvalidInputError{reason: :invalid_utf8, found: <<255, ?a>>}} = MDEx.to_xml(<<255, ?a>>, auto_close: true)
    end

    test "to_json/2 returns an error for invalid UTF-8 with no options" do
      assert {:error, %MDEx.InvalidInputError{reason: :invalid_utf8, found: <<255, ?a>>}} = MDEx.to_json(<<255, ?a>>, [])
    end

    test "to_json/2 returns an error for invalid UTF-8 with auto_close: true" do
      assert {:error, %MDEx.InvalidInputError{reason: :invalid_utf8, found: <<255, ?a>>}} = MDEx.to_json(<<255, ?a>>, auto_close: true)
    end

    test "to_delta/2 returns an error for invalid UTF-8 with no options" do
      assert {:error, %MDEx.InvalidInputError{reason: :invalid_utf8, found: <<255, ?a>>}} = MDEx.to_delta(<<255, ?a>>, [])
    end

    test "to_delta/2 returns an error for invalid UTF-8 with auto_close: true" do
      assert {:error, %MDEx.InvalidInputError{reason: :invalid_utf8, found: <<255, ?a>>}} = MDEx.to_delta(<<255, ?a>>, auto_close: true)
    end

    test "to_slack/2 returns an error for invalid UTF-8 with no options" do
      assert {:error, %MDEx.InvalidInputError{reason: :invalid_utf8, found: <<255, ?a>>}} = MDEx.to_slack(<<255, ?a>>, [])
    end

    test "to_slack/2 returns an error for invalid UTF-8 with auto_close: true" do
      assert {:error, %MDEx.InvalidInputError{reason: :invalid_utf8, found: <<255, ?a>>}} = MDEx.to_slack(<<255, ?a>>, auto_close: true)
    end

    test "every native renderer returns a decode error for a document it cannot decode" do
      document = %Document{nodes: [%Heading{level: -1, nodes: [%Text{literal: "x"}]}]}

      for fun <- [:to_html, :to_xml, :to_markdown],
          document <- [document, Document.put_markdown(document, "more")] do
        assert {:error, %MDEx.DecodeError{document: ^document}} = apply(MDEx, fun, [document, []]), "#{fun}"
      end
    end

    test "raises on invalid json with bang version" do
      assert_raise MDEx.DecodeError, fn ->
        MDEx.parse_document!({:json, "invalid"})
      end
    end
  end

  describe "to_json decode errors" do
    test "to_json returns a decode error for nodes [1]" do
      document = %Document{nodes: [1]}
      assert {:error, %MDEx.DecodeError{document: ^document, error: nil}} = MDEx.to_json(document, [])
    end

    test "to_json! raises a decode error for nodes [1]" do
      document = %Document{nodes: [1]}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_json!(document, []) end
    end

    test "to_json returns a decode error for nodes :x" do
      document = %Document{nodes: :x}
      assert {:error, %MDEx.DecodeError{document: ^document, error: nil}} = MDEx.to_json(document, [])
    end

    test "to_json! raises a decode error for nodes :x" do
      document = %Document{nodes: :x}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_json!(document, []) end
    end

    test "to_json returns a decode error for nodes nil" do
      document = %Document{nodes: nil}
      assert {:error, %MDEx.DecodeError{document: ^document, error: nil}} = MDEx.to_json(document, [])
    end

    test "to_json! raises a decode error for nodes nil" do
      document = %Document{nodes: nil}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_json!(document, []) end
    end

    test "to_json returns a decode error for a map that is not a node in nodes" do
      sourcepos = %MDEx.Sourcepos{start: {1, 1}, end: {1, 4}}
      document = %Document{nodes: [%{nodes: [], sourcepos: sourcepos}]}
      assert {:error, %MDEx.DecodeError{document: ^document, error: nil}} = MDEx.to_json(document, [])
    end

    test "to_json! raises a decode error for a map that is not a node in nodes" do
      sourcepos = %MDEx.Sourcepos{start: {1, 1}, end: {1, 4}}
      document = %Document{nodes: [%{nodes: [], sourcepos: sourcepos}]}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_json!(document, []) end
    end

    test "to_json returns a decode error for nodes as an improper list" do
      heading = %Heading{level: 1, nodes: [%Text{literal: "Hi"}]}
      document = %Document{nodes: [heading | :x]}
      assert {:error, %MDEx.DecodeError{document: ^document, error: nil}} = MDEx.to_json(document, [])
    end

    test "to_json! raises a decode error for nodes as an improper list" do
      heading = %Heading{level: 1, nodes: [%Text{literal: "Hi"}]}
      document = %Document{nodes: [heading | :x]}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_json!(document, []) end
    end

    test "to_json returns a decode error for an improper list in a list item" do
      heading = %Heading{level: 1, nodes: [%Text{literal: "Hi"}]}
      document = %Document{nodes: [%MDEx.List{nodes: [%MDEx.ListItem{nodes: [heading | :x]}]}]}
      assert {:error, %MDEx.DecodeError{document: ^document, error: nil}} = MDEx.to_json(document, [])
    end

    test "to_json! raises a decode error for an improper list in a list item" do
      heading = %Heading{level: 1, nodes: [%Text{literal: "Hi"}]}
      document = %Document{nodes: [%MDEx.List{nodes: [%MDEx.ListItem{nodes: [heading | :x]}]}]}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_json!(document, []) end
    end

    test "to_json returns a decode error for a map with nodes [1]" do
      sourcepos = %MDEx.Sourcepos{start: {1, 1}, end: {1, 4}}
      map = %{nodes: [1], sourcepos: sourcepos}
      assert {:error, %MDEx.DecodeError{document: ^map, error: nil}} = MDEx.to_json(map, [])
    end

    test "to_json returns a decode error for a plugin step that sets nodes to an improper list" do
      heading = %Heading{level: 1, nodes: [%Text{literal: "Hi"}]}
      nodes = [heading | :x]
      plugin = fn document -> Document.append_steps(document, bad: fn document -> %{document | nodes: nodes} end) end
      assert {:error, %MDEx.DecodeError{document: %Document{nodes: ^nodes}, error: nil}} = MDEx.to_json("# hi", plugins: [plugin])
    end

    test "to_json! raises a decode error for a plugin step that sets nodes to an improper list" do
      heading = %Heading{level: 1, nodes: [%Text{literal: "Hi"}]}
      nodes = [heading | :x]
      plugin = fn document -> Document.append_steps(document, bad: fn document -> %{document | nodes: nodes} end) end
      assert_raise MDEx.DecodeError, fn -> MDEx.to_json!("# hi", plugins: [plugin]) end
    end

    test "to_json returns a decode error for a plugin step that sets nodes to :x" do
      nodes = :x
      plugin = fn document -> Document.append_steps(document, bad: fn document -> %{document | nodes: nodes} end) end
      assert {:error, %MDEx.DecodeError{document: %Document{nodes: ^nodes}, error: nil}} = MDEx.to_json("# hi", plugins: [plugin])
    end

    test "to_json! raises a decode error for a plugin step that sets nodes to :x" do
      nodes = :x
      plugin = fn document -> Document.append_steps(document, bad: fn document -> %{document | nodes: nodes} end) end
      assert_raise MDEx.DecodeError, fn -> MDEx.to_json!("# hi", plugins: [plugin]) end
    end

    test "to_json returns a decode error for a plugin step that sets nodes to [1]" do
      nodes = [1]
      plugin = fn document -> Document.append_steps(document, bad: fn document -> %{document | nodes: nodes} end) end
      assert {:error, %MDEx.DecodeError{document: %Document{nodes: ^nodes}, error: nil}} = MDEx.to_json("# hi", plugins: [plugin])
    end

    test "to_json! raises a decode error for a plugin step that sets nodes to [1]" do
      nodes = [1]
      plugin = fn document -> Document.append_steps(document, bad: fn document -> %{document | nodes: nodes} end) end
      assert_raise MDEx.DecodeError, fn -> MDEx.to_json!("# hi", plugins: [plugin]) end
    end

    test "to_json returns a decode error with a Jason.EncodeError for an invalid sourcepos" do
      sourcepos = %MDEx.Sourcepos{start: 1, end: nil}
      document = %Document{nodes: [%Text{literal: "a", sourcepos: sourcepos}]}
      assert {:error, %MDEx.DecodeError{document: ^document, error: %Jason.EncodeError{}}} = MDEx.to_json(document)
    end

    test "to_json returns a decode error for a plugin step that sets integer FootnoteReference texts" do
      plugin = fn document ->
        Document.append_steps(document, texts: fn document -> %{document | nodes: [%MDEx.FootnoteReference{name: "1", texts: 123}]} end)
      end

      assert {:error, %MDEx.DecodeError{error: %Jason.EncodeError{}}} = MDEx.to_json("hi", plugins: [plugin])
    end

    test "to_json! raises a decode error for a plugin step that sets integer FootnoteReference texts" do
      plugin = fn document ->
        Document.append_steps(document, texts: fn document -> %{document | nodes: [%MDEx.FootnoteReference{name: "1", texts: 123}]} end)
      end

      assert_raise MDEx.DecodeError, fn -> MDEx.to_json!("hi", plugins: [plugin]) end
    end

    test "to_json returns a decode error for an integer FootnoteReference texts" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.FootnoteReference{name: "1", texts: 123}]}]}
      assert {:error, %MDEx.DecodeError{document: ^document, error: %Jason.EncodeError{}}} = MDEx.to_json(document)
    end

    test "to_json! raises a decode error for an integer FootnoteReference texts" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.FootnoteReference{name: "1", texts: 123}]}]}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_json!(document) end
    end

    test "to_json returns a decode error for a nil FootnoteReference texts" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.FootnoteReference{name: "1", texts: nil}]}]}
      assert {:error, %MDEx.DecodeError{document: ^document, error: %Jason.EncodeError{}}} = MDEx.to_json(document)
    end

    test "to_json! raises a decode error for a nil FootnoteReference texts" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.FootnoteReference{name: "1", texts: nil}]}]}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_json!(document) end
    end

    test "to_json returns a decode error for [1] as FootnoteReference texts" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.FootnoteReference{name: "1", texts: [1]}]}]}
      assert {:error, %MDEx.DecodeError{document: ^document, error: %Jason.EncodeError{}}} = MDEx.to_json(document)
    end

    test "to_json! raises a decode error for [1] as FootnoteReference texts" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.FootnoteReference{name: "1", texts: [1]}]}]}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_json!(document) end
    end

    test "to_json returns a decode error for an improper list FootnoteReference texts" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.FootnoteReference{name: "1", texts: [{"a", 1} | :x]}]}]}
      assert {:error, %MDEx.DecodeError{document: ^document, error: %Jason.EncodeError{}}} = MDEx.to_json(document)
    end

    test "to_json! raises a decode error for an improper list FootnoteReference texts" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.FootnoteReference{name: "1", texts: [{"a", 1} | :x]}]}]}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_json!(document) end
    end
  end

  describe "to_slack decode errors" do
    test "to_slack returns a decode error for nodes [1]" do
      document = %Document{nodes: [1]}
      assert {:error, %MDEx.DecodeError{document: ^document, error: nil}} = MDEx.to_slack(document, [])
    end

    test "to_slack! raises a decode error for nodes [1]" do
      document = %Document{nodes: [1]}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!(document, []) end
    end

    test "to_slack returns a decode error for nodes :x" do
      document = %Document{nodes: :x}
      assert {:error, %MDEx.DecodeError{document: ^document, error: nil}} = MDEx.to_slack(document, [])
    end

    test "to_slack! raises a decode error for nodes :x" do
      document = %Document{nodes: :x}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!(document, []) end
    end

    test "to_slack returns a decode error for nodes nil" do
      document = %Document{nodes: nil}
      assert {:error, %MDEx.DecodeError{document: ^document, error: nil}} = MDEx.to_slack(document, [])
    end

    test "to_slack! raises a decode error for nodes nil" do
      document = %Document{nodes: nil}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!(document, []) end
    end

    test "to_slack returns a decode error for a map that is not a node in nodes" do
      sourcepos = %MDEx.Sourcepos{start: {1, 1}, end: {1, 4}}
      document = %Document{nodes: [%{nodes: [], sourcepos: sourcepos}]}
      assert {:error, %MDEx.DecodeError{document: ^document, error: nil}} = MDEx.to_slack(document, [])
    end

    test "to_slack! raises a decode error for a map that is not a node in nodes" do
      sourcepos = %MDEx.Sourcepos{start: {1, 1}, end: {1, 4}}
      document = %Document{nodes: [%{nodes: [], sourcepos: sourcepos}]}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!(document, []) end
    end

    test "to_slack returns a decode error for nodes as an improper list" do
      heading = %Heading{level: 1, nodes: [%Text{literal: "Hi"}]}
      document = %Document{nodes: [heading | :x]}
      assert {:error, %MDEx.DecodeError{document: ^document, error: nil}} = MDEx.to_slack(document, [])
    end

    test "to_slack! raises a decode error for nodes as an improper list" do
      heading = %Heading{level: 1, nodes: [%Text{literal: "Hi"}]}
      document = %Document{nodes: [heading | :x]}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!(document, []) end
    end

    test "to_slack returns a decode error for an improper list in a list item" do
      heading = %Heading{level: 1, nodes: [%Text{literal: "Hi"}]}
      document = %Document{nodes: [%MDEx.List{nodes: [%MDEx.ListItem{nodes: [heading | :x]}]}]}
      assert {:error, %MDEx.DecodeError{document: ^document, error: nil}} = MDEx.to_slack(document, [])
    end

    test "to_slack! raises a decode error for an improper list in a list item" do
      heading = %Heading{level: 1, nodes: [%Text{literal: "Hi"}]}
      document = %Document{nodes: [%MDEx.List{nodes: [%MDEx.ListItem{nodes: [heading | :x]}]}]}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!(document, []) end
    end

    test "to_slack returns a decode error for a map with nodes [1]" do
      sourcepos = %MDEx.Sourcepos{start: {1, 1}, end: {1, 4}}
      map = %{nodes: [1], sourcepos: sourcepos}
      assert {:error, %MDEx.DecodeError{document: ^map, error: nil}} = MDEx.to_slack(map, [])
    end

    test "to_slack returns a decode error for a plugin step that sets nodes to an improper list" do
      heading = %Heading{level: 1, nodes: [%Text{literal: "Hi"}]}
      nodes = [heading | :x]
      plugin = fn document -> Document.append_steps(document, bad: fn document -> %{document | nodes: nodes} end) end
      assert {:error, %MDEx.DecodeError{document: %Document{nodes: ^nodes}, error: nil}} = MDEx.to_slack("# hi", plugins: [plugin])
    end

    test "to_slack! raises a decode error for a plugin step that sets nodes to an improper list" do
      heading = %Heading{level: 1, nodes: [%Text{literal: "Hi"}]}
      nodes = [heading | :x]
      plugin = fn document -> Document.append_steps(document, bad: fn document -> %{document | nodes: nodes} end) end
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!("# hi", plugins: [plugin]) end
    end

    test "to_slack returns a decode error for a plugin step that sets nodes to :x" do
      nodes = :x
      plugin = fn document -> Document.append_steps(document, bad: fn document -> %{document | nodes: nodes} end) end
      assert {:error, %MDEx.DecodeError{document: %Document{nodes: ^nodes}, error: nil}} = MDEx.to_slack("# hi", plugins: [plugin])
    end

    test "to_slack! raises a decode error for a plugin step that sets nodes to :x" do
      nodes = :x
      plugin = fn document -> Document.append_steps(document, bad: fn document -> %{document | nodes: nodes} end) end
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!("# hi", plugins: [plugin]) end
    end

    test "to_slack returns a decode error for a plugin step that sets nodes to [1]" do
      nodes = [1]
      plugin = fn document -> Document.append_steps(document, bad: fn document -> %{document | nodes: nodes} end) end
      assert {:error, %MDEx.DecodeError{document: %Document{nodes: ^nodes}, error: nil}} = MDEx.to_slack("# hi", plugins: [plugin])
    end

    test "to_slack! raises a decode error for a plugin step that sets nodes to [1]" do
      nodes = [1]
      plugin = fn document -> Document.append_steps(document, bad: fn document -> %{document | nodes: nodes} end) end
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!("# hi", plugins: [plugin]) end
    end

    test "to_slack returns a decode error for an integer Text literal" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%Text{literal: 123}]}]}
      assert {:error, %MDEx.DecodeError{document: ^document}} = MDEx.to_slack(document)
    end

    test "to_slack! raises a decode error for an integer Text literal" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%Text{literal: 123}]}]}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!(document) end
    end

    test "to_slack returns a decode error for a nil Text literal" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%Text{literal: nil}]}]}
      assert {:error, %MDEx.DecodeError{document: ^document}} = MDEx.to_slack(document)
    end

    test "to_slack! raises a decode error for a nil Text literal" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%Text{literal: nil}]}]}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!(document) end
    end

    test "to_slack returns a decode error for an atom Code literal" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.Code{literal: :x}]}]}
      assert {:error, %MDEx.DecodeError{document: ^document}} = MDEx.to_slack(document)
    end

    test "to_slack! raises a decode error for an atom Code literal" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.Code{literal: :x}]}]}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!(document) end
    end

    test "to_slack returns a decode error for an integer HtmlInline literal" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.HtmlInline{literal: 123}]}]}
      assert {:error, %MDEx.DecodeError{document: ^document}} = MDEx.to_slack(document)
    end

    test "to_slack! raises a decode error for an integer HtmlInline literal" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.HtmlInline{literal: 123}]}]}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!(document) end
    end

    test "to_slack returns a decode error for a nil Math literal" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.Math{literal: nil}]}]}
      assert {:error, %MDEx.DecodeError{document: ^document}} = MDEx.to_slack(document)
    end

    test "to_slack! raises a decode error for a nil Math literal" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.Math{literal: nil}]}]}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!(document) end
    end

    test "to_slack returns a decode error for an integer Image title" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.Image{url: "u", title: 123, nodes: []}]}]}
      assert {:error, %MDEx.DecodeError{document: ^document}} = MDEx.to_slack(document)
    end

    test "to_slack! raises a decode error for an integer Image title" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.Image{url: "u", title: 123, nodes: []}]}]}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!(document) end
    end

    test "to_slack returns a decode error for a nil ShortCode emoji" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.ShortCode{code: "smile", emoji: nil}]}]}
      assert {:error, %MDEx.DecodeError{document: ^document}} = MDEx.to_slack(document)
    end

    test "to_slack! raises a decode error for a nil ShortCode emoji" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.ShortCode{code: "smile", emoji: nil}]}]}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!(document) end
    end

    test "to_slack returns a decode error for an integer FootnoteReference name" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.FootnoteReference{name: 123}]}]}
      assert {:error, %MDEx.DecodeError{document: ^document}} = MDEx.to_slack(document)
    end

    test "to_slack! raises a decode error for an integer FootnoteReference name" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.FootnoteReference{name: 123}]}]}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!(document) end
    end

    test "to_slack returns a decode error for an integer CodeBlock literal" do
      document = %Document{nodes: [%MDEx.CodeBlock{literal: 123}]}
      assert {:error, %MDEx.DecodeError{document: ^document}} = MDEx.to_slack(document)
    end

    test "to_slack returns a decode error for an atom MathBlock literal" do
      document = %Document{nodes: [%MDEx.MathBlock{literal: :x}]}
      assert {:error, %MDEx.DecodeError{document: ^document}} = MDEx.to_slack(document)
    end

    test "to_slack returns a decode error for an integer Alert title" do
      document = %Document{nodes: [%MDEx.Alert{title: 123, nodes: []}]}
      assert {:error, %MDEx.DecodeError{document: ^document}} = MDEx.to_slack(document)
    end

    test "to_slack returns a decode error for a nil BlockDirective info" do
      document = %Document{nodes: [%MDEx.BlockDirective{info: nil, nodes: []}]}
      assert {:error, %MDEx.DecodeError{document: ^document}} = MDEx.to_slack(document)
    end

    test "to_slack returns a decode error for a nil Link url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.Link{url: nil, title: "", nodes: [%Text{literal: "l"}]}]}]}
      assert {:error, %MDEx.DecodeError{document: ^document, error: nil}} = MDEx.to_slack(document)
    end

    test "to_slack! raises a decode error for a nil Link url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.Link{url: nil, title: "", nodes: [%Text{literal: "l"}]}]}]}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!(document) end
    end

    test "to_slack returns a decode error for a nil Image url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.Image{url: nil, title: "", nodes: [%Text{literal: "l"}]}]}]}
      assert {:error, %MDEx.DecodeError{document: ^document, error: nil}} = MDEx.to_slack(document)
    end

    test "to_slack! raises a decode error for a nil Image url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.Image{url: nil, title: "", nodes: [%Text{literal: "l"}]}]}]}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!(document) end
    end

    test "to_slack returns a decode error for a nil WikiLink url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.WikiLink{url: nil, nodes: [%Text{literal: "l"}]}]}]}
      assert {:error, %MDEx.DecodeError{document: ^document, error: nil}} = MDEx.to_slack(document)
    end

    test "to_slack! raises a decode error for a nil WikiLink url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.WikiLink{url: nil, nodes: [%Text{literal: "l"}]}]}]}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!(document) end
    end

    test "to_slack returns a decode error for an integer Link url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.Link{url: 123, title: "", nodes: [%Text{literal: "l"}]}]}]}
      assert {:error, %MDEx.DecodeError{document: ^document, error: nil}} = MDEx.to_slack(document)
    end

    test "to_slack! raises a decode error for an integer Link url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.Link{url: 123, title: "", nodes: [%Text{literal: "l"}]}]}]}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!(document) end
    end

    test "to_slack returns a decode error for an integer Image url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.Image{url: 123, title: "", nodes: [%Text{literal: "l"}]}]}]}
      assert {:error, %MDEx.DecodeError{document: ^document, error: nil}} = MDEx.to_slack(document)
    end

    test "to_slack! raises a decode error for an integer Image url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.Image{url: 123, title: "", nodes: [%Text{literal: "l"}]}]}]}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!(document) end
    end

    test "to_slack returns a decode error for an integer WikiLink url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.WikiLink{url: 123, nodes: [%Text{literal: "l"}]}]}]}
      assert {:error, %MDEx.DecodeError{document: ^document, error: nil}} = MDEx.to_slack(document)
    end

    test "to_slack! raises a decode error for an integer WikiLink url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.WikiLink{url: 123, nodes: [%Text{literal: "l"}]}]}]}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!(document) end
    end

    test "to_slack returns a decode error for an atom Link url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.Link{url: :x, title: "", nodes: [%Text{literal: "l"}]}]}]}
      assert {:error, %MDEx.DecodeError{document: ^document, error: nil}} = MDEx.to_slack(document)
    end

    test "to_slack! raises a decode error for an atom Link url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.Link{url: :x, title: "", nodes: [%Text{literal: "l"}]}]}]}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!(document) end
    end

    test "to_slack returns a decode error for an atom Image url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.Image{url: :x, title: "", nodes: [%Text{literal: "l"}]}]}]}
      assert {:error, %MDEx.DecodeError{document: ^document, error: nil}} = MDEx.to_slack(document)
    end

    test "to_slack! raises a decode error for an atom Image url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.Image{url: :x, title: "", nodes: [%Text{literal: "l"}]}]}]}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!(document) end
    end

    test "to_slack returns a decode error for an atom WikiLink url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.WikiLink{url: :x, nodes: [%Text{literal: "l"}]}]}]}
      assert {:error, %MDEx.DecodeError{document: ^document, error: nil}} = MDEx.to_slack(document)
    end

    test "to_slack! raises a decode error for an atom WikiLink url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.WikiLink{url: :x, nodes: [%Text{literal: "l"}]}]}]}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!(document) end
    end

    test "to_slack returns a decode error for a list Link url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.Link{url: ["a"], title: "", nodes: [%Text{literal: "l"}]}]}]}
      assert {:error, %MDEx.DecodeError{document: ^document, error: nil}} = MDEx.to_slack(document)
    end

    test "to_slack! raises a decode error for a list Link url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.Link{url: ["a"], title: "", nodes: [%Text{literal: "l"}]}]}]}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!(document) end
    end

    test "to_slack returns a decode error for a list Image url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.Image{url: ["a"], title: "", nodes: [%Text{literal: "l"}]}]}]}
      assert {:error, %MDEx.DecodeError{document: ^document, error: nil}} = MDEx.to_slack(document)
    end

    test "to_slack! raises a decode error for a list Image url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.Image{url: ["a"], title: "", nodes: [%Text{literal: "l"}]}]}]}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!(document) end
    end

    test "to_slack returns a decode error for a list WikiLink url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.WikiLink{url: ["a"], nodes: [%Text{literal: "l"}]}]}]}
      assert {:error, %MDEx.DecodeError{document: ^document, error: nil}} = MDEx.to_slack(document)
    end

    test "to_slack! raises a decode error for a list WikiLink url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.WikiLink{url: ["a"], nodes: [%Text{literal: "l"}]}]}]}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!(document) end
    end

    test "to_slack returns a decode error for a map Link url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.Link{url: %{}, title: "", nodes: [%Text{literal: "l"}]}]}]}
      assert {:error, %MDEx.DecodeError{document: ^document, error: nil}} = MDEx.to_slack(document)
    end

    test "to_slack! raises a decode error for a map Link url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.Link{url: %{}, title: "", nodes: [%Text{literal: "l"}]}]}]}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!(document) end
    end

    test "to_slack returns a decode error for a map Image url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.Image{url: %{}, title: "", nodes: [%Text{literal: "l"}]}]}]}
      assert {:error, %MDEx.DecodeError{document: ^document, error: nil}} = MDEx.to_slack(document)
    end

    test "to_slack! raises a decode error for a map Image url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.Image{url: %{}, title: "", nodes: [%Text{literal: "l"}]}]}]}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!(document) end
    end

    test "to_slack returns a decode error for a map WikiLink url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.WikiLink{url: %{}, nodes: [%Text{literal: "l"}]}]}]}
      assert {:error, %MDEx.DecodeError{document: ^document, error: nil}} = MDEx.to_slack(document)
    end

    test "to_slack! raises a decode error for a map WikiLink url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.WikiLink{url: %{}, nodes: [%Text{literal: "l"}]}]}]}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!(document) end
    end

    test "to_slack returns a decode error for a tuple Link url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.Link{url: {1, 2}, title: "", nodes: [%Text{literal: "l"}]}]}]}
      assert {:error, %MDEx.DecodeError{document: ^document, error: nil}} = MDEx.to_slack(document)
    end

    test "to_slack! raises a decode error for a tuple Link url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.Link{url: {1, 2}, title: "", nodes: [%Text{literal: "l"}]}]}]}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!(document) end
    end

    test "to_slack returns a decode error for a tuple Image url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.Image{url: {1, 2}, title: "", nodes: [%Text{literal: "l"}]}]}]}
      assert {:error, %MDEx.DecodeError{document: ^document, error: nil}} = MDEx.to_slack(document)
    end

    test "to_slack! raises a decode error for a tuple Image url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.Image{url: {1, 2}, title: "", nodes: [%Text{literal: "l"}]}]}]}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!(document) end
    end

    test "to_slack returns a decode error for a tuple WikiLink url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.WikiLink{url: {1, 2}, nodes: [%Text{literal: "l"}]}]}]}
      assert {:error, %MDEx.DecodeError{document: ^document, error: nil}} = MDEx.to_slack(document)
    end

    test "to_slack! raises a decode error for a tuple WikiLink url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.WikiLink{url: {1, 2}, nodes: [%Text{literal: "l"}]}]}]}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!(document) end
    end

    test "to_slack returns a decode error for a bitstring Link url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.Link{url: <<1::3>>, title: "", nodes: [%Text{literal: "l"}]}]}]}
      assert {:error, %MDEx.DecodeError{document: ^document, error: nil}} = MDEx.to_slack(document)
    end

    test "to_slack! raises a decode error for a bitstring Link url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.Link{url: <<1::3>>, title: "", nodes: [%Text{literal: "l"}]}]}]}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!(document) end
    end

    test "to_slack returns a decode error for a bitstring Image url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.Image{url: <<1::3>>, title: "", nodes: [%Text{literal: "l"}]}]}]}
      assert {:error, %MDEx.DecodeError{document: ^document, error: nil}} = MDEx.to_slack(document)
    end

    test "to_slack! raises a decode error for a bitstring Image url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.Image{url: <<1::3>>, title: "", nodes: [%Text{literal: "l"}]}]}]}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!(document) end
    end

    test "to_slack returns a decode error for a bitstring WikiLink url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.WikiLink{url: <<1::3>>, nodes: [%Text{literal: "l"}]}]}]}
      assert {:error, %MDEx.DecodeError{document: ^document, error: nil}} = MDEx.to_slack(document)
    end

    test "to_slack! raises a decode error for a bitstring WikiLink url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.WikiLink{url: <<1::3>>, nodes: [%Text{literal: "l"}]}]}]}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!(document) end
    end

    test "to_slack returns a decode error for an improper list Link url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.Link{url: ["a" | :x], title: "", nodes: [%Text{literal: "l"}]}]}]}
      assert {:error, %MDEx.DecodeError{document: ^document, error: nil}} = MDEx.to_slack(document)
    end

    test "to_slack! raises a decode error for an improper list Link url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.Link{url: ["a" | :x], title: "", nodes: [%Text{literal: "l"}]}]}]}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!(document) end
    end

    test "to_slack returns a decode error for an improper list Image url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.Image{url: ["a" | :x], title: "", nodes: [%Text{literal: "l"}]}]}]}
      assert {:error, %MDEx.DecodeError{document: ^document, error: nil}} = MDEx.to_slack(document)
    end

    test "to_slack! raises a decode error for an improper list Image url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.Image{url: ["a" | :x], title: "", nodes: [%Text{literal: "l"}]}]}]}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!(document) end
    end

    test "to_slack returns a decode error for an improper list WikiLink url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.WikiLink{url: ["a" | :x], nodes: [%Text{literal: "l"}]}]}]}
      assert {:error, %MDEx.DecodeError{document: ^document, error: nil}} = MDEx.to_slack(document)
    end

    test "to_slack! raises a decode error for an improper list WikiLink url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.WikiLink{url: ["a" | :x], nodes: [%Text{literal: "l"}]}]}]}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!(document) end
    end

    test "to_slack returns a decode error for a struct Link url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.Link{url: %MDEx.Sourcepos{}, title: "", nodes: [%Text{literal: "l"}]}]}]}
      assert {:error, %MDEx.DecodeError{document: ^document, error: nil}} = MDEx.to_slack(document)
    end

    test "to_slack! raises a decode error for a struct Link url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.Link{url: %MDEx.Sourcepos{}, title: "", nodes: [%Text{literal: "l"}]}]}]}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!(document) end
    end

    test "to_slack returns a decode error for a struct Image url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.Image{url: %MDEx.Sourcepos{}, title: "", nodes: [%Text{literal: "l"}]}]}]}
      assert {:error, %MDEx.DecodeError{document: ^document, error: nil}} = MDEx.to_slack(document)
    end

    test "to_slack! raises a decode error for a struct Image url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.Image{url: %MDEx.Sourcepos{}, title: "", nodes: [%Text{literal: "l"}]}]}]}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!(document) end
    end

    test "to_slack returns a decode error for a struct WikiLink url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.WikiLink{url: %MDEx.Sourcepos{}, nodes: [%Text{literal: "l"}]}]}]}
      assert {:error, %MDEx.DecodeError{document: ^document, error: nil}} = MDEx.to_slack(document)
    end

    test "to_slack! raises a decode error for a struct WikiLink url" do
      document = %Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.WikiLink{url: %MDEx.Sourcepos{}, nodes: [%Text{literal: "l"}]}]}]}
      assert_raise MDEx.DecodeError, fn -> MDEx.to_slack!(document) end
    end
  end

  describe "new with invalid markdown option" do
    test "raises on non-binary markdown" do
      assert_raise NimbleOptions.ValidationError, "invalid value for :markdown option: expected string, got: :invalid", fn ->
        MDEx.new(markdown: :invalid)
      end
    end
  end

  describe "sanitize lists that conflict after their merge" do
    @conflict_message "invalid value for :sanitize option: `video` is in :tags and in :clean_content_tags; remove it from one of them"

    setup do
      document = MDEx.new(markdown: "<p>x</p><video>v</video>", render: [unsafe: true], sanitize: [add_clean_content_tags: ["video"]])
      %{document: document, both: Document.put_sanitize_options(document, add_tags: ["video"])}
    end

    test "to_html/1 returns the validation error", %{both: both} do
      assert {:error, %NimbleOptions.ValidationError{message: @conflict_message}} = MDEx.to_html(both)
    end

    test "to_xml/1 returns the validation error", %{both: both} do
      assert {:error, %NimbleOptions.ValidationError{message: @conflict_message}} = MDEx.to_xml(both)
    end

    test "to_json/1 returns the validation error", %{both: both} do
      assert {:error, %NimbleOptions.ValidationError{message: @conflict_message}} = MDEx.to_json(both)
    end

    test "to_delta/1 returns the validation error", %{both: both} do
      assert {:error, %NimbleOptions.ValidationError{message: @conflict_message}} = MDEx.to_delta(both)
    end

    test "to_slack/1 returns the validation error", %{both: both} do
      assert {:error, %NimbleOptions.ValidationError{message: @conflict_message}} = MDEx.to_slack(both)
    end

    test "to_markdown/1 returns the validation error", %{both: both} do
      assert {:error, %NimbleOptions.ValidationError{message: @conflict_message}} = MDEx.to_markdown(both)
    end

    test "to_html/2 returns the validation error for a sanitize call option", %{document: document} do
      assert {:error, %NimbleOptions.ValidationError{message: @conflict_message}} =
               MDEx.to_html(document, sanitize: [add_tags: ["video"]])
    end

    test "to_html/1 returns the validation error when a step adds the conflict", %{document: document} do
      document = Document.append_steps(document, add_video: &Document.put_sanitize_options(&1, add_tags: ["video"]))

      assert {:error, %NimbleOptions.ValidationError{message: @conflict_message}} = MDEx.to_html(document)
    end

    test "to_html/1 returns the validation error for options set on the struct", %{document: document} do
      sanitize = [add_clean_content_tags: ["video"], add_tags: ["video"]]

      assert {:error, %NimbleOptions.ValidationError{message: @conflict_message}} =
               MDEx.to_html(%{document | options: Keyword.put(document.options, :sanitize, sanitize)})
    end

    test "Document.run/1 halts with the validation error", %{both: both} do
      assert {%Document{halted: true}, %NimbleOptions.ValidationError{message: @conflict_message}} = Document.run(both)
    end

    test "to_html!/1 raises the validation error", %{both: both} do
      assert_raise NimbleOptions.ValidationError, @conflict_message, fn -> MDEx.to_html!(both) end
    end
  end

  @spec bang_plugin(pid()) :: (Document.t() -> Document.t())
  defp bang_plugin(pid) do
    fn document ->
      send(pid, :attached)

      Document.append_steps(document,
        bang: fn document ->
          send(pid, :step_ran)

          MDEx.traverse_and_update(document, fn
            %Text{} = text -> %{text | literal: text.literal <> "!"}
            node -> node
          end)
        end
      )
    end
  end

  @spec bang_xml() :: String.t()
  defp bang_xml do
    sourcepos = %MDEx.Sourcepos{start: {1, 1}, end: {1, 2}}

    MDEx.to_xml!(%Document{
      nodes: [%MDEx.Paragraph{nodes: [%Text{literal: "hi!", sourcepos: sourcepos}], sourcepos: sourcepos}],
      sourcepos: sourcepos
    })
  end
end

defmodule MDExTest.SafeHTMLDoctest do
  use ExUnit.Case, async: true

  @moduletag :sanitize

  doctest MDEx, import: true, only: [safe_html: 2]
end
