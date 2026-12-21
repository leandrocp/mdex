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

    test "non-bang functions return them as NimbleOptions.ValidationError, which the bang functions raise" do
      document = MDEx.parse_document!("# Hi")

      calls =
        for function <- [:to_html, :to_xml, :to_json, :to_delta, :to_slack, :parse_document, :parse_fragment] do
          {function, "# Hi"}
        end ++ for(function <- [:to_html, :to_xml, :to_json, :to_delta, :to_slack, :to_markdown], do: {function, document})

      for {function, source} <- calls,
          {options, message} <- [
            {[extension: [nope: true]], ~r/unknown options \[:nope\]/},
            {[render: [unsafe: 1]], ~r/expected boolean, got: 1/},
            {:x, "expected options to be a keyword list, got: :x"},
            {[1], "expected options to be a keyword list, got: [1]"},
            {[{:extension, []} | :x], "expected options to be a keyword list, got: [{:extension, []} | :x]"},
            {[extension: [{:table, true} | :x]], "expected a keyword list for :extension, got: [{:table, true} | :x]"},
            {[render: [{:unsafe, true} | :x]], "expected a keyword list for :render, got: [{:unsafe, true} | :x]"},
            {[sanitize: [{:add_tags, []} | :x]], "expected a keyword list for :sanitize, got: [{:add_tags, []} | :x]"},
            {[extension: :x], "invalid value for :extension option: expected keyword list, got: :x"},
            {[extension: %{table: true}], "invalid value for :extension option: expected keyword list, got: %{table: true}"},
            {[unknown_top: 1], "unknown option :unknown_top"},
            {[rendr: [unsafe: true]], "unknown option :rendr. Did you mean :render?"},
            {[plugins: [:not_a_module]], "plugin :not_a_module is not available: :nofile"}
          ] do
        assert {:error, %NimbleOptions.ValidationError{} = error} = apply(MDEx, function, [source, options])
        assert {function, options, Exception.message(error) =~ message} == {function, options, true}
        assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> apply(MDEx, :"#{function}!", [source, options]) end
      end
    end

    test "a :document option of the wrong type returns NimbleOptions.ValidationError" do
      document = MDEx.parse_document!("# Hi")

      for {function, source, value} <- [
            {:to_html, "# Hi", document},
            {:to_xml, "# Hi", :x},
            {:parse_document, "# Hi", :x},
            {:to_html, document, :x},
            {:to_xml, document, :x},
            {:to_json, document, :x},
            {:to_delta, document, :x},
            {:to_slack, document, :x},
            {:to_markdown, document, :x}
          ] do
        assert {:error, %NimbleOptions.ValidationError{key: :document} = error} = apply(MDEx, function, [source, [document: value]])
        assert Exception.message(error) =~ "invalid value for :document option: expected string"
        assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> apply(MDEx, :"#{function}!", [source, [document: value]]) end
      end
    end

    test "to_xml/2 with Markdown renders a :document option that is an MDEx.Document" do
      document = MDEx.parse_document!("## Other *x*")

      assert MDEx.to_xml("# Hi", document: document) == MDEx.to_xml(document)
    end

    test "new/1 and safe_html/2 raise NimbleOptions.ValidationError, as Document.put_options/2 does" do
      for options <- [:x, [{:extension, []} | :x]] do
        message = "expected options to be a keyword list, got: #{inspect(options)}"
        assert_raise NimbleOptions.ValidationError, message, fn -> MDEx.Document.put_options(MDEx.new(), options) end
        assert_raise NimbleOptions.ValidationError, message, fn -> MDEx.new(options) end
        assert_raise NimbleOptions.ValidationError, message, fn -> MDEx.safe_html("<b>x</b>", options) end
      end

      for group <- [:extension, :parse, :render, :sanitize] do
        message = "expected a keyword list for #{inspect(group)}, got: [{:x, true} | :x]"
        assert_raise NimbleOptions.ValidationError, message, fn -> MDEx.new([{group, [{:x, true} | :x]}]) end

        assert {:error, %NimbleOptions.ValidationError{key: ^group, message: ^message}} =
                 MDEx.parse_document({:json, ~s({"node_type": "MDEx.Document", "nodes": []})}, [{group, [{:x, true} | :x]}])
      end
    end

    @tag :syntax_highlight
    test "Lumis opts the parser does not know return NimbleOptions.ValidationError" do
      options = [syntax_highlight: [engine: :lumis, opts: [nope: 1]]]

      assert {:error, %NimbleOptions.ValidationError{key: :syntax_highlight} = error} = MDEx.to_html("```elixir\na\n```", options)
      assert Exception.message(error) =~ "unknown option :nope"
      assert_raise NimbleOptions.ValidationError, Exception.message(error), fn -> MDEx.to_html!("```elixir\na\n```", options) end
    end

    test "a source of the wrong type returns InvalidInputError, after the options are checked" do
      for {function, source} <- [
            {:parse_document, 123},
            {:parse_fragment, nil},
            {:to_markdown, "# Hi"},
            {:to_html, 123},
            {:to_xml, :x},
            {:to_json, 1.5},
            {:to_delta, []},
            {:to_slack, {:x}}
          ] do
        assert {:error, %MDEx.InvalidInputError{reason: :invalid_type, found: ^source} = error} = apply(MDEx, function, [source, []])
        assert_raise MDEx.InvalidInputError, Exception.message(error), fn -> apply(MDEx, :"#{function}!", [source, []]) end
        assert {:error, %NimbleOptions.ValidationError{}} = apply(MDEx, function, [source, :x])

        valid = if function == :to_markdown, do: MDEx.parse_document!("x"), else: "x"

        for options <- [[nope: 1], [render: [nope: 1]], [extension: [nope: true]], [render: [unsafe: 1]], [extension: :x]] do
          assert {function, options, apply(MDEx, function, [source, options])} == {function, options, apply(MDEx, function, [valid, options])}
          assert {:error, %NimbleOptions.ValidationError{}} = apply(MDEx, function, [source, options])
        end
      end
    end

    test "an exception raised by a plugin step keeps raising" do
      assert_raise ArgumentError, "from a step", fn -> MDEx.to_html("# Hi", plugins: [RaisingStepPlugin]) end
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

    @invalid_safe_html_options [
      {[escape_content: false], :escape_content, "unknown option :escape_content"},
      {[escape: [unknown: true]], :unknown, "unknown option :unknown"},
      {[escape: false], nil, "expected options to be a keyword list, got: false"},
      {[escape: true], nil, "expected options to be a keyword list, got: true"},
      {[escape: [:curly_braces_in_code]], nil, "expected options to be a keyword list, got: [:curly_braces_in_code]"}
    ]

    test "raises on an unknown top-level option with its key" do
      error = assert_raise NimbleOptions.ValidationError, fn -> MDEx.safe_html("<b>x</b>", sanitize: false, escape_content: false) end

      assert {error.key, Exception.message(error)} == {:escape_content, "unknown option :escape_content"}
    end

    test "raises on an unknown option inside escape: with its key" do
      error = assert_raise NimbleOptions.ValidationError, fn -> MDEx.safe_html("<b>x</b>", sanitize: false, escape: [unknown: true]) end

      assert {error.key, Exception.message(error)} == {:unknown, "unknown option :unknown"}
    end

    test "raises when escape: is not a keyword list" do
      for escape <- [false, true, [:curly_braces_in_code]] do
        error = assert_raise NimbleOptions.ValidationError, fn -> MDEx.safe_html("<b>x</b>", sanitize: false, escape: escape) end

        assert {error.key, Exception.message(error)} == {nil, "expected options to be a keyword list, got: #{inspect(escape)}"}
      end
    end

    test "raises the key and message the parser raises for an invalid option" do
      for {options, key, message} <- @invalid_safe_html_options do
        parser_error =
          assert_raise NimbleOptions.ValidationError, fn -> MDEx.ParserChoice.parser().safe_html("<b>x</b>", [{:sanitize, false} | options]) end

        assert {options, parser_error.key, Exception.message(parser_error)} == {options, key, message}
      end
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
    test "renders a node or a list of nodes as MDEx.Parser implementations do" do
      heading = %MDEx.Heading{level: 1, nodes: [%MDEx.Text{literal: "Hi"}]}
      paragraph = %MDEx.Paragraph{nodes: [%MDEx.Text{literal: "text"}]}

      for {source, markdown} <- [{heading, "# Hi"}, {[heading, paragraph], "# Hi\n\ntext"}, {%MDEx.Text{literal: "a"}, "a"}] do
        assert MDEx.to_markdown(source) == {:ok, markdown}
        assert MDEx.to_markdown!(source) == markdown
        assert MDEx.ParserChoice.parser().to_markdown(source, []) == {:ok, markdown}
      end

      assert {:error, %MDEx.InvalidInputError{reason: :invalid_type, found: []}} = MDEx.to_markdown([])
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

  describe "anchorize" do
    test "converts text to anchor" do
      assert MDEx.anchorize("Hello World") == "hello-world"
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

    test "each converter returns the validation error", %{both: both} do
      for converter <- [:to_html, :to_xml, :to_json, :to_delta, :to_slack, :to_markdown] do
        assert {:error, %NimbleOptions.ValidationError{message: @conflict_message}} = apply(MDEx, converter, [both])
      end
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
end

defmodule MDExTest.SafeHTMLDoctest do
  use ExUnit.Case, async: true

  @moduletag :sanitize

  doctest MDEx, import: true, only: [safe_html: 2]
end
