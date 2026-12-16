defmodule MDEx.Parser do
  @moduledoc """
  The behaviour of a parser package: the package that parses, renders and
  sanitizes Markdown for MDEx. MDEx uses mdex_native.

  To implement a parser package, define a module with `@behaviour MDEx.Parser`
  and implement every callback below. The package must also define a struct
  for each `MDEx` node struct, including `MDEx.Document`, `MDEx.Sourcepos` and
  `MDEx.Attributes`, with the same name and fields under the module that
  `c:node_namespace/0` returns. For example, when it returns `MyParser.Nodes`,
  `MDEx.Heading` needs `MyParser.Nodes.Heading`.
  MDEx converts between its nodes and the package's nodes when it compiles,
  so every one of these structs must exist then.

  The conversion callbacks return `{:ok, result}` or `{:error, exception}`,
  with the `MDEx` exceptions in `t:markdown_error/0` and `t:document_error/0`.
  MDEx returns the exception from its non-bang functions and raises it from
  the bang functions. MDEx fills in the `:document` of a `MDEx.DecodeError`.
  """

  @typedoc """
  The `%Options{}` struct that `validate/1` of `c:options_module/0` returns
  for a document's `t:MDEx.Document.options/0`. MDEx validates the options
  before it calls a conversion callback.
  """
  @type options :: struct()

  @typedoc """
  The package's `Document` struct under `c:node_namespace/0`, whose `:nodes`
  field holds the package's node structs.
  """
  @type document :: struct()

  @typedoc """
  An error from a callback that takes Markdown: `MDEx.InvalidInputError` for
  Markdown that is not valid UTF-8, with the Markdown in `:found`, and the
  errors of `t:document_error/0` except `MDEx.DecodeError`.
  """
  @type markdown_error ::
          MDEx.InvalidInputError.t()
          | MDEx.ParseTimeExceededError.t()
          | MDEx.ParseMemoryExceededError.t()
          | MDEx.SyntaxHighlightError.t()

  @typedoc """
  An error from a callback that takes a document: `MDEx.DecodeError` for a
  document the package cannot decode, a parse over its `:budget`, or a failed
  syntax highlighter.
  """
  @type document_error ::
          MDEx.DecodeError.t()
          | MDEx.ParseTimeExceededError.t()
          | MDEx.ParseMemoryExceededError.t()
          | MDEx.SyntaxHighlightError.t()

  @typedoc "The options `MDEx.safe_html/2` passes to `c:safe_html/2`."
  @type safe_html_options :: [
          sanitize: {:custom, map()} | nil,
          escape_content: boolean(),
          escape_curly_braces_in_code: boolean()
        ]

  @doc "Parses Markdown into the package's `Document` struct."
  @callback parse_document(markdown :: String.t(), options()) :: {:ok, document()} | {:error, markdown_error()}

  @doc "Renders Markdown as HTML."
  @callback markdown_to_html(markdown :: String.t(), options()) :: {:ok, String.t()} | {:error, markdown_error()}

  @doc "Renders a document as HTML."
  @callback document_to_html(document(), options()) :: {:ok, String.t()} | {:error, document_error()}

  @doc "Renders Markdown as CommonMark XML."
  @callback markdown_to_xml(markdown :: String.t(), options()) :: {:ok, String.t()} | {:error, markdown_error()}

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

  @doc """
  The module under which the package defines its node structs, such as
  `MDExNative.Comrak` for `MDExNative.Comrak.Heading`.
  """
  @callback node_namespace() :: module()

  @doc """
  The package's options module, such as `MDExNative.Options`, built from a
  copy of MDEx's `priv/options.exs`. It defines the `%Options{}` struct,
  `validate/1`, which returns `{:ok, %Options{}}` or
  `{:error, %NimbleOptions.ValidationError{}}`, and `validate!/1`, which
  returns the struct or raises that error.
  """
  @callback options_module() :: module()

  # The private, undocumented `MDEX_PARSER=pure` environment variable, read
  # when MDEx compiles, selects mdex_pure in place of mdex_native.
  @parser_env System.get_env("MDEX_PARSER")

  {parser, adapter} =
    case @parser_env do
      env when env in [nil, "", "native"] -> {MDExNative, MDEx.Parser.Native}
      "pure" -> {MDExPure, MDEx.Parser.Pure}
      env -> raise ArgumentError, "invalid MDEX_PARSER=#{env}, expected native or pure"
    end

  unless Code.ensure_loaded?(parser) do
    raise ArgumentError, "MDEX_PARSER=#{@parser_env} is set, but #{inspect(parser)} is not available. Add its package to your deps"
  end

  @adapter adapter

  # Recompiles MDEx when `MDEX_PARSER` changes.
  @doc false
  def __mix_recompile__?, do: System.get_env("MDEX_PARSER") != @parser_env

  @doc false
  @spec adapter() :: module()
  def adapter, do: @adapter
end
