# based on https://github.com/wojtekmach/easyhtml

defmodule MDEx.Sourcepos do
  @moduledoc """
  Source position information for AST nodes.

  Contains the start and end positions as `{line, column}` tuples,
  both 1-based. These values reflect the original source positions
  from parsing and are not updated when the AST is modified programmatically.

  See https://docs.rs/comrak/latest/comrak/nodes/struct.Sourcepos.html
  """

  @type t :: %__MODULE__{start: {pos_integer(), pos_integer()}, end: {pos_integer(), pos_integer()}}
  defstruct start: {0, 0}, end: {0, 0}
end

defmodule MDEx.Attributes do
  @moduledoc """
  Attributes attached to supported Markdown nodes.

  Attribute extensions can add an ID, CSS classes, and arbitrary key-value pairs.
  """

  @type t :: %__MODULE__{
          id: String.t() | nil,
          classes: [String.t()],
          pairs: [{String.t(), String.t()}]
        }
  defstruct id: nil, classes: [], pairs: []
end

defmodule MDEx.Document do
  @moduledoc """
  Document is the core structure to store, manipulate, and render Markdown documents.

  ## Tree

  ```elixir
  %MDEx.Document{
    nodes: [
      %MDEx.Paragraph{
        nodes: [
          %MDEx.Code{num_backticks: 1, literal: "Elixir"}
        ]
      }
    ]
  }
  ```

  Each node may contain attributes and children nodes as in the example above where `MDEx.Document`
  contains a `MDEx.Paragraph` node which contains a `MDEx.Code` node with the attributes `:num_backticks` and `:literal`.

  You can check out each node's documentation in the `Document Nodes` section, for example `MDEx.HtmlBlock`.

  The `MDEx.Document` module represents the root of a document and implements several behaviours and protocols
  to enable operations to fetch, update, and manipulate the document tree.

  In these examples we will be using the [~MD](https://hexdocs.pm/mdex/MDEx.Sigil.html#sigil_MD/2) sigil.

  ### Tree Traversal

  **Understanding tree traversal is fundamental to working with MDEx documents**, as it affects how all 
  `Enum` functions, `Access` operations, and other protocols behave.

  The document tree is enumerated using **depth-first pre-order traversal**. This means:

  1. The parent node is visited first
  2. Then each child node is visited recursively
  3. Children are processed in the order they appear in the `:nodes` list

  This traversal order affects all `Enum` functions, including `Enum.at/2`, `Enum.map/2`, `Enum.find/2`, and friends.

  ```elixir
  iex> doc = ~MD[# Hello]
  iex> Enum.at(doc, 0)
  %MDEx.Document{nodes: [%MDEx.Heading{nodes: [%MDEx.Text{literal: "Hello"}], level: 1, setext: false}]}
  iex> Enum.at(doc, 1)
  %MDEx.Heading{nodes: [%MDEx.Text{literal: "Hello"}], level: 1, setext: false}
  iex> Enum.at(doc, 2)
  %MDEx.Text{literal: "Hello"}
  ```

  More complex traversal with nested elements:

  ```elixir
  iex> doc = ~MD[**bold** text]
  iex> Enum.at(doc, 0)
  %MDEx.Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.Strong{nodes: [%MDEx.Text{literal: "bold"}]}, %MDEx.Text{literal: " text"}]}]}
  iex> Enum.at(doc, 1)
  %MDEx.Paragraph{nodes: [%MDEx.Strong{nodes: [%MDEx.Text{literal: "bold"}]}, %MDEx.Text{literal: " text"}]}
  iex> Enum.at(doc, 2)
  %MDEx.Strong{nodes: [%MDEx.Text{literal: "bold"}]}
  iex> Enum.at(doc, 3)
  %MDEx.Text{literal: "bold"}
  iex> Enum.at(doc, 4)
  %MDEx.Text{literal: " text"}
  ```

  ### Traverse and Update

  You can also use the low-level `MDEx.traverse_and_update/2` and `MDEx.traverse_and_update/3` APIs
  to traverse each node of the AST and either update the nodes or do some calculation with an accumulator.

  ## Streaming

  Use `MDEx.stream/2` for an Enumerable of Markdown chunks. Use
  `put_markdown/3` to build one document in steps.

  See the [Streaming guide](streaming.html) for partial Markdown in HTTP
  requests and LiveView.

  ## Protocols

  ### Enumerable

  The `Enumerable` protocol allows us to call `Enum` functions to iterate over and manipulate the document tree.
  All enumeration follows the depth-first traversal order described above.

  Count the nodes in a document:

  ```elixir
  iex> doc = ~MD\"""
  ...> # Languages
  ...>
  ...> `elixir`
  ...>
  ...> `rust`
  ...> \"""
  iex> Enum.count(doc)
  7
  ```

  Count how many nodes have the `:literal` attribute:

  ```elixir
  iex> doc = ~MD\"""
  ...> # Languages
  ...>
  ...> `elixir`
  ...>
  ...> `rust`
  ...> \"""
  iex> Enum.reduce(doc, 0, fn
  ...>   %{literal: _literal}, acc -> acc + 1
  ...>
  ...>   _node, acc -> acc
  ...> end)
  3
  ```

  Check if a node is member of the document:

  ```elixir
  iex> doc = ~MD\"""
  ...> # Languages
  ...>
  ...> `elixir`
  ...>
  ...> `rust`
  ...> \"""
  iex> Enum.member?(doc, %MDEx.Code{literal: "elixir", num_backticks: 1})
  true
  ```

  Map each node to its module name:

  ```elixir
  iex> doc = ~MD\"""
  ...> # Languages
  ...>
  ...> `elixir`
  ...>
  ...> `rust`
  ...> \"""
  iex> Enum.map(doc, fn %node{} -> inspect(node) end)
  ["MDEx.Document", "MDEx.Heading", "MDEx.Text", "MDEx.Paragraph", "MDEx.Code", "MDEx.Paragraph", "MDEx.Code"]
  ```

  ### Collectable

  The `Collectable` protocol allows you to build documents by collecting nodes or merging multiple documents together.
  This is particularly useful for programmatically constructing documents from various sources.

  Merge two documents together using `Enum.into/2`:

  ```elixir
  iex> first_doc = ~MD[# First Document]
  iex> second_doc = ~MD[# Second Document]
  iex> Enum.into(second_doc, first_doc)
  %MDEx.Document{
    nodes: [
      %MDEx.Heading{nodes: [%MDEx.Text{literal: "First Document"}], level: 1, setext: false},
      %MDEx.Heading{nodes: [%MDEx.Text{literal: "Second Document"}], level: 1, setext: false}
    ]
  }
  ```

  Collect individual nodes into a document:

  ```elixir
  iex> chunks = [
  ...>   %MDEx.Text{literal: "Hello "},
  ...>   %MDEx.Code{literal: "world", num_backticks: 1}
  ...> ]
  iex> document = Enum.into(chunks, %MDEx.Document{})
  %MDEx.Document{
    nodes: [
      %MDEx.Text{literal: "Hello "},
      %MDEx.Code{literal: "world", num_backticks: 1}
    ]
  }
  iex> MDEx.to_html!(document)
  "Hello <code>world</code>"
  ```

  Build a document incrementally by collecting mixed content:

  ```elixir
  iex> chunks = [
  ...>   %MDEx.Heading{nodes: [%MDEx.Text{literal: "Title"}], level: 1, setext: false},
  ...>   %MDEx.Paragraph{nodes: []},
  ...>   %MDEx.Text{literal: "Some text"},
  ...>   %MDEx.ListItem{nodes: [%MDEx.Text{literal: "Item 1"}]},
  ...>   %MDEx.Text{literal: " - WIP"},
  ...> ]
  iex> document = Enum.into(chunks, %MDEx.Document{})
  %MDEx.Document{
    nodes: [
      %MDEx.Heading{
        level: 1,
        nodes: [%MDEx.Text{literal: "Title"}],
        setext: false
      },
      %MDEx.Paragraph{
        nodes: [%MDEx.Text{literal: "Some text"}]
      },
      %MDEx.List{
        bullet_char: "-",
        delimiter: :period,
        is_task_list: false,
        list_type: :bullet,
        marker_offset: 0,
        nodes: [%MDEx.ListItem{nodes: [%MDEx.Text{literal: "Item 1 - WIP"}], list_type: :bullet, marker_offset: 0, padding: 2, start: 1, delimiter: :period, bullet_char: "-", tight: true, is_task_list: false}],
        padding: 2,
        start: 1,
        tight: true
      }
    ]
  }
  iex> MDEx.to_html!(document)
  "<h1>Title</h1>\\n<p>Some text</p>\\n<ul>\\n<li>Item 1 - WIP</li>\\n</ul>"
  ```

  ### Access

  The `Access` behaviour gives you the ability to fetch and update nodes using different types of keys.
  Access operations also follow the depth-first traversal order when searching through nodes.

  #### Access by Index

  You can access nodes by their position in the depth-first traversal using integer indices:

  ```elixir
  iex> doc = ~MD[# Hello]
  iex> doc[0]
  %MDEx.Document{nodes: [%MDEx.Heading{nodes: [%MDEx.Text{literal: "Hello"}], level: 1, setext: false}]}
  iex> doc[1]
  %MDEx.Heading{nodes: [%MDEx.Text{literal: "Hello"}], level: 1, setext: false}
  iex> doc[2]
  %MDEx.Text{literal: "Hello"}
  ```

  Negative indices access nodes from the end:

  ```elixir
  iex> doc = ~MD[# Hello **world**]
  iex> doc[-1]  # Last node
  %MDEx.Text{literal: "world"}
  ```

  #### Access by Node Type

  Starting with a simple Markdown document, let's fetch only the text node by matching the `MDEx.Text` node:

  ```elixir
  iex> ~MD[# Hello][%MDEx.Text{literal: "Hello"}]
  [%MDEx.Text{literal: "Hello"}]
  ```

  That's essentially the same as:

  ```elixir
  doc = %MDEx.Document{nodes: [%MDEx.Heading{nodes: [%MDEx.Text{literal: "Hello"}], level: 1, setext: false}]},

  Enum.filter(
    doc,
    fn node -> node == %MDEx.Text{literal: "Hello"} end
  )
  ```

  The key can also be modules, atoms, and even functions! For example:

  Fetch all Code nodes, either by `MDEx.Code` module or the `:code` atom representing the Code node:

  ```elixir
  iex> doc = ~MD\"""
  ...> # Languages
  ...>
  ...> `elixir`
  ...>
  ...> `rust`
  ...> \"""
  iex> doc[MDEx.Code]
  [%MDEx.Code{num_backticks: 1, literal: "elixir"}, %MDEx.Code{num_backticks: 1, literal: "rust"}]
  iex> doc[:code]
  [%MDEx.Code{num_backticks: 1, literal: "elixir"}, %MDEx.Code{num_backticks: 1, literal: "rust"}]
  ```

  Dynamically fetch Code nodes where the `:literal` (node content) starts with `"eli"` using a function to filter the result:

  ```elixir
  iex> doc = ~MD\"""
  ...> # Languages
  ...>
  ...> `elixir`
  ...>
  ...> `rust`
  ...> \"""
  iex> doc[fn node -> String.starts_with?(Map.get(node, :literal, ""), "eli") end]
  [%MDEx.Code{num_backticks: 1, literal: "elixir"}]
  ```

  That's the most flexible option, in case struct, modules, or atoms are not enough to match the node you want.

  The Access protocol also allows us to update nodes that match a selector.
  In the example below we'll capitalize the content of all `MDEx.Code` nodes:

  ```elixir
  iex> doc = ~MD\"""
  ...> # Languages
  ...>
  ...> `elixir`
  ...>
  ...> `rust`
  ...>
  ...> Continue...
  ...> \"""
  iex> update_in(doc, [:document, Access.key!(:nodes), Access.all(), :code, Access.key!(:literal)], fn literal ->
  ...>   String.upcase(literal)
  ...> end)
  %MDEx.Document{
    nodes: [
      %MDEx.Heading{nodes: [%MDEx.Text{literal: "Languages"}], level: 1, setext: false},
      %MDEx.Paragraph{nodes: [%MDEx.Code{num_backticks: 1, literal: "ELIXIR"}]},
      %MDEx.Paragraph{nodes: [%MDEx.Code{num_backticks: 1, literal: "RUST"}]},
      %MDEx.Paragraph{nodes: [%MDEx.Text{literal: "Continue..."}]}
    ]
  }
  ```

  ### String.Chars

  Calling `Kernel.to_string/1` will format it as CommonMark text:

  ```elixir
  iex> to_string(~MD[# Hello])
  "# Hello"
  ```

  Fragments (nodes without the parent `%Document{}`) are also formatted:

  ```elixir
  iex> to_string(%MDEx.Heading{nodes: [%MDEx.Text{literal: "Hello"}], level: 1})
  "# Hello"
  ```

  A fragment carries no options, so it's formatted with the default options, and a node
  whose extension is off is written as plain Markdown, such as a callout as a block quote.
  To keep its syntax, format it with `MDEx.to_markdown!/2` and the extension options:

  ```elixir
  iex> callout = %MDEx.Callout{
  ...>   callout_type: "note",
  ...>   nodes: [%MDEx.Paragraph{nodes: [%MDEx.Text{literal: "Hi"}]}]
  ...> }
  iex> MDEx.to_markdown!(%MDEx.Document{nodes: [callout]}, extension: [ofm_callouts: true])
  "> [!note]\\n> Hi"
  ```

  ### Inspect

  The `Inspect` protocol provides two display formats for documents:

  **Tree format (default)**: Shows the document structure as a visual tree, making it easy to understand the hierarchy and relationships between nodes.

  ```elixir
  iex> ~MD[# Hello :smile:]
  #MDEx.Document(3 nodes)<
  └── 1 [heading] level: 1, setext: false
      ├── 2 [text] literal: "Hello "
      └── 3 [short_code] code: "smile", emoji: "😄"
  >
  ```

  **Struct format**: Shows the raw struct representation, useful for debugging and testing. To enable this format:

  ```elixir
  iex> Application.put_env(:mdex, :inspect_format, :struct)
  iex> ~MD[# Hello :smile:]
  %MDEx.Document{
    nodes: [
      %MDEx.Heading{
        nodes: [%MDEx.Text{literal: "Hello "}, %MDEx.ShortCode{code: "smile", emoji: "😄"}],
        level: 1,
        setext: false
      }
    ],
    # ... other fields
  }
  ```

  The struct format is particularly useful in tests where you need to see exact differences between expected and actual values. You can set this in your `test/test_helper.exs`:

  ```elixir
  Application.put_env(:mdex, :inspect_format, :struct)
  ```

  ## Pipeline and Plugins

  MDEx.Document is a Req-like API to transform Markdown documents through a series of steps in a pipeline.

  Its main use case is to enable plugins. There are two ways to use plugins:

  ### Using the `:plugins` Option

  For quick one-off conversions, pass plugins directly to any `MDEx.to_*` function:

      markdown = \"\"\"
      # Project Diagram

      \`\`\`mermaid
      graph TD
          A[Enter Chart Definition] --> B(Preview)
          B --> C{decide}
          C --> D[Keep]
      \`\`\`
      \"\"\"

      # Simple plugin without options
      MDEx.to_html!(markdown, plugins: [MDExMermaid])

      # Plugin with options
      MDEx.to_html!(markdown, plugins: [{MDExMermaid, mermaid_version: "11"}])

      # Multiple plugins with other options
      MDEx.to_html!(markdown,
        extension: [table: true],
        plugins: [MDExGFM, {MDExMermaid, mermaid_version: "11"}]
      )

  You can also use `MDEx.Document.put_plugins/2` to attach plugins to a document:

      MDEx.new(markdown: markdown)
      |> MDEx.Document.put_plugins([MDExMermaid])
      |> MDEx.to_html!()

  ### Using Plugin.attach

  For more control or when building pipelines, use the pipeline `attach` pattern:

      MDEx.new(markdown: markdown)
      |> MDExMermaid.attach(mermaid_version: "11")
      |> MDEx.to_html!()

  To understand how it works, let's write that Mermaid plugin.

  ### Writing Plugins

  Let's start with a simple plugin as example to render Mermaid diagrams.

  In order to render Mermaid diagrams, we need to inject a `<script>` into the document,
  as outlined in their [docs](https://mermaid.js.org/intro/#installation):

      <script type="module">
        import mermaid from 'https://cdn.jsdelivr.net/npm/mermaid@11/dist/mermaid.esm.min.mjs';
        mermaid.initialize({ startOnLoad: true });
      </script>

  Note that the package version is specified in the URL, so we'll add an option
  `:mermaid_version` to the plugin to let users specify the version they want to use.

  By default, we'll use the latest version:

      MDEx.new() |> MDExMermaid.attach()

  But users can override it:

      MDEx.new() |> MDExMermaid.attach(mermaid_version: "11")

  Let's get into the actual code, with comments to explain each part:

      defmodule MDExMermaid do
        alias MDEx.Document

        @latest_version "11"

        def attach(document, options \\\\ []) do
          document
          # register option with prefix `:mermaid_` to avoid conflicts with other plugins
          |> Document.register_options([:mermaid_version])
          #  merge all options given by users
          |> Document.put_options(options)
          # actual steps to manipulate the document
          # see respective Document functions for more info
          |> Document.append_steps(inject_script: &inject_script/1)
          |> Document.append_steps(update_code_blocks: &update_code_blocks/1)
        end

        # MDEx.Raw ignores the caller's `:unsafe` and `:escape`, so this script
        # shows up without asking them to turn anything on. `:sanitize` still
        # applies, and its default rules would remove this tag.
        defp inject_script(document) do
          version = Document.get_option(document, :mermaid_version, @latest_version)

          script_node =
            %MDEx.Raw{
              literal: \"\"\"
              <script type="module">
                import mermaid from 'https://cdn.jsdelivr.net/npm/mermaid@\#\{version\}/dist/mermaid.esm.min.mjs';
                mermaid.initialize({ startOnLoad: true });
              </script>
              \"\"\"
            }

          Document.put_node_in_document_root(document, script_node)
        end

        defp update_code_blocks(document) do
          selector = fn
            %MDEx.CodeBlock{info: "mermaid"} -> true
            _ -> false
          end

          # the diagram comes from the Markdown source, so escape it
          Document.update_nodes(document, selector, fn node ->
            %MDEx.Raw{literal: ~s(<pre class="mermaid">\#\{escape(node.literal)\}</pre>)}
          end)
        end

        defp escape(text), do: MDEx.safe_html(text, sanitize: false)
      end

  Now we can `attach/1` that plugin into any MDEx document to render Mermaid diagrams.
  This one uses `MDEx.Raw`, so it works with the default options. Using
  `MDEx.HtmlBlock` and telling users to set `render: [unsafe: true]` is fine
  too. See [Emitting HTML](plugins.html#emitting-html) to pick one.

  ## Practical Examples

  Here are some common patterns for working with MDEx documents that combine the protocols described above.

  ### Update all code block nodes filtered by the `selector` function

  _Add line "// Modified" in Rust block codes_:

  ```elixir
  iex> doc = ~MD\"""
  ...> # Code Examples
  ...>
  ...> ```elixir
  ...> def hello do
  ...>   :world
  ...> end
  ...> ```
  ...>
  ...> ```rust
  ...> fn main() {
  ...>   println!(\"Hello\");
  ...> }
  ...> ```
  ...> \"""
  iex> selector = fn
  ...>   %MDEx.CodeBlock{info: "rust"} -> true
  ...>   _ -> false
  ...> end
  iex> update_in(doc, [:document, Access.key!(:nodes), Access.all(), selector], fn node ->
  ...>   %{node | literal: "// Modified\\n" <> node.literal}
  ...> end)
  %MDEx.Document{
    nodes: [
      %MDEx.Heading{
        nodes: [%MDEx.Text{literal: "Code Examples"}],
        level: 1,
        setext: false
      },
      %MDEx.CodeBlock{
        info: "elixir",
        literal: "def hello do\\n  :world\\nend\\n"
      },
      %MDEx.CodeBlock{
        info: "rust",
        literal: "// Modified\\nfn main() {\\n  println!(\\\"Hello\\\");\\n}\\n"
      }
    ]
  }
  ```

  ### Collect headings by level

  ```elixir
  iex> doc = ~MD\"""
  ...> # Main Title
  ...>
  ...> ## Section 1
  ...>
  ...> ### Subsection
  ...>
  ...> ## Section 2
  ...> \"""
  iex> Enum.reduce(doc, %{}, fn
  ...>   %MDEx.Heading{level: level, nodes: [%MDEx.Text{literal: text}]}, acc ->
  ...>     Map.update(acc, level, [text], &[text | &1])
  ...>   _node, acc -> acc
  ...> end)
  %{
    1 => ["Main Title"],
    2 => ["Section 2", "Section 1"],
    3 => ["Subsection"]
  }
  ```

  ### Extract and transform task list items

  ```elixir
  iex> doc = ~MD\"""
  ...> # Todo List
  ...>
  ...> - [ ] Buy groceries
  ...> - [x] Call mom
  ...> - [ ] Read book
  ...> \"""
  iex> Enum.map(doc, fn
  ...>   %MDEx.TaskItem{checked: checked, nodes: [%MDEx.Paragraph{nodes: [%MDEx.Text{literal: text}]}]} ->
  ...>     {checked, text}
  ...>   _ -> nil
  ...> end)
  ...> |> Enum.reject(&is_nil/1)
  [
    {false, "Buy groceries"},
    {true, "Call mom"},
    {false, "Read book"}
  ]
  ```

  ### Bump all heading levels, except level 6

  ```elixir
  iex> doc = ~MD\"""
  ...> # Main Title
  ...>
  ...> ## Subtitle
  ...>
  ...> ###### Notes
  ...> \"""
  iex> selector = fn
  ...>   %MDEx.Heading{level: level} when level < 6 -> true
  ...>   _ -> false
  ...> end
  iex> update_in(doc, [:document, Access.key!(:nodes), Access.all(), selector], fn node ->
  ...>   %{node | level: node.level + 1}
  ...> end)
  %MDEx.Document{
    nodes: [
      %MDEx.Heading{nodes: [%MDEx.Text{literal: "Main Title"}], level: 2, setext: false},
      %MDEx.Heading{nodes: [%MDEx.Text{literal: "Subtitle"}], level: 3, setext: false},
      %MDEx.Heading{nodes: [%MDEx.Text{literal: "Notes"}], level: 6, setext: false}
    ]
  }
  ```
  """

  @behaviour Access
  alias __MODULE__
  alias MDEx.ComrakConverter
  alias MDEx.Document.Traversal
  alias MDExNative.Comrak

  @built_in_options [
    :extension,
    :parse,
    :render,
    :syntax_highlight,
    :sanitize,
    :budget,
    :auto_close,
    :streaming,
    :assigns,
    :plugins,
    :codefence_renderers
  ]

  @extension_options_schema [
    strikethrough: [
      type: :boolean,
      default: false,
      doc: "Enables the [strikethrough extension](https://github.github.com/gfm/#strikethrough-extension-) from the GFM spec."
    ],
    tagfilter: [
      type: :boolean,
      default: false,
      doc: "Enables the [tagfilter extension](https://github.github.com/gfm/#disallowed-raw-html-extension-) from the GFM spec."
    ],
    table: [
      type: :boolean,
      default: false,
      doc: "Enables the [table extension](https://github.github.com/gfm/#tables-extension-) from the GFM spec."
    ],
    grid_table: [
      type: :boolean,
      default: false,
      doc:
        "Enables [Pandoc-style grid tables](https://comrak.ee/extensions/grid-table.html), whose cells hold blocks and can span columns and rows. See `MDEx.GridTable`."
    ],
    autolink: [
      type: :boolean,
      default: false,
      doc: "Enables the [autolink extension](https://github.github.com/gfm/#autolinks-extension-) from the GFM spec."
    ],
    tasklist: [
      type: :boolean,
      default: false,
      doc: "Enables the [task list extension](https://github.github.com/gfm/#task-list-items-extension-) from the GFM spec."
    ],
    superscript: [
      type: :boolean,
      default: false,
      doc: "Enables the superscript Comrak extension."
    ],
    header_ids: [
      type: {:or, [:string, nil]},
      default: nil,
      doc: "Deprecated: use `:header_id_prefix` instead."
    ],
    header_id_prefix: [
      type: {:or, [:string, nil]},
      default: nil,
      doc: "Enables the header IDs Comrak extension, with the given ID prefix."
    ],
    header_id_prefix_in_href: [
      type: :boolean,
      default: false,
      doc: "When enabled alongside `header_id_prefix`, the prefix is also applied to the `href` anchor in the generated link."
    ],
    footnotes: [
      type: :boolean,
      default: false,
      doc: "Enables the footnotes extension per cmark-gfm"
    ],
    inline_footnotes: [
      type: :boolean,
      default: false,
      doc: "Enables inline footnotes with ^[footnote content] syntax"
    ],
    description_lists: [
      type: :boolean,
      default: false,
      doc: "Enables the description lists extension."
    ],
    front_matter_delimiter: [
      type: {:or, [:string, nil]},
      default: nil,
      doc: "Enables the front matter extension."
    ],
    multiline_block_quotes: [
      type: :boolean,
      default: false,
      doc: "Enables the multiline block quotes extension."
    ],
    alerts: [
      type: :boolean,
      default: false,
      doc: "Enables GitHub style alerts."
    ],
    ofm_callouts: [
      type: :boolean,
      default: false,
      doc:
        "Enables Obsidian callouts with arbitrary types, metadata, Markdown titles, and fold markers. Takes precedence over alerts; folding behavior requires application CSS/JavaScript."
    ],
    ofm_comments: [
      type: :boolean,
      default: false,
      doc:
        "Enables Obsidian `%%` comments. Like Obsidian, rendered output (HTML, Slack, and Delta) omits them; Markdown output and the document tree (AST, JSON, and XML) keep them."
    ],
    ofm_block_ids: [
      type: :boolean,
      default: false,
      doc:
        "Enables [Obsidian block identifiers](https://comrak.ee/extensions/ofm-block-ids.html): a trailing `^name` becomes a `MDEx.BlockId`, and HTML renders it as `id=\"^name\"` on the block it ends."
    ],
    math_dollars: [
      type: :boolean,
      default: false,
      doc: "Enables math using dollar syntax."
    ],
    math_dollars_block: [
      type: :boolean,
      default: false,
      doc:
        "With `:math_dollars`, parses lines between `$$` fences as a [display math block](https://comrak.ee/extensions/math-dollars-block.html), `MDEx.MathBlock`, instead of a paragraph of inline math."
    ],
    math_latex: [
      type: :boolean,
      default: false,
      doc: "Enables math using LaTeX-style `\(...)` and `\[...]` delimiters."
    ],
    math_code: [
      type: :boolean,
      default: false,
      doc: "Enables the [math code extension](https://github.github.com/gfm/#math-code) from the GFM spec."
    ],
    shortcodes: [
      type: :boolean,
      default: false,
      doc: "Phrases wrapped inside of ':' blocks will be replaced with emojis."
    ],
    wikilinks_title_after_pipe: [
      type: :boolean,
      default: false,
      doc: "Enables wikilinks using title after pipe syntax."
    ],
    wikilinks_title_before_pipe: [
      type: :boolean,
      default: false,
      doc: "Enables wikilinks using title before pipe syntax."
    ],
    wikilinks_ignore_embeds: [
      type: :boolean,
      default: false,
      doc: "Leaves `![[url]]` embeds as literal text while still parsing ordinary wikilinks. Requires one of the wikilink title options."
    ],
    underline: [
      type: :boolean,
      default: false,
      doc: "Enables underlines using double underscores."
    ],
    subscript: [
      type: :boolean,
      default: false,
      doc: "Enables subscript text using single tildes."
    ],
    spoiler: [
      type: :boolean,
      default: false,
      doc: "Enables spoilers using double vertical bars."
    ],
    greentext: [
      type: :boolean,
      default: false,
      doc: "Requires at least one space after a > character to generate a blockquote, and restarts blockquote nesting across unique lines of input."
    ],
    subtext: [
      type: :boolean,
      default: false,
      doc: "Enables Discord-style subtext using curly braces with hyphens: {-text-}."
    ],
    highlight: [
      type: :boolean,
      default: false,
      doc: "Enables the highlight extension using double equals ==highlighted text== (wraps text in <mark> tags)."
    ],
    insert: [
      type: :boolean,
      default: false,
      doc: "Enables the insert extension using double plus ++inserted text++ (wraps text in <ins> tags)."
    ],
    image_url_rewriter: [
      type: {:or, [:string, nil]},
      default: nil,
      doc: """
        Wraps embedded image URLs using a string template.

        Example:

        Given this image `![alt text](http://unsafe.com/image.png)` and this rewriter:

          image_url_rewriter: "https://example.com?url={@url}"

        Renders `<p><img src="https://example.com?url=http://unsafe.com/image.png" alt="alt text" /></p>`

        Notes:

        - Assign `@url` is always passed to the template.
        - Function callback is not supported, only string templates.
          Transform the Document AST for more complex cases.
      """
    ],
    link_url_rewriter: [
      type: {:or, [:string, nil]},
      default: nil,
      doc: """
        Wraps link URLs using a string template.

        Example:

        Given this link `[my link](http://unsafe.example.com/bad)` and this rewriter:

          link_url_rewriter: "https://safe.example.com/norefer?url={@url}"

        Renders `<p><a href="https://safe.example.com/norefer?url=http://unsafe.example.com/bad">my link</a></p>`

        Notes:

        - Assign `@url` is always passed to the template.
        - Function callback is not supported, only string templates.
          Transform the Document AST for more complex cases.
      """
    ],
    cjk_friendly_emphasis: [
      type: :boolean,
      default: false,
      doc: "Recognizes many emphasis that appear in CJK contexts but are not recognized by plain CommonMark."
    ],
    header_attributes: [
      type: :boolean,
      default: false,
      doc: "Enables attributes on headings."
    ],
    fenced_code_attributes: [
      type: :boolean,
      default: false,
      doc: "Enables attributes on fenced code blocks."
    ],
    inline_code_attributes: [
      type: :boolean,
      default: true,
      doc: "Enables attributes on inline code spans."
    ],
    link_attributes: [
      type: :boolean,
      default: false,
      doc: "Enables attributes on links and images."
    ],
    phoenix_heex: [
      type: :boolean,
      default: false,
      doc: "Enables Phoenix HEEx components and expressions."
    ],
    block_directive: [
      type: :boolean,
      default: false,
      doc: "Enables the container block directive extension. Uses `:::info` syntax to create `<div class=\"info\">` blocks."
    ]
  ]

  @parse_options_schema [
    smart: [
      type: :boolean,
      default: false,
      doc: "Punctuation (quotes, full-stops and hyphens) are converted into 'smart' punctuation."
    ],
    default_info_string: [
      type: {:or, [:string, nil]},
      default: nil,
      doc: "The default info string for fenced code blocks."
    ],
    relaxed_tasklist_matching: [
      type: :boolean,
      default: false,
      doc: "Whether or not a simple `x` or `X` is used for tasklist or any other symbol is allowed."
    ],
    relaxed_autolinks: [
      type: :boolean,
      default: true,
      doc:
        "Relax parsing of autolinks, allow links to be detected inside brackets and allow all url schemes. It is intended to allow a very specific type of autolink detection, such as `[this http://and.com that]` or `{http://foo.com}`, on a best can basis."
    ],
    ignore_setext: [
      type: :boolean,
      default: false,
      doc: "Ignore setext headings in input."
    ],
    tasklist_in_table: [
      type: :boolean,
      default: false,
      doc: "Parse a tasklist item if it's the only content of a table cell."
    ],
    leave_footnote_definitions: [
      type: :boolean,
      default: false,
      doc: "Leave footnote definitions inline instead of moving them to the end of the document."
    ],
    leave_link_reference_definitions: [
      type: :boolean,
      default: false,
      doc:
        "Keep link reference definitions in the document as `MDEx.LinkReferenceDefinition` nodes instead of removing them while parsing. Links that use them still hold their own url and title."
    ],
    escaped_char_spans: [
      type: :boolean,
      default: false,
      doc: "Wrap escaped characters in a <span> to allow any post-processing to recognize them."
    ],
    sourcepos_chars: [
      type: :boolean,
      default: false,
      doc:
        "Convert byte-based columns in Sourcepos to character-based columns, so that multi-byte UTF-8 characters occupy one column instead of multiple."
    ]
  ]

  @render_options_schema [
    hardbreaks: [
      type: :boolean,
      default: false,
      doc: "[Soft line breaks](http://spec.commonmark.org/0.27/#soft-line-breaks) in the input translate into hard line breaks in the output."
    ],
    github_pre_lang: [
      type: :boolean,
      default: false,
      doc: "GitHub-style `<pre lang=\"xyz\">` is used for fenced code blocks with info tags."
    ],
    full_info_string: [
      type: :boolean,
      default: false,
      doc: "Enable full info strings for code blocks."
    ],
    width: [
      type: :integer,
      default: 0,
      doc: "The wrap column when outputting CommonMark."
    ],
    unsafe: [
      type: :boolean,
      default: false,
      doc: "Allow rendering of raw HTML and potentially dangerous links."
    ],
    escape: [
      type: :boolean,
      default: false,
      doc: "Escape raw HTML instead of clobbering it."
    ],
    list_style: [
      type: {:in, [:dash, :plus, :star]},
      default: :dash,
      doc: """
      Set the type of [bullet list marker](https://spec.commonmark.org/0.30/#bullet-list-marker) to use.
      Either one of `:dash`, `:plus`, or `:star`.
      """
    ],
    sourcepos: [
      type: :boolean,
      default: false,
      doc: "Include source position attributes in HTML and XML output."
    ],
    attributes: [
      type: :boolean,
      default: false,
      doc: """
      With `:unsafe`, render the attributes parsed by `:header_attributes`, `:fenced_code_attributes`,
      `:inline_code_attributes`, and `:link_attributes` on headings, code blocks (on the `<pre>`), code spans,
      links, and images. Without it, `:unsafe` renders them on links, images, and highlighted code spans only.
      Attributes can run script like raw HTML can, so sanitize the output of untrusted input.
      """
    ],
    escaped_char_spans: [
      type: :boolean,
      default: false,
      doc: "Wrap escaped characters in a `<span>` to allow any post-processing to recognize them."
    ],
    ignore_empty_links: [
      type: :boolean,
      default: false,
      doc: "Ignore empty links in input."
    ],
    gfm_quirks: [
      type: :boolean,
      default: false,
      doc: "Enables GFM quirks in HTML output which break CommonMark compatibility."
    ],
    prefer_fenced: [
      type: :boolean,
      default: false,
      doc: "Prefer fenced code blocks when outputting CommonMark."
    ],
    figure_with_caption: [
      type: :boolean,
      default: false,
      doc: "Render the image as a figure element with the title as its caption."
    ],
    tasklist_classes: [
      type: :boolean,
      default: false,
      doc: "Add classes to the output of the tasklist extension. This allows tasklists to be styled."
    ],
    ol_width: [
      type: :integer,
      default: 1,
      doc: "Render ordered list with a minimum marker width. Having a width lower than 3 doesn't do anything."
    ],
    experimental_minimize_commonmark: [
      type: :boolean,
      default: false,
      doc: """
      Minimise escapes used in CommonMark output (`-t commonmark`) by removing each individually and seeing if the resulting document roundtrips.
      Brute-force and expensive, but produces nicer output.
      Note that the result may not in fact be minimal.
      """
    ],
    compact_html: [
      type: :boolean,
      default: false,
      doc: "Suppress newlines in pretty-printing"
    ],
    alert_style: [
      type: {:in, [:specific, :semantic]},
      default: :specific,
      doc: "Controls whether alerts render using specific or semantic HTML elements."
    ],
    grid_table_widths: [
      type: :boolean,
      default: false,
      doc: "Render a `<colgroup>` in grid tables with each column's share of the total width."
    ],
    grid_table_width_unit: [
      type: {:in, [:percent, :ch]},
      default: :percent,
      doc: """
      The unit of the widths written by `grid_table_widths`: `:percent` writes each column's share of the total width,
      and `:ch` writes each column's width in the source, in `ch`.
      """
    ]
  ]

  @default_lumis_formatter {:html_inline, theme: "onedark"}

  @syntax_highlight_options_schema [
    engine: [
      type: {:in, [:lumis, :syntect]},
      type_spec: quote(do: :lumis | :syntect),
      default: :lumis,
      doc:
        "Syntax highlighting engine. Supported engines are `:lumis` and `:syntect`. See the [Lumis](https://mdex.hexdocs.pm/lumis.html) and [Syntect](https://mdex.hexdocs.pm/syntect.html) guides."
    ],
    opts: [
      type: :keyword_list,
      type_spec: quote(do: lumis_options() | syntect_options()),
      default: [formatter: @default_lumis_formatter],
      doc:
        "Engine-specific syntax highlighting options. For `:lumis`, see [`Lumis.options()`](https://hexdocs.pm/lumis/Lumis.html#t:options/0) and the [Lumis guide](https://mdex.hexdocs.pm/lumis.html). For `:syntect`, see `t:syntect_options/0` and the [Syntect guide](https://mdex.hexdocs.pm/syntect.html)."
    ],
    inline_code: [
      type: :boolean,
      doc:
        "Defaults to `true`. Also highlight inline code that names its language, as in `` `IO.puts(1){:elixir}` `` or `` `IO.puts(1)`{.language-elixir} ``. Lumis only. See the [Lumis guide](https://mdex.hexdocs.pm/lumis.html#inline-code)."
    ],
    formatter: [
      type: :any,
      type_doc: "[`Lumis.formatter()`](https://hexdocs.pm/lumis/Lumis.html#t:formatter/0)",
      doc: false
    ]
  ]

  @default_filter_style_properties ~w(
    -webkit-user-select
    background-color
    color
    display
    font-style
    font-weight
    min-height
    min-width
    overflow-wrap
    text-decoration
    user-select
    vertical-align
    width
  )

  @sanitize_options_schema [
    tags: [
      type: {:list, :string},
      default:
        ~w(a abbr acronym area article aside b bdi bdo blockquote br caption center cite code col colgroup data dd del details dfn div dl dt em figcaption figure footer h1 h2 h3 h4 h5 h6 header hgroup hr i img ins kbd li map mark nav ol p pre q rp rt rtc ruby s samp small span strike strong sub summary sup table tbody td th thead time tr tt u ul var wbr),
      doc: "Sets the tags that are allowed."
    ],
    add_tags: [
      type: {:list, :string},
      default: [],
      doc: "Add additional whitelisted tags without overwriting old ones."
    ],
    rm_tags: [
      type: {:list, :string},
      default: [],
      doc: "Remove already-whitelisted tags."
    ],
    clean_content_tags: [
      type: {:list, :string},
      default: ~w(script style),
      doc: "Sets the tags whose contents will be completely removed from the output."
    ],
    add_clean_content_tags: [
      type: {:list, :string},
      default: [],
      doc: "Add additional blacklisted clean-content tags without overwriting old ones."
    ],
    rm_clean_content_tags: [
      type: {:list, :string},
      default: [],
      doc: "Remove already-blacklisted clean-content tags."
    ],
    tag_attributes: [
      type: {:map, :string, {:list, :string}},
      default: %{
        "a" => ~w(href hreflang),
        "bdo" => ~w(dir),
        "blockquote" => ~w(cite),
        "code" => ~w(class style translate tabindex),
        "div" => ~w(class style data-line),
        "col" => ~w(align char charoff span),
        "colgroup" => ~w(align char charoff span),
        "del" => ~w(cite datetime),
        "hr" => ~w(align size width),
        "img" => ~w(align alt height src width),
        "ins" => ~w(cite datetime),
        "ol" => ~w(start),
        "pre" => ~w(class style),
        "q" => ~w(cite),
        "span" => ~w(class style data-line),
        "table" => ~w(align char charoff summary),
        "tbody" => ~w(align char charoff),
        "td" => ~w(align char charoff colspan headers rowspan),
        "tfoot" => ~w(align char charoff),
        "th" => ~w(align char charoff colspan headers rowspan scope),
        "thead" => ~w(align char charoff),
        "tr" => ~w(align char charoff)
      },
      doc: "Sets the HTML attributes that are allowed on specific tags."
    ],
    add_tag_attributes: [
      type: {:map, :string, {:list, :string}},
      default: %{},
      doc: "Add additional whitelisted tag-specific attributes without overwriting old ones."
    ],
    rm_tag_attributes: [
      type: {:map, :string, {:list, :string}},
      default: %{},
      doc: "Remove already-whitelisted tag-specific attributes."
    ],
    tag_attribute_values: [
      type: {:map, :string, {:map, :string, {:list, :string}}},
      default: %{},
      doc: "Sets the values of HTML attributes that are allowed on specific tags."
    ],
    add_tag_attribute_values: [
      type: {:map, :string, {:map, :string, {:list, :string}}},
      default: %{},
      doc: "Add additional whitelisted tag-specific attribute values without overwriting old ones."
    ],
    rm_tag_attribute_values: [
      type: {:map, :string, {:map, :string, {:list, :string}}},
      default: %{},
      doc: "Remove already-whitelisted tag-specific attribute values."
    ],
    set_tag_attribute_values: [
      type: {:map, :string, {:map, :string, :string}},
      default: %{},
      doc: "Sets the values of HTML attributes that are to be set on specific tags."
    ],
    set_tag_attribute_value: [
      type: {:map, :string, {:map, :string, :string}},
      default: %{},
      doc: "Add an attribute value to set on a specific element."
    ],
    rm_set_tag_attribute_value: [
      type: {:map, :string, :string},
      default: %{},
      doc: "Remove existing tag-specific attribute values to be set."
    ],
    generic_attribute_prefixes: [
      type: {:list, :string},
      default: [],
      doc: "Sets the prefix of attributes that are allowed on any tag."
    ],
    add_generic_attribute_prefixes: [
      type: {:list, :string},
      default: [],
      doc: "Add additional whitelisted attribute prefix without overwriting old ones."
    ],
    rm_generic_attribute_prefixes: [
      type: {:list, :string},
      default: [],
      doc: "Remove already-whitelisted attribute prefixes."
    ],
    generic_attributes: [
      type: {:list, :string},
      default: ~w(lang title),
      doc: "Sets the attributes that are allowed on any tag."
    ],
    add_generic_attributes: [
      type: {:list, :string},
      default: [],
      doc: "Add additional whitelisted attributes without overwriting old ones."
    ],
    rm_generic_attributes: [
      type: {:list, :string},
      default: [],
      doc: "Remove already-whitelisted attributes."
    ],
    url_schemes: [
      type: {:list, :string},
      default: ~w(bitcoin ftp ftps geo http https im irc ircs magnet mailto mms mx news nntp openpgp4fpr sip sms smsto ssh tel url webcal wtai xmpp),
      doc: "Sets the URL schemes permitted on href and src attributes."
    ],
    add_url_schemes: [
      type: {:list, :string},
      default: [],
      doc: "Add additional whitelisted URL schemes without overwriting old ones."
    ],
    rm_url_schemes: [
      type: {:list, :string},
      default: [],
      doc: "Remove already-whitelisted attributes."
    ],
    url_relative: [
      type: {:or, [{:in, [:deny, :passthrough]}, {:tuple, [:atom, :string]}, {:tuple, [:atom, {:tuple, [:string, :string]}]}]},
      default: :passthrough,
      doc: "Configures the behavior for relative URLs: pass-through, resolve-with-base, or deny."
    ],
    link_rel: [
      type: {:or, [:string, nil]},
      default: "noopener noreferrer",
      doc: "Configures a `rel` attribute that will be added on links. Must be `nil` when `rel` is an allowed attribute."
    ],
    allowed_classes: [
      type: {:map, :string, {:list, :string}},
      default: %{},
      doc: "Sets the CSS classes that are allowed on specific tags."
    ],
    add_allowed_classes: [
      type: {:map, :string, {:list, :string}},
      default: %{},
      doc: "Add additional whitelisted classes without overwriting old ones."
    ],
    rm_allowed_classes: [
      type: {:map, :string, {:list, :string}},
      default: %{},
      doc: "Remove already-whitelisted attributes."
    ],
    strip_comments: [
      type: :boolean,
      default: true,
      doc: "Configures the handling of HTML comments."
    ],
    filter_style_properties: [
      type: {:or, [{:list, :string}, nil]},
      default: @default_filter_style_properties,
      doc: """
      Sets the CSS property names allowed in `style` attributes. Matching is
      case-sensitive.

      Defaults to the properties needed for inline syntax highlighting and text
      styling (plus the generated CSS custom properties when
      `:html_multi_themes` is configured), blocking positioning, overlay, and
      URL-fetching properties such as `position`, `z-index`, `background`, and
      `background-image`. Set to `nil` to allow any CSS property.

      Allowing the `style` tag, as in
      `add_tags: ["style"], rm_clean_content_tags: ["style"]`, turns the filter
      off and lets any CSS property through, because Ammonia can't filter
      properties while it keeps `<style>` elements, which can set any CSS
      anyway. Passing a list other than the default together with the `style`
      tag raises `ArgumentError`.
      """
    ],
    id_prefix: [
      type: {:or, [:string, nil]},
      default: nil,
      doc: "Prefixes all `id` attribute values with a given string. Note that the tag and attribute themselves must still be whitelisted."
    ]
  ]

  @default_sanitize_options NimbleOptions.validate!([], @sanitize_options_schema)

  @options_schema [
    extension: [
      type: :keyword_list,
      type_spec: quote(do: extension_options()),
      default: [],
      doc:
        "Enable extensions. See comrak's [ExtensionOptions](https://docs.rs/comrak/latest/comrak/struct.ExtensionOptions.html) for more info and examples.",
      keys: @extension_options_schema
    ],
    parse: [
      type: :keyword_list,
      type_spec: quote(do: parse_options()),
      default: [],
      doc:
        "Configure parsing behavior. See comrak's [ParseOptions](https://docs.rs/comrak/latest/comrak/struct.ParseOptions.html) for more info and examples.",
      keys: @parse_options_schema
    ],
    render: [
      type: :keyword_list,
      type_spec: quote(do: render_options()),
      default: [],
      doc:
        "Configure rendering behavior. See comrak's [RenderOptions](https://docs.rs/comrak/latest/comrak/struct.RenderOptions.html) for more info and examples.",
      keys: @render_options_schema
    ],
    syntax_highlight: [
      type: {:or, [{:keyword_list, @syntax_highlight_options_schema}, nil, {:in, [false]}]},
      type_spec: quote(do: syntax_highlight_options() | nil | false),
      default: nil,
      doc: """
        Apply syntax highlighting to code blocks.

        Defaults to `nil` (disabled).

        See `t:syntax_highlight_options/0` for options and examples,
        or check the [Syntax Highlight](https://mdex.hexdocs.pm/syntax_highlight.html) guide for more info.

      """
    ],
    sanitize: [
      type: {:or, [{:keyword_list, @sanitize_options_schema}, nil, {:in, [false]}]},
      type_spec: quote(do: sanitize_options() | nil | false),
      default: nil,
      doc: """
      Cleans HTML using [ammonia](https://crates.io/crates/ammonia) after rendering.

      It's disabled by default but you can enable its [conservative set of default options](https://docs.rs/ammonia/latest/ammonia/fn.clean.html) as:

          [sanitize: MDEx.Document.default_sanitize_options()]

      Or customize one of the options. For example, to disallow `<a>` tags:

          [sanitize: [rm_tags: ["a"]]]

      In the example above it will append `rm_tags: ["a"]` into the default set of options, essentially the same as:

          sanitize = Keyword.put(MDEx.Document.default_sanitize_options(), :rm_tags, ["a"])
          [sanitize: sanitize]

      Tags listed in `:allowed_classes` or `:add_allowed_classes` lose `class` from their default
      `:tag_attributes`, so the allowlist decides which classes are kept.

      To allow a `rel` attribute, also pass `link_rel: nil`.

      Set it to `nil` or `false` to disable it.

      See the [Safety](#module-safety) section for more info.
      """
    ],
    budget: [
      type:
        {:or,
         [
           {:keyword_list, parse_time: [type: {:or, [:non_neg_integer, nil]}], parse_memory: [type: {:or, [:non_neg_integer, nil]}]},
           nil
         ]},
      type_spec: quote(do: [parse_time: non_neg_integer() | nil, parse_memory: non_neg_integer() | nil] | nil),
      doc: """
      Limits parsing, using `[parse_time: milliseconds, parse_memory: bytes]`. A parse is cancelled
      once it runs longer than `:parse_time` or holds more than `:parse_memory` bytes of heap.
      Each limit defaults to no limit. A value of `0` or `nil` also means no limit.
      """
    ],
    auto_close: [
      type:
        {:or,
         [
           :boolean,
           {:keyword_list,
            links: [type: {:or, [{:in, [:text, :placeholder]}, {:tuple, [{:in, [:placeholder]}, :string]}]}],
            images: [type: {:or, [{:in, [:text, :placeholder]}, {:tuple, [{:in, [:placeholder]}, :string]}]}]}
         ]},
      type_spec: quote(do: boolean() | keyword()),
      doc: """
      Closes Markdown syntax left open at the end of the source.

      Defaults to `false`, and to `true` in `MDEx.stream/2`.
      A keyword list enables completion and sets independent `:links` and `:images`
      policies: `:text` keeps the label Markdown, `:placeholder` uses
      `mdex:incomplete-link`, and `{:placeholder, url}` uses a custom destination.
      Omitted policies default to `:placeholder`. Completed destinations are unchanged.
      Link policies also cover wikilinks and bare autolinks. Reference definitions
      keep the default placeholder because they can be shared by links and images.
      Custom destinations behave like ordinary URLs, including navigation, image
      requests, and sanitization. See the [Streaming guide](streaming.html).
      """
    ],
    streaming: [
      type: :boolean,
      doc: false
    ],
    assigns: [
      type: {:or, [:map, :keyword_list]},
      type_spec: quote(do: map() | keyword()),
      default: %{},
      doc: """
      A map or keyword list of assigns available for use in pipelines, plugins, and HEEx rendering.
      A keyword list is converted to a map.

      Assigns can be set at document creation time:

          MDEx.new(assigns: %{title: "My Doc"})

      Or dynamically using `MDEx.Document.assign/2` and `MDEx.Document.assign/3`:

          document
          |> MDEx.Document.assign(:title, "My Doc")
          |> MDEx.Document.assign(author: "Jane", version: 1)

      When rendering HEEx templates, assigns are available as `@variables`:

          MDEx.to_heex!(document, assigns: %{name: "World"})
          # In the template: Hello, {@name}!
      """
    ],
    plugins: [
      type: {:list, :any},
      default: [],
      doc: """
      A list of plugins to attach to the document.

      Each plugin may be one of:

      - `t:module/0` - A module that exposes `attach/1`
      - `{module, keyword}` - A module exposing `attach/2` with options
      - `(document -> document)` - A function that accepts and returns a document

      See the [Pipeline and Plugins](#module-pipeline-and-plugins) section for more info.

      ## Examples

          MDEx.to_html!("# Hello", plugins: [MDExGFM])

          MDEx.to_html!("# Hello", plugins: [{MDExMermaid, version: "11"}])
      """
    ],
    codefence_renderers: [
      type: :map,
      default: %{},
      doc: """
      Provide language-specific renderers for codefence blocks.

      See [Codefence Renderers examples](https://hexdocs.pm/mdex/codefence_renderers.html) for more info.
      """
    ]
  ]

  # Schemas are validated once here instead of on every `NimbleOptions.validate!/2`
  # call, and defaults are computed once instead of on every render.
  #
  # The `put_*_options/2` functions validate options but store them as given, so
  # they validate against schemas without defaults. Otherwise NimbleOptions would
  # validate every default value, such as the sanitize allowlists, on every call.
  # The errors are the same.
  without_defaults = fn schema -> Enum.map(schema, fn {key, spec} -> {key, Keyword.delete(spec, :default)} end) end

  #
  # NimbleOptions validation is quadratic in the number of options given, so each
  # option is also validated on its own against a one-key schema. Only when that
  # fails does the full schema run, to raise the same error it always did.
  @validation_schemas (for {name, schema} <- [
                             extension: @extension_options_schema,
                             parse: @parse_options_schema,
                             render: @render_options_schema,
                             syntax_highlight: @syntax_highlight_options_schema,
                             sanitize: @sanitize_options_schema
                           ],
                           into: %{} do
                         schema = without_defaults.(schema)
                         key_schemas = Map.new(schema, fn {key, spec} -> {key, NimbleOptions.new!([{key, spec}])} end)
                         {name, {NimbleOptions.new!(schema), key_schemas}}
                       end)

  @compiled_syntax_highlight_options_schema_with_defaults NimbleOptions.new!(@syntax_highlight_options_schema)

  @default_options NimbleOptions.validate!([], @options_schema)
  @default_extension_options NimbleOptions.validate!([], @extension_options_schema)
  @default_parse_options NimbleOptions.validate!([], @parse_options_schema)
  @default_render_options NimbleOptions.validate!([], @render_options_schema)

  @default_extension_options_map Map.new(@default_options[:extension])
  @default_parse_options_map Map.new(@default_options[:parse])
  @default_render_options_map Map.new(@default_options[:render])
  @default_options_extension @default_options[:extension]
  @default_options_parse @default_options[:parse]
  @default_options_render @default_options[:render]
  # What extension_map/1 and render_map/1 return for the defaults: the
  # deprecated :header_ids (nil by default) is dropped, and :unsafe is kept.
  @default_extension_native_map Map.delete(@default_extension_options_map, :header_ids)
  @default_render_native_map Map.put(@default_render_options_map, :unsafe, Keyword.get(@default_options[:render], :unsafe, false))

  @typedoc """
  Tree root of a Markdown document, including all children nodes.
  """
  @type t :: %__MODULE__{
          nodes: [md_node()],
          options: options(),
          registered_options: MapSet.t(),
          halted: boolean(),
          steps: [step()],
          private: %{}
        }

  defstruct nodes: [],
            sourcepos: %MDEx.Sourcepos{},
            buffer: [],
            options: [],
            registered_options: MapSet.new(@built_in_options),
            halted: false,
            steps: [],
            current_steps: [],
            private: %{}

  @typedoc """
  Fragment of a Markdown document, a single node. May contain children nodes.
  """
  @type md_node ::
          MDEx.FrontMatter.t()
          | MDEx.BlockQuote.t()
          | MDEx.List.t()
          | MDEx.ListItem.t()
          | MDEx.DescriptionList.t()
          | MDEx.DescriptionItem.t()
          | MDEx.DescriptionTerm.t()
          | MDEx.DescriptionDetails.t()
          | MDEx.CodeBlock.t()
          | MDEx.HtmlBlock.t()
          | MDEx.Paragraph.t()
          | MDEx.Heading.t()
          | MDEx.ThematicBreak.t()
          | MDEx.FootnoteDefinition.t()
          | MDEx.FootnoteReference.t()
          | MDEx.Table.t()
          | MDEx.TableRow.t()
          | MDEx.TableCell.t()
          | MDEx.Text.t()
          | MDEx.TaskItem.t()
          | MDEx.SoftBreak.t()
          | MDEx.LineBreak.t()
          | MDEx.Code.t()
          | MDEx.HtmlInline.t()
          | MDEx.Raw.t()
          | MDEx.Emph.t()
          | MDEx.Strong.t()
          | MDEx.Strikethrough.t()
          | MDEx.Highlight.t()
          | MDEx.Insert.t()
          | MDEx.Superscript.t()
          | MDEx.Link.t()
          | MDEx.Image.t()
          | MDEx.ShortCode.t()
          | MDEx.Math.t()
          | MDEx.MultilineBlockQuote.t()
          | MDEx.Escaped.t()
          | MDEx.WikiLink.t()
          | MDEx.Underline.t()
          | MDEx.Subscript.t()
          | MDEx.SpoileredText.t()
          | MDEx.Subtext.t()
          | MDEx.EscapedTag.t()
          | MDEx.Alert.t()
          | MDEx.Callout.t()
          | MDEx.CalloutTitle.t()
          | MDEx.CommentInline.t()
          | MDEx.MultilineComment.t()
          | MDEx.BlockId.t()
          | MDEx.LinkReferenceDefinition.t()
          | MDEx.GridTable.t()
          | MDEx.GridTableRow.t()
          | MDEx.GridTableCell.t()
          | MDEx.MathBlock.t()
          | MDEx.BlockDirective.t()
          | MDEx.HeexBlock.t()
          | MDEx.HeexInline.t()

  @typedoc """
  Step in a pipeline.

  It's a function that receives a `t:MDEx.Document.t/0` struct and must return either one of the following:

    - a `t:MDEx.Document.t/0` struct
    - a tuple with a `t:MDEx.Document.t/0` struct and an `t:Exception.t/0` as `{document, exception}`
    - a tuple with a module, function and arguments which will be invoked with `apply/3`
  """
  @type step() ::
          (t() -> t())
          | (t() -> {t(), Exception.t()})
          | (t() -> {module(), atom(), [term()]})

  @typedoc """
  Selector used to match nodes in the document.

  Valid selectors can be the module or struct, an atom representing the node name, or a function that receives a node and returns a boolean.

  See `MDEx.Document` for more info and examples.
  """
  @type selector :: md_node() | module() | atom() | (md_node() -> boolean())

  @typedoc """
  A list of plugins to attach to a document.

  Each plugin may be one of:

  - `t:module/0` - A module that exposes `attach/1`, where the `t:MDEx.Document.t/0` is the only parameter
  - `{module, keyword}` - A module exposing `attach/2`, where the `t:MDEx.Document.t/0` is
    the first parameter, and the second parameter is a keyword option list
  - `(document -> document)` - A function that accepts a `t:MDEx.Document.t/0` and returns one
  """
  @type plugins :: [module() | {module(), keyword()} | (t() -> t())]

  @doc """
  Returns all default options.

  ```elixir
  #{inspect(@default_options, pretty: true, limit: :infinity, printable_limit: :infinity)}
  ```
  """
  @spec default_options() :: options()
  def default_options, do: @default_options

  @doc """
  Returns the default `:extension` options.

  ```elixir
  #{inspect(@default_extension_options, pretty: true, limit: :infinity, printable_limit: :infinity)}
  ```
  """
  @spec default_extension_options() :: extension_options()
  def default_extension_options, do: @default_extension_options

  @doc """
  Returns the default `:parse` options.

  ```elixir
  #{inspect(@default_parse_options, pretty: true, limit: :infinity, printable_limit: :infinity)}
  ```
  """
  @spec default_parse_options() :: parse_options()
  def default_parse_options, do: @default_parse_options

  @doc """
  Returns the default `:render` options.

  ```elixir
  #{inspect(@default_render_options, pretty: true, limit: :infinity, printable_limit: :infinity)}
  ```
  """
  @spec default_render_options() :: render_options()
  def default_render_options, do: @default_render_options

  @doc """
  Returns the default `:syntax_highlight` options.

  ```elixir
  nil
  ```
  """
  @spec default_syntax_highlight_options() :: nil
  def default_syntax_highlight_options, do: nil

  @doc """
  Returns the default `:sanitize` options.

  ```elixir
  #{inspect(@default_sanitize_options, pretty: true, limit: :infinity, printable_limit: :infinity)}
  ```
  """
  @spec default_sanitize_options() :: sanitize_options()
  def default_sanitize_options, do: @default_sanitize_options

  @doc false
  def sanitize_options_schema, do: @sanitize_options_schema

  @doc false
  # `sanitize: MDEx.default_sanitize_options()` is the usual way to turn sanitizing
  # on, and the defaults are valid, so they skip validating their long allowlists.
  # `===` rather than a pattern: the default list is the same literal term, so this
  # is a pointer check instead of walking every allowlist.
  def validate_sanitize_options!(options) when options === @default_sanitize_options, do: options
  def validate_sanitize_options!(options), do: validate_options!(options, :sanitize)

  defp validate_options!(options, name) do
    {schema, key_schemas} = Map.fetch!(@validation_schemas, name)
    if valid_by_key?(options, key_schemas, %{}), do: options, else: NimbleOptions.validate!(options, schema)
  end

  # Repeated or unknown keys go to the full schema.
  defp valid_by_key?([], _key_schemas, _seen), do: true

  defp valid_by_key?([{key, value} | rest], key_schemas, seen) when not is_map_key(seen, key) do
    case key_schemas do
      %{^key => schema} ->
        match?({:ok, _}, NimbleOptions.validate([{key, value}], schema)) and
          valid_by_key?(rest, key_schemas, Map.put(seen, key, true))

      _ ->
        false
    end
  end

  defp valid_by_key?(_options, _key_schemas, _seen), do: false

  @doc """
  Registers a list of valid options that can be used by steps in the document pipeline.

  ## Examples

      iex> document = MDEx.new()
      iex> document = MDEx.Document.register_options(document, [:mermaid_version])
      iex> document = MDEx.Document.put_options(document, mermaid_version: "11")
      iex> document.options[:mermaid_version]
      "11"

      iex> MDEx.new(rendr: [unsafe: true])
      ** (ArgumentError) unknown option :rendr. Did you mean :render?

  """
  @spec register_options(t(), [atom()]) :: t()
  def register_options(%MDEx.Document{} = document, options) when is_list(options) do
    update_in(document.registered_options, &MapSet.union(&1, MapSet.new(options)))
  end

  @doc """
  Merges options into the document options.

  This function handles both built-in options (`:extension`, `:parse`, `:render`, `:syntax_highlight`, and `:sanitize`)
  and user-defined options that have been registered with `register_options/2`.

  ## Examples

      iex> document = MDEx.Document.register_options(MDEx.new(), [:custom_option])
      iex> document = MDEx.Document.put_options(document, [
      ...>   extension: [table: true],
      ...>   custom_option: "value"
      ...> ])
      iex> MDEx.Document.get_option(document, :extension)[:table]
      true
      iex> MDEx.Document.get_option(document, :custom_option)
      "value"

  Built-in options are validated against their respective schemas:

      iex> try do
      ...>   MDEx.Document.put_options(MDEx.new(), [extension: [invalid: true]])
      ...> rescue
      ...>   NimbleOptions.ValidationError -> :error
      ...> end
      :error

  """
  @spec put_options(t(), keyword()) :: t()
  def put_options(%MDEx.Document{} = document, [] = _options) do
    document
  end

  def put_options(%MDEx.Document{} = document, options) when is_list(options) do
    Enum.reduce(options, document, fn
      {name, options}, acc when name in @built_in_options ->
        put_built_in_options(acc, [{name, options}])

      {name, value}, acc ->
        put_user_options(acc, [{name, value}])
    end)
  end

  @doc false
  def put_built_in_options(document, options) when is_list(options) do
    options = Keyword.take(options, @built_in_options)

    Enum.reduce(options, document, fn
      {:extension, options}, acc ->
        put_extension_options(acc, options)

      {:render, options}, acc ->
        put_render_options(acc, options)

      {:parse, options}, acc ->
        put_parse_options(acc, options)

      {:syntax_highlight, options}, acc ->
        put_syntax_highlight_options(acc, options)

      {:sanitize, options}, acc ->
        put_sanitize_options(acc, options)

      {:budget, value}, acc ->
        NimbleOptions.validate!([budget: value], Keyword.take(@options_schema, [:budget]))
        %{acc | options: Keyword.put(acc.options || [], :budget, value)}

      {name, value}, acc when name in [:auto_close, :streaming] ->
        if name == :streaming, do: validate_boolean!(value, name), else: validate_auto_close!(value)

        acc
        |> Map.update!(:options, &Keyword.put(&1 || [], :auto_close, value))
        |> Document.put_private(:auto_close, value)

      {:assigns, value}, acc ->
        %{acc | options: Keyword.put(acc.options || [], :assigns, normalize_assigns!(value))}

      {:plugins, plugins}, acc ->
        put_plugins(acc, plugins)

      {:codefence_renderers, renderers}, acc ->
        put_codefence_renderers(acc, renderers)
    end)
  end

  @doc false
  def put_user_options(document, options) when is_list(options) do
    options = Keyword.take(options, Keyword.keys(options) -- @built_in_options)
    validate_user_options(options, document.registered_options)
    %{document | options: Keyword.merge(document.options, options)}
  end

  defp validate_user_options([{name, _value} | rest], registered) do
    if name in registered do
      validate_user_options(rest, registered)
    else
      case did_you_mean(Atom.to_string(name), registered) do
        {similar, score} when score > 0.8 ->
          raise ArgumentError, "unknown option #{inspect(name)}. Did you mean :#{similar}?"

        _ ->
          raise ArgumentError, "unknown option #{inspect(name)}"
      end
    end
  end

  defp validate_user_options([], _registered) do
    true
  end

  defp did_you_mean(option, registered) do
    registered
    |> Enum.map(&to_string/1)
    |> Enum.reduce({nil, 0}, &max_similar(&1, option, &2))
  end

  defp max_similar(option, registered, {_, current} = best) do
    score = String.jaro_distance(option, registered)
    if score < current, do: best, else: {option, score}
  end

  @doc false
  @spec validate_keyword_list!(term(), atom()) :: keyword()
  def validate_keyword_list!(options, name) do
    if Keyword.keyword?(options), do: options, else: raise_invalid_option!(name, options)
  end

  @doc false
  @spec validate_boolean!(term(), atom()) :: boolean()
  def validate_boolean!(value, name) do
    if is_boolean(value), do: value, else: raise_invalid_option!(name, value)
  end

  @doc false
  def validate_auto_close!(value) do
    NimbleOptions.validate!([auto_close: value], Keyword.take(@options_schema, [:auto_close]))
    value
  end

  @doc false
  @spec normalize_assigns!(term()) :: map()
  def normalize_assigns!(assigns) when is_map(assigns), do: assigns
  def normalize_assigns!(assigns) when is_list(assigns), do: assigns |> validate_keyword_list!(:assigns) |> Map.new()
  def normalize_assigns!(assigns), do: raise_invalid_option!(:assigns, assigns)

  # Reports an invalid top-level value the way `@options_schema` would, naming the option.
  defp raise_invalid_option!(name, value) do
    {:error, error} = NimbleOptions.validate([{name, value}], Keyword.take(@options_schema, [name]))
    raise error
  end

  @doc """
  Updates the document's `:extension` options.

  ## Examples

      iex> document = MDEx.Document.put_extension_options(MDEx.new(), table: true)
      iex> MDEx.Document.get_option(document, :extension)[:table]
      true

  """
  @spec put_extension_options(t(), extension_options()) :: t()
  def put_extension_options(%MDEx.Document{} = document, options) when is_list(options) do
    validate_keyword_list!(options, :extension)
    validate_options!(options, :extension)

    %{
      document
      | options:
          update_in(document.options, [:extension], fn extension ->
            Keyword.merge(extension || [], options)
          end)
    }
  end

  def put_extension_options(%MDEx.Document{}, options), do: raise_invalid_option!(:extension, options)

  @doc """
  Updates the document's `:render` options.

  ## Examples

      iex> document = MDEx.Document.put_render_options(MDEx.new(), escape: true)
      iex> MDEx.Document.get_option(document, :render)[:escape]
      true

  """
  @spec put_render_options(t(), render_options()) :: t()
  def put_render_options(%MDEx.Document{} = document, options) when is_list(options) do
    validate_keyword_list!(options, :render)
    {unsafe_, options} = Keyword.pop(options, :unsafe_, false)
    options = Keyword.put_new(options, :unsafe, unsafe_)

    validate_options!(options, :render)

    %{
      document
      | options:
          update_in(document.options, [:render], fn render ->
            Keyword.merge(render || [], options)
          end)
    }
  end

  def put_render_options(%MDEx.Document{}, options), do: raise_invalid_option!(:render, options)

  @doc """
  Updates the document's `:parse` options.

  ## Examples

      iex> document = MDEx.Document.put_parse_options(MDEx.new(), smart: true)
      iex> MDEx.Document.get_option(document, :parse)[:smart]
      true

  """
  @spec put_parse_options(t(), parse_options()) :: t()
  def put_parse_options(%MDEx.Document{} = document, options) when is_list(options) do
    validate_keyword_list!(options, :parse)
    validate_options!(options, :parse)

    %{
      document
      | options:
          update_in(document.options, [:parse], fn parse ->
            Keyword.merge(parse || [], options)
          end)
    }
  end

  def put_parse_options(%MDEx.Document{}, options), do: raise_invalid_option!(:parse, options)

  @doc """
  Updates the document's `:syntax_highlight` options.

  ## Examples

      iex> document = MDEx.Document.put_syntax_highlight_options(MDEx.new(), formatter: :html_linked)
      iex> MDEx.Document.get_option(document, :syntax_highlight)[:formatter]
      :html_linked

  """
  @spec put_syntax_highlight_options(t(), syntax_highlight_options() | nil | false) :: t()
  def put_syntax_highlight_options(%MDEx.Document{} = document, nil = _options) do
    %{
      document
      | options:
          update_in(document.options, [:syntax_highlight], fn _syntax_highlight ->
            nil
          end)
    }
  end

  def put_syntax_highlight_options(%MDEx.Document{} = document, false = _options) do
    put_syntax_highlight_options(document, nil)
  end

  def put_syntax_highlight_options(%MDEx.Document{} = document, options) when is_list(options) do
    validate_keyword_list!(options, :syntax_highlight)
    validate_options!(options, :syntax_highlight)

    %{
      document
      | options:
          update_in(document.options, [:syntax_highlight], fn syntax_highlight ->
            Keyword.merge(syntax_highlight || [], options)
          end)
    }
  end

  def put_syntax_highlight_options(%MDEx.Document{}, options), do: raise_invalid_option!(:syntax_highlight, options)

  @doc """
  Updates the document's `:sanitize` options.

  ## Examples

      iex> document = MDEx.Document.put_sanitize_options(MDEx.new(), add_tags: ["MyComponent"])
      iex> MDEx.Document.get_option(document, :sanitize)[:add_tags]
      ["MyComponent"]

  """
  @spec put_sanitize_options(t(), sanitize_options() | nil | false) :: t()
  def put_sanitize_options(%MDEx.Document{} = document, nil = _options) do
    %{
      document
      | options:
          update_in(document.options, [:sanitize], fn _syntax_highlight ->
            nil
          end)
    }
  end

  def put_sanitize_options(%MDEx.Document{} = document, options) when is_list(options) do
    validate_keyword_list!(options, :sanitize)
    # Only the given keys are stored, so later calls merge into earlier ones.
    # Defaults are filled in by adapt_sanitize_options/1.
    validate_sanitize_options!(options)

    %{
      document
      | options:
          update_in(document.options, [:sanitize], fn
            nil -> options
            sanitize -> Keyword.merge(sanitize, options)
          end)
    }
  end

  def put_sanitize_options(%MDEx.Document{} = document, true = _options) do
    IO.warn("""
    sanitize: true is deprecated. Pass :sanitize options instead, for example:

      sanitize: MDEx.default_sanitize_options()

    MDEx.default_sanitize_options() is the same behavior as [sanitize: true]

    """)

    put_sanitize_options(document, default_sanitize_options())
  end

  def put_sanitize_options(%MDEx.Document{} = document, false = _options) do
    put_sanitize_options(document, nil)
  end

  def put_sanitize_options(%MDEx.Document{}, options), do: raise_invalid_option!(:sanitize, options)

  @doc """
  Attaches plugins to the document.

  Plugins can be specified as:

  - A module atom (calls `Module.attach(document)`)
  - A tuple `{module, options}` (calls `Module.attach(document, options)`)
  - A function `(document -> document)`

  ## Examples

      iex> defmodule MyPlugin do
      ...>   def attach(doc, opts \\\\ []) do
      ...>     MDEx.Document.put_extension_options(doc, table: true)
      ...>   end
      ...> end
      iex> doc = MDEx.Document.put_plugins(MDEx.new(), [MyPlugin])
      iex> MDEx.Document.get_option(doc, :extension)[:table]
      true

      iex> attach_fn = fn doc -> MDEx.Document.put_extension_options(doc, strikethrough: true) end
      iex> doc = MDEx.Document.put_plugins(MDEx.new(), [attach_fn])
      iex> MDEx.Document.get_option(doc, :extension)[:strikethrough]
      true

  Note that you can also use the pipeline `Plugin.attach(document)` style:

      MDEx.new()
      |> MyPlugin.attach(option: "value")
      |> MDEx.to_html!()

  """
  @spec put_plugins(t(), plugins()) :: t()
  def put_plugins(%MDEx.Document{} = document, plugins) when is_list(plugins) do
    Enum.reduce(plugins, document, &attach_plugin/2)
  end

  def put_plugins(%MDEx.Document{}, plugins), do: raise_invalid_option!(:plugins, plugins)

  @doc """
  Updates the document's `:codefence_renderers` option.

  Codefence renderers allow to customize how code blocks are rendered based on their info string.

  See [Codefence Renderers examples](https://hexdocs.pm/mdex/codefence_renderers.html) for more info.

  ## Example

  Given a Markdown containing a code block with `chart` as info string:

      ```chart
      {"type": "bar", "width": 630, "height": 410, "title_text": "Weekly Revenue", ...
      ```

  Provide a custom renderer for `chart` code blocks to customize what will be rendered in that block (the key must match the info string):

      codefence_renderers: %{
        "chart" => fn _lang, _meta, code -> SvgCharts.render!(code) end
      }

  """
  @spec put_codefence_renderers(t(), map()) :: t()
  def put_codefence_renderers(%MDEx.Document{} = document, renderers) when renderers in [nil, %{}] do
    %{
      document
      | options:
          update_in(document.options, [:codefence_renderers], fn _renderers ->
            %{}
          end)
    }
  end

  def put_codefence_renderers(%MDEx.Document{} = document, renderers) when is_map(renderers) do
    %{
      document
      | options:
          update_in(document.options, [:codefence_renderers], fn old ->
            Map.merge(old || %{}, renderers)
          end)
    }
  end

  def put_codefence_renderers(%MDEx.Document{}, renderers), do: raise_invalid_option!(:codefence_renderers, renderers)

  defp attach_plugin(plugin, doc) when is_atom(plugin) do
    {:module, _} = Code.ensure_loaded(plugin)
    plugin.attach(doc)
  end

  defp attach_plugin({plugin, opts}, doc) when is_atom(plugin) do
    {:module, _} = Code.ensure_loaded(plugin)
    plugin.attach(doc, opts)
  end

  defp attach_plugin(plugin, doc) when is_function(plugin, 1) do
    plugin.(doc)
  end

  @doc """
  Retrieves an option value from the document.

  ## Examples

      iex> document = MDEx.new(render: [escape: true])
      iex> MDEx.Document.get_option(document, :render)[:escape]
      true
  """
  @spec get_option(t(), atom(), term()) :: term()
  def get_option(%MDEx.Document{} = document, key, default \\ nil) when is_atom(key) do
    Keyword.get(document.options, key, default)
  end

  @doc """
  Adds key-value pairs to the document assigns.

  ## Examples

      iex> document = MDEx.Document.assign(MDEx.new(), title: "Hello", author: "Jane")
      iex> MDEx.Document.get_option(document, :assigns)
      %{title: "Hello", author: "Jane"}

      iex> document = MDEx.Document.assign(MDEx.new(), %{title: "Hello"})
      iex> MDEx.Document.get_option(document, :assigns)
      %{title: "Hello"}

  """
  @spec assign(t(), keyword() | map()) :: t()
  def assign(%MDEx.Document{} = document, keyword_or_map) when is_list(keyword_or_map) or is_map(keyword_or_map) do
    assigns = get_option(document, :assigns, %{})
    new_assigns = Map.merge(assigns, Map.new(keyword_or_map))
    %{document | options: Keyword.put(document.options, :assigns, new_assigns)}
  end

  @doc """
  Adds a key-value pair to the document assigns.

  ## Examples

      iex> document = MDEx.Document.assign(MDEx.new(), :title, "Hello")
      iex> MDEx.Document.get_option(document, :assigns)
      %{title: "Hello"}

  """
  @spec assign(t(), atom(), term()) :: t()
  def assign(%MDEx.Document{} = document, key, value) when is_atom(key) do
    assign(document, [{key, value}])
  end

  @doc """
  Retrieves one of the `t:sanitize_options/0` options from the document.

  ## Examples

      iex> document =
      ...>   MDEx.new()
      ...>   |> MDEx.Document.put_sanitize_options(add_tags: ["x-component"])
      iex> MDEx.Document.get_sanitize_option(document, :add_tags)
      ["x-component"]
  """
  @spec get_sanitize_option(t(), atom(), term()) :: term()
  def get_sanitize_option(%MDEx.Document{} = document, key, default \\ nil) when is_atom(key) do
    document
    |> get_option(:sanitize, [])
    |> Keyword.get(key, default)
  end

  @doc """
  Returns `true` if the document has the `:sanitize` option set, otherwise `false`.
  """
  @spec sanitize_enabled?(t()) :: boolean()
  def sanitize_enabled?(%MDEx.Document{} = document) do
    case get_option(document, :sanitize) do
      nil -> false
      _ -> true
    end
  end

  @doc false
  @deprecated "Use sanitize_enabled?/1 instead"
  @spec is_sanitize_enabled(t()) :: boolean()
  # credo:disable-for-next-line Credo.Check.Readability.PredicateFunctionNames
  def is_sanitize_enabled(%MDEx.Document{} = document), do: sanitize_enabled?(document)

  @doc """
  Retrieves a private value from the document.

  ## Examples

      iex> document = MDEx.new() |> MDEx.Document.put_private(:count, 2)
      iex> MDEx.Document.get_private(document, :count)
      2
  """
  @spec get_private(t(), atom(), default) :: term() | default when default: var
  def get_private(%MDEx.Document{} = document, key, default \\ nil) when is_atom(key) do
    Map.get(document.private, key, default)
  end

  @doc """
  Updates a value in the document's private storage using a function.

  ## Examples

      iex> document = MDEx.new() |> MDEx.Document.put_private(:count, 1)
      iex> document = MDEx.Document.update_private(document, :count, 0, &(&1 + 1))
      iex> MDEx.Document.get_private(document, :count)
      2
  """
  @spec update_private(t(), key :: atom(), default :: term(), (term() -> term())) :: t()
  def update_private(%MDEx.Document{} = document, key, default, fun) when is_atom(key) and is_function(fun, 1) do
    update_in(document.private, &Map.update(&1, key, default, fun))
  end

  @doc """
  Stores a value in the document's private storage.

  ## Examples

      iex> document = MDEx.Document.put_private(MDEx.new(), :mermaid_version, "11")
      iex> MDEx.Document.get_private(document, :mermaid_version)
      "11"
  """
  @spec put_private(t(), atom(), term()) :: t()
  def put_private(%MDEx.Document{} = document, key, value) when is_atom(key) do
    put_in(document.private[key], value)
  end

  @doc """
  Appends steps to the end of the existing document's step list.

  ## Examples

      iex> document = MDEx.new()
      iex> document = MDEx.Document.append_steps(
      ...>   document,
      ...>   enable_tables: fn doc -> MDEx.Document.put_extension_options(doc, table: true) end
      ...> )
      iex> document
      ...> |> MDEx.Document.run()
      ...> |> MDEx.Document.get_option(:extension)
      ...> |> Keyword.get(:table)
      true

  """
  @spec append_steps(t(), keyword(step())) :: t()
  def append_steps(%MDEx.Document{} = document, steps) do
    %{
      document
      | steps: document.steps ++ steps,
        current_steps: document.current_steps ++ Keyword.keys(steps)
    }
  end

  @doc """
  Prepends steps to the beginning of the existing document's step list.
  """
  @spec prepend_steps(t(), keyword(step())) :: t()
  def prepend_steps(%MDEx.Document{} = document, steps) do
    %{
      document
      | steps: steps ++ document.steps,
        current_steps: Keyword.keys(steps) ++ document.current_steps
    }
  end

  @doc """
  Halts the document pipeline execution.

  This function is used to stop the pipeline from processing any further steps. Once a pipeline
  is halted, no more steps will be executed. This is useful for plugins that need to stop
  processing when certain conditions are met or when an error occurs.

  ## Examples

      iex> document = MDEx.Document.halt(MDEx.new())
      iex> document.halted
      true

  """
  @spec halt(t()) :: t()
  def halt(%MDEx.Document{} = document) do
    put_in(document.halted, true)
  end

  @doc """
  Halts the document pipeline execution with an exception.
  """
  @spec halt(t(), Exception.t()) :: {t(), Exception.t()}
  def halt(%MDEx.Document{} = document, %_{__exception__: true} = exception) do
    {put_in(document.halted, true), exception}
  end

  @doc """
  Executes the document pipeline.

  This function performs some main operations:

  1. Processes buffered markdown: If there are any markdown chunks in the buffer (added via `put_markdown/3` for example),
     they are parsed and added to the document. If the document already has nodes, they are combined with the buffer.

  2. Closes Markdown syntax left open at the end of the buffer, when `:auto_close` is set.

  3. Executes pipeline steps: All registered steps (added via `append_steps/2` or `prepend_steps/2`) are
     executed in order. Steps can transform the document or halt the pipeline.

  With `auto_close: true`, don't call `run/1` after each incoming chunk.
  It can close formatting before the rest of the text arrives. Use `MDEx.stream/2`
  for chunked Markdown.

  See `MDEx.new/1` for more info.

  ## Examples

  Processing buffered markdown:

      iex> document =
      ...>   MDEx.new(markdown: "# First\\n")
      ...>   |> MDEx.Document.put_markdown("# Second")
      ...>   |> MDEx.Document.run()
      iex> document.nodes
      [
        %MDEx.Heading{nodes: [%MDEx.Text{literal: "First", sourcepos: %MDEx.Sourcepos{start: {1, 3}, end: {1, 7}}}], level: 1, setext: false, closed: false, sourcepos: %MDEx.Sourcepos{start: {1, 1}, end: {1, 7}}},
        %MDEx.Heading{nodes: [%MDEx.Text{literal: "Second", sourcepos: %MDEx.Sourcepos{start: {2, 3}, end: {2, 8}}}], level: 1, setext: false, closed: false, sourcepos: %MDEx.Sourcepos{start: {2, 1}, end: {2, 8}}}
      ]

  Executing pipeline steps:

      iex> document =
      ...>   MDEx.new()
      ...>   |> MDEx.Document.append_steps(add_heading: fn doc ->
      ...>     heading = %MDEx.Heading{nodes: [%MDEx.Text{literal: "Intro"}], level: 1, setext: false}
      ...>     MDEx.Document.put_node_in_document_root(doc, heading, :top)
      ...>   end)
      ...>   |> MDEx.Document.run()
      iex> document.nodes
      [%MDEx.Heading{nodes: [%MDEx.Text{literal: "Intro"}], level: 1, setext: false}]

  """
  @spec run(t()) :: t()
  def run(%MDEx.Document{} = document) do
    document
    |> process_buffer()
    |> do_run()
  end

  defp do_run(%MDEx.Document{halted: true} = document), do: document

  defp do_run(%{current_steps: [step | rest]} = document) do
    step = Keyword.fetch!(document.steps, step)

    # TODO: run_error
    case run_step(step, document) |> process_buffer() do
      {%MDEx.Document{} = document, exception} ->
        {document, exception}

      %MDEx.Document{halted: true} = document ->
        document

      %MDEx.Document{} = document ->
        do_run(%{document | current_steps: rest})
    end
  end

  defp do_run({%MDEx.Document{} = document, exception}) do
    {document, exception}
  end

  defp do_run(%{current_steps: []} = document) do
    process_buffer(document)
  end

  defp run_step(step, state) when is_function(step, 1) do
    step.(state)
  end

  defp run_step({mod, fun, args}, state) when is_atom(mod) and is_atom(fun) and is_list(args) do
    apply(mod, fun, [state | args])
  end

  defp process_buffer({%MDEx.Document{}, _} = halted), do: halted

  defp process_buffer(%MDEx.Document{halted: true} = halted), do: halted

  defp process_buffer(%{buffer: []} = document), do: document

  defp process_buffer(%{nodes: []} = document) do
    buffer = buffer_to_binary(document.buffer)
    flush_buffer(document, buffer)
  end

  defp process_buffer(%{nodes: [_ | _]} = document) do
    case render_existing_nodes(document) do
      {:ok, existing_markdown} ->
        buffer = merge_with_existing(document, existing_markdown)
        document = clear_pending_html(document)
        flush_buffer(document, buffer)

      {:error, halted} ->
        halted
    end
  end

  defp process_buffer(document), do: document

  defp flush_buffer(document, buffer) do
    {buffer, document} =
      if Document.get_private(document, :auto_close, false) do
        state = Document.get_private(document, :fragment_state)
        options = Keyword.take(document.options, [:extension, :parse, :auto_close])
        {completed, new_state} = MDEx.FragmentParser.complete_with_state(buffer, state, options)
        {completed, Document.put_private(document, :fragment_state, new_state)}
      else
        {buffer, document}
      end

    case Comrak.parse_document(buffer, MDEx.__rust_options__(document.options)) do
      {:ok, %{nodes: nodes}} -> %{document | nodes: ComrakConverter.to_mdex(nodes), buffer: []}
      {:error, error} -> halt(document, error)
    end
  end

  defp render_existing_nodes(document) do
    document = %{document | buffer: [], current_steps: [], steps: []}

    case Comrak.document_to_commonmark(ComrakConverter.from_mdex(document), MDEx.__rust_options__(document.options)) do
      {:ok, markdown} -> {:ok, markdown}
      {:error, error} -> {:error, halt(document, error)}
    end
  end

  @doc false
  def unparsed_markdown(%MDEx.Document{nodes: [], buffer: [_ | _] = buffer, current_steps: [], halted: false} = document) do
    if get_private(document, :auto_close, false) do
      :error
    else
      {:ok, buffer_to_binary(buffer)}
    end
  end

  def unparsed_markdown(%MDEx.Document{}), do: :error

  defp buffer_to_binary(buffer) do
    buffer
    |> Enum.reverse()
    |> IO.iodata_to_binary()
  end

  defp merge_with_existing(%{nodes: nodes, buffer: buffer} = document, existing_markdown) do
    last_node = List.last(nodes)
    state = Document.get_private(document, :fragment_state)
    buffer = buffer ++ [pending_html(document)]
    MDEx.FragmentParser.merge_stream_buffer(existing_markdown, buffer, last_node, state)
  end

  defp pending_html(%{private: %{fragment_state: %MDEx.FragmentParser.State{pending_html: pending_html}}}) do
    pending_html || ""
  end

  defp pending_html(_document), do: ""

  defp clear_pending_html(%{private: %{fragment_state: %MDEx.FragmentParser.State{} = state}} = document) do
    put_private(document, :fragment_state, %{state | pending_html: nil})
  end

  defp clear_pending_html(document), do: document

  @deprecated "Use MDEx.parse_document/2 or MDEx.Document.put_markdown/1 instead"
  def parse_markdown(%Document{} = document, markdown) when is_binary(markdown) do
    document
    |> put_markdown(markdown)
    |> run()
  end

  @deprecated "Use MDEx.parse_document/2 or MDEx.Document.put_markdown/1 instead"
  def parse_markdown!(%Document{} = document, markdown) when is_binary(markdown) do
    case parse_markdown(document, markdown) do
      {%Document{}, exception} -> raise exception
      %Document{} = document -> document
    end
  end

  @doc """
  Inserts `node` into the document root at the specified `position`.

    - By default, the node is inserted at the top of the document.
    - Node must be a single valid fragment node like a `MDEx.Heading`, `MDEx.HtmlBlock`, or `MDEx.HeexBlock`.
    - Invalid nodes, including lists of nodes, leave the document unchanged at either position.

  ## Examples

      iex> document =
      ...>   MDEx.new(markdown: "# Doc")
      ...>   |> MDEx.Document.append_steps(append_node: fn document ->
      ...>     html_block = %MDEx.HtmlBlock{literal: "<p>Hello</p>"}
      ...>     MDEx.Document.put_node_in_document_root(document, html_block, :bottom)
      ...>   end)
      iex> MDEx.to_html(document, render: [unsafe: true])
      {:ok, "<h1>Doc</h1>\\n<p>Hello</p>"}

  """
  @spec put_node_in_document_root(t(), MDEx.Document.md_node(), position :: :top | :bottom) :: t()
  def put_node_in_document_root(document, node, position \\ :top)

  def put_node_in_document_root(%MDEx.Document{} = document, node, :top = _position) do
    case is_struct(node) and fragment?(node) do
      true ->
        nodes = [node | document.nodes]
        %{document | nodes: nodes}

      false ->
        document
    end
  end

  def put_node_in_document_root(%MDEx.Document{} = document, node, :bottom = _position) do
    case is_struct(node) and fragment?(node) do
      true ->
        nodes = document.nodes ++ [node]
        %{document | nodes: nodes}

      false ->
        document
    end
  end

  @doc """
  Adds Markdown to the document buffer.

  Use this to compose a document from separate pieces of Markdown. Any AST edit
  made by a pipeline step or by inserting nodes is kept when more Markdown is
  added later.

  > #### Not for streaming {: .warning}
  >
  > Keeping those AST edits means `run/1` renders the current AST back to
  > Markdown before parsing the buffer with it, so each call costs a full render
  > plus a full parse of everything added so far.
  >
  > That round trip also loses what the AST does not store: blank lines between
  > blocks, whether a list is loose or tight, and a table's delimiter row. Adding
  > one chunk at a time therefore changes the output — two paragraphs merge into
  > one, a loose list turns tight, and a table's `|---|` row becomes a data row.
  >
  > With `auto_close: true`, a run can also close formatting too early.
  > Later chunks won't undo it.
  >
  > For Markdown arriving in chunks use `MDEx.stream/2`, which keeps the source
  > text instead of the AST.

  ## Examples

      iex> document =
      ...>   MDEx.new(markdown: "# First\\n")
      ...>   |> MDEx.Document.put_markdown("# Second")
      ...>   |> MDEx.Document.run()
      iex> document.nodes
      [
        %MDEx.Heading{nodes: [%MDEx.Text{literal: "First", sourcepos: %MDEx.Sourcepos{start: {1, 3}, end: {1, 7}}}], level: 1, setext: false, closed: false, sourcepos: %MDEx.Sourcepos{start: {1, 1}, end: {1, 7}}},
        %MDEx.Heading{nodes: [%MDEx.Text{literal: "Second", sourcepos: %MDEx.Sourcepos{start: {2, 3}, end: {2, 8}}}], level: 1, setext: false, closed: false, sourcepos: %MDEx.Sourcepos{start: {2, 1}, end: {2, 8}}}
      ]

      iex> document =
      ...>   MDEx.new(markdown: "# Last")
      ...>   |> MDEx.Document.put_markdown("# First\\n", :top)
      ...>   |> MDEx.Document.run()
      iex> document.nodes
      [
        %MDEx.Heading{nodes: [%MDEx.Text{literal: "First", sourcepos: %MDEx.Sourcepos{start: {1, 3}, end: {1, 7}}}], level: 1, setext: false, closed: false, sourcepos: %MDEx.Sourcepos{start: {1, 1}, end: {1, 7}}},
        %MDEx.Heading{nodes: [%MDEx.Text{literal: "Last", sourcepos: %MDEx.Sourcepos{start: {2, 3}, end: {2, 6}}}], level: 1, setext: false, closed: false, sourcepos: %MDEx.Sourcepos{start: {2, 1}, end: {2, 6}}}
      ]

      iex> document = MDEx.new() |> MDEx.Document.put_markdown("`let x =`")
      iex> MDEx.to_html!(document)
      "<p><code>let x =</code></p>"

  """
  @spec put_markdown(t(), String.t() | [String.t()], position :: :top | :bottom) :: t()
  def put_markdown(document, markdown, position \\ :bottom)

  def put_markdown(%MDEx.Document{} = document, markdown, _position) when markdown in [nil, ""] do
    document
  end

  def put_markdown(%MDEx.Document{} = document, markdown, :top = _position) when is_binary(markdown) or is_list(markdown) do
    %{document | buffer: document.buffer ++ List.wrap(markdown)}
  end

  def put_markdown(%MDEx.Document{} = document, markdown, :bottom = _position) when is_binary(markdown) or is_list(markdown) do
    %{document | buffer: [markdown | document.buffer]}
  end

  @doc """
  Updates all nodes in the document that match `selector`.

  ## Example

      iex> markdown = \"""
      ...> # Hello
      ...> ## World
      ...> \"""
      iex> document =
      ...>   MDEx.new(markdown: markdown)
      ...>   |> MDEx.Document.run()
      ...>   |> MDEx.Document.update_nodes(MDEx.Text, fn node -> %{node | literal: String.upcase(node.literal)} end)
      iex> document.nodes
      [
        %MDEx.Heading{nodes: [%MDEx.Text{literal: "HELLO", sourcepos: %MDEx.Sourcepos{start: {1, 3}, end: {1, 7}}}], level: 1, setext: false, closed: false, sourcepos: %MDEx.Sourcepos{start: {1, 1}, end: {1, 7}}},
        %MDEx.Heading{nodes: [%MDEx.Text{literal: "WORLD", sourcepos: %MDEx.Sourcepos{start: {2, 4}, end: {2, 8}}}], level: 2, setext: false, closed: false, sourcepos: %MDEx.Sourcepos{start: {2, 1}, end: {2, 8}}}
      ]

  """
  @spec update_nodes(t(), MDEx.Document.selector(), (MDEx.Document.md_node() -> MDEx.Document.md_node())) :: t()
  def update_nodes(%MDEx.Document{} = document, selector, fun) when is_function(fun, 1) do
    # document = maybe_resolve_document(document)

    Traversal.traverse_and_update(document, fn node ->
      if match_selector?(node, selector) do
        fun.(node)
      else
        node
      end
    end)
  end

  defp match_selector?(node, selector) when is_struct(selector), do: MDEx.Document.Access.struct_match?(node, selector)
  defp match_selector?(%mod{} = _node, selector) when is_atom(selector), do: mod == MDEx.Document.Access.modulefy!(selector)
  defp match_selector?(node, selector) when is_function(selector, 1), do: selector.(node)

  @typedoc """
  List of [comrak extension options](https://docs.rs/comrak/latest/comrak/options/struct.Extension.html).

  ## Example

      MDEx.to_html!("~~strikethrough~~", extension: [strikethrough: true])
      #=> "<p><del>strikethrough</del></p>"

  """
  @type extension_options() :: [unquote(NimbleOptions.option_typespec(@extension_options_schema))]

  @typedoc """
  List of [comrak parse options](https://docs.rs/comrak/latest/comrak/options/struct.Parse.html).

  ## Example

      MDEx.to_html!("\"Hello\" -- world...", parse: [smart: true])
      #=> "<p>“Hello” – world…</p>"

  """
  @type parse_options() :: [unquote(NimbleOptions.option_typespec(@parse_options_schema))]

  @typedoc """
  List of [comrak render options](https://docs.rs/comrak/latest/comrak/options/struct.Render.html).

  ## Example

      MDEx.to_html!("<script>alert('xss')</script>", render: [unsafe: true])
      #=> "<script>alert('xss')</script>"

  """
  @type render_options() :: [unquote(NimbleOptions.option_typespec(@render_options_schema))]

  @typedoc """
  Syntax highlight code blocks using [Lumis](https://mdex.hexdocs.pm/lumis.html) or [Syntect](https://mdex.hexdocs.pm/syntect.html).

  - `:engine` - syntax highlighting engine, either `:lumis` or `:syntect`
  - `:opts` - engine-specific options, either [`Lumis.options()`](https://hexdocs.pm/lumis/Lumis.html#t:options/0) or `t:syntect_options/0`

  ## Examples

  **Lumis**

      MDEx.to_html!(\"""
      ...> ```elixir
      ...> {:mdex, "~> 0.1"}
      ...> ```
      ...> \""", syntax_highlight: [engine: :lumis, opts: [formatter: {:html_inline, theme: "nord"}]])
      #=> <pre class="lumis" style="color: #d8dee9; background-color: #2e3440;"><code class="language-elixir" translate="no" tabindex="0"><span class="l-line" data-line="1"><span style="color: #88c0d0;">&lbrace;</span><span style="color: #ebcb8b;">:mdex</span><span style="color: #88c0d0;">,</span> <span style="color: #a3be8c;">&quot;~&gt; 0.1&quot;</span><span style="color: #88c0d0;">&rbrace;</span></span></code></pre>

  **Syntect**

      MDEx.to_html!(\"\"\"
      ...> ```elixir
      ...> {:mdex, "~> 0.1"}
      ...> ```
      ...> \"\"\", syntax_highlight: [engine: :syntect, opts: [theme: "Catppuccin Macchiato"]])
      #=> <pre class="syntax-highlighting"><code class="language-elixir"><span class="source elixir">...</span></code></pre>

  """
  @type syntax_highlight_options() :: [
          engine: :lumis | :syntect,
          opts: lumis_options() | syntect_options()
        ]

  @typedoc """
  Lumis syntax highlighting options. See [`Lumis.options()`](https://hexdocs.pm/lumis/Lumis.html#t:options/0).

  Typed as a plain keyword list because MDEx does not depend on the `:lumis` package.
  """
  @type lumis_options() :: keyword()

  @typedoc """
  Syntect syntax highlighting options.

  - `:theme` - theme name from [two-face](https://crates.io/crates/two-face) crate.
  """
  @type syntect_options() :: [theme: String.t()]

  @typedoc """
  List of [ammonia options](https://docs.rs/ammonia/latest/ammonia/struct.Builder.html).

  ## Example

      iex> MDEx.to_html!("<h1>Title</h1><p>Content</p>", sanitize: [rm_tags: ["h1"]], render: [unsafe: true])
      "Title<p>Content</p>"

  """
  @type sanitize_options() :: [unquote(NimbleOptions.option_typespec(@sanitize_options_schema))]

  @typedoc """
  Options to customize the parsing and rendering of Markdown documents.

  ## Examples

  - Enable the `table` extension:

      ````elixir
      MDEx.to_html!(\"""
      | lang |
      |------|
      | elixir |
      \""",
      extension: [table: true]
      )
      ````

  - Syntax highlight using inline style and the `github_light` theme:

      ````elixir
      MDEx.to_html!(\"""
      ## Code Example

      ```elixir
      Atom.to_string(:elixir)
      ```
      \""",
      syntax_highlight: [
        engine: :lumis,
        opts: [formatter: {:html_inline, theme: "github_light"}]
      ])
      ````

  - Sanitize HTML output, in this example disallow `<a>` tags:

      ````elixir
      MDEx.to_html!(\"""
      ## Links won't be displayed

      <a href="https://example.com">Example</a>
      ```
      \""",
      sanitize: [
        rm_tags: ["a"],
      ])
      ````

  ## Options

  #{NimbleOptions.docs(@options_schema)}
  """
  @type options() :: [unquote(NimbleOptions.option_typespec(@options_schema))]

  @doc false
  def options_schema, do: @options_schema

  @doc false
  def fragment?([fragment | _]), do: fragment?(fragment)

  def fragment?(%node{}) do
    node in [
      MDEx.FrontMatter,
      MDEx.BlockQuote,
      MDEx.List,
      MDEx.ListItem,
      MDEx.DescriptionList,
      MDEx.DescriptionItem,
      MDEx.DescriptionTerm,
      MDEx.DescriptionDetails,
      MDEx.CodeBlock,
      MDEx.HtmlBlock,
      MDEx.Paragraph,
      MDEx.Heading,
      MDEx.ThematicBreak,
      MDEx.FootnoteDefinition,
      MDEx.FootnoteReference,
      MDEx.Table,
      MDEx.TableRow,
      MDEx.TableCell,
      MDEx.Text,
      MDEx.TaskItem,
      MDEx.SoftBreak,
      MDEx.LineBreak,
      MDEx.Code,
      MDEx.HtmlInline,
      MDEx.Raw,
      MDEx.Emph,
      MDEx.Strong,
      MDEx.Strikethrough,
      MDEx.Highlight,
      MDEx.Insert,
      MDEx.Superscript,
      MDEx.Link,
      MDEx.Image,
      MDEx.ShortCode,
      MDEx.Math,
      MDEx.MultilineBlockQuote,
      MDEx.Escaped,
      MDEx.WikiLink,
      MDEx.Underline,
      MDEx.Subscript,
      MDEx.SpoileredText,
      MDEx.Subtext,
      MDEx.EscapedTag,
      MDEx.Alert,
      MDEx.Callout,
      MDEx.CalloutTitle,
      MDEx.CommentInline,
      MDEx.MultilineComment,
      MDEx.BlockId,
      MDEx.LinkReferenceDefinition,
      MDEx.GridTable,
      MDEx.GridTableRow,
      MDEx.GridTableCell,
      MDEx.MathBlock,
      MDEx.BlockDirective,
      MDEx.HeexBlock,
      MDEx.HeexInline
    ]
  end

  def fragment?(_), do: false

  @doc """
  Wraps nodes in a `MDEx.Document`.

  * Passing an existing document returns it unchanged.
  * Passing a node or list of nodes builds a new document with default options.

  ## Examples

      iex> document = MDEx.Document.wrap(MDEx.new(markdown: "# Title") |> MDEx.Document.run())
      iex> document.nodes
      [%MDEx.Heading{nodes: [%MDEx.Text{literal: "Title", sourcepos: %MDEx.Sourcepos{start: {1, 3}, end: {1, 7}}}], level: 1, setext: false, closed: false, sourcepos: %MDEx.Sourcepos{start: {1, 1}, end: {1, 7}}}]

      iex> document = MDEx.Document.wrap(%MDEx.Text{literal: "Hello"})
      iex> document.nodes
      [%MDEx.Text{literal: "Hello"}]
  """
  @spec wrap(t() | md_node() | [md_node()]) :: t()
  def wrap(%MDEx.Document{} = document), do: document

  def wrap(nodes) do
    %{MDEx.new() | nodes: List.wrap(nodes)}
  end

  @doc false
  @spec rust_options!(Keyword.t()) :: map()
  def rust_options!(options) do
    extension = Keyword.get(options, :extension, [])
    parse = Keyword.get(options, :parse, [])
    render = Keyword.get(options, :render, [])

    # Same result as merging `options` into `default_options/0` with
    # `MDEx.merge_options/2` and converting the lists to maps, but merging maps
    # instead of keyword lists. As in a keyword list, the first `:unsafe` wins.
    %{
      extension: extension_map(extension),
      parse: parse_map(parse),
      render: render_map(render),
      syntax_highlight: syntax_highlight_options(options[:syntax_highlight]),
      sanitize: adapt_sanitize_options(options[:sanitize], options[:syntax_highlight]),
      budget: options[:budget]
    }
  end

  defp syntax_highlight_options(nil), do: nil
  defp syntax_highlight_options(false), do: nil

  defp syntax_highlight_options(options) do
    raw_options = options
    options = NimbleOptions.validate!(options, @compiled_syntax_highlight_options_schema_with_defaults)

    {formatter, options} = Keyword.pop(options, :formatter)
    {engine, options} = Keyword.pop(options, :engine)
    {opts, options} = Keyword.pop(options, :opts)

    opts = syntax_highlight_engine_options(engine, opts, formatter, raw_options)

    # A keyword list: `:mdex_native` validates and converts Lumis options
    # itself, but only when `:syntax_highlight` arrives as one.
    [engine: engine, opts: opts] ++ Keyword.take(options, [:inline_code])
  end

  defp syntax_highlight_engine_options(:lumis, opts, formatter, _raw_options) do
    if formatter, do: Keyword.put(opts, :formatter, legacy_lumis_formatter(formatter)), else: opts
  end

  defp syntax_highlight_engine_options(:syntect, opts, nil, raw_options) do
    if Keyword.has_key?(raw_options, :opts), do: opts, else: []
  end

  defp syntax_highlight_engine_options(:syntect, _opts, _formatter, _raw_options) do
    raise ArgumentError, "legacy :formatter syntax is only supported with syntax_highlight engine :lumis"
  end

  # Lumis 0.7 removed its default theme, but the legacy MDEx formatter shape
  # historically inherited MDEx's onedark default.
  defp legacy_lumis_formatter(:html_inline), do: @default_lumis_formatter

  defp legacy_lumis_formatter({:html_inline, options}) when is_list(options) do
    {:html_inline, default_options} = @default_lumis_formatter
    {:html_inline, Keyword.merge(default_options, options)}
  end

  defp legacy_lumis_formatter(formatter), do: formatter

  # Documents created with `MDEx.new/1` carry the default lists, so their maps
  # are computed at compile time.
  defp extension_map(@default_options_extension), do: @default_extension_native_map
  defp extension_map(extension), do: migrate_header_ids(extension)

  defp parse_map(@default_options_parse), do: @default_parse_options_map
  defp parse_map(parse), do: Map.merge(@default_parse_options_map, Map.new(parse))

  defp render_map(@default_options_render), do: @default_render_native_map

  defp render_map(render) do
    @default_render_options_map
    |> Map.merge(Map.new(render))
    |> Map.put(:unsafe, Keyword.get(render, :unsafe, Map.get(@default_render_options_map, :unsafe, false)))
  end

  defp migrate_header_ids(extension) do
    {_header_ids, merged} = @default_extension_options_map |> Map.merge(Map.new(extension)) |> Map.pop(:header_ids)
    header_ids = Keyword.get(extension, :header_ids, Map.get(@default_extension_options_map, :header_ids))

    if header_ids do
      IO.warn("extension :header_ids is deprecated, use :header_id_prefix instead")

      if Keyword.get(extension, :header_id_prefix, Map.get(@default_extension_options_map, :header_id_prefix)) do
        merged
      else
        Map.put(merged, :header_id_prefix, header_ids)
      end
    else
      merged
    end
  end

  @doc false
  def adapt_sanitize_options(options, syntax_highlight \\ nil)

  def adapt_sanitize_options(nil = _options, _syntax_highlight), do: nil

  # The default allowlists are the common case and always adapt to the same map.
  def adapt_sanitize_options(options, syntax_highlight) when options === @default_sanitize_options do
    adapted =
      case :persistent_term.get({__MODULE__, :default_sanitize}, nil) do
        {:custom, %{filter_style_properties: _}} = adapted ->
          adapted

        _ ->
          adapted = adapt_custom_sanitize_options(options, nil)
          :persistent_term.put({__MODULE__, :default_sanitize}, adapted)
          adapted
      end

    case multi_theme_style_properties(syntax_highlight) do
      [] ->
        adapted

      extra ->
        {:custom, custom} = adapted
        {:custom, Map.update!(custom, :filter_style_properties, &(&1 ++ extra))}
    end
  end

  def adapt_sanitize_options(options, syntax_highlight),
    do: adapt_custom_sanitize_options(options, syntax_highlight)

  defp adapt_custom_sanitize_options(options, syntax_highlight) do
    defaults = sanitize_defaults(options)
    filter_override = Keyword.fetch(options, :filter_style_properties)
    options = if options === defaults, do: options, else: Keyword.merge(defaults, options)
    filter_style_properties = resolve_filter_style_properties(filter_override, options, syntax_highlight)

    {:custom,
     %{
       link_rel: options[:link_rel],
       tags: %{
         set: options[:tags],
         add: options[:add_tags],
         rm: options[:rm_tags]
       },
       clean_content_tags: %{
         set: options[:clean_content_tags],
         add: options[:add_clean_content_tags],
         rm: options[:rm_clean_content_tags]
       },
       tag_attributes: %{
         set: options[:tag_attributes],
         add: options[:add_tag_attributes],
         rm: options[:rm_tag_attributes]
       },
       tag_attribute_values: %{
         set: options[:tag_attribute_values],
         add: options[:add_tag_attribute_values],
         rm: options[:rm_tag_attribute_values]
       },
       set_tag_attribute_values: %{
         set: options[:set_tag_attribute_values],
         add: options[:set_tag_attribute_value],
         rm: options[:rm_set_tag_attribute_value]
       },
       generic_attribute_prefixes: %{
         set: options[:generic_attribute_prefixes],
         add: options[:add_generic_attribute_prefixes],
         rm: options[:rm_generic_attribute_prefixes]
       },
       generic_attributes: %{
         set: options[:generic_attributes],
         add: options[:add_generic_attributes],
         rm: options[:rm_generic_attributes]
       },
       url_schemes: %{
         set: options[:url_schemes],
         add: options[:add_url_schemes],
         rm: options[:rm_url_schemes]
       },
       url_relative: options[:url_relative],
       allowed_classes: %{
         set: options[:allowed_classes],
         add: options[:add_allowed_classes],
         rm: options[:rm_allowed_classes]
       },
       strip_comments: options[:strip_comments],
       filter_style_properties: filter_style_properties,
       id_prefix: options[:id_prefix]
     }}
  end

  defp resolve_filter_style_properties({:ok, nil}, _options, _syntax_highlight), do: nil

  defp resolve_filter_style_properties({:ok, value}, options, syntax_highlight)
       when value === @default_filter_style_properties do
    resolve_filter_style_properties(:error, options, syntax_highlight)
  end

  defp resolve_filter_style_properties({:ok, value}, options, _syntax_highlight) when is_list(value) do
    if style_tag_allowed?(options) do
      raise ArgumentError,
            ~s(cannot set :filter_style_properties while allowing the "style" tag; set filter_style_properties: nil)
    end

    value
  end

  defp resolve_filter_style_properties(:error, options, syntax_highlight) do
    if style_tag_allowed?(options) do
      # Ammonia panics when <style> tags are kept while filter_style_properties is active.
      nil
    else
      options[:filter_style_properties] ++ multi_theme_style_properties(syntax_highlight)
    end
  end

  defp style_tag_allowed?(options) do
    tags = (options[:tags] || []) ++ (options[:add_tags] || [])
    rm_tags = options[:rm_tags] || []
    "style" in tags and "style" not in rm_tags
  end

  defp multi_theme_style_properties(syntax_highlight) do
    formatter = fetch_opt(syntax_highlight, :formatter) || fetch_opt(fetch_opt(syntax_highlight, :opts), :formatter)

    with {:html_multi_themes, opts} when is_list(opts) or is_map(opts) <- formatter,
         prefix when is_binary(prefix) <- multi_theme_css_prefix(opts) do
      opts
      |> fetch_opt(:themes)
      |> multi_theme_names()
      |> Enum.flat_map(&theme_style_properties(prefix, &1))
    else
      _ -> []
    end
  end

  defp multi_theme_css_prefix(opts) do
    case fetch_opt(opts, :css_variable_prefix) do
      nil -> "--lumis"
      "--" <> _ = custom_prefix -> custom_prefix
      _non_custom_property_prefix -> nil
    end
  end

  defp multi_theme_names(themes) when is_map(themes), do: Map.keys(themes)
  defp multi_theme_names(themes) when is_list(themes), do: Keyword.keys(themes)
  defp multi_theme_names(_), do: []

  defp theme_style_properties(prefix, theme) do
    normalized = Regex.replace(~r/[^\p{L}\p{N}_-]/u, to_string(theme), "-")
    base = "#{prefix}-#{normalized}"

    [
      base,
      "#{base}-bg",
      "#{base}-font-style",
      "#{base}-font-weight",
      "#{base}-text-decoration"
    ]
  end

  defp fetch_opt(opts, key) when is_map(opts), do: Map.get(opts, key)
  defp fetch_opt(opts, key) when is_list(opts), do: Keyword.get(opts, key)
  defp fetch_opt(_opts, _key), do: nil

  # ammonia panics when a tag in `allowed_classes` also allows `class`. Unlike
  # ammonia's own defaults, ours allow `class` on a few tags, so drop it from
  # the tags given `allowed_classes` and let the allowlist decide.
  defp sanitize_defaults(options) do
    class_tags = Map.keys(options[:allowed_classes] || %{}) ++ Map.keys(options[:add_allowed_classes] || %{})
    sanitize_defaults_without_class(class_tags)
  end

  defp sanitize_defaults_without_class([]), do: @default_sanitize_options

  defp sanitize_defaults_without_class(class_tags) do
    tag_attributes =
      Map.new(@default_sanitize_options[:tag_attributes], fn {tag, attributes} ->
        if tag in class_tags, do: {tag, List.delete(attributes, "class")}, else: {tag, attributes}
      end)

    Keyword.put(@default_sanitize_options, :tag_attributes, tag_attributes)
  end

  @doc """
  Callback implementation for `Access.fetch/2`.

  See the [Access](#module-access) section for more info.
  """
  @spec fetch(t(), selector()) :: {:ok, [md_node()]} | :error
  def fetch(document, selector), do: MDEx.Document.Access.fetch(document, selector)

  @doc """
  Callback implementation for `Access.get_and_update/3`.

  See the [Access](#module-access) section for more info.
  """
  def get_and_update(%MDEx.Document{} = document, selector, fun), do: MDEx.Document.Access.get_and_update(document, selector, fun)

  @doc """
  Callback implementation for `Access.fetch/2`.

  See the [Access](#module-access) section for more info.
  """
  def pop(%MDEx.Document{} = document, key, default \\ nil), do: MDEx.Document.Access.pop(document, key, default)

  defimpl Collectable do
    def into(%MDEx.Document{} = document) do
      collector = fn
        {doc, mode, chunks}, {:cont, %MDEx.Document{}} ->
          {doc, mode, chunks}

        {doc, _mode, chunks}, {:cont, chunk} when is_binary(chunk) or is_list(chunk) ->
          {doc, :default, [chunk | chunks]}

        {doc, :skip_inline, chunks}, {:cont, chunk} ->
          if MDEx.Tree.block_node?(chunk) do
            {doc, :skip_inline, [chunk | chunks]}
          else
            {doc, :skip_inline, chunks}
          end

        {doc, _mode, chunks}, {:cont, chunk} when is_struct(chunk, MDEx.Text) ->
          {doc, :default, [chunk.literal | chunks]}

        {doc, _mode, chunks}, {:cont, chunk} when is_struct(chunk) ->
          mode = if MDEx.Tree.block_node?(chunk), do: :skip_inline, else: :default
          {doc, mode, [chunk | chunks]}

        {doc, _mode, chunks}, :done ->
          chunks = Enum.reverse(chunks)
          definitions = for %{__struct__: MDEx.FootnoteDefinition} = definition <- chunks, do: definition

          Enum.reduce(chunks, doc, fn
            chunk, doc when is_struct(chunk) -> append_block(doc, chunk, definitions)
            chunk, doc -> MDEx.Document.put_markdown(doc, chunk)
          end)

        _acc, :halt ->
          :ok
      end

      {{document, :default, []}, collector}
    end

    defp append_block(doc, chunk, definitions) do
      names = for %{__struct__: MDEx.FootnoteReference, name: name} <- chunk, uniq: true, do: name
      definitions = Enum.filter(definitions, &(&1.name in names))
      root = if definitions == [] or MDEx.Tree.block_node?(chunk), do: chunk, else: struct(MDEx.Paragraph, nodes: [chunk])

      markdown =
        [root | definitions]
        |> MDEx.Document.wrap()
        |> MDEx.to_markdown!(extension: Keyword.get(doc.options, :extension, []))

      payload = if MDEx.Tree.block_node?(chunk), do: ["\n", markdown], else: markdown
      payload = if definitions == [], do: payload, else: [payload, "\n\n"]
      MDEx.Document.put_markdown(doc, payload)
    end
  end
end

defmodule MDEx.FrontMatter do
  @moduledoc """
  Document metadata.
  """

  @type t :: %__MODULE__{literal: String.t(), sourcepos: MDEx.Sourcepos.t()}
  defstruct literal: "", sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.BlockQuote do
  @moduledoc """
  A block quote marker.

  Spec: https://github.github.com/gfm/#block-quotes
  """

  @type t :: %__MODULE__{nodes: [MDEx.Document.md_node()], sourcepos: MDEx.Sourcepos.t()}
  defstruct nodes: [], sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.List do
  @moduledoc """
  A List that contains `MDEx.ListItem`.

  Spec: https://github.github.com/gfm/#lists
  """

  @type t :: %__MODULE__{
          nodes: [MDEx.Document.md_node()],
          list_type: :bullet | :ordered,
          marker_offset: non_neg_integer(),
          padding: non_neg_integer(),
          start: non_neg_integer(),
          delimiter: :period | :paren,
          bullet_char: String.t(),
          tight: boolean(),
          is_task_list: boolean()
        }
  defstruct nodes: [],
            list_type: :bullet,
            marker_offset: 0,
            padding: 2,
            start: 1,
            delimiter: :period,
            bullet_char: "-",
            tight: true,
            is_task_list: false,
            sourcepos: %MDEx.Sourcepos{}

  use MDEx.Document.Access
end

defmodule MDEx.ListItem do
  @moduledoc """
  A List Item of a `MDEx.List`.

  Spec: https://github.github.com/gfm/#list-items
  """

  @type t :: %__MODULE__{
          nodes: [MDEx.Document.md_node()],
          list_type: :bullet | :ordered,
          marker_offset: non_neg_integer(),
          padding: non_neg_integer(),
          start: non_neg_integer(),
          delimiter: :period | :paren,
          bullet_char: String.t(),
          tight: boolean(),
          is_task_list: boolean()
        }
  defstruct nodes: [],
            list_type: :bullet,
            marker_offset: 0,
            padding: 2,
            start: 1,
            delimiter: :period,
            bullet_char: "-",
            tight: true,
            is_task_list: false,
            sourcepos: %MDEx.Sourcepos{}

  use MDEx.Document.Access
end

defmodule MDEx.DescriptionList do
  @moduledoc """
  A description list.
  """

  @type t :: %__MODULE__{nodes: [MDEx.Document.md_node()]}
  defstruct nodes: [], sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.DescriptionItem do
  @moduledoc """
  A description item of a description list.

  See `MDEx.DescriptionList`
  """

  @type t :: %__MODULE__{nodes: [MDEx.Document.md_node()], marker_offset: non_neg_integer(), padding: non_neg_integer(), tight: boolean()}
  defstruct nodes: [], marker_offset: 0, padding: 0, tight: false, sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.DescriptionTerm do
  @moduledoc """
  A description term of a description item.

  See `MDEx.DescriptionList`
  """

  @type t :: %__MODULE__{nodes: [MDEx.Document.md_node()]}
  defstruct nodes: [], sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.DescriptionDetails do
  @moduledoc """
  Description details of a description item.

  See `MDEx.DescriptionList`
  """

  @type t :: %__MODULE__{nodes: [MDEx.Document.md_node()]}
  defstruct nodes: [], sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.CodeBlock do
  @moduledoc """
  A code block, fenced or indented.

  Spec: https://github.github.com/gfm/#fenced-code-blocks and https://github.github.com/gfm/#indented-code-blocks
  """

  @type t :: %__MODULE__{
          nodes: [MDEx.Document.md_node()],
          fenced: boolean(),
          fence_char: String.t(),
          fence_length: non_neg_integer(),
          fence_offset: non_neg_integer(),
          info: String.t(),
          literal: String.t(),
          closed: boolean(),
          attrs: MDEx.Attributes.t() | nil
        }
  defstruct nodes: [],
            fenced: true,
            fence_char: "`",
            fence_length: 3,
            fence_offset: 0,
            info: "",
            literal: "",
            closed: true,
            attrs: nil,
            sourcepos: %MDEx.Sourcepos{}

  use MDEx.Document.Access
end

defmodule MDEx.HtmlBlock do
  @moduledoc """
  A HTML block.

  Spec: https://github.github.com/gfm/#html-blocks
  """

  @type t :: %__MODULE__{nodes: [MDEx.Document.md_node()], block_type: non_neg_integer(), literal: String.t()}
  defstruct nodes: [], block_type: 0, literal: "", sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.Paragraph do
  @moduledoc """
  A paragraph that contains nodes.

  Spec: https://github.github.com/gfm/#paragraphs
  """

  @type t :: %__MODULE__{nodes: [MDEx.Document.md_node()]}
  defstruct nodes: [], sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.Heading do
  @moduledoc """
  A heading, either ATX or setext.

  ATX is the most common heading, a line starting with 1-6 `#` characters,
  and setext is represented as one or more lines followed by a heading underline as `===` or `---`.

  Spec: https://github.github.com/gfm/#atx-headings and https://github.github.com/gfm/#setext-headings
  """

  @type t :: %__MODULE__{
          nodes: [MDEx.Document.md_node()],
          level: pos_integer(),
          setext: boolean(),
          closed: boolean(),
          attrs: MDEx.Attributes.t() | nil
        }
  defstruct nodes: [], level: 1, setext: false, closed: false, attrs: nil, sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.ThematicBreak do
  @moduledoc """
  A break between lines.

  Spec: https://github.github.com/gfm/#thematic-breaks
  """

  @type t :: %__MODULE__{}
  defstruct sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.FootnoteDefinition do
  @moduledoc """
  A footnote definition.
  """

  @type t :: %__MODULE__{nodes: [MDEx.Document.md_node()], name: String.t(), total_references: non_neg_integer()}
  defstruct nodes: [], name: "", total_references: 0, sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.FootnoteReference do
  @moduledoc """
  The reference to a footnote.
  """

  @type t :: %__MODULE__{name: String.t(), ref_num: non_neg_integer(), ix: non_neg_integer(), texts: [{String.t(), non_neg_integer()}]}
  defstruct name: "", ref_num: nil, ix: nil, texts: [], sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.Table do
  @moduledoc """
  A table with rows and columns.

  Spec: https://github.github.com/gfm/#tables-extension-
  """

  @type t :: %__MODULE__{
          nodes: [MDEx.Document.md_node()],
          alignments: [:none | :left | :right | :center],
          num_columns: non_neg_integer(),
          num_rows: non_neg_integer(),
          num_nonempty_cells: non_neg_integer()
        }
  defstruct nodes: [], alignments: [], num_columns: 0, num_rows: 0, num_nonempty_cells: 0, sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.TableRow do
  @moduledoc """
  A table row.

  See `MDEx.Table`
  """

  @type t :: %__MODULE__{nodes: [MDEx.Document.md_node()], header: boolean()}
  defstruct nodes: [], header: false, sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.TableCell do
  @moduledoc """
  A table cell inside a table row.

  See `MDEx.Table`
  """

  @type t :: %__MODULE__{nodes: [MDEx.Document.md_node()]}
  defstruct nodes: [], sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.GridTable do
  @moduledoc """
  A Pandoc-style grid table, enabled with `extension: [grid_table: true]`.

  Its children are `MDEx.GridTableRow`s. `columns` holds one `MDEx.GridTableColumn`
  per column. `render: [grid_table_widths: true]` writes a `<colgroup>` with each
  column's share of the total width, as a percentage. `render: [grid_table_width_unit: :ch]`
  writes each column's source width in `ch` instead.

  Spec: https://comrak.ee/extensions/grid-table.html
  """

  @type t :: %__MODULE__{nodes: [MDEx.Document.md_node()], columns: [MDEx.GridTableColumn.t()]}
  defstruct nodes: [], columns: [], sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.GridTableColumn do
  @moduledoc """
  A column of a grid table: its alignment, and its `width` in display columns
  between the borders, wide characters counting as two.

  See `MDEx.GridTable`
  """

  @type t :: %__MODULE__{alignment: :none | :left | :center | :right, width: non_neg_integer()}
  defstruct alignment: :none, width: 0
end

defmodule MDEx.GridTableRow do
  @moduledoc """
  A row of a grid table, in its head, body, or foot `section`.

  See `MDEx.GridTable`
  """

  @type t :: %__MODULE__{nodes: [MDEx.Document.md_node()], section: :head | :body | :foot}
  defstruct nodes: [], section: :body, sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.GridTableCell do
  @moduledoc """
  A cell of a grid table row. Unlike `MDEx.TableCell`, it holds blocks, and it
  can span columns and rows. `column` is its zero-based starting column.

  See `MDEx.GridTable`
  """

  @type t :: %__MODULE__{
          nodes: [MDEx.Document.md_node()],
          column: non_neg_integer(),
          colspan: pos_integer(),
          rowspan: pos_integer()
        }
  defstruct nodes: [], column: 0, colspan: 1, rowspan: 1, sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.Text do
  @moduledoc """
  Literal text.

  Spec: https://github.github.com/gfm/#textual-content
  """

  @type t :: %__MODULE__{literal: String.t()}
  defstruct literal: "", sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.TaskItem do
  @moduledoc """
  A task item inside a list.

  Spec: https://github.github.com/gfm/#task-list-items-extension-
  """

  @type t :: %__MODULE__{nodes: [MDEx.Document.md_node()], checked: boolean(), marker: String.t()}
  defstruct nodes: [], checked: false, marker: "", sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.SoftBreak do
  @moduledoc """
  A soft line break.

  Spec: https://github.github.com/gfm/#soft-line-breaks
  """

  @type t :: %__MODULE__{}
  defstruct sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.LineBreak do
  @moduledoc """
  A hard line break.

  Spec: https://github.github.com/gfm/#hard-line-breaks
  """

  @type t :: %__MODULE__{}
  defstruct sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.Code do
  @moduledoc """
  Inline code span.

  Spec: https://github.github.com/gfm/#code-spans
  """

  @type t :: %__MODULE__{
          num_backticks: non_neg_integer(),
          literal: String.t(),
          attrs: MDEx.Attributes.t() | nil
        }
  defstruct num_backticks: 0, literal: "", attrs: nil, sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.HtmlInline do
  @moduledoc """
  Raw HTML.

  Spec: https://github.github.com/gfm/#raw-html
  """

  @type t :: %__MODULE__{literal: String.t()}
  defstruct literal: "", sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.Raw do
  @moduledoc """
  A Raw output node. This will be inserted verbatim into CommonMark and HTML output. It can only be created programmatically, and is never parsed from input.
  """

  @type t :: %__MODULE__{literal: String.t()}
  defstruct literal: "", sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.Emph do
  @moduledoc """
  Emphasis.

  Spec: https://github.github.com/gfm/#emphasis-and-strong-emphasis
  """

  @type t :: %__MODULE__{nodes: [MDEx.Document.md_node()]}
  defstruct nodes: [], sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.Strong do
  @moduledoc """
  Strong emphasis.

  Spec: https://github.github.com/gfm/#emphasis-and-strong-emphasis
  """

  @type t :: %__MODULE__{nodes: [MDEx.Document.md_node()]}
  defstruct nodes: [], sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.Strikethrough do
  @moduledoc """
  Strikethrough.

  Spec: https://github.github.com/gfm/#strikethrough-extension-
  """

  @type t :: %__MODULE__{nodes: [MDEx.Document.md_node()]}
  defstruct nodes: [], sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.Highlight do
  @moduledoc """
  Highlight (mark) text.

  Uses double equals syntax: `==highlighted text==`
  """

  @type t :: %__MODULE__{nodes: [MDEx.Document.md_node()]}
  defstruct nodes: [], sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.Insert do
  @moduledoc """
  Inserted text.

  Uses double plus syntax: `++inserted text++`
  """

  @type t :: %__MODULE__{nodes: [MDEx.Document.md_node()]}
  defstruct nodes: [], sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.Superscript do
  @moduledoc """
  Superscript.
  """

  @type t :: %__MODULE__{nodes: [MDEx.Document.md_node()]}
  defstruct nodes: [], sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.Link do
  @moduledoc """
  Link to a URL.

  Spec: https://github.github.com/gfm/#links
  """

  @type t :: %__MODULE__{
          nodes: [MDEx.Document.md_node()],
          url: String.t(),
          title: String.t(),
          attrs: MDEx.Attributes.t() | nil
        }
  defstruct nodes: [], url: "", title: "", attrs: nil, sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.Image do
  @moduledoc """
  An image.

  Spec: https://github.github.com/gfm/#images
  """

  @type t :: %__MODULE__{
          nodes: [MDEx.Document.md_node()],
          url: String.t(),
          title: String.t(),
          attrs: MDEx.Attributes.t() | nil
        }
  defstruct nodes: [], url: "", title: "", attrs: nil, sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.ShortCode do
  @moduledoc """
  Emoji generated from a shortcode.
  """

  @type t :: %__MODULE__{code: String.t(), emoji: String.t()}
  defstruct code: "", emoji: "", sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.Math do
  @moduledoc """
  Inline math span.
  """

  @type t :: %__MODULE__{dollar_math: boolean(), display_math: boolean(), literal: String.t()}
  defstruct dollar_math: false, display_math: false, literal: "", sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.MathBlock do
  @moduledoc """
  Display math between lines of only `$$`, enabled with
  `extension: [math_dollars: true, math_dollars_block: true]`.

  The literal is not parsed as Markdown. `closed` records whether a closing
  `$$` line was present; an unclosed block runs to the end of its container.

  Spec: https://comrak.ee/extensions/math-dollars-block.html
  """

  @type t :: %__MODULE__{fence_offset: non_neg_integer(), literal: String.t(), closed: boolean()}
  defstruct fence_offset: 0, literal: "", closed: true, sourcepos: %MDEx.Sourcepos{}
end

defmodule MDEx.MultilineBlockQuote do
  @moduledoc """
  A multiline block quote.

  Spec: https://github.github.com/gfm/#block-quotes
  """

  @type t :: %__MODULE__{nodes: [MDEx.Document.md_node()], fence_length: non_neg_integer(), fence_offset: non_neg_integer()}
  defstruct nodes: [], fence_length: 0, fence_offset: 0, sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.Escaped do
  @moduledoc """
  An escaped character.

  Spec: https://github.github.com/gfm/#backslash-escapes
  """

  @type t :: %__MODULE__{nodes: [MDEx.Document.md_node()]}
  defstruct nodes: [], sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.WikiLink do
  @moduledoc """
  A wiki link (`[[url]]`) or embed (`![[url]]`).

  `embed` preserves the embed marker in the AST and Markdown/XML/JSON output.
  HTML, Slack, and Delta render embeds as ordinary links without fetching content.
  """

  @type t :: %__MODULE__{nodes: [MDEx.Document.md_node()], url: String.t(), embed: boolean()}
  defstruct nodes: [], url: "", embed: false, sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.Underline do
  @moduledoc """
  Underline.
  """

  @type t :: %__MODULE__{nodes: [MDEx.Document.md_node()]}
  defstruct nodes: [], sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.Subscript do
  @moduledoc """
  Subscript.
  """

  @type t :: %__MODULE__{nodes: [MDEx.Document.md_node()]}
  defstruct nodes: [], sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.SpoileredText do
  @moduledoc """
  Spoilered text.
  """

  @type t :: %__MODULE__{nodes: [MDEx.Document.md_node()]}
  defstruct nodes: [], sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.Subtext do
  @moduledoc """
  Discord-style subtext.

  Uses curly braces with hyphens syntax: `{-text-}`
  """

  @type t :: %__MODULE__{nodes: [MDEx.Document.md_node()]}
  defstruct nodes: [], sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.EscapedTag do
  @moduledoc """
  Escaped tag.
  """

  @type t :: %__MODULE__{nodes: [MDEx.Document.md_node()], literal: String.t()}
  defstruct nodes: [], literal: "", sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.Alert do
  @moduledoc """
  GitHub and GitLab style alerts / admonitions.

  See [GitHub](https://docs.github.com/en/get-started/writing-on-github/getting-started-with-writing-and-formatting-on-github/basic-writing-and-formatting-syntax#alerts)
  and [GitLab](https://docs.gitlab.com/user/markdown/#alerts) docs.
  """

  @type t :: %__MODULE__{
          nodes: [MDEx.Document.md_node()],
          alert_type: :note | :tip | :important | :warning | :caution,
          title: String.t() | nil,
          multiline: boolean(),
          fence_length: non_neg_integer(),
          fence_offset: non_neg_integer()
        }
  defstruct nodes: [],
            alert_type: :note,
            title: nil,
            multiline: false,
            fence_length: 0,
            fence_offset: 0,
            sourcepos: %MDEx.Sourcepos{}

  use MDEx.Document.Access
end

defmodule MDEx.Callout do
  @moduledoc """
  An Obsidian callout, enabled with `extension: [ofm_callouts: true]`.

  The type is normalized (`My Type` becomes `my-type`). Metadata preserves text
  after `|`. The optional first child is a `MDEx.CalloutTitle`; remaining children
  form the body. `fold` is `:none`, `:expanded` (`+`), or `:collapsed` (`-`).

  HTML exposes these fields as `data-callout`, `data-callout-metadata`, and
  `data-callout-fold`. Folding needs application CSS/JavaScript. Slack and Delta
  flatten the explicit title and body, without fold state or metadata.
  """

  @type t :: %__MODULE__{
          nodes: [MDEx.Document.md_node()],
          callout_type: String.t(),
          metadata: String.t() | nil,
          fold: :none | :expanded | :collapsed
        }
  defstruct nodes: [], callout_type: "note", metadata: nil, fold: :none, sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.CalloutTitle do
  @moduledoc """
  A custom Markdown callout title. Must be the first child of `MDEx.Callout`.

  The children are blocks, not just inline nodes; headings are supported too.
  """

  @type t :: %__MODULE__{nodes: [MDEx.Document.md_node()]}
  defstruct nodes: [], sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.CommentInline do
  @moduledoc """
  An Obsidian `%%comment%%` span, enabled with `extension: [ofm_comments: true]`.

  The literal excludes delimiters. Like Obsidian, rendered output (HTML, Slack,
  and Delta) omits comments, while Markdown output and the document tree (AST,
  JSON, and XML) keep them. Do not store secrets in them.
  """

  @type t :: %__MODULE__{literal: String.t()}
  defstruct literal: "", sourcepos: %MDEx.Sourcepos{}
end

defmodule MDEx.MultilineComment do
  @moduledoc """
  An Obsidian block comment, enabled with `extension: [ofm_comments: true]`.

  The literal excludes delimiters. `closed` records whether the closing `%%`
  was present. Visibility follows `MDEx.CommentInline`.
  """

  @type t :: %__MODULE__{literal: String.t(), closed: boolean()}
  defstruct literal: "", closed: false, sourcepos: %MDEx.Sourcepos{}
end

defmodule MDEx.BlockId do
  @moduledoc """
  An Obsidian block identifier, `^name` at the end of a block, enabled with
  `extension: [ofm_block_ids: true]`.

  It is the last inline of the block it labels. HTML does not render it as
  text; the block gets `id="^name"` instead. Slack and Delta omit it. `name`
  excludes the caret.

  Spec: https://comrak.ee/extensions/ofm-block-ids.html
  """

  @type t :: %__MODULE__{name: String.t()}
  defstruct name: "", sourcepos: %MDEx.Sourcepos{}
end

defmodule MDEx.LinkReferenceDefinition do
  @moduledoc """
  A link reference definition, `[label]: url "title"`, kept in the document with
  `parse: [leave_link_reference_definitions: true]`.

  It is a block with no children. `label` is written as in the source, with
  whitespace collapsed and backslash escapes kept; `url` and `title` are unescaped.

  Links that use it are resolved when parsing: each `MDEx.Link` gets its own `url`
  and `title`, and Markdown output writes them inline. Editing a definition does not
  change its links. HTML, Slack, and Delta render nothing for it.

  Spec: https://spec.commonmark.org/0.31.2/#link-reference-definitions
  """

  @type t :: %__MODULE__{label: String.t(), url: String.t(), title: String.t(), sourcepos: MDEx.Sourcepos.t()}
  defstruct label: "", url: "", title: "", sourcepos: %MDEx.Sourcepos{}
end

defmodule MDEx.BlockDirective do
  @moduledoc """
  Container block directive.

  Uses `:::` syntax to create container blocks:

      :::warning
      A paragraph.

      - item one
      - item two
      :::

  Renders as `<div class="warning">...</div>`.
  """

  @type t :: %__MODULE__{
          nodes: [MDEx.Document.md_node()],
          info: String.t(),
          fence_length: non_neg_integer(),
          fence_offset: non_neg_integer()
        }
  defstruct nodes: [],
            info: "",
            fence_length: 0,
            fence_offset: 0,
            sourcepos: %MDEx.Sourcepos{}

  use MDEx.Document.Access
end

defmodule MDEx.HeexBlock do
  @moduledoc """
  Phoenix LiveView HEEx block-level element.

  Used for HEEx components, directives, comments, and expressions in Markdown.
  """

  @type t :: %__MODULE__{
          nodes: [MDEx.Document.md_node()],
          literal: String.t(),
          node: String.t()
        }
  defstruct nodes: [], literal: "", node: "", sourcepos: %MDEx.Sourcepos{}

  use MDEx.Document.Access
end

defmodule MDEx.HeexInline do
  @moduledoc """
  Phoenix LiveView HEEx inline element.

  Used for inline HEEx expressions in Markdown.
  """

  @type t :: %__MODULE__{literal: String.t()}
  defstruct literal: "", sourcepos: %MDEx.Sourcepos{}
end

defimpl Enumerable,
  for: [
    MDEx.Document,
    MDEx.BlockQuote,
    MDEx.List,
    MDEx.ListItem,
    MDEx.DescriptionList,
    MDEx.DescriptionItem,
    MDEx.DescriptionTerm,
    MDEx.DescriptionDetails,
    MDEx.CodeBlock,
    MDEx.HtmlBlock,
    MDEx.Paragraph,
    MDEx.Heading,
    MDEx.FootnoteDefinition,
    MDEx.Table,
    MDEx.TableRow,
    MDEx.TableCell,
    MDEx.GridTable,
    MDEx.GridTableRow,
    MDEx.GridTableCell,
    MDEx.TaskItem,
    MDEx.Emph,
    MDEx.Strong,
    MDEx.Strikethrough,
    MDEx.Highlight,
    MDEx.Insert,
    MDEx.Superscript,
    MDEx.Link,
    MDEx.Image,
    MDEx.MultilineBlockQuote,
    MDEx.WikiLink,
    MDEx.Underline,
    MDEx.Subscript,
    MDEx.SpoileredText,
    MDEx.Subtext,
    MDEx.Escaped,
    MDEx.EscapedTag,
    MDEx.Alert,
    MDEx.Callout,
    MDEx.CalloutTitle,
    MDEx.BlockDirective,
    MDEx.HeexBlock
  ] do
  def count(_), do: {:error, __MODULE__}
  def member?(_, _), do: {:error, __MODULE__}
  def slice(_), do: {:error, __MODULE__}

  def reduce(_node, {:halt, acc}, _fun), do: {:halted, acc}
  def reduce(node, {:suspend, acc}, fun), do: {:suspended, acc, &reduce(node, &1, fun)}

  def reduce(%{nodes: nodes} = node, {:cont, acc}, fun) do
    reduce_nodes(nodes, fun.(node, acc), fun)
  end

  defp reduce_nodes([], acc, _fun), do: acc

  defp reduce_nodes([%{nodes: inner_nodes} = node | tail], {:cont, acc}, fun) do
    case reduce_nodes(inner_nodes, fun.(node, acc), fun) do
      {:cont, acc} -> reduce_nodes(tail, {:cont, acc}, fun)
      result -> result
    end
  end

  defp reduce_nodes([%{nodes: _inner_nodes} = node | tail], {:suspend, acc}, fun) do
    {:suspended, acc, &reduce_nodes([node | tail], &1, fun)}
  end

  defp reduce_nodes([%{nodes: _inner_nodes} = _node | _tail], acc, _fun), do: acc

  defp reduce_nodes([node | tail], {:cont, acc}, fun) do
    reduce_nodes(tail, fun.(node, acc), fun)
  end

  defp reduce_nodes([node | tail], {:suspend, acc}, fun) do
    {:suspended, acc, &reduce_nodes([node | tail], &1, fun)}
  end

  defp reduce_nodes([_node | _tail], acc, _fun), do: acc
end

defimpl Enumerable,
  for: [
    MDEx.FrontMatter,
    MDEx.ThematicBreak,
    MDEx.FootnoteReference,
    MDEx.Text,
    MDEx.SoftBreak,
    MDEx.LineBreak,
    MDEx.Code,
    MDEx.HtmlInline,
    MDEx.Raw,
    MDEx.ShortCode,
    MDEx.Math,
    MDEx.MathBlock,
    MDEx.CommentInline,
    MDEx.MultilineComment,
    MDEx.BlockId,
    MDEx.LinkReferenceDefinition,
    MDEx.HeexInline
  ] do
  def count(_), do: {:error, __MODULE__}
  def member?(_, _), do: {:error, __MODULE__}
  def slice(_), do: {:error, __MODULE__}

  def reduce(node, acc, fun), do: Enumerable.List.reduce([node], acc, fun)
end

defimpl String.Chars, for: [MDEx.Document] do
  def to_string(%MDEx.Document{} = doc) do
    MDEx.to_markdown!(doc)
  end
end

defimpl String.Chars,
  for: [
    MDEx.FrontMatter,
    MDEx.BlockQuote,
    MDEx.List,
    MDEx.ListItem,
    MDEx.DescriptionList,
    MDEx.DescriptionItem,
    MDEx.DescriptionTerm,
    MDEx.DescriptionDetails,
    MDEx.CodeBlock,
    MDEx.HtmlBlock,
    MDEx.Paragraph,
    MDEx.Heading,
    MDEx.ThematicBreak,
    MDEx.FootnoteDefinition,
    MDEx.FootnoteReference,
    MDEx.Table,
    MDEx.TableRow,
    MDEx.TableCell,
    MDEx.Text,
    MDEx.TaskItem,
    MDEx.SoftBreak,
    MDEx.LineBreak,
    MDEx.Code,
    MDEx.HtmlInline,
    MDEx.Raw,
    MDEx.Emph,
    MDEx.Strong,
    MDEx.Strikethrough,
    MDEx.Highlight,
    MDEx.Insert,
    MDEx.Superscript,
    MDEx.Link,
    MDEx.Image,
    MDEx.ShortCode,
    MDEx.Math,
    MDEx.MultilineBlockQuote,
    MDEx.Escaped,
    MDEx.WikiLink,
    MDEx.Underline,
    MDEx.Subscript,
    MDEx.SpoileredText,
    MDEx.Subtext,
    MDEx.EscapedTag,
    MDEx.Alert,
    MDEx.Callout,
    MDEx.CalloutTitle,
    MDEx.CommentInline,
    MDEx.MultilineComment,
    MDEx.BlockId,
    MDEx.LinkReferenceDefinition,
    MDEx.GridTable,
    MDEx.GridTableRow,
    MDEx.GridTableCell,
    MDEx.MathBlock,
    MDEx.BlockDirective,
    MDEx.HeexBlock,
    MDEx.HeexInline
  ] do
  def to_string(node) do
    MDEx.to_markdown!(%MDEx.Document{nodes: [node]})
  end
end

defimpl String.Chars, for: MDEx.Sourcepos do
  def to_string(%MDEx.Sourcepos{start: {sl, sc}, end: {el, ec}}) do
    "#{sl}:#{sc}-#{el}:#{ec}"
  end
end

defimpl Jason.Encoder, for: MDEx.Sourcepos do
  def encode(%MDEx.Sourcepos{start: {sl, sc}, end: {el, ec}}, opts) do
    Jason.Encode.map(%{"start" => [sl, sc], "end" => [el, ec]}, opts)
  end
end

defimpl Jason.Encoder, for: MDEx.Attributes do
  def encode(%MDEx.Attributes{id: id, classes: classes, pairs: pairs}, opts) do
    pairs = Enum.map(pairs, &Tuple.to_list/1)
    Jason.Encode.map(%{"id" => id, "classes" => classes, "pairs" => pairs}, opts)
  end
end

defimpl Jason.Encoder, for: MDEx.GridTableColumn do
  def encode(%MDEx.GridTableColumn{alignment: alignment, width: width}, opts) do
    Jason.Encode.map(%{"alignment" => alignment, "width" => width}, opts)
  end
end

defimpl Jason.Encoder, for: MDEx.Document do
  def encode(%MDEx.Document{} = document, opts) do
    map = %{"nodes" => document.nodes, "node_type" => inspect(MDEx.Document)}
    Jason.Encode.map(map, opts)
  end
end

defimpl Jason.Encoder, for: MDEx.FootnoteReference do
  def encode(%MDEx.FootnoteReference{} = node, opts) do
    map =
      node
      |> Map.from_struct()
      |> Map.update!(:texts, &Enum.map(&1, fn {text, count} -> [text, count] end))
      |> Map.put("node_type", inspect(MDEx.FootnoteReference))

    Jason.Encode.map(map, opts)
  end
end

defimpl Jason.Encoder,
  for: [
    MDEx.FrontMatter,
    MDEx.BlockQuote,
    MDEx.List,
    MDEx.ListItem,
    MDEx.DescriptionList,
    MDEx.DescriptionItem,
    MDEx.DescriptionTerm,
    MDEx.DescriptionDetails,
    MDEx.CodeBlock,
    MDEx.HtmlBlock,
    MDEx.Paragraph,
    MDEx.Heading,
    MDEx.ThematicBreak,
    MDEx.FootnoteDefinition,
    MDEx.Table,
    MDEx.TableRow,
    MDEx.TableCell,
    MDEx.Text,
    MDEx.TaskItem,
    MDEx.SoftBreak,
    MDEx.LineBreak,
    MDEx.Code,
    MDEx.HtmlInline,
    MDEx.Raw,
    MDEx.Emph,
    MDEx.Strong,
    MDEx.Strikethrough,
    MDEx.Highlight,
    MDEx.Insert,
    MDEx.Superscript,
    MDEx.Link,
    MDEx.Image,
    MDEx.ShortCode,
    MDEx.Math,
    MDEx.MultilineBlockQuote,
    MDEx.Escaped,
    MDEx.WikiLink,
    MDEx.Underline,
    MDEx.Subscript,
    MDEx.SpoileredText,
    MDEx.Subtext,
    MDEx.EscapedTag,
    MDEx.Alert,
    MDEx.Callout,
    MDEx.CalloutTitle,
    MDEx.CommentInline,
    MDEx.MultilineComment,
    MDEx.BlockId,
    MDEx.LinkReferenceDefinition,
    MDEx.GridTable,
    MDEx.GridTableRow,
    MDEx.GridTableCell,
    MDEx.MathBlock,
    MDEx.BlockDirective,
    MDEx.HeexBlock,
    MDEx.HeexInline
  ] do
  def encode(%type{} = node, opts) do
    map =
      node
      |> Map.from_struct()
      |> Map.put("node_type", inspect(type))

    Jason.Encode.map(map, opts)
  end
end

defimpl Inspect, for: MDEx.Document do
  import Inspect.Algebra

  def inspect(%MDEx.Document{} = document, opts) do
    case Application.get_env(:mdex, :inspect_format, :tree) do
      :struct ->
        infos =
          for %{field: field} = map <- MDEx.Document.__info__(:struct),
              field != :__exception__,
              do: map

        # credo:disable-for-lines:12 Credo.Check.Refactor.Apply
        # `apply/3` is what keeps this compiling against the Elixir versions
        # that export only one of these two private Inspect helpers.
        if function_exported?(Inspect.Map, :inspect, 4) do
          apply(Inspect.Map, :inspect, [document, inspect(document.__struct__), infos, opts])
        else
          apply(Inspect.Map, :inspect_as_struct, [
            document,
            inspect(document.__struct__),
            infos,
            opts
          ])
        end

      _ ->
        inspect_tree(document, opts)
    end
  end

  defp inspect_tree(%MDEx.Document{nodes: nodes}, _opts) do
    node_count = Enum.count(%MDEx.Document{nodes: nodes}) - 1
    header = concat(["#MDEx.Document(", to_string(node_count), " nodes)<"])

    if Enum.empty?(nodes) do
      concat([header, ">"])
    else
      {tree_lines, _} = build_tree_lines(nodes, [], 1)

      tree_content =
        tree_lines
        |> Enum.map(&string/1)
        |> Enum.intersperse(line())
        |> concat()

      force_unfit(
        concat([
          header,
          line(),
          tree_content,
          line(),
          ">"
        ])
      )
    end
  end

  defp build_tree_lines([], _prefixes, start_index), do: {[], start_index}

  defp build_tree_lines([node | rest], prefixes, start_index) do
    is_last = Enum.empty?(rest)
    {current_lines, next_index} = format_node(node, prefixes, is_last, start_index)
    {remaining_lines, final_index} = build_tree_lines(rest, prefixes, next_index)
    {current_lines ++ remaining_lines, final_index}
  end

  defp format_node(node, prefixes, is_last, index) do
    connector = if is_last, do: "└── ", else: "├── "
    prefix = Enum.join(prefixes, "")
    node_info = get_node_info(node)
    line_content = "#{prefix}#{connector}#{index} #{node_info}"
    child_prefix = if is_last, do: "    ", else: "│   "
    new_prefixes = prefixes ++ [child_prefix]

    case Map.get(node, :nodes, []) do
      [] ->
        {[line_content], index + 1}

      children ->
        {child_lines, final_index} = build_tree_lines(children, new_prefixes, index + 1)
        {[line_content | child_lines], final_index}
    end
  end

  defp get_node_info(node) do
    module_name = node.__struct__ |> Module.split() |> List.last() |> Macro.underscore()

    attrs =
      node
      |> Map.from_struct()
      |> Map.delete(:nodes)
      |> Enum.map(fn {k, v} -> "#{k}: #{format_value(v)}" end)

    case attrs do
      [] -> "[#{module_name}]"
      attrs -> "[#{module_name}] #{Enum.join(attrs, ", ")}"
    end
  end

  defp format_value(%MDEx.Sourcepos{} = sourcepos), do: to_string(sourcepos)
  defp format_value(v), do: inspect(v)
end
