defmodule MDEx.Parser do
  @moduledoc """
  The behaviour of a Markdown parser for MDEx: the package that parses,
  renders and sanitizes Markdown. MDEx uses mdex_native unless the
  application sets another parser in `config/config.exs`:

      config :mdex, parser: MyParser

  MDEx reads the key when it compiles, so `config/runtime.exs` can't set it.

  A parser defines a module with `@behaviour MDEx.Parser`, implements every
  callback below and depends only on `mdex_core`. It builds and reads the
  `MDEx` node structs, such as `MDEx.Heading`, and returns the `MDEx`
  exceptions in `t:markdown_error/0` and `t:document_error/0`. MDEx returns the
  exception from its non-bang functions and raises it from the bang functions,
  and it fills in the `:document` of a `MDEx.DecodeError`.

  The root of a document is a map with `:nodes` and `:sourcepos`, see
  `t:document/0`. MDEx passes its `MDEx.Document` struct, and the parser reads
  only those two keys.

  The parser builds its options struct from the `extension`, `parse` and
  `render` groups in `priv/options.exs` of `mdex_core`:

      @options_path Application.app_dir(:mdex_core, "priv/options.exs")
      @external_resource @options_path
  """

  @typedoc "A node of a document: one of the `MDEx` node structs."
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
  A value a caller keeps on its own document root, such as the `:options`,
  `:buffer`, `:steps` and `:private` of `MDEx.Document`. A parser ignores it.
  """
  @type root_field :: module() | boolean() | keyword() | [String.t()] | [{atom(), function()}] | map()

  @typedoc """
  The root of a document. `c:parse_document/2` returns a map with only
  `:nodes` and `:sourcepos`, and the `document_to_*` callbacks read only these
  two keys, so they accept an `MDEx.Document` struct as is.
  """
  @type document :: %{
          required(:nodes) => [md_node()],
          required(:sourcepos) => MDEx.Sourcepos.t(),
          optional(atom()) => root_field()
        }

  @typedoc """
  The parser's own options struct, which `c:validate_options/1` returns.
  MDEx validates the options once and passes this struct to the other callbacks.
  """
  @type options :: struct()

  @typedoc """
  The options MDEx passes to `c:validate_options/1`. The `extension`, `parse`
  and `render` keyword lists hold the keys of `priv/options.exs`.
  """
  @type options_input :: [
          extension: keyword(),
          parse: keyword(),
          render: keyword(),
          syntax_highlight: [engine: :lumis | :syntect, opts: keyword(), inline_code: boolean()] | nil,
          sanitize: {:custom, map()} | nil,
          budget: [parse_time: non_neg_integer() | nil, parse_memory: non_neg_integer() | nil] | nil
        ]

  @typedoc """
  An error from a callback that takes Markdown: `MDEx.InvalidInputError` for
  Markdown that is not valid UTF-8, with the Markdown in `:found`, a parse over
  its `:budget`, a failed syntax highlighter, or an option the parser does not
  have.
  """
  @type markdown_error ::
          MDEx.InvalidInputError.t()
          | MDEx.ParseTimeExceededError.t()
          | MDEx.ParseMemoryExceededError.t()
          | MDEx.SyntaxHighlightError.t()
          | MDEx.UnsupportedOptionError.t()

  @typedoc """
  An error from a callback that takes a document: `MDEx.DecodeError` for a
  document the parser cannot decode, a failed syntax highlighter, or an option
  the parser does not have.
  """
  @type document_error ::
          MDEx.DecodeError.t()
          | MDEx.ParseTimeExceededError.t()
          | MDEx.ParseMemoryExceededError.t()
          | MDEx.SyntaxHighlightError.t()
          | MDEx.UnsupportedOptionError.t()

  @typedoc "The options `MDEx.safe_html/2` passes to `c:safe_html/2`."
  @type safe_html_options :: [
          sanitize: {:custom, map()} | nil,
          escape_content: boolean(),
          escape_curly_braces_in_code: boolean()
        ]

  @doc """
  Validates the options and returns the parser's options struct, or a
  `NimbleOptions.ValidationError` for an unknown key or a wrong value.
  """
  @callback validate_options(options_input()) :: {:ok, options()} | {:error, NimbleOptions.ValidationError.t()}

  @doc "Parses Markdown into a `t:document/0` with only `:nodes` and `:sourcepos`."
  @callback parse_document(markdown :: String.t(), options()) :: {:ok, document()} | {:error, markdown_error()}

  @doc "Renders Markdown as HTML."
  @callback markdown_to_html(markdown :: String.t(), options()) :: {:ok, String.t()} | {:error, markdown_error()}

  @doc "Renders Markdown as CommonMark XML."
  @callback markdown_to_xml(markdown :: String.t(), options()) :: {:ok, String.t()} | {:error, markdown_error()}

  @doc "Renders a document as HTML."
  @callback document_to_html(document(), options()) :: {:ok, String.t()} | {:error, document_error()}

  @doc "Renders a document as CommonMark XML."
  @callback document_to_xml(document(), options()) :: {:ok, String.t()} | {:error, document_error()}

  @doc "Renders a document as CommonMark."
  @callback document_to_commonmark(document(), options()) :: {:ok, String.t()} | {:error, document_error()}

  @doc "Turns heading text into the anchor `MDEx.anchorize/1` returns."
  @callback anchorize(text :: String.t()) :: String.t()

  @doc """
  Returns `true` for a URL, such as `javascript:alert(1)`, that MDEx leaves out
  of Delta and Slack output unless `render: [unsafe: true]` is set.
  """
  @callback dangerous_url?(url :: String.t()) :: boolean()

  @doc "Sanitizes and escapes HTML for `MDEx.safe_html/2`."
  @callback safe_html(html :: String.t(), safe_html_options()) :: String.t()
end
