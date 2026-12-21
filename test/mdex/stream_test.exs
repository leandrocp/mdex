defmodule MDEx.StreamTest do
  use ExUnit.Case, async: false

  import ExUnit.CaptureIO

  alias MDEx.Document

  @parser Application.compile_env(:mdex, :parser, MDExNative)

  # alias MDEx.BlockQuote
  alias MDEx.Code
  alias MDEx.CodeBlock
  alias MDEx.Emph
  alias MDEx.Heading
  alias MDEx.HtmlBlock
  # alias MDEx.Image
  # alias MDEx.Link
  alias MDEx.List
  alias MDEx.ListItem
  alias MDEx.Paragraph
  alias MDEx.SoftBreak
  alias MDEx.Strikethrough
  alias MDEx.Strong
  # alias MDEx.TaskItem
  alias MDEx.Text

  defp streaming_document(options \\ []) do
    options
    |> Keyword.put(:auto_close, true)
    |> MDEx.new()
  end

  defp nodes(chunks, document \\ streaming_document()) do
    Enum.reduce(chunks, document, fn chunk, doc -> Enum.into([chunk], doc) end)
    |> MDEx.Document.run()
    |> Map.get(:nodes)
  end

  describe "the blank lines that end an HTML block between runs" do
    @spec run_each_chunk([String.t()], boolean()) :: Document.t()
    defp run_each_chunk(chunks, auto_close) do
      Enum.reduce(chunks, MDEx.new(render: [unsafe: true], auto_close: auto_close), fn chunk, document ->
        [chunk] |> Enum.into(document) |> Document.run()
      end)
    end

    test "stay in a <pre> block without auto_close" do
      assert MDEx.to_html!(run_each_chunk(["<pre>a\n\n", "b"], false)) == "<pre>a\n\nb"
    end

    test "stay in a <pre> block with auto_close" do
      assert MDEx.to_html!(run_each_chunk(["<pre>a\n\n", "b"], true)) == "<pre>a\n\nb"
    end

    test "stay in an HTML comment without auto_close" do
      assert MDEx.to_html!(run_each_chunk(["<!-- a\n\n", "b"], false)) == "<!-- a\n\nb"
    end

    test "stay in an HTML comment with auto_close" do
      assert MDEx.to_html!(run_each_chunk(["<!-- a\n\n", "b"], true)) == "<!-- a\n\nb"
    end

    test "stay in a <script> block without auto_close" do
      assert MDEx.to_html!(run_each_chunk(["<script>\nx\n\n\n", "y\n"], false)) == "<script>\nx\n\n\ny"
    end

    test "stay in a <script> block with auto_close" do
      assert MDEx.to_html!(run_each_chunk(["<script>\nx\n\n\n", "y\n"], true)) == "<script>\nx\n\n\ny"
    end

    test "match to_html!/2 of the joined <pre> block" do
      assert MDEx.to_html!("<pre>a\n\nb", render: [unsafe: true]) == "<pre>a\n\nb"
    end

    test "match to_html!/2 of the joined HTML comment" do
      assert MDEx.to_html!("<!-- a\n\nb", render: [unsafe: true]) == "<!-- a\n\nb"
    end

    test "match to_html!/2 of the joined <script> block" do
      assert MDEx.to_html!("<script>\nx\n\n\ny\n", render: [unsafe: true]) == "<script>\nx\n\n\ny"
    end
  end

  test "build gradually with complete chunks" do
    chunks = [
      "# Title\n",
      "## Subtitle"
    ]

    assert [
             %Heading{level: 1, nodes: [%Text{literal: "Title"}]},
             %Heading{level: 2, nodes: [%Text{literal: "Subtitle"}]}
           ] = nodes(chunks)
  end

  test "build gradually with incomplete chunks" do
    chunks = [
      "#",
      " Title",
      " **Bold"
    ]

    assert [
             %MDEx.Heading{
               level: 1,
               nodes: [
                 %MDEx.Text{literal: "Title "},
                 %MDEx.Strong{nodes: [%MDEx.Text{literal: "Bold"}]}
               ],
               setext: false
             }
           ] = nodes(chunks)
  end

  test "build gradually with mixed chunks" do
    chunks = [
      "#",
      " Title\n",
      "##",
      [" ", ["Subtitle"]],
      %Heading{level: 3, setext: false, nodes: [%Text{literal: "Level 3"}]}
    ]

    assert [
             %Heading{level: 1, nodes: [%Text{literal: "Title"}]},
             %Heading{level: 2, nodes: [%Text{literal: "Subtitle"}]},
             %Heading{level: 3, nodes: [%Text{literal: "Level 3"}]}
           ] = nodes(chunks)
  end

  test "preserves trailing spaces between chunks" do
    chunks = [
      "# Hello ",
      "World"
    ]

    assert [
             %MDEx.Heading{
               nodes: [
                 %MDEx.Text{literal: "Hello World"}
               ],
               level: 1,
               setext: false
             }
           ] = nodes(chunks)
  end

  test "hard line breaks cause a new paragraph" do
    chunks = [
      "# Title\n\n",
      "Content here"
    ]

    assert [
             %Heading{
               nodes: [
                 %Text{literal: "Title"}
               ]
             },
             %Paragraph{nodes: [%Text{literal: "Content here"}]}
           ] = nodes(chunks)
  end

  test "hard line breaks chunks" do
    chunks = [
      "# Title\n",
      "## Subtitle\n",
      "\n\n",
      "`code`"
    ]

    assert [
             %MDEx.Heading{nodes: [%MDEx.Text{literal: "Title"}], level: 1, setext: false},
             %MDEx.Heading{nodes: [%MDEx.Text{literal: "Subtitle"}], level: 2, setext: false},
             %MDEx.Paragraph{nodes: [%MDEx.Code{num_backticks: 1, literal: "code"}]}
           ] = nodes(chunks)
  end

  test "handles multiple spaces between chunks" do
    chunks = [
      "Some text  ",
      " with spaces"
    ]

    assert [
             %Paragraph{
               nodes: [
                 %Text{literal: "Some text   with spaces"}
               ]
             }
           ] = nodes(chunks)
  end

  test "preserves whitespace with emphasis markers" do
    chunks = [
      "**Bold text** ",
      "more text"
    ]

    assert [
             %Paragraph{
               nodes: [
                 %Strong{nodes: [%Text{literal: "Bold text"}]},
                 %Text{literal: " more text"}
               ]
             }
           ] = nodes(chunks)
  end

  test "preserves spaces in heading" do
    chunks = [
      "# CommonMark Complete ",
      "Reference Guide\n\n"
    ]

    assert [
             %Heading{
               nodes: [
                 %Text{literal: "CommonMark Complete Reference Guide"}
               ]
             }
           ] = nodes(chunks)
  end

  test "preserves spaces in paragraph text" do
    chunks = [
      "This is some ",
      "text    with ",
      "preserved spaces"
    ]

    assert [
             %MDEx.Paragraph{
               nodes: [
                 %MDEx.Text{literal: "This is some text    with preserved spaces"}
               ]
             }
           ] = nodes(chunks)
  end

  test "handle empty chunks" do
    chunks = [
      "Hello ",
      "",
      "World"
    ]

    assert [
             %Paragraph{
               nodes: [
                 %Text{literal: "Hello World"}
               ]
             }
           ] = nodes(chunks)
  end

  test "incomplete code fragments" do
    chunks = [
      "`Enum",
      ".count( [ 1, 2, 3 ] )"
    ]

    assert [
             %Paragraph{
               nodes: [
                 %Code{num_backticks: 1, literal: "Enum.count( [ 1, 2, 3 ] )"}
               ]
             }
           ] = nodes(chunks)
  end

  test "incomplete code fragments up to completed code" do
    chunks = [
      "`Enum",
      ".count( [ 1, 2, 3 ] )",
      "`",
      " <- count"
    ]

    assert [
             %Paragraph{
               nodes: [
                 %Code{num_backticks: 1, literal: "Enum.count( [ 1, 2, 3 ] )"},
                 %Text{literal: " <- count"}
               ]
             }
           ] = nodes(chunks)
  end

  test "simple emphasis completion" do
    chunks = [
      "*bold ",
      "text*"
    ]

    assert [
             %Paragraph{
               nodes: [
                 %Emph{nodes: [%Text{literal: "bold text"}]}
               ]
             }
           ] = nodes(chunks)
  end

  test "simple code completion" do
    chunks = [
      "`hello ",
      "world`"
    ]

    assert [
             %Paragraph{
               nodes: [
                 %Code{num_backticks: 1, literal: "hello world"}
               ]
             }
           ] = nodes(chunks)
  end

  test "heading with word boundary" do
    chunks = [
      "# Hello ",
      "Coding ",
      "World"
    ]

    assert [
             %Heading{
               level: 1,
               nodes: [
                 %Text{literal: "Hello Coding World"}
               ]
             }
           ] = nodes(chunks)
  end

  test "paragraph with multiple sentences" do
    chunks = [
      "This is ",
      "the first ",
      "sentence. ",
      "This is ",
      "the second."
    ]

    assert [
             %Paragraph{
               nodes: [
                 %MDEx.Text{literal: "This is the first sentence. This is the second."}
               ]
             }
           ] = nodes(chunks)
  end

  test "simple list creation" do
    chunks = [
      "- Item ",
      "One"
    ]

    assert [
             %List{
               nodes: [
                 %ListItem{
                   nodes: [
                     %Paragraph{
                       nodes: [
                         %Text{literal: "Item One"}
                       ]
                     }
                   ]
                 }
               ]
             }
           ] = nodes(chunks)
  end

  test "mixed content with preserved spacing" do
    chunks = [
      "# Title\n\n",
      "Some paragraph ",
      "text here."
    ]

    assert [
             %Heading{nodes: [%Text{literal: "Title"}]},
             %Paragraph{
               nodes: [
                 %Text{literal: "Some paragraph text here."}
               ]
             }
           ] = nodes(chunks)
  end

  test "soft breaks in list items" do
    chunks = [
      "- Item 1\nContinue"
    ]

    assert [
             %List{
               nodes: [
                 %ListItem{
                   nodes: [
                     %Paragraph{
                       nodes: [
                         %Text{literal: "Item 1"},
                         %SoftBreak{},
                         %Text{literal: "Continue"}
                       ]
                     }
                   ]
                 }
               ]
             }
           ] = nodes(chunks)
  end

  test "simple strikethrough" do
    chunks = [
      "~~deleted ",
      "text~~"
    ]

    assert [
             %Paragraph{
               nodes: [
                 %Strikethrough{nodes: [%Text{literal: "deleted text"}]}
               ]
             }
           ] = nodes(chunks, streaming_document(extension: [strikethrough: true]))
  end

  test "simple insert" do
    chunks = [
      "++inserted ",
      "text++"
    ]

    assert [
             %Paragraph{
               nodes: [
                 %MDEx.Insert{nodes: [%Text{literal: "inserted text"}]}
               ]
             }
           ] = nodes(chunks, streaming_document(extension: [insert: true]))
  end

  test "simple highlight" do
    chunks = [
      "==marked ",
      "text=="
    ]

    assert [
             %Paragraph{
               nodes: [
                 %MDEx.Highlight{nodes: [%Text{literal: "marked text"}]}
               ]
             }
           ] = nodes(chunks, streaming_document(extension: [highlight: true]))
  end

  test "incomplete insert across chunks" do
    chunks = [
      "++inserted ",
      "text"
    ]

    assert [
             %Paragraph{
               nodes: [
                 %MDEx.Insert{nodes: [%Text{literal: "inserted text"}]}
               ]
             }
           ] = nodes(chunks, streaming_document(extension: [insert: true]))
  end

  test "incomplete highlight across chunks" do
    chunks = [
      "==marked ",
      "text"
    ]

    assert [
             %Paragraph{
               nodes: [
                 %MDEx.Highlight{nodes: [%Text{literal: "marked text"}]}
               ]
             }
           ] = nodes(chunks, streaming_document(extension: [highlight: true]))
  end

  test "simple subtext" do
    chunks = [
      "-# Some ",
      "Subtext"
    ]

    assert [
             %MDEx.Subtext{
               nodes: [
                 %Text{literal: "Some Subtext"}
               ]
             }
           ] = nodes(chunks, streaming_document(extension: [subtext: true]))
  end

  test "bold emphasis across chunks" do
    chunks = [
      "**strong ",
      "text**"
    ]

    assert [
             %Paragraph{
               nodes: [
                 %Strong{nodes: [%Text{literal: "strong text"}]}
               ]
             }
           ] = nodes(chunks)
  end

  test "collect individual document nodes" do
    chunks = [
      %Heading{level: 1, setext: false, nodes: [%Text{literal: "Title"}]}
    ]

    assert [%Heading{level: 1, nodes: [%Text{literal: "Title"}], setext: false}] = nodes(chunks)
  end

  test "triple emphasis across chunks" do
    chunks = [
      "***bo",
      "th*** text"
    ]

    assert [
             %Paragraph{
               nodes: [
                 %Emph{
                   nodes: [
                     %Strong{
                       nodes: [
                         %Text{literal: "both"}
                       ]
                     }
                   ]
                 },
                 %Text{literal: " text"}
               ]
             }
           ] = nodes(chunks)
  end

  test "mixed emphasis syntax" do
    chunks = [
      "**bo",
      "ld** and *ital",
      "ic*"
    ]

    assert [
             %Paragraph{
               nodes: [
                 %Strong{nodes: [%Text{literal: "bold"}]},
                 %Text{literal: " and "},
                 %Emph{nodes: [%Text{literal: "italic"}]}
               ]
             }
           ] = nodes(chunks)
  end

  test "incomplete link with only text part" do
    chunks = [
      "[CommonMark "
    ]

    assert [
             %MDEx.Paragraph{
               nodes: [
                 %MDEx.Link{nodes: [%MDEx.Text{literal: "CommonMark"}], url: "mdex:incomplete-link", title: ""}
               ]
             }
           ] = nodes(chunks)
  end

  test "incomplete link label crossing newline stays as text" do
    chunks = [
      "[foo\nbar"
    ]

    assert [
             %MDEx.Paragraph{
               nodes: [
                 %Text{literal: "[foo"},
                 %SoftBreak{},
                 %Text{literal: "bar"}
               ]
             }
           ] = nodes(chunks)
  end

  test "incomplete link with incomplete url" do
    chunks = [
      "[CommonMark ",
      "spec](https://commonmark"
    ]

    assert [
             %MDEx.Paragraph{
               nodes: [
                 %MDEx.Link{
                   url: "mdex:incomplete-link",
                   nodes: [%MDEx.Text{literal: "CommonMark spec"}]
                 }
               ]
             }
           ] = nodes(chunks)
  end

  test "link split across chunks" do
    chunks = [
      "[CommonMark ",
      "spec](https://commonmark",
      ".org)"
    ]

    assert [
             %MDEx.Paragraph{
               nodes: [%MDEx.Link{nodes: [%MDEx.Text{literal: "CommonMark spec"}], url: "https://commonmark.org", title: ""}]
             }
           ] = nodes(chunks)
  end

  test "incomplete image" do
    chunks = [
      "![Small ic"
    ]

    assert [
             %MDEx.Paragraph{
               nodes: [
                 %MDEx.Image{
                   nodes: [
                     %MDEx.Text{literal: "Small ic"}
                   ],
                   url: "mdex:incomplete-link",
                   title: ""
                 }
               ]
             }
           ] = nodes(chunks)
  end

  test "image alt text split" do
    chunks = [
      "![Small ic",
      "on](https://example.com/icon.png)"
    ]

    assert [
             %MDEx.Paragraph{
               nodes: [
                 %MDEx.Image{
                   nodes: [
                     %MDEx.Text{literal: "Small icon"}
                   ],
                   url: "https://example.com/icon.png",
                   title: ""
                 }
               ]
             }
           ] = nodes(chunks)
  end

  test "partial link and image URLs never render while streaming" do
    options = [extension: [autolink: true, footnotes: true, wikilinks_title_after_pipe: true]]

    source = """
    ![chart](https://cdn.example.test/q3.png "Q3") and **[report](https://docs.example.test/q3_(final))**.

    [![badge](https://img.example.test/b.svg)](https://ci.example.test) [docs][1] [[Wiki Page]] note[^1]
    and https://example.test/a_b or me@example.test.

    [1]: https://docs.example.test/
    [^1]: The note.
    """

    urls = fn document ->
      for %node{url: url} <- document, node in [MDEx.Link, MDEx.Image, MDEx.WikiLink], do: url
    end

    documents = source |> String.graphemes() |> MDEx.stream(options) |> Enum.map(&elem(&1, 1))
    final_urls = source |> MDEx.parse_document!(options) |> urls.()

    assert documents |> Enum.flat_map(urls) |> Enum.uniq() |> Enum.sort() ==
             Enum.sort(["mdex:incomplete-link" | final_urls])

    for document <- documents, %MDEx.Text{literal: literal} <- document do
      refute literal =~ "incomplete-link"
    end
  end

  test "quoted reference definitions never stream partial link or image URLs" do
    for definition <- [
          "> [a]: https://x.test/a\n",
          "> > [a]: https://x.test/a\n",
          "text\n> [a]: https://x.test/a\n",
          "> text\n> > [a]: https://x.test/a\n",
          "> \t [a]: https://x.test/a\n",
          "> [a]:\n> https://x.test/a\n",
          "> [a]: <https://x.test/a>\n",
          "> [a]: https://x.test/a \"Title\"\n",
          "> [b]: https://b.test\n> \"Café\n> noir\"\n> [a]: https://x.test/a\n",
          "> text\n>\n> [a]: https://x.test/a\n"
        ],
        newline <- ["\n", "\r\n", "\r"],
        final_newline? <- [true, false] do
      definition = if final_newline?, do: definition, else: String.trim_trailing(definition, "\n")
      source = String.replace("[a] ![a]\n\n" <> definition, "\n", newline)
      events = source |> String.graphemes() |> MDEx.stream() |> Enum.to_list()

      urls =
        for {_id, document} <- events,
            %node{url: url} <- document,
            node in [MDEx.Link, MDEx.Image],
            uniq: true,
            do: url

      assert Enum.sort(urls) == ["https://x.test/a", "mdex:incomplete-link"], inspect(source)

      html = events |> Map.new() |> Enum.sort_by(&elem(&1, 0)) |> Enum.map_join("\n", fn {_, doc} -> MDEx.to_html!(doc) end)
      assert html == MDEx.to_html!(source), inspect(source)
    end
  end

  test "only fenced" do
    chunks = [
      "```"
    ]

    assert [
             %CodeBlock{
               info: "",
               literal: ""
             }
           ] = nodes(chunks)
  end

  test "fenced with info" do
    chunks = [
      "```elixir"
    ]

    assert [
             %CodeBlock{
               info: "elixir",
               literal: ""
             }
           ] = nodes(chunks)
  end

  test "fenced code block with incomplete literal" do
    chunks = [
      "```elixir\n",
      "defmodule Demo do"
    ]

    assert [
             %CodeBlock{
               info: "elixir",
               literal: "defmodule Demo do\n"
             }
           ] = nodes(chunks)
  end

  test "fenced code block across chunks" do
    chunks = [
      "```elixir\n",
      "defmodule Demo do\n",
      "  def hello, do: :world\n",
      "end\n",
      "```"
    ]

    assert [
             %CodeBlock{
               info: "elixir",
               literal: "defmodule Demo do\n  def hello, do: :world\nend\n"
             }
           ] = nodes(chunks)
  end

  test "multiple fenced code block across chunks" do
    chunks = [
      "```elixir\n",
      "IO.puts",
      "\n```",
      "\n```",
      "rust\nprint\n",
      "```"
    ]

    assert [
             %CodeBlock{
               info: "elixir",
               literal: "IO.puts\n"
             },
             %CodeBlock{
               info: "rust",
               literal: "print\n"
             }
           ] = nodes(chunks)
  end

  test "incomplete strong at the end" do
    chunks = [
      "# Streaming\n",
      "`Starting ",
      "streaming...`\n\n",
      "## Code Blocks\n\n",
      "**Elixir"
    ]

    assert [
             %MDEx.Heading{nodes: [%MDEx.Text{literal: "Streaming"}], level: 1, setext: false},
             %MDEx.Paragraph{nodes: [%MDEx.Code{num_backticks: 1, literal: "Starting streaming..."}]},
             %MDEx.Heading{nodes: [%MDEx.Text{literal: "Code Blocks"}], level: 2, setext: false},
             %MDEx.Paragraph{nodes: [%MDEx.Strong{nodes: [%MDEx.Text{literal: "Elixir"}]}]}
           ] = nodes(chunks)
  end

  test "incomplete first code block" do
    chunks = [
      "# Streaming\n",
      "`Starting ",
      "streaming...`\n\n",
      "## Code Blocks\n\n",
      "**Elixir",
      "** example:\n",
      "```",
      "elixir\n",
      "defmodule StreamDemo do\n"
    ]

    assert [
             %MDEx.Heading{
               level: 1,
               nodes: [%MDEx.Text{literal: "Streaming"}],
               setext: false
             },
             %MDEx.Paragraph{
               nodes: [%MDEx.Code{num_backticks: 1, literal: "Starting streaming..."}]
             },
             %MDEx.Heading{
               level: 2,
               nodes: [%MDEx.Text{literal: "Code Blocks"}],
               setext: false
             },
             %MDEx.Paragraph{
               nodes: [%MDEx.Strong{nodes: [%MDEx.Text{literal: "Elixir"}]}, %MDEx.Text{literal: " example:"}]
             },
             %MDEx.CodeBlock{
               fence_char: "`",
               fence_length: 3,
               fence_offset: 0,
               fenced: true,
               info: "elixir",
               literal: "defmodule StreamDemo do\n",
               nodes: []
             }
           ] = nodes(chunks)
  end

  test "incomplete second code block" do
    chunks = [
      "# Streaming\n",
      "`Starting ",
      "streaming...`\n\n",
      "## Code Blocks\n\n",
      "**Elixir",
      "** example:\n",
      "```",
      "elixir\n",
      "defmodule StreamDemo do\n",
      "  def stream(chunks), do: @magic\n",
      "end\n",
      "```\n",
      "**Rust** example:\n",
      "```rust\nfn parse_document<'a>"
    ]

    assert [
             %MDEx.Heading{
               level: 1,
               nodes: [%MDEx.Text{literal: "Streaming"}],
               setext: false
             },
             %MDEx.Paragraph{
               nodes: [%MDEx.Code{num_backticks: 1, literal: "Starting streaming..."}]
             },
             %MDEx.Heading{
               level: 2,
               nodes: [%MDEx.Text{literal: "Code Blocks"}],
               setext: false
             },
             %MDEx.Paragraph{
               nodes: [%MDEx.Strong{nodes: [%MDEx.Text{literal: "Elixir"}]}, %MDEx.Text{literal: " example:"}]
             },
             %MDEx.CodeBlock{
               fence_char: "`",
               fence_length: 3,
               fence_offset: 0,
               fenced: true,
               info: "elixir",
               literal: "defmodule StreamDemo do\n  def stream(chunks), do: @magic\nend\n",
               nodes: []
             },
             %MDEx.Paragraph{
               nodes: [%MDEx.Strong{nodes: [%MDEx.Text{literal: "Rust"}]}, %MDEx.Text{literal: " example:"}]
             },
             %MDEx.CodeBlock{
               fence_char: "`",
               fence_length: 3,
               fence_offset: 0,
               fenced: true,
               info: "rust",
               literal: "fn parse_document<'a>\n",
               nodes: []
             }
           ] = nodes(chunks)
  end

  test "table header" do
    chunks = ["| Lang | Version |\n"]

    assert [
             %MDEx.Table{
               nodes: [
                 %MDEx.TableRow{
                   nodes: [
                     %MDEx.TableCell{nodes: [%MDEx.Text{literal: "Lang"}]},
                     %MDEx.TableCell{nodes: [%MDEx.Text{literal: "Version"}]}
                   ],
                   header: true
                 }
               ],
               alignments: [:none, :none],
               num_columns: 2,
               num_rows: 1,
               num_nonempty_cells: 2
             }
           ] = nodes(chunks, streaming_document(extension: [table: true]))
  end

  test "table with incomplete header separator" do
    chunks = [
      "| Lang | Version |\n",
      "| ---- | -------"
    ]

    assert [
             %MDEx.Table{
               nodes: [
                 %MDEx.TableRow{
                   nodes: [
                     %MDEx.TableCell{nodes: [%MDEx.Text{literal: "Lang"}]},
                     %MDEx.TableCell{nodes: [%MDEx.Text{literal: "Version"}]}
                   ],
                   header: true
                 }
               ],
               alignments: [:none, :none],
               num_columns: 2,
               num_rows: 1,
               num_nonempty_cells: 2
             }
           ] = nodes(chunks, streaming_document(extension: [table: true]))
  end

  test "table with incomplete row" do
    chunks = [
      "| Lang | Version |\n",
      "| ---- | ------- |\n",
      "| Elixir"
    ]

    assert [
             %MDEx.Table{
               nodes: [
                 %MDEx.TableRow{
                   nodes: [
                     %MDEx.TableCell{nodes: [%MDEx.Text{literal: "Lang"}]},
                     %MDEx.TableCell{nodes: [%MDEx.Text{literal: "Version"}]}
                   ],
                   header: true
                 },
                 %MDEx.TableRow{
                   nodes: [
                     %MDEx.TableCell{nodes: [%MDEx.Text{literal: "Elixir"}]},
                     %MDEx.TableCell{nodes: []}
                   ],
                   header: false
                 }
               ],
               alignments: [:none, :none],
               num_columns: 2,
               num_rows: 2,
               num_nonempty_cells: 3
             }
           ] = nodes(chunks, streaming_document(extension: [table: true]))
  end

  # FIXME
  # test "emoji" do
  #   chunks = [
  #     "# Emoji :r\n",
  #     "ocket: `:r\n",
  #     "ocket:`\n\n",
  #     ":smile:"
  #   ]
  #
  #   assert [
  #            %MDEx.Heading{
  #              nodes: [
  #                %MDEx.Text{literal: "Emoji "},
  #                %MDEx.ShortCode{code: "rocket", emoji: "🚀"},
  #                %MDEx.Text{literal: " "},
  #                %MDEx.Code{num_backticks: 1, literal: ":rocket:"}
  #              ],
  #              level: 1,
  #              setext: false
  #            },
  #            %MDEx.Paragraph{nodes: [%MDEx.ShortCode{code: "smile", emoji: "😄"}]}
  #          ] = Enum.reduce(chunks, MDEx.new(extension: [shortcodes: true]), fn chunk, doc -> Enum.into([chunk], doc) end).nodes
  # end

  test "task list with formatting" do
    chunks = [
      "- [x] **Phase ",
      "1:** Setup\n",
      "- [ ] Testing"
    ]

    options = [
      extension: [tasklist: true],
      parse: [relaxed_tasklist_matching: true]
    ]

    assert [
             %List{
               nodes: [
                 %MDEx.TaskItem{
                   checked: true,
                   nodes: [
                     %Paragraph{
                       nodes: [
                         %Strong{
                           nodes: [
                             %Text{literal: "Phase 1:"}
                           ]
                         },
                         %Text{literal: " Setup"}
                       ]
                     }
                   ]
                 },
                 %MDEx.TaskItem{
                   checked: false,
                   nodes: [
                     %Paragraph{
                       nodes: [
                         %Text{literal: "Testing"}
                       ]
                     }
                   ]
                 }
               ]
             }
           ] = nodes(chunks, streaming_document(options))
  end

  test "task list retains emphasis across chunks" do
    options = [
      extension: [tasklist: true],
      parse: [relaxed_tasklist_matching: true]
    ]

    chunks = [
      "- [x] Collect *n",
      "odes*\n"
    ]

    assert [
             %MDEx.List{
               bullet_char: "-",
               delimiter: :period,
               is_task_list: true,
               list_type: :bullet,
               marker_offset: 0,
               nodes: [
                 %MDEx.TaskItem{
                   nodes: [
                     %MDEx.Paragraph{
                       nodes: [
                         %MDEx.Text{literal: "Collect "},
                         %MDEx.Emph{nodes: [%MDEx.Text{literal: "nodes"}]}
                       ]
                     }
                   ],
                   checked: true,
                   marker: "x"
                 }
               ],
               padding: 2,
               start: 1,
               tight: true
             }
           ] =
             nodes(chunks, streaming_document(options))
  end

  test "nested blockquotes with formatting" do
    chunks = [
      "> **Important No",
      "te**: This is important\n",
      "> \n",
      "> > Nested quote"
    ]

    assert [
             %MDEx.BlockQuote{
               nodes: [
                 %MDEx.Paragraph{
                   nodes: [
                     %MDEx.Strong{nodes: [%MDEx.Text{literal: "Important Note"}]},
                     %MDEx.Text{literal: ": This is important"}
                   ]
                 },
                 %MDEx.BlockQuote{nodes: [%MDEx.Paragraph{nodes: [%MDEx.Text{literal: "Nested quote"}]}]}
               ]
             }
           ] = nodes(chunks)
  end

  test "autolink detection across chunks" do
    chunks = [
      "Visit https://common",
      "mark.org for specs"
    ]

    assert [
             %Paragraph{
               nodes: [
                 %Text{literal: "Visit "},
                 %MDEx.Link{
                   url: "https://commonmark.org",
                   nodes: [%Text{literal: "https://commonmark.org"}]
                 },
                 %Text{literal: " for specs"}
               ]
             }
           ] = nodes(chunks, streaming_document(extension: [autolink: true]))
  end

  test "line breaks with trailing spaces" do
    chunks = [
      "First line  \n",
      "Second line"
    ]

    assert [
             %MDEx.Paragraph{
               nodes: [
                 %MDEx.Text{literal: "First line"},
                 %MDEx.LineBreak{},
                 %MDEx.Text{literal: "Second line"}
               ]
             }
           ] = nodes(chunks)
  end

  test "escaped characters across chunks" do
    chunks = [
      "\\*not ital",
      "ic\\*"
    ]

    assert [
             %MDEx.Paragraph{nodes: [%MDEx.Text{literal: "*not italic*"}]}
           ] = nodes(chunks)
  end

  test "complex nested list with code" do
    chunks = [
      "1. **Setup:**\n",
      "   ```bash\n",
      "   mix deps.get\n",
      "   ```\n",
      "2. Run tests"
    ]

    assert [
             %MDEx.List{
               nodes: [
                 %MDEx.ListItem{
                   nodes: [
                     %MDEx.Paragraph{nodes: [%MDEx.Strong{nodes: [%MDEx.Text{literal: "Setup:"}]}]},
                     %MDEx.CodeBlock{
                       nodes: [],
                       fenced: true,
                       fence_char: "`",
                       fence_length: 3,
                       fence_offset: 0,
                       info: "bash",
                       literal: "mix deps.get\n"
                     }
                   ],
                   list_type: :ordered,
                   marker_offset: 0,
                   padding: 3,
                   start: 1,
                   delimiter: :period,
                   bullet_char: "",
                   tight: false,
                   is_task_list: false
                 },
                 %MDEx.ListItem{
                   nodes: [%MDEx.Paragraph{nodes: [%MDEx.Text{literal: "Run tests"}]}],
                   list_type: :ordered,
                   marker_offset: 0,
                   padding: 3,
                   start: 2,
                   delimiter: :period,
                   bullet_char: "",
                   tight: false,
                   is_task_list: false
                 }
               ],
               list_type: :ordered,
               marker_offset: 0,
               padding: 3,
               start: 1,
               delimiter: :period,
               bullet_char: "",
               tight: true,
               is_task_list: false
             }
           ] = nodes(chunks)
  end

  describe "space-flanked asterisk (not emphasis)" do
    test "arithmetic expression with * stays unchanged" do
      chunks = ["5 * 0 = ?"]

      assert [
               %Paragraph{nodes: [%Text{literal: "5 * 0 = ?"}]}
             ] = nodes(chunks)
    end

    test "multiple space-flanked * stays unchanged" do
      chunks = ["2 * 3 ", "* 4"]

      assert [
               %Paragraph{nodes: [%Text{literal: "2 * 3 * 4"}]}
             ] = nodes(chunks)
    end
  end

  describe "incomplete HTML tag stripping" do
    test "incomplete tag at end is stripped" do
      chunks = ["Hello <div"]

      assert [
               %Paragraph{nodes: [%Text{literal: "Hello"}]}
             ] = nodes(chunks)
    end

    test "complete tag is preserved" do
      chunks = ["<br> hello"]

      assert [
               %Paragraph{nodes: [%MDEx.HtmlInline{literal: "<br>"}, %Text{literal: " hello"}]}
             ] = nodes(chunks)
    end
  end

  describe "proper nesting order for multiple unclosed markers" do
    test "**bold _under closes inner first" do
      chunks = ["**bold _under"]

      assert [
               %Paragraph{
                 nodes: [
                   %Strong{nodes: [%Text{literal: "bold "}, %Emph{nodes: [%Text{literal: "under"}]}]}
                 ]
               }
             ] = nodes(chunks)
    end
  end

  describe "multi-flush streaming (run between chunks)" do
    # These tests exercise the fragment_state persistence across
    # multiple run() calls, unlike the nodes() helper which buffers
    # all chunks and flushes once.

    defp multi_flush_nodes(chunks, document) do
      Enum.reduce(chunks, document, fn chunk, doc ->
        Enum.into([chunk], doc)
        |> MDEx.Document.run()
      end)
      |> Map.get(:nodes)
    end

    test "fragment state tracks unclosed token across flushes" do
      doc = streaming_document()

      # First flush: ** opens bold, FragmentParser completes it
      doc = Enum.into(["**bold "], doc) |> MDEx.Document.run()
      state = MDEx.Document.get_private(doc, :fragment_state)
      assert %MDEx.FragmentParser.State{last_unclosed_token: "**"} = state
    end

    test "complete link then more text across flushes" do
      assert [
               %Paragraph{nodes: nodes}
             ] =
               multi_flush_nodes(
                 ["[click](https://example.com) ", "more text"],
                 streaming_document()
               )

      assert %MDEx.Link{url: "https://example.com"} = hd(nodes)
    end

    test "code block complete in single flush then text" do
      assert [
               %CodeBlock{literal: "hello\n"},
               %Paragraph{nodes: [%Text{literal: "after"}]}
             ] =
               multi_flush_nodes(
                 ["```\nhello\n```\n", "after"],
                 streaming_document()
               )
    end

    test "plain text across multiple flushes" do
      assert [
               %Paragraph{nodes: nodes}
             ] =
               multi_flush_nodes(
                 ["Hello ", "world ", "!"],
                 streaming_document()
               )

      text =
        Enum.map_join(nodes, "", fn
          %Text{literal: t} -> t
          %SoftBreak{} -> " "
        end)

      assert text =~ "Hello"
      assert text =~ "world"
    end

    test "continues trailing html block without injecting a newline" do
      assert [
               %HtmlBlock{literal: "<div>foobar</div>"}
             ] =
               multi_flush_nodes(
                 ["<div>foo", "bar</div>"],
                 streaming_document()
               )
    end

    test "preserves incomplete html across multiple flushes" do
      assert [
               %HtmlBlock{literal: "<div>foo</div>"}
             ] =
               multi_flush_nodes(
                 ["<div", ">foo<", "/div>"],
                 streaming_document()
               )
    end

    test "continues trailing title" do
      assert [
               %Heading{nodes: [%Text{literal: "Title"}]}
             ] =
               multi_flush_nodes(
                 ["# Tit", "le"],
                 streaming_document()
               )
    end
  end

  test "deprecates the MDEx.new streaming option while preserving compatibility" do
    warning =
      capture_io(:stderr, fn ->
        document = MDEx.new(streaming: true) |> Document.put_markdown("**partial")
        assert MDEx.to_html!(document) == "<p><strong>partial</strong></p>"
      end)

    assert warning =~ "the :streaming option is deprecated"
    assert warning =~ ":auto_close"
  end

  test "auto_close is on by default and can be turned off" do
    assert [{0, ~s(<p>a <a href="mdex:incomplete-link">x</a></p>)}, {0, "<p>a [x](htt</p>"}] =
             ["a [x](htt"] |> MDEx.stream() |> Enum.map(fn {id, doc} -> {id, MDEx.to_html!(doc)} end)

    assert [{0, "<p>a [x](htt</p>"}] =
             ["a [x](htt"]
             |> MDEx.stream(auto_close: false)
             |> Enum.map(fn {id, doc} -> {id, MDEx.to_html!(doc)} end)
  end

  test "auto_close validates completion policies" do
    for auto_close <- [nil, "no", [:text], [unknown: :text], [links: :other], [images: {:placeholder, 123}]] do
      assert_raise NimbleOptions.ValidationError, ~r/:auto_close option/, fn ->
        MDEx.to_html!("a [x](htt", auto_close: auto_close)
      end

      assert_raise NimbleOptions.ValidationError, ~r/:auto_close option/, fn ->
        ["a [x](htt"] |> MDEx.stream(auto_close: auto_close) |> Enum.to_list()
      end
    end
  end

  test "auto_close is off by default outside streaming" do
    assert MDEx.to_html!("a [x](htt") == "<p>a [x](htt</p>"
    assert MDEx.to_html!("a [x](htt", auto_close: true) == ~s(<p>a <a href="mdex:incomplete-link">x</a></p>)
  end

  test "auto_close policies apply before parsing, independently for links and images" do
    options = [auto_close: [links: :text, images: {:placeholder, "/pending.svg"}]]

    for source <- ["[**docs", "[**docs**]", "[**docs**](https://exa", "[**docs**][ref"] do
      assert MDEx.to_html!(source, options) == "<p><strong>docs</strong></p>"
    end

    assert MDEx.to_html!("[![badge](https://img", options) == ~s(<p><img src="/pending.svg" alt="badge" /></p>)

    assert MDEx.to_html!("[![badge](https://img", auto_close: [links: {:placeholder, "app:pending"}, images: :text]) ==
             ~s(<p><a href="app:pending">badge</a></p>)

    assert MDEx.to_html!("![chart](https://cdn.exa", auto_close: [images: :text]) == "<p>chart</p>"
    assert MDEx.to_html!("![chart](https://cdn.exa", auto_close: [links: :text]) =~ ~s(src="mdex:incomplete-link")
    assert MDEx.to_html!("[docs](https://exa", auto_close: []) == MDEx.to_html!("[docs](https://exa", auto_close: true)
    assert MDEx.to_html!("[docs](https://exa", auto_close: [links: :placeholder]) =~ ~s(href="mdex:incomplete-link")

    for source <- ["[docs](https://example.test)", ~s([docs](https://example.test "tit)] do
      assert MDEx.to_html!(source, options) == ~s(<p><a href="https://example.test">docs</a></p>)
    end
  end

  test "text completion keeps label block markers literal without losing inline formatting" do
    for {label, html} <- [
          {"1. Introduction", "1. Introduction"},
          {"2) Introduction", "2) Introduction"},
          {"# Title", "# Title"},
          {"> note", "&gt; note"},
          {"- note", "- note"},
          {"+ note", "+ note"},
          {"* note", "* note"},
          {"---", "---"},
          {"===", "==="},
          {"    code", "    code"},
          {"\t\tcode", "\t\tcode"},
          {"~~~", "~~~"},
          {"~~~ x", "~~~ x"},
          {"~~~x~~~", "~~~x~~~"},
          {"```code```", "<code>code</code>"},
          {"\\# Title", "# Title"},
          {"\\* note", "* note"},
          {"*bold*", "<em>bold</em>"},
          {"#tag", "#tag"},
          {"-text", "-text"}
        ],
        {prefix, before, after_label} <- [
          {"", "<p>", "</p>"},
          {"See ", "<p>See ", "</p>"},
          {"- ", "<ul>\n<li>", "</li>\n</ul>"},
          {"2. ", "<ol start=\"2\">\n<li>", "</li>\n</ol>"}
        ],
        opener <- ["[", "!["],
        ending <- ["", "](htt"] do
      source = prefix <> opener <> label <> ending
      assert MDEx.to_html!(source, auto_close: [links: :text, images: :text]) == before <> html <> after_label
    end
  end

  test "text completion protects newly exposed first and last lines, not middle lines" do
    options = [auto_close: [links: :text, images: :text], extension: [table: true]]

    for opener <- ["[", "!["], marker <- ["---", "-", "=", "===", "***", "* * *", "___", "- - -"] do
      assert MDEx.to_html!(opener <> "note\n" <> marker <> "](p", options) == "<p>note\n#{marker}</p>"
    end

    for opener <- ["[", "!["] do
      assert MDEx.to_html!(opener <> "a | b\n|-|-|](p", options) == "<p>a | b\n|-|-|</p>"
      assert MDEx.to_html!("a | b\n" <> opener <> "|-|-|\nmore](p", options) == "<p>a | b\n|-|-|\nmore</p>"
      assert MDEx.to_html!("text\n" <> opener <> "===", options) == "<p>text\n===</p>"
      assert MDEx.to_html!(opener <> "note\n# Heading\nend](p", options) == "<p>note</p>\n<h1>Heading</h1>\n<p>end</p>"
    end
  end

  test "text completion escapes unfinished HTML block openers but preserves complete inline HTML" do
    for opener <- ["[", "!["], unsafe <- [false, true], label <- ["<!-- c", "<?pi", "<!DOCTYPE html"], ending <- ["", "](p"] do
      options = [auto_close: [links: :text, images: :text], render: [unsafe: unsafe]]
      assert MDEx.to_html!(opener <> label <> ending, options) == "<p>&lt;#{String.trim_leading(label, "<")}</p>"
    end

    assert MDEx.to_html!("[<!-- c -->](p", auto_close: [links: :text], render: [unsafe: true]) == "<!-- c -->"
    assert MDEx.to_html!("[<em>label</em>](p", auto_close: [links: :text], render: [unsafe: true]) == "<p><em>label</em></p>"
  end

  test "completion policies are shared by renderers and streaming previews, not EOF" do
    require MDEx
    options = [auto_close: [links: :text, images: :text]]
    source = "[**docs**](https://exa"
    document = MDEx.parse_document!(source, options)

    assert MDEx.to_html!(document) == "<p><strong>docs</strong></p>"
    assert MDEx.to_slack!(source, options) == "*docs*\n"
    assert MDEx.to_markdown!(document) == "**docs**"
    assert MDEx.to_xml!(source, options) == MDEx.to_xml!(document)
    refute MDEx.to_xml!(source, options) =~ "<link"
    refute MDEx.to_json!(source, options) =~ "MDEx.Link"
    assert MDEx.to_delta!(source, options) == MDEx.to_delta!("**docs**")
    assert source |> MDEx.to_heex!(options) |> MDEx.to_html!() == "<p><strong>docs</strong></p>"

    assert [{0, "<p><strong>docs</strong></p>"}, {0, final}] =
             [source] |> MDEx.stream(options) |> Enum.map(fn {id, doc} -> {id, MDEx.to_html!(doc)} end)

    assert final == MDEx.to_html!(source)

    events = [source, "mple.test)"] |> MDEx.stream(options) |> Enum.to_list()

    assert events |> Elixir.List.last() |> elem(1) |> MDEx.to_html!() ==
             ~s(<p><a href="https://example.test"><strong>docs</strong></a></p>)
  end

  test "link completion policies cover wikilinks and bare autolinks" do
    for {extension, source} <- [
          {:wikilinks_title_after_pipe, "[[Page|docs"},
          {:wikilinks_title_before_pipe, "[[docs|Page"}
        ] do
      assert MDEx.to_html!(source, extension: [{extension, true}], auto_close: [links: :text]) == "<p>docs</p>"

      assert MDEx.to_html!(source, extension: [{extension, true}], auto_close: [links: {:placeholder, "/pending"}]) ==
               ~s(<p><a href="/pending" data-wikilink="true">docs</a></p>)
    end

    for source <- ["https://example.test", "www.example.test", "user@example.test"] do
      assert MDEx.to_html!(source, extension: [autolink: true], auto_close: [links: :text]) == "<p>#{source}</p>"

      assert MDEx.to_html!(source, extension: [autolink: true], auto_close: [links: {:placeholder, "/pending"}]) ==
               ~s(<p><a href="/pending">#{source}</a></p>)
    end
  end

  test "custom placeholder destinations cannot inject Markdown or HTML" do
    url = "/a b(1)[2]|x\\y<>\n?x=&copy;&q=\"hi\""
    expected = "/a%20b%281%29%5B2%5D%7Cx%5Cy%3C%3E%0A?x=&copy;&q=\"hi\""

    for {source, node_type, extensions} <- [
          {"[docs](htt", MDEx.Link, []},
          {"![docs](htt", MDEx.Image, []},
          {"[[Page|docs", MDEx.WikiLink, [wikilinks_title_after_pipe: true]},
          {"[[docs|Page", MDEx.WikiLink, [wikilinks_title_before_pipe: true]}
        ] do
      options = [auto_close: [links: {:placeholder, url}, images: {:placeholder, url}], extension: extensions]
      assert %Document{nodes: [%Paragraph{nodes: [node]}]} = MDEx.parse_document!(source, options)
      assert node.__struct__ == node_type
      assert node.url == expected
      html = MDEx.to_html!(source, options)
      assert html =~ "&amp;copy;"
      assert html =~ "%22hi%22"
      refute html =~ "<script"
    end
  end

  test "auto_close preserves bullet list markers" do
    for marker <- ["*", "-", "+"], ending <- ["", "\n", "\r\n"] do
      assert MDEx.to_html!("#{marker} one#{ending}", auto_close: true) == "<ul>\n<li>one</li>\n</ul>"
    end
  end

  test "auto_close preserves task list checkboxes" do
    options = [extension: [tasklist: true]]

    for marker <- ["*", "-", "+"], checkbox <- ["[x]", "[X]", "[ ]"], ending <- ["", "\n"] do
      markdown = "#{marker} #{checkbox}#{ending}"
      html = MDEx.to_html!(markdown, [auto_close: true] ++ options)

      assert html == MDEx.to_html!(markdown, options)
      assert html =~ ~s(type="checkbox")
    end
  end

  test "asterisk list stream updates do not append emphasis markers" do
    events =
      ["* o", "ne", "\n* tw", "o"]
      |> MDEx.stream()
      |> Enum.map(fn {id, document} -> {id, MDEx.to_html!(document)} end)

    assert events == [
             {0, "<ul>\n<li>o</li>\n</ul>"},
             {0, "<ul>\n<li>one</li>\n</ul>"},
             {0, "<ul>\n<li>one</li>\n<li>tw</li>\n</ul>"},
             {0, "<ul>\n<li>one</li>\n<li>two</li>\n</ul>"}
           ]
  end

  test "asterisk task list stream updates preserve checkboxes" do
    options = [extension: [tasklist: true]]
    chunks = ["* [x]", " done", "\n* [ ]", " todo"]

    events =
      chunks
      |> MDEx.stream(options)
      |> Enum.map(fn {id, document} -> {id, MDEx.to_html!(document)} end)

    expected =
      chunks
      |> Enum.scan(&(&2 <> &1))
      |> Enum.map(&{0, MDEx.to_html!(&1, options)})

    assert events == expected
  end

  test "auto_close applies to every renderer that accepts Markdown" do
    source = "a [x](htt"

    assert MDEx.to_html!(source, auto_close: true) =~ ~s(<a href="mdex:incomplete-link">)
    assert MDEx.to_json!(source, auto_close: true) =~ "MDEx.Link"
    assert [_, %{"attributes" => %{"link" => "mdex:incomplete-link"}} | _] = MDEx.to_delta!(source, auto_close: true)

    assert [%MDEx.Paragraph{nodes: [_, %MDEx.Link{url: "mdex:incomplete-link"}]}] =
             MDEx.parse_document!(source, auto_close: true).nodes

    # to_xml/2 renders a binary natively instead of running the document
    # pipeline, so it needs the source completed before the native call.
    xml = MDEx.to_xml!(source, auto_close: true)
    assert xml =~ "<link"
    assert xml == MDEx.new(markdown: source, auto_close: true) |> MDEx.to_xml!()
    refute MDEx.to_xml!(source) =~ "<link"
  end

  test "auto_close holds back a trailing < in every renderer" do
    source = "1 <"

    assert MDEx.to_html!(source, auto_close: true) == MDEx.to_html!("1")
    assert MDEx.to_xml!(source, auto_close: true) == MDEx.to_xml!("1")
    assert MDEx.to_xml!(source, auto_close: true) == MDEx.new(markdown: source, auto_close: true) |> MDEx.to_xml!()
  end

  test "returns a native lazy Stream" do
    parent = self()

    chunks =
      Stream.resource(
        fn ->
          send(parent, :started)
          ["# One", "\n\nTwo"]
        end,
        fn
          [chunk | rest] -> {[chunk], rest}
          [] -> {:halt, []}
        end,
        fn _state -> send(parent, :closed) end
      )

    stream = MDEx.stream(chunks)

    assert %Stream{} = stream
    refute_received :started

    assert [{0, %Document{}}] = Enum.take(stream, 1)
    assert_received :started
    assert_received :closed
  end

  test "does not emit an unchanged open chunk at EOF" do
    events =
      ["# Hel", "lo\n\nNow **wri", "ting**"]
      |> MDEx.stream()
      |> Enum.map(fn {id, document} -> {id, MDEx.to_html!(document)} end)

    assert events == [
             {0, "<h1>Hel</h1>"},
             {0, "<h1>Hello</h1>"},
             {1, "<p>Now <strong>wri</strong></p>"},
             {1, "<p>Now <strong>writing</strong></p>"}
           ]
  end

  test "emits the open chunk at EOF when removing fragment completion changes its AST" do
    events =
      ["**partial"]
      |> MDEx.stream()
      |> Enum.map(fn {id, document} -> {id, MDEx.to_html!(document)} end)

    assert events == [
             {0, "<p><strong>partial</strong></p>"},
             {0, "<p>**partial</p>"}
           ]
  end

  test "emits no chunks for empty input" do
    assert [] = Enum.to_list(MDEx.stream([]))
    assert [] = Enum.to_list(MDEx.stream([""]))
  end

  test "buffers UTF-8 code points divided across chunks" do
    events = MDEx.stream(["ol", <<0xC3>>, <<0xA1>>, "\n\n# Next"])

    assert final_html(events) == MDEx.to_html!("olá\n\n# Next")
  end

  test "raises lazily for incomplete or invalid UTF-8" do
    incomplete = MDEx.stream(["ol", <<0xC3>>])
    invalid = MDEx.stream([<<0xFF>>])

    assert %Stream{} = incomplete

    assert_raise ArgumentError, ~r/end-of-input with incomplete UTF-8/, fn ->
      Enum.to_list(incomplete)
    end

    assert_raise ArgumentError, ~r/received invalid UTF-8/, fn ->
      Enum.to_list(invalid)
    end
  end

  test "raises lazily when the source emits a non-binary" do
    stream = MDEx.stream(["valid", :not_a_binary])

    assert_raise ArgumentError, ~r/expected a binary chunk/, fn ->
      Enum.to_list(stream)
    end
  end

  test "can be enumerated again when its source is repeatable" do
    stream = MDEx.stream(["# One\n\n", "Two"])

    assert Enum.map(stream, &elem(&1, 0)) == Enum.map(stream, &elem(&1, 0))
    assert final_html(stream) == MDEx.to_html!("# One\n\nTwo")
  end

  test "stops requesting upstream chunks when downstream halts" do
    parent = self()

    chunks =
      Stream.resource(
        fn -> 0 end,
        fn
          0 ->
            {["**fir"], 1}

          1 ->
            send(parent, :requested_unseen_chunk)
            {["st**"], 2}

          2 ->
            {:halt, 2}
        end,
        fn _state -> send(parent, :source_closed) end
      )

    assert [{0, document}] = chunks |> MDEx.stream() |> Enum.take(1)
    assert MDEx.to_html!(document) == "<p><strong>fir</strong></p>"
    refute_received :requested_unseen_chunk
    assert_received :source_closed
  end

  test "propagates upstream failures and closes the source" do
    parent = self()

    chunks =
      Stream.resource(
        fn -> 0 end,
        fn
          0 -> {["# Started"], 1}
          1 -> raise "upstream failed"
        end,
        fn _state -> send(parent, :source_closed) end
      )

    assert_raise RuntimeError, "upstream failed", fn ->
      chunks |> MDEx.stream() |> Enum.to_list()
    end

    assert_received :source_closed
  end

  test "applies parser options and preserves final rendering across chunk boundaries" do
    options = [extension: [strikethrough: true, table: true, tasklist: true]]

    markdown = """
    # Status

    - [x] ~~prototype~~ Stream

    | API | Value |
    | --- | --- |
    | input | Enumerable |
    """

    chunks = ["# Sta", "tus\n\n- [x] ~~proto", "type~~ Stream\n\n| API |", " Value |\n| --- | --- |\n| input | Enumerable |\n"]

    events = MDEx.stream(chunks, options)

    assert final_html(events) == MDEx.to_html!(markdown, options)
    assert Enum.all?(events, fn {_id, document} -> document.buffer == [] end)
  end

  test "matches the final put_markdown document for document-wide constructs" do
    options = [extension: [table: true]]

    cases = [
      ["- one\n\n", "- two\n\n"],
      ["~~~~\nalpha\n\n", "beta\n~~~~\n"],
      ["Read [the docs].\n\nNext paragraph.\n\n", "[the docs]: https://example.com\n"],
      ["| Name | Value |\n| --- | --- |\n|", " mdex | Stream |\n"]
    ]

    for chunks <- cases do
      document =
        Enum.reduce(chunks, MDEx.new(options), fn chunk, document ->
          Document.put_markdown(document, chunk)
        end)
        |> Document.run()

      assert final_html(MDEx.stream(chunks, options)) == MDEx.to_html!(document)
    end
  end

  test "derives blank block boundaries from parser source positions" do
    for separator <- ["\n\n", "\n \t\n", "\r\n\r\n", "\r\n \t\r\n"] do
      events = Enum.to_list(MDEx.stream(["First#{separator}Second"]))

      assert [{0, first}, {1, second}] = events
      assert MDEx.to_html!(first) == "<p>First</p>"
      assert MDEx.to_html!(second) == "<p>Second</p>"
      refute Enum.any?(events, fn {_id, document} -> Keyword.has_key?(document.options, :streaming) end)
    end

    assert [{0, joined}] = Enum.to_list(MDEx.stream(["First\nSecond"]))
    assert MDEx.to_html!(joined) == "<p>First\nSecond</p>"
  end

  test "advances past adjacent blocks when a later stable boundary exists" do
    events = Enum.to_list(MDEx.stream(["# Title\n```elixir\none\n```\n\nNext"]))

    assert [{0, title_and_code}, {1, next}] = events
    assert [%Heading{}, %CodeBlock{}] = title_and_code.nodes
    assert MDEx.to_html!(next) == "<p>Next</p>"
  end

  test "keeps a raw HTML container in one keyed document" do
    chunks = ["<div>\nfirst\n\n", "**second**\n\n", "</div>\n\nAfter"]
    events = Enum.to_list(MDEx.stream(chunks, render: [unsafe: true]))

    assert [
             {0, opening},
             {0, inside},
             {0, complete},
             {1, following}
           ] = events

    assert [%HtmlBlock{}] = opening.nodes
    assert [%HtmlBlock{}, %Paragraph{}] = inside.nodes
    assert [%HtmlBlock{}, %Paragraph{}, %HtmlBlock{}] = complete.nodes
    assert MDEx.to_html!(complete) == "<div>\nfirst\n<p><strong>second</strong></p>\n</div>"
    assert MDEx.to_html!(following) == "<p>After</p>"
    assert final_html(events) == MDEx.to_html!(Enum.join(chunks), render: [unsafe: true])
  end

  test "keeps raw inline HTML across paragraphs in one keyed document" do
    chunks = [
      "Before\n\nOne <span data-label=\">\">first\n\n",
      "second</span><br>\n\nAfter"
    ]

    events = Enum.to_list(MDEx.stream(chunks, render: [unsafe: true]))

    assert [
             {0, before},
             {1, opening},
             {1, complete},
             {2, following}
           ] = events

    assert MDEx.to_html!(before) == "<p>Before</p>"
    assert [%Paragraph{}] = opening.nodes
    assert [%Paragraph{}, %Paragraph{}] = complete.nodes
    assert MDEx.to_html!(following) == "<p>After</p>"
    assert final_html(events) == MDEx.to_html!(Enum.join(chunks), render: [unsafe: true])
  end

  test "re-emits an earlier id when document-wide syntax changes its AST" do
    reference_events =
      Enum.to_list(
        MDEx.stream([
          "Read [the docs].\n\nAnother paragraph.\n\nTail.\n\n",
          "[the docs]: https://example.com\n"
        ])
      )

    assert [{0, unresolved}, {1, tail}, {0, linked}] = reference_events
    assert MDEx.to_html!(unresolved) =~ "<p>Read [the docs].</p>"
    assert MDEx.to_html!(linked) =~ ~s(<a href="https://example.com">the docs</a>)
    assert MDEx.to_html!(tail) == "<p>Tail.</p>"

    ids = Enum.map(reference_events, &elem(&1, 0))
    assert ids == [0, 1, 0]
  end

  test "preserves a late footnote definition across keyed documents" do
    chunks = [
      "Fact.[^note]\n\nAnother paragraph.\n\n",
      "[^note]: More context.\n"
    ]

    options = [extension: [footnotes: true]]
    events = Enum.to_list(MDEx.stream(chunks, options))

    assert Enum.count(events, fn {id, _document} -> id == 0 end) == 2
    assert final_html(events) == MDEx.to_html!(Enum.join(chunks), options)
    assert final_html(events) =~ ~s(<section class="footnotes")
  end

  test "does not treat task items as link references" do
    task_events =
      Enum.to_list(MDEx.stream(["- [x] done\n\nNext"], extension: [tasklist: true]))

    assert [{0, task}, {1, next}] = task_events
    assert MDEx.to_html!(task) =~ ~s(type="checkbox" checked="")
    assert MDEx.to_html!(next) == "<p>Next</p>"
  end

  test "parses the cumulative source once per input chunk and once at EOF" do
    source = "First **bold**\n\nSecond `code`\n\n- Third\n  - nested **strong**"

    {calls, events} =
      trace_parser_calls(fn ->
        Enum.to_list(MDEx.stream([source]))
      end)

    assert calls == [:parse_document, :parse_document]
    assert [{0, stable}, {1, final}] = events
    assert stable.nodes == MDEx.parse_document!("First **bold**\n\nSecond `code`\n\n").nodes
    assert MDEx.to_html!(final) == MDEx.to_html!("- Third\n  - nested **strong**")
    assert [%MDEx.List{sourcepos: %{start: {5, 1}}}] = final.nodes
  end

  test "allows each streamed AST to be changed before rendering" do
    chunks = [
      "Intro [site](https://example.com/a",
      ").\n\nRead [the docs].\n\n",
      "[the docs]: https://example.com/docs\n"
    ]

    rewrite_links = fn document ->
      Document.update_nodes(document, MDEx.Link, fn link ->
        %{link | url: "https://proxy.test/?target=" <> URI.encode_www_form(link.url)}
      end)
    end

    transformed_events =
      chunks
      |> MDEx.stream()
      |> Enum.map(fn {id, document} -> {id, rewrite_links.(document)} end)

    expected =
      chunks
      |> Enum.join()
      |> MDEx.parse_document!()
      |> rewrite_links.()
      |> MDEx.to_html!()

    assert final_html(transformed_events) == expected

    assert Enum.any?(transformed_events, fn {_id, document} ->
             MDEx.to_html!(document) =~ "https://proxy.test/?target=https%3A%2F%2Fexample.com%2Fdocs"
           end)
  end

  test "runs document plugins on reused stable and open ASTs" do
    rewrite_links = fn document ->
      Document.append_steps(document,
        rewrite_links: fn document ->
          Document.update_nodes(document, MDEx.Link, fn link ->
            %{link | url: "https://proxy.test/?target=" <> URI.encode_www_form(link.url)}
          end)
        end
      )
    end

    events =
      Enum.to_list(
        MDEx.stream(
          ["[one](https://example.com/one)\n\n[two](https://example.com/two)"],
          plugins: [rewrite_links]
        )
      )

    assert [{0, stable}, {1, final}] = events
    assert MDEx.to_html!(stable) =~ "target=https%3A%2F%2Fexample.com%2Fone"
    assert MDEx.to_html!(final) =~ "target=https%3A%2F%2Fexample.com%2Ftwo"
  end

  test "attaches plugins once and applies their parser options before parsing" do
    test_process = self()

    plugin = fn document ->
      send(test_process, :plugin_attached)

      document
      |> Document.put_extension_options(table: true)
      |> Document.append_steps(
        plugin_step: fn document ->
          send(test_process, :plugin_step_ran)
          document
        end
      )
    end

    stream =
      MDEx.stream(
        ["| A |\n| --- |\n| B |\n\nTail"],
        plugins: [plugin]
      )

    refute_received :plugin_attached
    events = Enum.to_list(stream)

    assert [{0, stable}, {1, final}] = events
    assert MDEx.to_html!(stable) =~ "<table>"
    assert MDEx.to_html!(final) == "<p>Tail</p>"

    assert_received :plugin_attached
    refute_received :plugin_attached

    for _event <- events do
      assert_received :plugin_step_ran
    end

    refute_received :plugin_step_ran
  end

  test "raises the exception that a plugin step gives to halt/2" do
    quota = fn document ->
      Document.append_steps(document, stop: &Document.halt(&1, %RuntimeError{message: "quota exceeded"}))
    end

    stream = MDEx.stream(["# Title\n\n", "first para\n\n", "second para"], plugins: [quota])

    assert_raise RuntimeError, "quota exceeded", fn -> Enum.to_list(stream) end
  end

  test "emits halted documents for a plugin step that calls halt/1" do
    stop = fn document -> Document.append_steps(document, stop: &Document.halt/1) end

    events = Enum.to_list(MDEx.stream(["# Title\n\n", "para"], plugins: [stop]))

    assert events != []
    assert Enum.all?(events, fn {_id, document} -> match?(%Document{halted: true}, document) end)
  end

  test "to_html! renders each halted document of a plugin step that calls halt/1" do
    stop = fn document -> Document.append_steps(document, stop: &Document.halt/1) end

    documents = for {_id, document} <- Enum.to_list(MDEx.stream(["# Title\n\n", "para"], plugins: [stop])), do: document

    assert Enum.all?(documents, &is_binary(MDEx.to_html!(&1)))
  end

  defp final_html(events) do
    {ids, documents} =
      Enum.reduce(events, {[], %{}}, fn {id, document}, {ids, documents} ->
        ids = if Map.has_key?(documents, id), do: ids, else: ids ++ [id]
        {ids, Map.put(documents, id, document)}
      end)

    Enum.map_join(ids, "\n", fn id -> documents |> Map.fetch!(id) |> MDEx.to_html!() end)
  end

  defp trace_parser_calls(fun) do
    Elixir.Code.ensure_loaded!(@parser)
    tracee = self()
    tracer = spawn_link(fn -> collect_parser_calls([]) end)

    :erlang.trace(tracee, true, [:call, {:tracer, tracer}])
    :erlang.trace_pattern({@parser, :parse_document, 2}, true, [:local])

    on_exit(fn ->
      :erlang.trace_pattern({@parser, :parse_document, 2}, false, [:local])
      Process.exit(tracer, :kill)
    end)

    result = fun.()
    :erlang.trace(tracee, false, [:call])
    reference = :erlang.trace_delivered(tracee)
    assert_receive {:trace_delivered, ^tracee, ^reference}
    send(tracer, {:get_calls, self()})
    assert_receive {:parser_calls, calls}
    {calls, result}
  end

  defp collect_parser_calls(calls) do
    receive do
      {:trace, _pid, :call, {@parser, name, _args}} ->
        collect_parser_calls([name | calls])

      {:get_calls, caller} ->
        send(caller, {:parser_calls, Enum.reverse(calls)})
    end
  end

  describe "streaming a source matches rendering it in one shot" do
    @comparison_options [
      extension: [table: true, strikethrough: true, tasklist: true, footnotes: true, autolink: true],
      render: [unsafe: true]
    ]

    @sources [
      heading_and_paragraphs: "# Title\n\nFirst paragraph.\n\nSecond paragraph.\n",
      tight_list: "- one\n- two\n- three\n",
      loose_list: "- one\n\n- two\n\n- three\n",
      nested_list: "- one\n  - nested\n  - also\n- two\n",
      task_list: "- [ ] todo\n- [x] done\n",
      fenced_code: "Intro:\n\n```elixir\ndef a(b), do: b\n```\n\nOutro.\n",
      nested_fence_lines: "````\n~~~\n```elixir\ncode\n```\n````\n\nOutro.\n",
      table: "| name | qty |\n|---|---|\n| apples | 3 |\n| pears | 7 |\n",
      block_quote: "> quoted\n> lines\n\nAfter.\n",
      raw_html: "<div class=\"x\">\n  <p>raw</p>\n</div>\n\nAfter.\n",
      reference_link: "See [docs][1] and [more][2].\n\n[1]: https://a.test\n[2]: https://b.test\n",
      footnote: "Text with a note[^1].\n\n[^1]: The note.\n",
      inline_marks: "A **bold**, *em*, ~~struck~~, `code`, and [link](https://a.test).\n",
      image: "![alt](https://a.test/i.png)\n\nAfter.\n",
      thematic_break: "Before.\n\n---\n\nAfter.\n",
      setext_heading: "Title\n=====\n\nBody.\n",
      mixed: """
      # Report

      Summary paragraph with **bold** and a [link](https://a.test).

      - first
      - second

      ```elixir
      IO.puts(:ok)
      ```

      | col | val |
      |---|---|
      | a | 1 |

      > closing note
      """
    ]

    # A chunk boundary can fall anywhere, so exercise sizes that split inside
    # markers, across lines, and across whole blocks.
    @chunk_sizes [1, 2, 3, 5, 7, 13, 64]

    defp chunk_every(source, size) do
      source |> :binary.bin_to_list() |> Enum.chunk_every(size) |> Enum.map(&:binary.list_to_bin/1)
    end

    defp latest_per_id(source, size, options) do
      source
      |> chunk_every(size)
      |> MDEx.stream(options)
      |> Enum.reduce(%{}, fn {id, document}, acc -> Map.put(acc, id, document) end)
      |> Enum.sort_by(&elem(&1, 0))
      |> Enum.map(&elem(&1, 1))
    end

    defp squeeze(html), do: String.replace(html, ~r/\s+/, "")

    test "the final keyed chunks render the same HTML as to_html!/2" do
      for {name, source} <- @sources, size <- @chunk_sizes do
        expected = MDEx.to_html!(source, @comparison_options)

        streamed =
          source
          |> latest_per_id(size, @comparison_options)
          |> Enum.map_join("\n", &MDEx.to_html!/1)

        assert squeeze(streamed) == squeeze(expected),
               "#{name} at chunk size #{size}\nstreamed: #{inspect(streamed)}\nexpected: #{inspect(expected)}"
      end
    end

    test "every top-level node of the one-shot parse lands in exactly one keyed chunk" do
      for {name, source} <- @sources, size <- @chunk_sizes do
        expected = MDEx.parse_document!(source, @comparison_options).nodes
        streamed = source |> latest_per_id(size, @comparison_options) |> Enum.flat_map(& &1.nodes)

        assert streamed == expected,
               "#{name} at chunk size #{size}: keyed chunks do not partition the document"
      end
    end

    test "a single chunk holding the whole source matches to_html!/2" do
      for {name, source} <- @sources do
        streamed =
          [source]
          |> MDEx.stream(@comparison_options)
          |> Enum.reduce(%{}, fn {id, document}, acc -> Map.put(acc, id, MDEx.to_html!(document)) end)
          |> Enum.sort_by(&elem(&1, 0))
          |> Enum.map_join("\n", &elem(&1, 1))

        assert squeeze(streamed) == squeeze(MDEx.to_html!(source, @comparison_options)),
               to_string(name)
      end
    end

    test "auto_close: false also converges on the one-shot render" do
      options = Keyword.put(@comparison_options, :auto_close, false)

      for {name, source} <- @sources, size <- [1, 7, 64] do
        streamed =
          source
          |> latest_per_id(size, options)
          |> Enum.map_join("\n", &MDEx.to_html!/1)

        assert squeeze(streamed) == squeeze(MDEx.to_html!(source, options)),
               "#{name} at chunk size #{size} with auto_close: false"
      end
    end

    test "no keyed chunk ever renders temporary closing syntax at the end of input" do
      for {_name, source} <- @sources, size <- @chunk_sizes do
        html = source |> latest_per_id(size, @comparison_options) |> Enum.map_join(&MDEx.to_html!/1)

        refute html =~ "mdex:incomplete-link"
      end
    end
  end
end
