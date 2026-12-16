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

  @type t :: %__MODULE__{nodes: [MDEx.Parser.md_node()], sourcepos: MDEx.Sourcepos.t()}
  defstruct nodes: [], sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.List do
  @moduledoc """
  A List that contains `MDEx.ListItem`.

  Spec: https://github.github.com/gfm/#lists
  """

  @type t :: %__MODULE__{
          nodes: [MDEx.Parser.md_node()],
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
          nodes: [MDEx.Parser.md_node()],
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

  @type t :: %__MODULE__{nodes: [MDEx.Parser.md_node()]}
  defstruct nodes: [], sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.DescriptionItem do
  @moduledoc """
  A description item of a description list.

  See `MDEx.DescriptionList`
  """

  @type t :: %__MODULE__{nodes: [MDEx.Parser.md_node()], marker_offset: non_neg_integer(), padding: non_neg_integer(), tight: boolean()}
  defstruct nodes: [], marker_offset: 0, padding: 0, tight: false, sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.DescriptionTerm do
  @moduledoc """
  A description term of a description item.

  See `MDEx.DescriptionList`
  """

  @type t :: %__MODULE__{nodes: [MDEx.Parser.md_node()]}
  defstruct nodes: [], sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.DescriptionDetails do
  @moduledoc """
  Description details of a description item.

  See `MDEx.DescriptionList`
  """

  @type t :: %__MODULE__{nodes: [MDEx.Parser.md_node()]}
  defstruct nodes: [], sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.CodeBlock do
  @moduledoc """
  A code block, fenced or indented.

  Spec: https://github.github.com/gfm/#fenced-code-blocks and https://github.github.com/gfm/#indented-code-blocks
  """

  @type t :: %__MODULE__{
          nodes: [MDEx.Parser.md_node()],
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

  @type t :: %__MODULE__{nodes: [MDEx.Parser.md_node()], block_type: non_neg_integer(), literal: String.t()}
  defstruct nodes: [], block_type: 0, literal: "", sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.Paragraph do
  @moduledoc """
  A paragraph that contains nodes.

  Spec: https://github.github.com/gfm/#paragraphs
  """

  @type t :: %__MODULE__{nodes: [MDEx.Parser.md_node()]}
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
          nodes: [MDEx.Parser.md_node()],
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

  @type t :: %__MODULE__{nodes: [MDEx.Parser.md_node()], name: String.t(), total_references: non_neg_integer()}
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
          nodes: [MDEx.Parser.md_node()],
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

  @type t :: %__MODULE__{nodes: [MDEx.Parser.md_node()], header: boolean()}
  defstruct nodes: [], header: false, sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.TableCell do
  @moduledoc """
  A table cell inside a table row.

  See `MDEx.Table`
  """

  @type t :: %__MODULE__{nodes: [MDEx.Parser.md_node()]}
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

  @type t :: %__MODULE__{nodes: [MDEx.Parser.md_node()], columns: [MDEx.GridTableColumn.t()]}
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

  @type t :: %__MODULE__{nodes: [MDEx.Parser.md_node()], section: :head | :body | :foot}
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
          nodes: [MDEx.Parser.md_node()],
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

  @type t :: %__MODULE__{nodes: [MDEx.Parser.md_node()], checked: boolean(), marker: String.t()}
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

  @type t :: %__MODULE__{nodes: [MDEx.Parser.md_node()]}
  defstruct nodes: [], sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.Strong do
  @moduledoc """
  Strong emphasis.

  Spec: https://github.github.com/gfm/#emphasis-and-strong-emphasis
  """

  @type t :: %__MODULE__{nodes: [MDEx.Parser.md_node()]}
  defstruct nodes: [], sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.Strikethrough do
  @moduledoc """
  Strikethrough.

  Spec: https://github.github.com/gfm/#strikethrough-extension-
  """

  @type t :: %__MODULE__{nodes: [MDEx.Parser.md_node()]}
  defstruct nodes: [], sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.Highlight do
  @moduledoc """
  Highlight (mark) text.

  Uses double equals syntax: `==highlighted text==`
  """

  @type t :: %__MODULE__{nodes: [MDEx.Parser.md_node()]}
  defstruct nodes: [], sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.Insert do
  @moduledoc """
  Inserted text.

  Uses double plus syntax: `++inserted text++`
  """

  @type t :: %__MODULE__{nodes: [MDEx.Parser.md_node()]}
  defstruct nodes: [], sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.Superscript do
  @moduledoc """
  Superscript.
  """

  @type t :: %__MODULE__{nodes: [MDEx.Parser.md_node()]}
  defstruct nodes: [], sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.Link do
  @moduledoc """
  Link to a URL.

  Spec: https://github.github.com/gfm/#links
  """

  @type t :: %__MODULE__{
          nodes: [MDEx.Parser.md_node()],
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
          nodes: [MDEx.Parser.md_node()],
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

  @type t :: %__MODULE__{nodes: [MDEx.Parser.md_node()], fence_length: non_neg_integer(), fence_offset: non_neg_integer()}
  defstruct nodes: [], fence_length: 0, fence_offset: 0, sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.Escaped do
  @moduledoc """
  An escaped character.

  Spec: https://github.github.com/gfm/#backslash-escapes
  """

  @type t :: %__MODULE__{nodes: [MDEx.Parser.md_node()]}
  defstruct nodes: [], sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.WikiLink do
  @moduledoc """
  A wiki link (`[[url]]`) or embed (`![[url]]`).

  `embed` preserves the embed marker in the AST and Markdown/XML/JSON output.
  HTML, Slack, and Delta render embeds as ordinary links without fetching content.
  """

  @type t :: %__MODULE__{nodes: [MDEx.Parser.md_node()], url: String.t(), embed: boolean()}
  defstruct nodes: [], url: "", embed: false, sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.Underline do
  @moduledoc """
  Underline.
  """

  @type t :: %__MODULE__{nodes: [MDEx.Parser.md_node()]}
  defstruct nodes: [], sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.Subscript do
  @moduledoc """
  Subscript.
  """

  @type t :: %__MODULE__{nodes: [MDEx.Parser.md_node()]}
  defstruct nodes: [], sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.SpoileredText do
  @moduledoc """
  Spoilered text.
  """

  @type t :: %__MODULE__{nodes: [MDEx.Parser.md_node()]}
  defstruct nodes: [], sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.Subtext do
  @moduledoc """
  Discord-style subtext.

  Uses curly braces with hyphens syntax: `{-text-}`
  """

  @type t :: %__MODULE__{nodes: [MDEx.Parser.md_node()]}
  defstruct nodes: [], sourcepos: %MDEx.Sourcepos{}
  use MDEx.Document.Access
end

defmodule MDEx.EscapedTag do
  @moduledoc """
  Escaped tag.
  """

  @type t :: %__MODULE__{nodes: [MDEx.Parser.md_node()], literal: String.t()}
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
          nodes: [MDEx.Parser.md_node()],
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
          nodes: [MDEx.Parser.md_node()],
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

  @type t :: %__MODULE__{nodes: [MDEx.Parser.md_node()]}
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
          nodes: [MDEx.Parser.md_node()],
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
          nodes: [MDEx.Parser.md_node()],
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
  @spec count(MDEx.Parser.md_node()) :: {:error, module()}
  def count(_), do: {:error, __MODULE__}
  @spec member?(MDEx.Parser.md_node(), MDEx.Parser.md_node()) :: {:error, module()}
  def member?(_, _), do: {:error, __MODULE__}
  @spec slice(MDEx.Parser.md_node()) :: {:error, module()}
  def slice(_), do: {:error, __MODULE__}

  defdelegate reduce(node, acc, fun), to: MDEx.Document.Traversal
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
  @spec count(MDEx.Parser.md_node()) :: {:error, module()}
  def count(_), do: {:error, __MODULE__}
  @spec member?(MDEx.Parser.md_node(), MDEx.Parser.md_node()) :: {:error, module()}
  def member?(_, _), do: {:error, __MODULE__}
  @spec slice(MDEx.Parser.md_node()) :: {:error, module()}
  def slice(_), do: {:error, __MODULE__}

  @spec reduce(MDEx.Parser.md_node(), Enumerable.acc(), Enumerable.reducer()) :: Enumerable.result()
  def reduce(node, acc, fun), do: Enumerable.List.reduce([node], acc, fun)
end
