defmodule MDEx do
  @external_resource "README.md"

  @inner_moduledoc """
  ## Parsing

  Converts Markdown to an AST data structure that can be inspected and manipulated to change the content of the document programmatically.

  The data structure format is inspired on [Floki](https://github.com/philss/floki) (with `:attributes_as_maps = true`) so we can keep similar APIs and keep the same mental model when
  working with these documents, either Markdown or HTML, where each node is represented as a struct holding the node name as the struct name and its attributes and children, for eg:

      %MDEx.Heading{
        level: 1
        nodes: [...],
      }

  The parent node that represents the root of the document is the `MDEx.Document` struct,
  where you can find more more information about the AST and what operations are available.

  The complete list of nodes is listed in the the section `Document Nodes`.

  ## Formatting

  Formatting is the process of converting from one format to another, for example from AST or Markdown to HTML.
  Formatting to XML and to Markdown is also supported.

  You can use `MDEx.parse_document/2` to generate an AST or any of the `to_*` functions to convert to Markdown (CommonMark), HTML, JSON, or XML.
  """

  @moduledoc "README.md"
             |> File.read!()
             |> String.split("<!-- MDOC -->")
             |> Enum.fetch!(1)
             |> Kernel.<>(@inner_moduledoc)

  alias MDEx.DecodeError
  alias MDEx.Document
  alias MDEx.InvalidInputError
  alias MDEx.SlackConverter

  import MDEx.Document, only: [fragment?: 1]

  @doc """
  Sets up MDEx in the calling module.

  This macro:

    * `require MDEx` - enables the `to_heex/2` macro (requires Phoenix LiveView)
    * `import MDEx.Sigil` - enables the `~MD` sigil

  ## Options

  You can pass `t:MDEx.Document.options/0` to customize the `~MD` sigil behavior.
  These options are merged with the sigil's default options (see `MDEx.Sigil` for defaults).

  ```elixir
  defmodule MyApp.CustomMarkdown do
    use MDEx,
      extension: [strikethrough: false],
      syntax_highlight: [engine: :lumis, opts: [formatter: {:html_inline, theme: "catppuccin_latte"}]],
      plugins: [MyApp.MarkdownPlugin]

    def render do
      ~MD|Hello ~world~|HTML
    end
  end
  ```

  > #### HEEX modifier requirements {: .info}
  >
  > The `HEEX` modifier enforces `extension: [phoenix_heex: true]` and `render: [unsafe: true]`
  > regardless of custom options.

  ## Examples

  Using the `~MD` sigil in a LiveView:

  ```elixir
  defmodule MyApp.PageLive do
    use Phoenix.LiveView
    use MDEx

    def render(assigns) do
      ~MD\"\"\"
      # FAQ

      <%= for {title, href} <- @toc do %>
        ## <.link href={href}>{title}</.link>
      <% end %>
      \"\"\"HEEX
    end
  end
  ```

  Generating static HTML on environments where `~MD` sigil is not available:

      defmodule MyApp.StaticHtmlBlog do
        use MDEx
        import Phoenix.Component

        def render(assigns) do
          MDEx.to_heex!(~s[<.link href={@url}>Click here</.link>], assigns: assigns)
          |> MDEx.to_html!()
        end
      end

  """
  defmacro __using__(opts \\ []) do
    quote do
      require MDEx
      import MDEx.Sigil
      @__mdex_opts__ unquote(opts)
    end
  end

  @typedoc """
  Input source document.

  ## Examples

  * From Markdown to HTML

        iex> MDEx.to_html!("# Hello")
        "<h1>Hello</h1>"

  * From Markdown to `MDEx.Document`

        iex> MDEx.parse_document!("Hello")
        %MDEx.Document{
          nodes: [
            %MDEx.Paragraph{nodes: [%MDEx.Text{literal: "Hello"}]}
          ]
        }

  * From `MDEx.Document` to HTML

        iex> MDEx.to_html!(%MDEx.Document{
        ...>   nodes: [
        ...>     %MDEx.Paragraph{nodes: [%MDEx.Text{literal: "Hello"}]}
        ...>   ]
        ...> })
        "<p>Hello</p>"

  You can also leverage `MDEx.Document` as an intermediate data type to convert between formats:

  * From JSON to HTML:

        iex> json = ~s|{"nodes":[{"nodes":[{"literal":"Hello","node_type":"MDEx.Text"}],"level":1,"setext":false,"node_type":"MDEx.Heading"}],"node_type":"MDEx.Document"}|
        iex> {:json, json} |> MDEx.parse_document!() |> MDEx.to_html!()
        "<h1>Hello</h1>"

  """
  @type source :: markdown :: String.t() | Document.t() | MDEx.Fragment.t() | MDEx.Root.t()

  @deprecated "Use `MDEx.Document.default_extension_options/0` instead"
  def default_extension_options, do: Document.default_extension_options()

  @deprecated "Use `MDEx.Document.default_parse_options/0` instead"
  def default_parse_options, do: Document.default_parse_options()

  @deprecated "Use `MDEx.Document.default_render_options/0` instead"
  def default_render_options, do: Document.default_render_options()

  @deprecated "Use `MDEx.Document.default_syntax_highlight_options/0` instead"
  def default_syntax_highlight_options, do: Document.default_syntax_highlight_options()

  @deprecated "Use `MDEx.Document.default_sanitize_options/0` instead"
  def default_sanitize_options, do: Document.default_sanitize_options()

  @doc """
  Parse `source` and returns `MDEx.Document`.

  Source can be either a Markdown string or a tagged JSON string.

  JSON is loaded as a document as it is, so nodes like `MDEx.Raw` render verbatim.
  See the [Safety guide](https://hexdocs.pm/mdex/safety.html) before rendering JSON from untrusted sources.

  The options can also be an `MDEx.Options` struct, as `to_html/2` explains.

  This function is essentially a shortcut for `MDEx.new(markdown: source) |> MDEx.Document.run()`

  ## Examples

  * Parse Markdown with default options:

        iex> MDEx.parse_document!(\"""
        ...> # Languages
        ...>
        ...> - Elixir
        ...> - Rust
        ...> \""")
        %MDEx.Document{
          nodes: [
            %MDEx.Heading{nodes: [%MDEx.Text{literal: "Languages"}], level: 1, setext: false},
            %MDEx.List{
              nodes: [
                %MDEx.ListItem{
                  nodes: [%MDEx.Paragraph{nodes: [%MDEx.Text{literal: "Elixir"}]}],
                  list_type: :bullet,
                  marker_offset: 0,
                  padding: 2,
                  start: 1,
                  delimiter: :period,
                  bullet_char: "-",
                  tight: false
                },
                %MDEx.ListItem{
                  nodes: [%MDEx.Paragraph{nodes: [%MDEx.Text{literal: "Rust"}]}],
                  list_type: :bullet,
                  marker_offset: 0,
                  padding: 2,
                  start: 1,
                  delimiter: :period,
                  bullet_char: "-",
                  tight: false
                }
              ],
              list_type: :bullet,
              marker_offset: 0,
              padding: 2,
              start: 1,
              delimiter: :period,
              bullet_char: "-",
              tight: true
            }
          ]
        }

  * Parse Markdown with custom options:

        iex> MDEx.parse_document!("Darth Vader is ||Luke's father||", extension: [spoiler: true])
        %MDEx.Document{
          nodes: [
            %MDEx.Paragraph{
              nodes: [
                %MDEx.Text{literal: "Darth Vader is "},
                %MDEx.SpoileredText{nodes: [%MDEx.Text{literal: "Luke's father"}]}
              ]
            }
          ]
        }

  * Parse JSON:

        iex> json = ~s|{"nodes":[{"nodes":[{"literal":"Title","node_type":"MDEx.Text"}],"level":1,"setext":false,"node_type":"MDEx.Heading"}],"node_type":"MDEx.Document"}|
        iex> MDEx.parse_document!({:json, json})
        %MDEx.Document{
          nodes: [
            %MDEx.Heading{
              nodes: [%MDEx.Text{literal: "Title"} ],
              level: 1,
              setext: false
            }
          ]
        }

  """
  @spec parse_document(markdown :: String.t() | {:json, String.t()}, MDEx.Document.options() | MDEx.Options.t()) ::
          {:ok, Document.t()} | {:error, NimbleOptions.ValidationError.t() | DecodeError.t() | MDEx.Parser.markdown_error() | Exception.t()}
  # TODO: support :xml :json :delta
  def parse_document(source, options \\ [])

  def parse_document(source, options) when is_binary(source) and (is_list(options) or is_struct(options, MDEx.Options)) do
    parse_document({:markdown, source}, options)
  end

  def parse_document({:markdown, markdown}, %MDEx.Options{} = options) when is_binary(markdown) do
    with {:ok, %{nodes: nodes, sourcepos: sourcepos}} <- MDEx.ParserChoice.parser().parse_document(markdown, options) do
      {:ok, %{new() | nodes: nodes, sourcepos: sourcepos, options: document_options(options)}}
    end
  end

  def parse_document({:json, json}, %MDEx.Options{}) when is_binary(json) do
    parse_document({:json, json}, [])
  end

  def parse_document({:markdown, markdown}, []) when is_binary(markdown) do
    markdown |> new_document() |> run_result()
  end

  def parse_document({:markdown, markdown}, options) when is_binary(markdown) and is_list(options) do
    with :ok <- keyword_options(options),
         {:ok, document} <- new_with_options([{:markdown, markdown} | options]) do
      run_result(document)
    end
  end

  def parse_document({:json, json}, options) when is_binary(json) and is_list(options) do
    with {:ok, document} <- new_with_options(options) do
      case Jason.decode(json, keys: :atoms!) do
        {:ok, decoded} -> {:ok, %{document | nodes: json_to_node(decoded).nodes}}
        {:error, error} -> {:error, %DecodeError{error: error}}
      end
    end
  rescue
    # Valid JSON in the wrong shape: unknown keys or node types, a missing `node_type`, or fields of the wrong type.
    error in [ArgumentError, BadMapError, FunctionClauseError, KeyError, Protocol.UndefinedError, UndefinedFunctionError] ->
      {:error, %DecodeError{error: error}}
  end

  def parse_document(source, options), do: invalid_source(source, options)

  defp json_to_node(json) do
    {node_type, node} = Map.pop!(json, :node_type)
    node_type = Module.safe_concat([node_type])
    node = node |> map_nodes() |> map_sourcepos() |> map_node_fields(node_type)
    struct(node_type, node)
  end

  defp map_nodes(%{nodes: nodes} = node) do
    node
    |> Map.put(:nodes, Enum.map(nodes, &json_to_node/1))
    |> map_attrs()
  end

  defp map_nodes(node), do: map_attrs(node)

  defp map_attrs(%{attrs: nil} = node), do: node

  defp map_attrs(%{attrs: attrs} = node) do
    attrs = Map.update(attrs, :pairs, [], &Enum.map(&1, fn [key, value] -> {key, value} end))
    %{node | attrs: struct(MDEx.Attributes, attrs)}
  end

  defp map_attrs(node), do: node

  defp map_sourcepos(%{sourcepos: %{start: [start_line, start_column], end: [end_line, end_column]}} = node) do
    sourcepos = %MDEx.Sourcepos{start: {start_line, start_column}, end: {end_line, end_column}}
    %{node | sourcepos: sourcepos}
  end

  defp map_sourcepos(node), do: node

  defp map_node_fields(node, type) when type in [MDEx.List, MDEx.ListItem] do
    node
    |> Map.update(:list_type, :bullet, &String.to_existing_atom/1)
    |> Map.update(:delimiter, :period, &String.to_existing_atom/1)
  end

  defp map_node_fields(node, MDEx.Table) do
    Map.update(node, :alignments, [], &Enum.map(&1, fn alignment -> String.to_existing_atom(alignment) end))
  end

  defp map_node_fields(node, MDEx.FootnoteReference) do
    Map.update(node, :texts, [], &Enum.map(&1, fn [text, count] -> {text, count} end))
  end

  defp map_node_fields(node, MDEx.Alert) do
    Map.update(node, :alert_type, :note, &String.to_existing_atom/1)
  end

  defp map_node_fields(node, MDEx.Callout) do
    Map.update(node, :fold, :none, &String.to_existing_atom/1)
  end

  defp map_node_fields(node, MDEx.GridTable) do
    Map.update(
      node,
      :columns,
      [],
      &Enum.map(&1, fn column -> %MDEx.GridTableColumn{alignment: String.to_existing_atom(column.alignment), width: column.width} end)
    )
  end

  defp map_node_fields(node, MDEx.GridTableRow) do
    Map.update(node, :section, :body, &String.to_existing_atom/1)
  end

  defp map_node_fields(node, _type), do: node

  @doc """
  Same as `parse_document/2` but raises if the parsing fails.
  """
  @spec parse_document!(markdown :: String.t() | {:json, String.t()}, MDEx.Document.options() | MDEx.Options.t()) :: Document.t()
  def parse_document!(source, options \\ []) do
    case parse_document(source, options) do
      {:ok, document} -> document
      {:error, error} -> raise error
    end
  end

  @doc """
  Parse a `markdown` string and returns only the node that represents the fragment.

  Usually that means filtering out the parent document and paragraphs.

  That's useful to generate fragment nodes and inject them into the document
  when you're manipulating it.

  Use `parse_document/2` to generate a complete document.

  > #### Experimental {: .warning}
  >
  > Consider this function experimental and subject to change.

  ## Examples

      iex> MDEx.parse_fragment("# Elixir")
      {:ok, %MDEx.Heading{nodes: [%MDEx.Text{literal: "Elixir", sourcepos: %MDEx.Sourcepos{start: {1, 3}, end: {1, 8}}}], level: 1, setext: false, closed: false, sourcepos: %MDEx.Sourcepos{start: {1, 1}, end: {1, 8}}}}

      iex> MDEx.parse_fragment("<h1>Elixir</h1>")
      {:ok, %MDEx.HtmlBlock{nodes: [], block_type: 6, literal: "<h1>Elixir</h1>", sourcepos: %MDEx.Sourcepos{start: {1, 1}, end: {1, 15}}}}

  """
  @spec parse_fragment(String.t(), MDEx.Document.options()) ::
          {:ok, Document.md_node()} | {:error, NimbleOptions.ValidationError.t() | InvalidInputError.t()} | nil
  def parse_fragment(markdown, options \\ [])

  def parse_fragment(markdown, options) when is_binary(markdown) do
    case parse_document(markdown, options) do
      {:ok, %Document{nodes: [%MDEx.Paragraph{nodes: [node]}]}} -> {:ok, node}
      {:ok, %Document{nodes: [node]}} -> {:ok, node}
      {:error, %NimbleOptions.ValidationError{}} = error -> error
      _ -> nil
    end
  end

  def parse_fragment(source, options), do: invalid_source(source, options)

  @doc """
  Same as `parse_fragment/2` but raises if the parsing fails or returns `nil`.

  > #### Experimental {: .warning}
  >
  > Consider this function experimental and subject to change.

  """
  @spec parse_fragment!(String.t(), MDEx.Document.options()) :: Document.md_node()
  def parse_fragment!(markdown, options \\ []) do
    case parse_fragment(markdown, options) do
      {:ok, fragment} -> fragment
      {:error, error} -> raise error
      nil -> raise InvalidInputError, reason: :invalid_fragment, found: markdown
    end
  end

  @doc """
  Convert Markdown, `MDEx.Document`, or the `t:MDEx.Root.t/0` map that a parser's
  `c:MDEx.Parser.parse_document/2` returns, to HTML.

  > #### Phoenix Components Not Supported in to_html {: .warning}
  >
  > This function does not support Phoenix components like `<.link>` or custom components.
  > If you need to use Phoenix components in your Markdown or HTML content, use either `MDEx.Sigil.sigil_MD/2` or `to_heex/2` instead.

  ## Examples

      iex> MDEx.to_html("# MDEx")
      {:ok, "<h1>MDEx</h1>"}

      iex> MDEx.to_html("Implemented with:\\n1. Elixir\\n2. Rust")
      {:ok, "<p>Implemented with:</p>\\n<ol>\\n<li>Elixir</li>\\n<li>Rust</li>\\n</ol>"}

      iex> MDEx.to_html(%MDEx.Document{nodes: [%MDEx.Heading{nodes: [%MDEx.Text{literal: "MDEx"}], level: 3, setext: false}]})
      {:ok, "<h3>MDEx</h3>"}

      iex> MDEx.to_html("Hello ~world~ there", extension: [strikethrough: true])
      {:ok, "<p>Hello <del>world</del> there</p>"}

      iex> MDEx.to_html("<marquee>visit https://beaconcms.org</marquee>", extension: [autolink: true], render: [unsafe: true])
      {:ok, "<p><marquee>visit <a href=\\"https://beaconcms.org\\">https://beaconcms.org</a></marquee></p>"}

  Using plugins for one-off conversions:

      MDEx.to_html("# Hello", plugins: [MDExGFM])

      MDEx.to_html("| a | b |\\n|---|---|", plugins: [{MyTablePlugin, style: :compact}])

  Fragments of a document are also supported:

      iex> MDEx.to_html(%MDEx.Paragraph{nodes: [%MDEx.Text{literal: "MDEx"}]})
      {:ok, "<p>MDEx</p>"}

  So is the `t:MDEx.Root.t/0` map that a parser's `c:MDEx.Parser.parse_document/2` returns.
  MDEx reads only those two keys:

      iex> MDEx.to_html(%{nodes: [%MDEx.Heading{nodes: [%MDEx.Text{literal: "MDEx"}], level: 1}], sourcepos: %MDEx.Sourcepos{start: {1, 1}, end: {1, 6}}})
      {:ok, "<h1>MDEx</h1>"}

  ## Options struct

  Pass an `MDEx.Options` struct to validate the options once. MDEx gives it to the parser as it is, without MDEx's defaults.
  The struct is the full set of options for the call: a document's own options, such as `:render` and `:sanitize`, are not used to render it.

      iex> options = MDEx.Options.validate!(extension: [strikethrough: true])
      iex> MDEx.to_html("Hello ~world~", options)
      {:ok, "<p>Hello <del>world</del></p>"}

  """
  @spec to_html(source(), Document.options() | MDEx.Options.t()) ::
          {:ok, String.t()}
          | {:error, NimbleOptions.ValidationError.t()}
          | {:error, MDEx.DecodeError.t()}
          | {:error, MDEx.InvalidInputError.t()}
  def to_html(source, options \\ [])

  def to_html(markdown, []) when is_binary(markdown) do
    markdown |> new_document() |> to_html([])
  end

  def to_html(markdown, options) when is_binary(markdown) and is_list(options) do
    with :ok <- keyword_options(options),
         {:ok, document} <- new_with_options([markdown: markdown] ++ options) do
      to_html(document)
    end
  end

  def to_html(markdown, %MDEx.Options{} = options) when is_binary(markdown) do
    MDEx.ParserChoice.parser().to_html(markdown, options)
  end

  def to_html(%Document{} = document, options) when is_list(options) do
    parser = MDEx.ParserChoice.parser()
    run_pipeline(document, options, parser, &parser.to_html/2, &parser.to_html/2)
  end

  def to_html(%Document{} = document, %MDEx.Options{} = options) do
    parser = MDEx.ParserChoice.parser()
    render_with_options(document, options, &parser.to_html/2)
  end

  if Code.ensure_loaded?(Phoenix.LiveView.Rendered) do
    def to_html(%Phoenix.LiveView.Rendered{} = rendered, _options) do
      {:ok,
       rendered
       |> Phoenix.HTML.html_escape()
       |> Phoenix.HTML.safe_to_string()}
    end
  end

  def to_html(source, options) when is_map(source) and not is_struct(source) do
    map_result(source, options, &to_html/2)
  end

  def to_html(source, options) do
    cond do
      not (is_struct(options, MDEx.Options) or Keyword.keyword?(options)) -> {:error, Document.not_keyword_error(options)}
      fragment?(source) -> source |> Document.wrap() |> to_html(options)
      true -> invalid_source(source, options)
    end
  end

  @doc """
  Same as `to_html/2` but raises error if the conversion fails.
  """
  @spec to_html!(source(), MDEx.Document.options() | MDEx.Options.t()) :: String.t()
  def to_html!(source, options \\ []) do
    case to_html(source, options) do
      {:ok, html} -> html
      {:error, error} -> raise error
    end
  end

  @doc """
  Convert Markdown, `MDEx.Document`, or HTML to HEEx with support for Phoenix components.

  Returns a `Phoenix.LiveView.Rendered` struct that can be used in LiveView templates,
  or converted to HTML string using `MDEx.to_html/1`.

  > #### Requires `use MDEx` or `require MDEx` {: .warning}
  >
  > This macro requires the module to be required before use.
  > You can include `use MDEx` at the top of your module to enable it or add `require MDEx`.

  > #### Trusted content only {: .warning}
  >
  > The source is compiled as a HEEx template, so `<%= ... %>` and `{...}` run as Elixir code.
  > Never pass user input. Use `to_html/2` to render untrusted Markdown.

  > #### Performance {: .warning}
  >
  > Calling `to_heex/2` multiple times during runtime might be slow because the template
  > must be evaluated every time. Prefer moving the operation to compile-time or use `MDEx.Sigil.sigil_MD/2`.

  ## Options

    * `:assigns` - a map or keyword list of assigns to pass to the HEEx template. Defaults to `%{}`.

  Note that the following options are automatically enabled: `extension: [phoenix_heex: true]` and `render: [unsafe: true]`
  in order to let the parser recognize all tags properly.

  ## Examples

      use MDEx
      import Phoenix.Component

      iex> MDEx.to_heex(~s[<.link href="https://elixir-lang.org">Elixir</.link>])
      #=> {:ok, %Phoenix.LiveView.Rendered{...}}

      iex> MDEx.to_heex(~s[<.link href="https://elixir-lang.org">Elixir</.link>]) |> MDEx.to_html!()
      #=> {:ok, "<a href=\\"https://elixir-lang.org\\">Elixir</a>"}

      iex> assigns = %{url: "https://elixir-lang.org"}
      iex> MDEx.to_heex(~s[<.link href={@url}>Elixir</.link>], assigns: assigns) |> MDEx.to_html!()
      #=> {:ok, "<a href=\\"https://elixir-lang.org\\">Elixir</a>"}

  Using `MDEx.Document.assign/3` to set assigns on a document:

      iex> MDEx.new(markdown: ~s[<.link href={@url}>{@title}</.link>])
      ...> |> MDEx.Document.assign(:url, "https://elixir-lang.org")
      ...> |> MDEx.Document.assign(:title, "Elixir")
      ...> |> MDEx.to_heex!()
      ...> |> MDEx.to_html!()
      #=> "<a href=\\"https://elixir-lang.org\\">Elixir</a>"

  """
  @spec to_heex(source(), Document.options()) :: struct()
  defmacro to_heex(source, options \\ []) do
    if MDEx.__live_view_available__?() do
      caller = Macro.escape(__CALLER__)

      quote do
        MDEx.__to_heex__(unquote(source), unquote(options), unquote(caller))
      end
    else
      quote do
        IO.warn("Phoenix LiveView with HEEx support is required to use to_heex/2")
        :ok
      end
    end
  end

  @doc """
  Same as `to_heex/2` but raises error if the conversion fails.
  """
  @spec to_heex!(source(), MDEx.Document.options()) :: struct()
  defmacro to_heex!(source, options \\ []) do
    if MDEx.__live_view_available__?() do
      caller = Macro.escape(__CALLER__)

      quote do
        MDEx.__to_heex__!(unquote(source), unquote(options), unquote(caller))
      end
    else
      quote do
        IO.warn("Phoenix LiveView with HEEx support is required to use to_heex!/2")
        :ok
      end
    end
  end

  @doc false
  def __live_view_available__? do
    Code.ensure_loaded?(Phoenix.LiveView.TagEngine)
  end

  @doc false
  def __compile_heex__(html, caller) do
    opts = [file: caller.file, line: caller.line + 1, caller: caller, tag_handler: Phoenix.LiveView.HTMLEngine]

    if function_exported?(Phoenix.LiveView.TagEngine, :compile, 2) do
      # `apply/3` is what keeps this compiling against the LiveView versions
      # that do not export `compile/2`; a direct call would not.
      # credo:disable-for-next-line Credo.Check.Refactor.Apply
      apply(Phoenix.LiveView.TagEngine, :compile, [html, opts])
    else
      EEx.compile_string(
        html,
        Keyword.merge(opts,
          engine: Phoenix.LiveView.TagEngine,
          indentation: 0,
          source: html
        )
      )
    end
  end

  @doc false
  def __to_heex__({:html, html}, options, caller) do
    assigns = options[:assigns] || %{}

    rendered = __compile_heex__(html, caller)

    {rendered, _} = Code.eval_quoted(rendered, [assigns: assigns], Macro.Env.prune_compile_info(caller))
    {:ok, rendered}
  end

  @doc false
  def __to_heex__(%Document{} = doc, options, caller) do
    {assigns, _options} = Keyword.pop(options, :assigns, %{})
    assigns = Map.merge(Document.get_option(doc, :assigns, %{}), Document.normalize_assigns!(assigns))

    html =
      doc
      |> Document.put_extension_options(phoenix_heex: true)
      |> Document.put_render_options(unsafe: true)
      |> to_html()

    case html do
      {:ok, html} -> __to_heex__({:html, html}, [assigns: assigns], caller)
      error -> error
    end
  end

  @doc false
  def __to_heex__(source, options, caller) do
    {assigns, options} = Keyword.pop(options, :assigns, %{})
    assigns = Document.normalize_assigns!(assigns)
    extension = Keyword.merge(options[:extension] || [], phoenix_heex: true)
    render = Keyword.merge(options[:render] || [], unsafe: true)
    options = Keyword.merge(options, extension: extension, render: render)

    case to_html(source, options) do
      {:ok, html} -> __to_heex__({:html, html}, [assigns: assigns], caller)
      error -> error
    end
  end

  @doc false
  def __to_heex__!(source, options, caller) do
    case __to_heex__(source, options, caller) do
      {:ok, heex} -> heex
      {:error, error} -> raise error
    end
  end

  @doc """
  Convert Markdown, `MDEx.Document`, or the `t:MDEx.Root.t/0` map that a parser's
  `c:MDEx.Parser.parse_document/2` returns, to XML.

  The options can also be an `MDEx.Options` struct, as `to_html/2` explains.

  ## Examples

      iex> {:ok, xml} = MDEx.to_xml("Hello ~world~ there", extension: [strikethrough: true])
      iex> xml
      ~s|<?xml version="1.0" encoding="UTF-8"?>
      <!DOCTYPE document SYSTEM "CommonMark.dtd">
      <document xmlns="http://commonmark.org/xml/1.0">
        <paragraph>
          <text xml:space="preserve">Hello </text>
          <strikethrough>
            <text xml:space="preserve">world</text>
          </strikethrough>
          <text xml:space="preserve"> there</text>
        </paragraph>
      </document>|

      iex> {:ok, xml} = MDEx.to_xml("<marquee>visit https://beaconcms.org</marquee>", extension: [autolink: true], render: [unsafe: true])
      iex> xml
      ~s|<?xml version="1.0" encoding="UTF-8"?>
      <!DOCTYPE document SYSTEM "CommonMark.dtd">
      <document xmlns="http://commonmark.org/xml/1.0">
        <paragraph>
          <html_inline xml:space="preserve">&lt;marquee&gt;</html_inline>
          <text xml:space="preserve">visit </text>
          <link destination="https://beaconcms.org" title="">
            <text xml:space="preserve">https://beaconcms.org</text>
          </link>
          <html_inline xml:space="preserve">&lt;/marquee&gt;</html_inline>
        </paragraph>
      </document>|

  Fragments of a document are also supported:

      iex> {:ok, xml} = MDEx.to_xml(%MDEx.Paragraph{nodes: [%MDEx.Text{literal: "MDEx"}]})
      iex> xml
      ~s|<?xml version="1.0" encoding="UTF-8"?>
      <!DOCTYPE document SYSTEM "CommonMark.dtd">
      <document xmlns="http://commonmark.org/xml/1.0">
        <paragraph>
          <text xml:space="preserve">MDEx</text>
        </paragraph>
      </document>|

  """
  @spec to_xml(source(), MDEx.Document.options() | MDEx.Options.t()) ::
          {:ok, String.t()}
          | {:error, NimbleOptions.ValidationError.t()}
          | {:error, MDEx.DecodeError.t()}
          | {:error, MDEx.InvalidInputError.t()}
  def to_xml(source, options \\ [])

  def to_xml(markdown, options) when is_binary(markdown) and is_list(options) do
    with :ok <- keyword_options(options),
         {document, options} = Keyword.pop(options, :document, nil),
         {:ok, source} <- xml_source(document || markdown),
         {:ok, document} <- put_call_options(MDEx.new(), options) do
      markdown_to_xml(source, document)
    end
  end

  def to_xml(markdown, %MDEx.Options{} = options) when is_binary(markdown) do
    MDEx.ParserChoice.parser().to_xml(markdown, options)
  end

  def to_xml(%Document{} = document, options) when is_list(options) do
    parser = MDEx.ParserChoice.parser()
    run_pipeline(document, options, parser, &parser.to_xml/2)
  end

  def to_xml(%Document{} = document, %MDEx.Options{} = options) do
    parser = MDEx.ParserChoice.parser()
    render_with_options(document, options, &parser.to_xml/2)
  end

  def to_xml(source, options) when is_map(source) and not is_struct(source) do
    map_result(source, options, &to_xml/2)
  end

  def to_xml(source, options) do
    cond do
      not (is_struct(options, MDEx.Options) or Keyword.keyword?(options)) -> {:error, Document.not_keyword_error(options)}
      fragment?(source) -> to_xml(%Document{nodes: List.wrap(source)}, options)
      true -> invalid_source(source, options)
    end
  end

  @spec markdown_to_xml(String.t() | Document.t(), Document.t()) :: {:ok, String.t()} | {:error, Exception.t()}
  defp markdown_to_xml(markdown, %Document{current_steps: [_ | _]} = document) when is_binary(markdown) do
    parser = MDEx.ParserChoice.parser()

    document
    |> Document.put_markdown(markdown)
    |> run_pipeline([], parser, &parser.to_xml/2)
  end

  defp markdown_to_xml(source, document) do
    parser = MDEx.ParserChoice.parser()

    with {:ok, rust_options} <- __rust_options__(document.options, parser) do
      source
      |> maybe_auto_close(document)
      |> parser.to_xml(rust_options)
    end
  end

  defp maybe_auto_close(markdown, document) do
    if is_binary(markdown) and Document.get_private(document, :auto_close, false) do
      # Hold back a trailing `<` as the other renderers do, since it may start a tag.
      options = [preserve_pending_html: true] ++ Keyword.take(document.options, [:extension, :parse, :auto_close])
      MDEx.FragmentParser.complete(markdown, options)
    else
      markdown
    end
  end

  @doc """
  Same as `to_xml/2` but raises error if the conversion fails.
  """
  @spec to_xml!(source(), MDEx.Document.options() | MDEx.Options.t()) :: String.t()
  def to_xml!(source, options \\ []) do
    case to_xml(source, options) do
      {:ok, xml} -> xml
      {:error, error} -> raise error
    end
  end

  @doc """
  Convert Markdown, `MDEx.Document`, or the `t:MDEx.Root.t/0` map that a parser's
  `c:MDEx.Parser.parse_document/2` returns, to JSON.

  ## Examples

      iex> MDEx.to_json("# Hello")
      {:ok, ~s|{"nodes":[{"nodes":[{"literal":"Hello","node_type":"MDEx.Text"}],"level":1,"setext":false,"node_type":"MDEx.Heading"}],"node_type":"MDEx.Document"}|}

      iex> MDEx.to_json("1. First\\n2. Second")
      {:ok, ~s|{"nodes":[{"start":1,"nodes":[{"start":1,"nodes":[{"nodes":[{"literal":"First","node_type":"MDEx.Text"}],"node_type":"MDEx.Paragraph"}],"delimiter":"period","padding":3,"list_type":"ordered","marker_offset":0,"bullet_char":"","tight":false,"is_task_list":false,"node_type":"MDEx.ListItem"},{"start":2,"nodes":[{"nodes":[{"literal":"Second","node_type":"MDEx.Text"}],"node_type":"MDEx.Paragraph"}],"delimiter":"period","padding":3,"list_type":"ordered","marker_offset":0,"bullet_char":"","tight":false,"is_task_list":false,"node_type":"MDEx.ListItem"}],"delimiter":"period","padding":3,"list_type":"ordered","marker_offset":0,"bullet_char":"","tight":true,"is_task_list":false,"node_type":"MDEx.List"}],"node_type":"MDEx.Document"}|}

      iex> MDEx.to_json(%MDEx.Document{nodes: [%MDEx.Heading{nodes: [%MDEx.Text{literal: "Hello"}], level: 3, setext: false}]})
      {:ok, ~s|{"nodes":[{"nodes":[{"literal":"Hello","node_type":"MDEx.Text"}],"level":3,"setext":false,"node_type":"MDEx.Heading"}],"node_type":"MDEx.Document"}|}

      iex> MDEx.to_json("Hello ~world~", extension: [strikethrough: true])
      {:ok, ~s|{"nodes":[{"nodes":[{"literal":"Hello ","node_type":"MDEx.Text"},{"nodes":[{"literal":"world","node_type":"MDEx.Text"}],"node_type":"MDEx.Strikethrough"}],"node_type":"MDEx.Paragraph"}],"node_type":"MDEx.Document"}|}

  Fragments of a document are also supported:

      iex> MDEx.to_json(%MDEx.Paragraph{nodes: [%MDEx.Text{literal: "Hello"}]})
      {:ok, ~s|{"nodes":[{"nodes":[{"literal":"Hello","node_type":"MDEx.Text"}],"node_type":"MDEx.Paragraph"}],"node_type":"MDEx.Document"}|}

  """
  @spec to_json(source(), MDEx.Document.options()) ::
          {:ok, String.t()}
          | {:error, NimbleOptions.ValidationError.t()}
          | {:error, MDEx.DecodeError.t()}
          | {:error, MDEx.InvalidInputError.t()}
          | {:error, Exception.t()}
  def to_json(source, options \\ [])

  def to_json(source, options) when is_binary(source) and is_list(options) do
    with :ok <- keyword_options(options),
         {_document_opt, options} = pop_deprecated_document_option(options),
         {:ok, document} <- parse_document(source, options),
         :ok <- check_nodes(document) do
      encode_json(document)
    end
  end

  def to_json(%Document{} = document, options) when is_list(options) do
    with :ok <- keyword_options(options),
         {document_opt, options} = pop_deprecated_document_option(options),
         {:ok, document} <- put_call_options(document, options),
         {:ok, document} <- maybe_apply_document_option(document, document_opt),
         {:ok, document} <- run_result(document),
         :ok <- check_nodes(document) do
      encode_json(document)
    end
  end

  def to_json(source, options) when is_map(source) and not is_struct(source) do
    map_result(source, options, &to_json/2)
  end

  def to_json(source, options) do
    cond do
      not Keyword.keyword?(options) -> {:error, Document.not_keyword_error(options)}
      fragment?(source) -> source |> Document.wrap() |> to_json(options)
      true -> invalid_source(source, options)
    end
  end

  @doc """
  Same as `to_json/2` but raises an error if the conversion fails.
  """
  @spec to_json!(source(), MDEx.Document.options()) :: String.t()
  def to_json!(source, options \\ []) do
    case to_json(source, options) do
      {:ok, json} -> json
      {:error, error} -> raise error
    end
  end

  @doc """
  Convert Markdown, `MDEx.Document`, or the `t:MDEx.Root.t/0` map that a parser's
  `c:MDEx.Parser.parse_document/2` returns, to Quill Delta format.

  Quill Delta is a JSON-based format that represents documents as a sequence
  of insert, retain, and delete operations. This format is commonly used by
  the Quill rich text editor.

  ## Examples

      iex> MDEx.to_delta("# Hello\\n**World**")
      {:ok, [
        %{"insert" => "Hello"},
        %{"insert" => "\\n", "attributes" => %{"header" => 1}},
        %{"insert" => "World", "attributes" => %{"bold" => true}},
        %{"insert" => "\\n"}
      ]}

      iex> doc = MDEx.parse_document!("*italic* text")
      iex> MDEx.to_delta(doc)
      {:ok, [
        %{"insert" => "italic", "attributes" => %{"italic" => true}},
        %{"insert" => " text"},
        %{"insert" => "\\n"}
      ]}

  ## Node Type Mappings

  The following table shows how MDEx node types are converted to Delta attributes:

  | MDEx Node Type | Delta Attribute | Example |
  |---|---|---|
  | `MDEx.Strong` | `{"bold": true}` | `**text**` → `{"insert": "text", "attributes": {"bold": true}}` |
  | `MDEx.Emph` | `{"italic": true}` | `*text*` → `{"insert": "text", "attributes": {"italic": true}}` |
  | `MDEx.Code` | `{"code": true}` | `` `code` `` → `{"insert": "code", "attributes": {"code": true}}` |
  | `MDEx.Strikethrough` | `{"strike": true}` | `~~text~~` → `{"insert": "text", "attributes": {"strike": true}}` |
  | `MDEx.Underline` | `{"underline": true}` | `__text__` → `{"insert": "text", "attributes": {"underline": true}}` |
  | `MDEx.Subscript` | `{"subscript": true}` | `H~2~O` → `{"insert": "2", "attributes": {"subscript": true}}` |
  | `MDEx.Superscript` | `{"superscript": true}` | `E=mc^2^` → `{"insert": "2", "attributes": {"superscript": true}}` |
  | `MDEx.SpoileredText` | `{"spoiler": true}` | `\\|\\|spoiler\\|\\|` → `{"insert": "spoiler", "attributes": {"spoiler": true}}` |
  | `MDEx.Link` | `{"link": "url"}` | `[text](url)` → `{"insert": "text", "attributes": {"link": "url"}}` |
  | `MDEx.WikiLink` | `{"link": "url", "wikilink": true}` | `[[WikiPage]]` → `{"insert": "WikiPage", "attributes": {"link": "WikiPage", "wikilink": true}}` |
  | `MDEx.Math` | `{"math": "inline"\\|"display"}` | `$x^2$` → `{"insert": "x^2", "attributes": {"math": "inline"}}` |
  | `MDEx.FootnoteReference` | `{"footnote_ref": "id"}` | `[^1]` → `{"insert": "[^1]", "attributes": {"footnote_ref": "1"}}` |
  | `MDEx.HtmlInline` | `{"html": "inline"}` | `<span>text</span>` → `{"insert": "<span>text</span>", "attributes": {"html": "inline"}}` |
  | `MDEx.Heading` | `{"header": level}` | `# Title` → `{"insert": "Title"}`, `{"insert": "\\n", "attributes": {"header": 1}}` |
  | `MDEx.BlockQuote` | `{"blockquote": true}` | `> quote` → `{"insert": "\\n", "attributes": {"blockquote": true}}` |
  | `MDEx.CodeBlock` | `{"code-block": true, "code-block-lang": "lang"}` | ` ```js\\ncode``` ` → `{"insert": "\\n", "attributes": {"code-block": true, "code-block-lang": "js"}}` |
  | `MDEx.ThematicBreak` | Text insertion | `---` → `{"insert": "***\\n"}` |
  | `MDEx.List` (bullet) | `{"list": "bullet"}` | `- item` → `{"insert": "\\n", "attributes": {"list": "bullet"}}` |
  | `MDEx.List` (ordered) | `{"list": "ordered"}` | `1. item` → `{"insert": "\\n", "attributes": {"list": "ordered"}}` |
  | `MDEx.TaskItem` | `{"list": "bullet", "task": true/false}` | `- [x] done` → `{"insert": "\\n", "attributes": {"list": "bullet", "task": true}}` |
  | `MDEx.Table` | `{"table": "header/row"}` | Table rows → `{"insert": "\\n", "attributes": {"table": "header"}}` |
  | `MDEx.Alert` | `{"alert": "type", "alert_title": "title"}` | `> [!NOTE]\\n> text` → `{"insert": "\\n", "attributes": {"alert": "note"}}` |
  | `MDEx.FootnoteDefinition` | `{"footnote_definition": "id"}` | `[^1]: def` → `{"insert": "\\n", "attributes": {"footnote_definition": "1"}}` |
  | `MDEx.HtmlBlock` | `{"html": "block"}` | `<div>block</div>` → `{"insert": "\\n", "attributes": {"html": "block"}}` |
  | `MDEx.FrontMatter` | `{"front_matter": true}` | `---\\ntitle: x\\n---` → `{"insert": "\\n", "attributes": {"front_matter": true}}` |

  **Note**: Block-level attributes are applied to newline characters (`\\n`) following Quill Delta conventions.
  Inline attributes are applied directly to text content. Multiple attributes can be combined (e.g., bold + italic).

  Dangerous link, wikilink, and image URLs are rendered as empty strings by default,
  pass `render: [unsafe: true]` only for trusted input if you need to preserve those URLs.

  ## Options

    * `t:MDEx.Document.options/0` - options passed to the parser and document processing
    * `:custom_converters` - map of node types to converter functions for custom behavior

  ## Custom Converters

  Custom converters allow you to override the default behavior for any node type:

      # Example: Custom table converter that creates structured Delta objects
      table_converter = fn %MDEx.Table{nodes: rows}, _options ->
        [%{
          "insert" => %{
            "table" => %{
              "rows" => length(rows),
              "data" => "custom_table_data"
            }
          }
        }]
      end

      # Example: Skip math nodes entirely
      math_skipper = fn %MDEx.Math{}, _options -> :skip end

      # Example: Convert images to custom format
      image_converter = fn %MDEx.Image{url: url, title: title}, _options ->
        [%{
          "insert" => %{"custom_image" => %{"src" => url, "alt" => title || ""}},
          "attributes" => %{"display" => "block"}
        }]
      end

      # Usage
      MDEx.to_delta(document, [
        custom_converters: %{
          MDEx.Table => table_converter,
          MDEx.Math => math_skipper,
          MDEx.Image => image_converter
        }
      ])

  ### Custom Converter Contract

  Input: `(node :: MDEx.Document.md_node(), options :: keyword())`

  Output:
    - `[delta_op()]` - List of Delta operations to insert
    - `:skip` - Skip this node entirely
    - `{:error, reason}` - Return an error

  **Note**: If you need default conversion behavior for child nodes, call `MDEx.to_delta/2` on them.

  """
  @spec to_delta(source(), keyword()) ::
          {:ok, [map()]}
          | {:error, NimbleOptions.ValidationError.t()}
          | {:error, MDEx.DecodeError.t()}
          | {:error, MDEx.InvalidInputError.t()}
  def to_delta(source, options \\ [])

  def to_delta(source, options) when is_binary(source) and is_list(options) do
    with :ok <- keyword_options(options), do: markdown_to_delta(source, options)
  end

  def to_delta(%Document{} = document, options) when is_list(options) do
    with :ok <- keyword_options(options), do: document_to_delta(document, options)
  end

  def to_delta(source, options) when is_map(source) and not is_struct(source) do
    with :ok <- keyword_options(options), {:ok, _} <- delta_converter_options(options) do
      converters = Keyword.take(options, [:custom_converters])
      map_result(source, Keyword.delete(options, :custom_converters), &to_delta(&1, &2 ++ converters))
    end
  end

  def to_delta(source, options) do
    cond do
      not Keyword.keyword?(options) -> {:error, Document.not_keyword_error(options)}
      fragment?(source) -> source |> Document.wrap() |> to_delta(options)
      true -> with {:ok, _} <- delta_converter_options(options), do: invalid_source(source, Keyword.delete(options, :custom_converters))
    end
  end

  @spec markdown_to_delta(String.t(), keyword()) ::
          {:ok, [map()]} | {:error, NimbleOptions.ValidationError.t() | MDEx.Parser.markdown_error() | MDEx.Parser.document_error()}
  defp markdown_to_delta(source, options) do
    {_deprecated_document, options} = pop_deprecated_document_option(options)

    parse_options = Keyword.drop(options, [:custom_converters])

    with {:ok, _validated_options} <- delta_converter_options(options),
         {:ok, document} <- parse_document(source, parse_options) do
      to_delta(document, Keyword.delete(options, :plugins))
    end
  end

  @spec delta_converter_options(keyword()) :: {:ok, [custom_converters: map()]} | {:error, NimbleOptions.ValidationError.t()}
  defp delta_converter_options(options) do
    options
    |> Keyword.take([:custom_converters])
    |> NimbleOptions.validate(custom_converters: [type: :map, default: %{}])
  end

  @spec document_to_delta(Document.t(), keyword()) ::
          {:ok, [map()]} | {:error, NimbleOptions.ValidationError.t() | MDEx.Parser.document_error() | Exception.t()}
  defp document_to_delta(document, options) do
    {document_opt, options} = pop_deprecated_document_option(options)

    with {:ok, validated_options} <- delta_converter_options(options),
         {:ok, document} <- put_call_options(document, Keyword.drop(options, [:custom_converters])),
         validated_options = Keyword.put(validated_options, :unsafe, get_in(options, [:render, :unsafe]) || false),
         {:ok, document} <- maybe_apply_document_option(document, document_opt),
         {:ok, document} <- run_result(document) do
      case MDEx.DeltaConverter.convert(document, validated_options) do
        {:ok, ops} -> {:ok, ops}
        {:error, reason} -> {:error, %DecodeError{document: document, error: reason}}
      end
    end
  end

  @doc """
  Same as `to_delta/2` but raises on error.
  """
  @spec to_delta!(source(), keyword()) :: [map()]
  def to_delta!(source, options \\ []) do
    case to_delta(source, options) do
      {:ok, result} -> result
      {:error, error} -> raise error
    end
  end

  @doc """
  Convert Markdown, `MDEx.Document`, or the `t:MDEx.Root.t/0` map that a parser's
  `c:MDEx.Parser.parse_document/2` returns, to Slack mrkdwn format.

  Slack uses its own Markdown dialect named mrkdwn that differs from CommonMark
  described at https://docs.slack.dev/messaging/formatting-message-text

  Dangerous link and image URLs are omitted by default. Pass
  `render: [unsafe: true]` only for trusted input if you need to preserve them.

  ## Examples

      iex> MDEx.to_slack("**Hello** _world_")
      {:ok, "*Hello* _world_\\n"}

      iex> MDEx.to_slack("# Title\\n[link](https://example.com)")
      {:ok, "*Title*\\n<https://example.com|link>\\n"}

  ## Options

    * `t:MDEx.Document.options/0` - options passed to the parser and document processing

  """
  @spec to_slack(source(), keyword()) ::
          {:ok, String.t()}
          | {:error, NimbleOptions.ValidationError.t()}
          | {:error, MDEx.DecodeError.t()}
          | {:error, MDEx.InvalidInputError.t()}
  def to_slack(source, options \\ [])

  def to_slack(source, options) when is_binary(source) and is_list(options) do
    with :ok <- keyword_options(options), do: markdown_to_slack(source, options)
  end

  def to_slack(%Document{} = document, options) when is_list(options) do
    with :ok <- keyword_options(options),
         {document_opt, options} = pop_deprecated_document_option(options),
         {:ok, document} <- put_call_options(document, options),
         {:ok, document} <- maybe_apply_document_option(document, document_opt),
         {:ok, document} <- run_result(document) do
      case SlackConverter.convert(document, unsafe: get_in(options, [:render, :unsafe]) || false) do
        {:ok, slack} -> {:ok, slack}
        {:error, :invalid_nodes} -> {:error, %DecodeError{document: document, error: nil}}
      end
    end
  end

  def to_slack(source, options) when is_map(source) and not is_struct(source) do
    map_result(source, options, &to_slack/2)
  end

  def to_slack(source, options) do
    cond do
      not Keyword.keyword?(options) -> {:error, Document.not_keyword_error(options)}
      fragment?(source) -> source |> Document.wrap() |> to_slack(options)
      true -> invalid_source(source, options)
    end
  end

  @spec markdown_to_slack(String.t(), keyword()) ::
          {:ok, String.t()} | {:error, NimbleOptions.ValidationError.t() | MDEx.Parser.markdown_error() | MDEx.Parser.document_error()}
  defp markdown_to_slack(source, options) do
    {_deprecated_document, options} = pop_deprecated_document_option(options)

    # Slack mrkdwn renders strikethrough as ~text~, so enable the GFM
    # strikethrough extension by default when parsing. A caller can still
    # disable it explicitly via `extension: [strikethrough: false]`.
    extension = options[:extension] || []

    parse_options =
      if Keyword.keyword?(extension),
        do: Keyword.put(options, :extension, Keyword.merge([strikethrough: true], extension)),
        else: options

    with {:ok, document} <- parse_document(source, parse_options) do
      to_slack(document, Keyword.delete(options, :plugins))
    end
  end

  @doc """
  Same as `to_slack/2` but raises on error.
  """
  @spec to_slack!(source(), keyword()) :: String.t()
  def to_slack!(source, options \\ []) do
    case to_slack(source, options) do
      {:ok, result} -> result
      {:error, error} -> raise error
    end
  end

  @doc """
  Convert `MDEx.Document`, a node, a non-empty list of nodes, or the `t:MDEx.Root.t/0` map that a parser's
  `c:MDEx.Parser.parse_document/2` returns, to Markdown using default options.

  The options can also be an `MDEx.Options` struct, as `to_html/2` explains.

  ## Example

      iex> MDEx.to_markdown(%MDEx.Document{nodes: [%MDEx.Heading{nodes: [%MDEx.Text{literal: "Hello"}], level: 3, setext: false}]})
      {:ok, "### Hello"}

  Fragments of a document are also supported:

      iex> MDEx.to_markdown(%MDEx.Heading{nodes: [%MDEx.Text{literal: "Hello"}], level: 3, setext: false})
      {:ok, "### Hello"}

  """
  @spec to_markdown(Document.t() | MDEx.Fragment.t() | MDEx.Root.t(), MDEx.Document.options() | MDEx.Options.t()) ::
          {:ok, String.t()}
          | {:error, NimbleOptions.ValidationError.t()}
          | {:error, MDEx.DecodeError.t()}
          | {:error, MDEx.InvalidInputError.t()}
  def to_markdown(document, options \\ [])

  def to_markdown(%Document{} = document, options) when is_list(options) do
    parser = MDEx.ParserChoice.parser()
    run_pipeline(document, options, parser, &parser.to_markdown/2)
  end

  def to_markdown(%Document{} = document, %MDEx.Options{} = options) do
    parser = MDEx.ParserChoice.parser()
    render_with_options(document, options, &parser.to_markdown/2)
  end

  def to_markdown(source, options) when is_map(source) and not is_struct(source) do
    map_result(source, options, &to_markdown/2)
  end

  def to_markdown(source, options) do
    cond do
      not (is_struct(options, MDEx.Options) or Keyword.keyword?(options)) -> {:error, Document.not_keyword_error(options)}
      fragment?(source) -> source |> Document.wrap() |> to_markdown(options)
      true -> invalid_source(source, options)
    end
  end

  @doc """
  Same as `to_markdown/2` but raises `MDEx.DecodeError` or `MDEx.InvalidInputError` if the conversion fails.
  """
  @spec to_markdown!(Document.t() | MDEx.Fragment.t() | MDEx.Root.t(), MDEx.Document.options() | MDEx.Options.t()) :: String.t()
  def to_markdown!(document, options \\ []) do
    case to_markdown(document, options) do
      {:ok, md} -> md
      {:error, error} -> raise error
    end
  end

  @deprecated "Use `to_markdown/1` instead"
  def to_commonmark(document), do: to_markdown(document)

  @deprecated "Use `to_markdown!/1` instead"
  def to_commonmark!(document), do: to_markdown!(document)

  @deprecated "Use `to_markdown/2` instead"
  def to_commonmark(document, options), do: to_markdown(document, options)

  @deprecated "Use `to_markdown!/2` instead"
  def to_commonmark!(document, options), do: to_markdown!(document, options)

  @doc """
  Low-level function to traverse and update the Markdown document preserving the tree structure format.

  See `MDEx.Document` for more information about the tree structure and for higher-level functions
  using the Access and Enumerable protocols.

  ## Examples

  Traverse an entire Markdown document:

      iex> import MDEx.Sigil
      iex> doc = ~MD\"""
      ...> # Languages
      ...>
      ...> `elixir`
      ...>
      ...> `rust`
      ...> \"""
      iex> MDEx.traverse_and_update(doc, fn
      ...>   %MDEx.Code{literal: "elixir"} = node -> %{node | literal: "ex"}
      ...>   %MDEx.Code{literal: "rust"} = node -> %{node | literal: "rs"}
      ...>   node -> node
      ...> end)
      %MDEx.Document{
        nodes: [
          %MDEx.Heading{nodes: [%MDEx.Text{literal: "Languages"}], level: 1, setext: false},
          %MDEx.Paragraph{nodes: [%MDEx.Code{num_backticks: 1, literal: "ex"}]},
          %MDEx.Paragraph{nodes: [%MDEx.Code{num_backticks: 1, literal: "rs"}]}
        ]
      }

    Or fragments of a document:

      iex> fragment = MDEx.parse_fragment!("Lang: `elixir`")
      iex> MDEx.traverse_and_update(fragment, fn
      ...>   %MDEx.Code{literal: "elixir"} = node -> %{node | literal: "ex"}
      ...>   node -> node
      ...> end)
      %MDEx.Paragraph{nodes: [%MDEx.Text{literal: "Lang: "}, %MDEx.Code{num_backticks: 1, literal: "ex"}]}

  """
  # TODO: move to Document
  @spec traverse_and_update(MDEx.Document.t(), (MDEx.Document.md_node() -> MDEx.Document.md_node())) :: MDEx.Document.t()
  def traverse_and_update(ast, fun), do: Document.Traversal.traverse_and_update(ast, fun)

  @doc """
  Low-level function to traverse and update the Markdown document preserving the tree structure format and keeping an accumulator.

  See `MDEx.Document` for more information about the tree structure and for higher-level functions
  using the Access and Enumerable protocols.

  ## Example

      iex> import MDEx.Sigil
      iex> doc = ~MD\"""
      ...> # Languages
      ...>
      ...> `elixir`
      ...>
      ...> `rust`
      ...> \"""
      iex> MDEx.traverse_and_update(doc, 0, fn
      ...>   %MDEx.Code{literal: "elixir"} = node, acc -> {%{node | literal: "ex"}, acc + 1}
      ...>   %MDEx.Code{literal: "rust"} = node, acc -> {%{node | literal: "rs"}, acc + 1}
      ...>   node, acc -> {node, acc}
      ...> end)
      {%MDEx.Document{
         nodes: [
           %MDEx.Heading{nodes: [%MDEx.Text{literal: "Languages"}], level: 1, setext: false},
           %MDEx.Paragraph{nodes: [%MDEx.Code{num_backticks: 1, literal: "ex"}]},
           %MDEx.Paragraph{nodes: [%MDEx.Code{num_backticks: 1, literal: "rs"}]}
         ]
       }, 2}

  Also works with fragments.

  """
  # TODO: move to Document
  @spec traverse_and_update(MDEx.Document.t(), any(), (MDEx.Document.md_node() -> MDEx.Document.md_node())) :: MDEx.Document.t()
  def traverse_and_update(ast, acc, fun), do: Document.Traversal.traverse_and_update(ast, acc, fun)

  @typep converter ::
           (String.t() | MDEx.Root.t() | MDEx.Fragment.t(), MDEx.Parser.options() ->
              {:ok, String.t()}
              | {:error, NimbleOptions.ValidationError.t() | MDEx.Parser.markdown_error() | MDEx.Parser.document_error()})

  @spec run_pipeline(Document.t(), Document.options(), module(), converter(), converter() | nil) ::
          {:ok, String.t()} | {:error, MDEx.Parser.markdown_error() | MDEx.Parser.document_error() | Exception.t()}
  defp run_pipeline(document, options, parser, converter, markdown_converter \\ nil) do
    with :ok <- keyword_options(options),
         {document_opt, options} = pop_deprecated_document_option(options),
         {:ok, document} <- put_call_options(document, options),
         {:ok, document} <- maybe_apply_document_option(document, document_opt) do
      render_pipeline(document, parser, converter, markdown_converter)
    end
  end

  @spec render_pipeline(Document.t(), module(), converter(), converter() | nil) ::
          {:ok, String.t()} | {:error, MDEx.Parser.markdown_error() | MDEx.Parser.document_error() | Exception.t()}
  defp render_pipeline(document, parser, converter, markdown_converter) do
    case source_markdown(document, markdown_converter) do
      {:ok, markdown} ->
        with {:ok, rust_options} <- __rust_options__(document.options, parser) do
          markdown_converter.(markdown, rust_options)
        end

      :error ->
        with {:ok, document} <- run_result(document),
             document = apply_codefence_renderers_to_document(document, document.options[:codefence_renderers]),
             {:ok, rust_options} <- __rust_options__(document.options, parser) do
          document
          |> converter.(rust_options)
          |> document_result(document)
        end
    end
  end

  @spec render_with_options(Document.t(), MDEx.Options.t(), converter()) ::
          {:ok, String.t()} | {:error, MDEx.Parser.markdown_error() | MDEx.Parser.document_error() | Exception.t()}
  defp render_with_options(document, options, converter) do
    with {:ok, document} <- run_result(document) do
      document = apply_codefence_renderers_to_document(document, document.options[:codefence_renderers])

      document
      |> converter.(options)
      |> document_result(document)
    end
  end

  defp document_result({:error, %DecodeError{} = error}, document), do: {:error, %{error | document: document}}
  defp document_result(result, _document), do: result

  @spec map_result(
          map(),
          Document.options() | MDEx.Options.t(),
          (Document.t(), Document.options() | MDEx.Options.t() -> {:ok, String.t() | [map()]} | {:error, Exception.t()})
        ) ::
          {:ok, String.t() | [map()]} | {:error, Exception.t()}
  defp map_result(%{nodes: nodes, sourcepos: %MDEx.Sourcepos{} = sourcepos} = map, options, convert) when is_list(nodes) do
    %Document{nodes: nodes, sourcepos: sourcepos} |> convert.(options) |> document_result(map)
  end

  defp map_result(map, options, _convert) do
    with :ok <- check_options(options), do: {:error, %DecodeError{document: map, error: nil}}
  end

  # `Document.run/1` returns `{document, exception}` when a step or a native
  # parse halts the pipeline; non-bang functions report that as `{:error, exception}`.
  @spec new_with_options(Document.options()) :: {:ok, Document.t()} | {:error, NimbleOptions.ValidationError.t()}
  defp new_with_options(options) do
    with :ok <- keyword_options(options), do: {:ok, new(options)}
  rescue
    error in NimbleOptions.ValidationError -> {:error, error}
  end

  @spec document_options(MDEx.Options.t()) :: Document.options()
  defp document_options(%MDEx.Options{} = options) do
    Keyword.merge(default_document().options,
      extension: Map.to_list(options.extension),
      parse: Map.to_list(options.parse),
      render: Map.to_list(options.render),
      syntax_highlight: syntax_highlight_option(options.syntax_highlight),
      sanitize: keyword_option(options.sanitize),
      budget: Map.to_list(options.budget)
    )
  end

  @spec syntax_highlight_option(MDEx.Options.syntax_highlight()) :: keyword() | nil
  defp syntax_highlight_option(syntax_highlight) when is_map(syntax_highlight),
    do: syntax_highlight |> Map.to_list() |> syntax_highlight_option()

  defp syntax_highlight_option(syntax_highlight) when is_list(syntax_highlight),
    do: Keyword.replace_lazy(syntax_highlight, :opts, &keyword_option/1)

  defp syntax_highlight_option(syntax_highlight), do: keyword_option(syntax_highlight)

  @spec keyword_option(map() | keyword() | :clean | false | nil) :: keyword() | :clean | nil
  defp keyword_option(value) when is_map(value), do: Map.to_list(value)
  defp keyword_option(false), do: nil
  defp keyword_option(value), do: value

  @spec put_call_options(Document.t(), Document.options()) :: {:ok, Document.t()} | {:error, NimbleOptions.ValidationError.t()}
  defp put_call_options(document, options) do
    {:ok, Document.put_options(document, options)}
  rescue
    error in NimbleOptions.ValidationError -> {:error, error}
  end

  @spec invalid_source(InvalidInputError.input(), Document.options() | MDEx.Options.t() | InvalidInputError.input()) ::
          {:error, NimbleOptions.ValidationError.t() | InvalidInputError.t()}
  defp invalid_source(source, options) do
    with :ok <- check_options(options), do: {:error, InvalidInputError.exception(reason: :invalid_type, found: source)}
  end

  @spec check_options(Document.options() | MDEx.Options.t() | InvalidInputError.input()) :: :ok | {:error, NimbleOptions.ValidationError.t()}
  defp check_options(%MDEx.Options{}), do: :ok

  defp check_options(options) do
    with {:ok, _document} <- new_with_options(options), do: :ok
  end

  @spec keyword_options(Document.options() | InvalidInputError.input()) :: :ok | {:error, NimbleOptions.ValidationError.t()}
  defp keyword_options(options) do
    if Keyword.keyword?(options), do: :ok, else: {:error, Document.not_keyword_error(options)}
  end

  defp run_result(document) do
    case Document.run(document) do
      {%Document{}, exception} -> {:error, exception}
      %Document{} = document -> {:ok, document}
    end
  end

  @spec encode_json(Document.t()) :: {:ok, String.t()} | {:error, DecodeError.t()}
  defp encode_json(document) do
    case Jason.encode(document) do
      {:ok, json} -> {:ok, json}
      {:error, error} -> {:error, %DecodeError{document: document, error: error}}
    end
  end

  @spec check_nodes(Document.t()) :: :ok | {:error, DecodeError.t()}
  defp check_nodes(document) do
    if node_list?(document.nodes), do: :ok, else: {:error, %DecodeError{document: document, error: nil}}
  end

  @spec node_list?(InvalidInputError.input()) :: boolean()
  defp node_list?([]), do: true
  defp node_list?([node | nodes]), do: node?(node) and node_list?(nodes)
  defp node_list?(_nodes), do: false

  @spec node?(InvalidInputError.input()) :: boolean()
  defp node?(%Document{nodes: nodes}), do: node_list?(nodes)
  defp node?(%{nodes: nodes} = node) when is_struct(node), do: Document.fragment?(node) and node_list?(nodes)
  defp node?(node) when is_struct(node), do: Document.fragment?(node)
  defp node?(_node), do: false

  defp source_markdown(_document, nil), do: :error

  defp source_markdown(document, _markdown_converter) do
    if document.options[:codefence_renderers] in [nil, %{}] do
      Document.unparsed_markdown(document)
    else
      :error
    end
  end

  defp apply_codefence_renderers_to_document(document, renderers) when renderers in [nil, %{}] do
    document
  end

  defp apply_codefence_renderers_to_document(document, renderers) do
    update_codefence_nodes(document, renderers)
  end

  defguardp is_fence_whitespace(byte) when byte in ~c" \t\n\v\f\r"

  @spec split_code_fence_info(info :: String.t() | nil) :: {language :: String.t(), metadata :: String.t()}
  defp split_code_fence_info(nil), do: {"", ""}
  defp split_code_fence_info(info), do: info |> trim_fence_whitespace() |> split_fence_language()

  @spec split_fence_language(info :: String.t()) :: {language :: String.t(), metadata :: String.t()}
  defp split_fence_language(info), do: split_fence_language(info, info, 0)

  @spec split_fence_language(rest :: String.t(), info :: String.t(), language_size :: non_neg_integer()) ::
          {language :: String.t(), metadata :: String.t()}
  defp split_fence_language(<<byte, metadata::binary>>, info, size) when is_fence_whitespace(byte),
    do: {binary_part(info, 0, size), trim_fence_whitespace(metadata)}

  defp split_fence_language(<<_byte, rest::binary>>, info, size), do: split_fence_language(rest, info, size + 1)
  defp split_fence_language(<<>>, info, _size), do: {info, ""}

  @spec trim_fence_whitespace(String.t()) :: String.t()
  defp trim_fence_whitespace(<<byte, rest::binary>>) when is_fence_whitespace(byte), do: trim_fence_whitespace(rest)
  defp trim_fence_whitespace(info), do: info

  defp update_codefence_nodes(%MDEx.CodeBlock{info: info, literal: code, nodes: nodes, sourcepos: sourcepos} = node, renderers) do
    {lang, meta} = split_code_fence_info(info)

    case Map.get(renderers, lang) do
      nil -> %{node | nodes: update_codefence_nodes(nodes, renderers)}
      fun -> %MDEx.Raw{literal: fun.(lang, meta, code), sourcepos: sourcepos}
    end
  end

  defp update_codefence_nodes(%{nodes: nodes} = node, renderers) do
    %{node | nodes: update_codefence_nodes(nodes, renderers)}
  end

  defp update_codefence_nodes(nodes, renderers) when is_list(nodes) do
    Enum.map(nodes, &update_codefence_nodes(&1, renderers))
  end

  defp update_codefence_nodes(node, _renderers), do: node

  @doc """
  Utility function to sanitize and escape HTML.

  ## Examples

      iex> MDEx.safe_html("<script>console.log('attack')</script>")
      ""

      iex> MDEx.safe_html("<custom_tag>Hello</custom_tag>")
      "Hello"

      iex> MDEx.safe_html("<custom_tag>Hello</custom_tag>", sanitize: [add_tags: ["custom_tag"]], escape: [content: false])
      "<custom_tag>Hello</custom_tag>"

      iex> MDEx.safe_html("<script>console.log('attack')</script>", sanitize: false, escape: [content: false])
      "<script>console.log('attack')</script>"

      iex> MDEx.safe_html("<h1>{'Example:'}</h1><code>{:ok, 'MDEx'}</code>")
      "&lt;h1&gt;{&#x27;Example:&#x27;}&lt;&#x2f;h1&gt;&lt;code&gt;&lbrace;:ok, &#x27;MDEx&#x27;&rbrace;&lt;&#x2f;code&gt;"

      iex> MDEx.safe_html("<h1>{'Example:'}</h1><code>{:ok, 'MDEx'}</code>", escape: [content: false])
      "<h1>{'Example:'}</h1><code>&lbrace;:ok, 'MDEx'&rbrace;</code>"

  ## Options

    - `:sanitize` - cleans HTML after rendering. Defaults to `MDEx.Document.default_sanitize_options()/0` when omitted or `nil`.
        - `keyword` or map - `t:sanitize_options/0`, merged over the defaults.
        - `:clean` - ammonia's own allowlists, see `MDEx.Options.clean_sanitize_options/0`.
        - `false` - do not sanitize output.

    - `:escape` - a keyword list of booleans, which entities to escape. Defaults to `[content: true, curly_braces_in_code: true]`.
        - `:content` - escape common chars like `<`, `>`, `&`, and others in the HTML content;
        - `:curly_braces_in_code` - escape `{` and `}` only inside `<code>` tags, particularly useful for compiling HTML in LiveView;

  An unknown option, at the top level or inside `:escape`, raises `NimbleOptions.ValidationError`.
  """
  @spec safe_html(
          String.t(),
          options :: [
            sanitize: MDEx.Options.sanitize_input(),
            escape: [content: boolean(), curly_braces_in_code: boolean()]
          ]
        ) :: String.t()
  def safe_html(unsafe_html, options \\ []) when is_binary(unsafe_html) do
    options = validate_keys!(options, [:sanitize, :escape])

    escape =
      if(options[:escape] == nil, do: [], else: options[:escape])
      |> validate_keys!(content: true, curly_braces_in_code: true)
      |> Enum.map(fn {key, value} -> {key, if(value == nil, do: true, else: value)} end)

    sanitize =
      options
      |> opt([:sanitize], Document.default_sanitize_options())
      |> case do
        sanitize when sanitize in [false, :clean] ->
          sanitize

        options ->
          MDEx.Document.validate_sanitize_options!(options)
      end

    MDEx.ParserChoice.parser().safe_html(unsafe_html, sanitize: sanitize, escape: escape)
  end

  @spec validate_keys!(keyword(), [atom() | {atom(), boolean()}]) :: keyword()
  defp validate_keys!(options, keys) do
    unless Keyword.keyword?(options), do: raise(Document.not_keyword_error(options))

    case Keyword.validate(options, keys) do
      {:ok, options} -> options
      {:error, [key | _keys]} -> raise NimbleOptions.ValidationError, key: key, message: "unknown option #{inspect(key)}"
    end
  end

  defp opt(options, keys, default) do
    case get_in(options, keys) do
      nil -> default
      val -> val
    end
  end

  # `MDEx.new(markdown: markdown)`, without its option handling.
  defp new_document(markdown), do: Document.put_markdown(default_document(), markdown)

  @spec default_document() :: MDEx.Document.t()
  defp default_document do
    case :persistent_term.get({__MODULE__, :default_document}, nil) do
      nil ->
        document = Document.put_options(%MDEx.Document{}, MDEx.Document.default_options())
        :persistent_term.put({__MODULE__, :default_document}, document)
        document

      document ->
        document
    end
  end

  @doc false
  @spec __rust_options__(keyword(), module()) :: {:ok, MDEx.Parser.options()} | {:error, NimbleOptions.ValidationError.t()}
  def __rust_options__(options, parser) do
    if options === default_document().options do
      case :persistent_term.get({__MODULE__, :document_rust_options, parser}, nil) do
        nil ->
          rust_options = Document.rust_options!(options, parser)
          :persistent_term.put({__MODULE__, :document_rust_options, parser}, rust_options)
          {:ok, rust_options}

        rust_options ->
          {:ok, rust_options}
      end
    else
      Document.rust_options(options, parser)
    end
  end

  @typedoc """
  A list of [plugins](`m:MDEx.Document#module-pipeline-and-plugins`) to attach to an `MDEx.Document` with `MDEx.new/1`.

  Each list member may be one of:

  - `t:module/0` - A module that exposes `attach/1`, where the `t:MDEx.Document.t/0` is the only parameter
  - `{module, keyword}` - A module exposing `attach/2`, where the `t:MDEx.Document.t/0` is
  the first the parameter, and the second parameter is a keyword option list
  - `(document -> document)` - A `/1` function that accepts a `t:MDEx.Document.t/0`
  """
  @type plugins :: [module() | {module(), keyword()} | (MDEx.Document.t() -> MDEx.Document.t())]

  @doc """
  Creates an `MDEx.Document`.

  A document stores the CommonMark AST, options, assigns, and pipeline steps.
  `MDEx.Document` exposes the tree through Elixir's `Enumerable`, `Collectable`,
  and `Access` APIs. You can inspect and traverse the AST, find nodes by index,
  type, structure, or predicate, update or remove matching nodes, insert new
  nodes, merge documents, and run transformations before rendering.

  - Pass `:markdown` to add source when the document is created.
  - Call `MDEx.Document.put_markdown/3` to add more source later.
  - Pass MDEx options to control parsing and rendering.
  - Add pipeline steps or plugins to change the AST.
  - Use `MDEx.stream/2` instead when the source is an Enumerable of chunks.

  Call an `MDEx.to_*` function to render the document. Call
  `MDEx.Document.run/1` when you need the parsed AST.

  ## Options

    - `:markdown` (`t:String.t/0`) - Markdown source. Defaults to `""`.
    - `:plugins` (`t:plugins/0`) - Plugins for the document pipeline. Defaults to `[]`.
    - `:extension` (`t:MDEx.Document.extension_options/0`) - Markdown extensions.
    - `:parse` (`t:MDEx.Document.parse_options/0`) - Parser options.
    - `:render` (`t:MDEx.Document.render_options/0`) - Render options.
    - `:syntax_highlight` (`t:MDEx.Document.syntax_highlight_options/0` | `nil`) - Syntax highlight options, or `nil` to turn it off.
    - `:sanitize` (`t:sanitize_options/0` | `nil`) - HTML cleaning options, or `nil` to turn it off. Defaults to `nil`.
    - `:assigns` (`t:map/0` | `t:keyword/0`) - Values for pipelines, plugins, and HEEx. Defaults to `%{}`.
    - `:auto_close` (`t:boolean/0` | `t:keyword/0`) - Closes Markdown syntax left open at the end of the source. Defaults to `false`, and to `true` in `MDEx.stream/2`. A keyword list sets `:links` and `:images` to `:text`, `:placeholder`, or `{:placeholder, url}`. See the [Streaming guide](streaming.html).

  The `:streaming` option is deprecated. Use `:auto_close`.

  `:sanitize` and `:unsafe` are off by default. See the
  [Safety guide](https://hexdocs.pm/mdex/safety.html).

  ## Examples

      iex> MDEx.new(markdown: "# Hello") |> MDEx.to_html!()
      "<h1>Hello</h1>"

      iex> MDEx.new(markdown: "Hello ~world~", extension: [strikethrough: true]) |> MDEx.to_html!()
      "<p>Hello <del>world</del></p>"

      iex> MDEx.new(markdown: "# Intro")
      ...> |> MDEx.Document.append_steps(inject_html: fn doc ->
      ...>   snippet = %MDEx.HtmlBlock{literal: "<section>Injected</section>"}
      ...>   MDEx.Document.put_node_in_document_root(doc, snippet, :bottom)
      ...> end)
      ...> |> MDEx.to_html!(render: [unsafe: true])
      "<h1>Intro</h1>\\n<section>Injected</section>"

  Parse buffered Markdown and return the AST with `MDEx.Document.run/1`:

      iex> doc = MDEx.new(markdown: "# First\\n")
      ...> |> MDEx.Document.put_markdown("# Second")
      ...> |> MDEx.Document.run()
      iex> doc.nodes
      [
        %MDEx.Heading{nodes: [%MDEx.Text{literal: "First", sourcepos: %MDEx.Sourcepos{start: {1, 3}, end: {1, 7}}}], level: 1, setext: false, closed: false, sourcepos: %MDEx.Sourcepos{start: {1, 1}, end: {1, 7}}},
        %MDEx.Heading{nodes: [%MDEx.Text{literal: "Second", sourcepos: %MDEx.Sourcepos{start: {2, 3}, end: {2, 8}}}], level: 1, setext: false, closed: false, sourcepos: %MDEx.Sourcepos{start: {2, 1}, end: {2, 8}}}
      ]

  Attach [plugins](plugins.html) three different ways:

  ```elixir
  plugins = [
    MDExGFM,
    {MDExKatex,
      block_attrs: fn seq ->
        ~s(id="katex-) <> to_string(seq) <> ~s(" class="katex-block" phx-update="ignore")
      end},
    fn doc -> MDExMermaid.attach(doc) end
  ]

  MDEx.new(plugins: plugins)
  ```
  """
  @spec new(keyword()) :: Document.t()
  def new(options \\ []) do
    unless Keyword.keyword?(options), do: raise(Document.not_keyword_error(options))

    if Keyword.has_key?(options, :streaming) do
      IO.warn("the :streaming option is deprecated; use :auto_close instead")
    end

    # TODO: remove :document in v1.0
    {document, options} = Keyword.pop(options, :document, nil)
    {markdown, options} = Keyword.pop(options, :markdown, nil)
    markdown = document || markdown

    unless is_nil(markdown) or is_binary(markdown) do
      raise NimbleOptions.ValidationError,
        key: if(document, do: :document, else: :markdown),
        value: markdown,
        message: "invalid value for #{inspect(if(document, do: :document, else: :markdown))} option: expected string, got: #{inspect(markdown)}"
    end

    default_document()
    |> Document.put_markdown(markdown)
    |> Document.put_options(options)
  end

  @doc """
  Returns a lazy Stream of parsed Markdown chunks.

  The input must be an Enumerable of binaries. The output is a native Elixir
  `Stream` of `{id, %MDEx.Document{}}` pairs.

  Insert a chunk when its id is new. Replace it when the id repeats. A later
  source chunk may update any earlier id when document-wide Markdown changes
  its AST, such as a link reference definition. An id always keeps its original
  position. At EOF, MDEx parses the open chunk normally and emits it only when
  its AST changed after removing temporary fragment completion.

  A file or network read may split a UTF-8 code point. MDEx holds the incomplete
  bytes until the next chunk.

  Each document contains a parsed AST. It can be changed before rendering:

      markdown_chunks
      |> MDEx.stream()
      |> Stream.map(fn {id, document} ->
        document =
          MDEx.Document.update_nodes(document, MDEx.Link, fn link ->
            %{link | url: rewrite_url(link.url)}
          end)

        {id, MDEx.to_html!(document)}
      end)

  The transform sees one keyed document, not the full Markdown response. A
  transform that needs all content must wait for the full source or keep its
  own state across chunks and repeated ids.

  Plugins are attached once when the Stream starts. Parser options configured
  by a plugin apply to every parse. The plugin pipeline runs on every emitted
  document, including replacements with the same id. Plugins must not expect an
  emitted document or its buffer to contain the full Markdown response.

  The call returns the Stream before MDEx reads an option or a chunk, so each
  error raises when the Stream runs: `NimbleOptions.ValidationError` for an
  invalid option, `ArgumentError` for a chunk that is not a binary or not valid
  UTF-8, the exception that a plugin step gives to `MDEx.Document.halt/2`, and an
  exception that a plugin step raises.

  ## Examples

      iex> ["# Hel", "lo\\n\\nNow **wri", "ting**"]
      ...> |> MDEx.stream()
      ...> |> Enum.map(fn {id, document} -> {id, MDEx.to_html!(document)} end)
      [
        {0, "<h1>Hel</h1>"},
        {0, "<h1>Hello</h1>"},
        {1, "<p>Now <strong>wri</strong></p>"},
        {1, "<p>Now <strong>writing</strong></p>"}
      ]

  `File.stream!/1` and other Enumerables work without an adapter:

      "README.md"
      |> File.stream!([], 2048)
      |> MDEx.stream(extension: [table: true])
      |> Enum.each(fn {id, document} ->
        cache({id, :html}, MDEx.to_html!(document))
      end)

  Markdown syntax left open at the end of a chunk is closed so partial output
  stays readable, which is why the first document above renders `<h1>Hel</h1>`
  rather than `# Hel`. Pass `auto_close: false` to render the source as written:

      iex> ["a [x](htt"] |> MDEx.stream(auto_close: false) |> Enum.map(fn {id, doc} -> {id, MDEx.to_html!(doc)} end)
      [{0, "<p>a [x](htt</p>"}]

  See the [Streaming guide](streaming.html) for the id rules, Req, and Phoenix
  LiveView.

  > #### Experimental {: .warning}
  >
  > Consider this function experimental and subject to change.

  """
  @spec stream(Enumerable.t(), Document.options()) :: Enumerable.t()
  def stream(chunks, options \\ []) when is_list(options) do
    chunks
    |> Stream.transform(
      fn ->
        {auto_close, options} = Keyword.pop(options, :auto_close, true)
        Document.validate_auto_close!(auto_close)

        document =
          options
          |> Keyword.drop([:document, :markdown, :streaming])
          |> new()

        parser = MDEx.ParserChoice.parser()

        %{
          document: document,
          parser: parser,
          auto_close: auto_close,
          rust_options: stream_rust_options!(document.options, parser),
          source: "",
          utf8_suffix: "",
          ranges: [],
          open_range: %{id: 0, start_line: 1},
          next_id: 1,
          segment_nodes: %{}
        }
      end,
      &stream_chunk/2,
      &finish_stream/1,
      fn _state -> :ok end
    )
    # Stream.transform/5 provides lifecycle callbacks through an Enumerable
    # function. This no-op native transform keeps the public value a %Stream{}.
    |> Stream.map(& &1)
  end

  @spec stream_rust_options!(keyword(), module()) :: MDEx.Parser.options()
  defp stream_rust_options!(options, parser) do
    case __rust_options__(options, parser) do
      {:ok, rust_options} -> rust_options
      {:error, error} -> raise error
    end
  end

  defp stream_chunk(chunk, state) when is_binary(chunk) do
    {valid, utf8_suffix} = split_incomplete_utf8(state.utf8_suffix <> chunk)
    state = %{state | utf8_suffix: utf8_suffix}

    case valid do
      "" -> {[], state}
      _ -> emit_stream_source(state.source <> valid, state)
    end
  end

  defp stream_chunk(chunk, _state) do
    raise ArgumentError, "MDEx.stream/2 expected a binary chunk, got: #{inspect(chunk)}"
  end

  defp finish_stream(%{utf8_suffix: suffix}) when suffix != "" do
    raise ArgumentError,
          "MDEx.stream/2 reached end-of-input with incomplete UTF-8: #{inspect(suffix)}"
  end

  defp finish_stream(%{source: ""} = state), do: {[], state}

  defp finish_stream(state) do
    nodes = stream_parse_nodes!(state.source, state)
    segment_nodes = stream_segment_nodes(state, nodes)

    changed_ids = stream_changed_ids(state.segment_nodes, segment_nodes)

    events = stream_document_events(changed_ids, segment_nodes, state.document)
    {events, %{state | segment_nodes: segment_nodes}}
  end

  defp emit_stream_source(source, state) do
    nodes =
      source
      |> stream_auto_close(state)
      |> stream_parse_nodes!(state)

    state = state |> Map.put(:source, source) |> stream_maybe_finalize_open(nodes)
    segment_nodes = stream_segment_nodes(state, nodes)
    changed_ids = stream_changed_ids(state.segment_nodes, segment_nodes)
    events = stream_document_events(changed_ids, segment_nodes, state.document)

    {events, %{state | segment_nodes: segment_nodes}}
  end

  defp stream_auto_close(source, %{auto_close: false}), do: source

  defp stream_auto_close(source, state) do
    options = Keyword.take(state.document.options, [:extension, :parse])
    MDEx.FragmentParser.complete(source, [preserve_pending_html: true, auto_close: state.auto_close] ++ options)
  end

  @spec stream_parse_nodes!(String.t(), %{
          required(:parser) => module(),
          required(:rust_options) => MDEx.Parser.options(),
          optional(atom()) => map() | list() | String.t() | boolean() | integer() | MDEx.Document.t()
        }) ::
          [MDEx.Document.md_node()]
  defp stream_parse_nodes!(source, %{parser: parser, rust_options: rust_options}) do
    case parser.parse_document(source, rust_options) do
      {:ok, %{nodes: nodes}} -> nodes
      {:error, error} -> raise error
    end
  end

  defp stream_maybe_finalize_open(state, nodes) do
    open_blocks =
      nodes
      |> stream_source_blocks()
      |> Enum.drop_while(fn {_stable?, start_line} -> start_line < state.open_range.start_line end)

    tail_start =
      open_blocks
      |> Enum.chunk_every(2, 1, :discard)
      |> Enum.reduce(nil, fn
        [{true, _start_line}, {_stable?, next_start_line}], _tail_start -> next_start_line
        _pair, tail_start -> tail_start
      end)

    case tail_start do
      nil ->
        state

      tail_start ->
        range = %{
          id: state.open_range.id,
          start_line: state.open_range.start_line,
          end_line: tail_start
        }

        %{
          state
          | ranges: state.ranges ++ [range],
            open_range: %{id: state.next_id, start_line: tail_start},
            next_id: state.next_id + 1
        }
    end
  end

  # Groups the top-level nodes by the range their first line falls in, in one
  # pass. Ranges are kept in source order, so the range of a line is found by a
  # binary search over their start lines.
  defp stream_segment_nodes(state, nodes) do
    ranges = List.to_tuple(state.ranges ++ [Map.put(state.open_range, :end_line, :infinity)])
    empty = for index <- 0..(tuple_size(ranges) - 1)//1, into: %{}, do: {index, []}

    buckets =
      Enum.reduce(nodes, empty, fn node, buckets ->
        line = elem(node.sourcepos.start, 0)

        case stream_range_index(ranges, line, 0, tuple_size(ranges) - 1, nil) do
          nil -> buckets
          index -> Map.update!(buckets, index, &[node | &1])
        end
      end)

    Map.new(buckets, fn {index, range_nodes} -> {elem(ranges, index).id, Enum.reverse(range_nodes)} end)
  end

  defp stream_range_index(ranges, line, low, high, found) when low > high do
    if found != nil and line < elem(ranges, found).end_line, do: found
  end

  defp stream_range_index(ranges, line, low, high, found) do
    middle = div(low + high, 2)

    if elem(ranges, middle).start_line <= line do
      stream_range_index(ranges, line, middle + 1, high, middle)
    else
      stream_range_index(ranges, line, low, middle - 1, found)
    end
  end

  defp stream_changed_ids(previous, current) do
    current
    |> Enum.flat_map(fn {id, nodes} ->
      if Map.get(previous, id) == nodes, do: [], else: [id]
    end)
    |> Enum.sort()
  end

  defp stream_document_events(ids, segment_nodes, document) do
    Enum.map(ids, fn id ->
      case document |> Map.put(:nodes, Map.fetch!(segment_nodes, id)) |> Document.run() do
        {%Document{}, exception} -> raise exception
        %Document{} = chunk_document -> {id, chunk_document}
      end
    end)
  end

  defp stream_source_blocks([]), do: [{false, 1}]

  defp stream_source_blocks(nodes) do
    nodes
    |> stream_node_groups()
    |> then(fn positions ->
      positions
      |> Enum.zip(tl(positions) ++ [nil])
      |> Enum.map(fn
        {{start_line, end_line, html_context}, {next_start_line, _next_end_line, _next_html_context}} ->
          {html_context == [] and next_start_line > end_line + 1, start_line}

        {{start_line, _end_line, _html_context}, nil} ->
          {false, start_line}
      end)
    end)
  end

  defp stream_node_groups(nodes) do
    nodes
    |> Enum.reduce({[], []}, fn node, {groups, html_context} ->
      {start_line, _start_column} = node.sourcepos.start
      {end_line, _end_column} = node.sourcepos.end
      html_context = MDEx.FragmentParser.continue_html_context(html_context, node)

      case groups do
        [{^start_line, previous_end_line, _previous_html_context} | rest] ->
          {[{start_line, max(end_line, previous_end_line), html_context} | rest], html_context}

        _other ->
          {[{start_line, end_line, html_context} | groups], html_context}
      end
    end)
    |> elem(0)
    |> Enum.reverse()
  end

  defp split_incomplete_utf8(binary) do
    case :unicode.characters_to_binary(binary, :utf8, :utf8) do
      valid when is_binary(valid) ->
        {valid, ""}

      {:incomplete, valid, suffix} ->
        {valid, suffix}

      {:error, _valid, invalid} ->
        raise ArgumentError, "MDEx.stream/2 received invalid UTF-8: #{inspect(invalid)}"
    end
  end

  @doc """
  Convert a given `text` string to a format that can be used as an "anchor", such as in a Table of Contents.

  This uses the same algorithm GFM uses for anchor ids, so it can be used reliably.
  It returns an anchor for every binary, including one that is not valid UTF-8.

  > #### Repeated anchors
  > GFM will dedupe multiple repeated anchors with the same value by appending
  > an incrementing number to the end of the anchor. That is beyond the scope of
  > this function, so you will have to handle it yourself.

  ## Examples

      iex> MDEx.anchorize("Hello World")
      "hello-world"

      iex> MDEx.anchorize("Hello, World!")
      "hello-world"

      iex> MDEx.anchorize("Hello -- World")
      "hello----world"

      iex> MDEx.anchorize("Hello World 123")
      "hello-world-123"

      iex> MDEx.anchorize("你好世界")
      "你好世界"
  """
  @spec anchorize(String.t()) :: String.t()
  def anchorize(text), do: MDEx.ParserChoice.parser().anchorize(text)

  @doc """
  Returns `true` for a URL, such as `javascript:alert(1)`, that MDEx leaves out of Delta and Slack output
  unless `render: [unsafe: true]` is set. The selected parser decides, with comrak's rules.
  It returns a boolean for every binary, including one that is not valid UTF-8.

  ## Examples

      iex> MDEx.dangerous_url?("javascript:alert(1)")
      true

      iex> MDEx.dangerous_url?("https://elixir-lang.org")
      false

      iex> MDEx.dangerous_url?("data:image/png;base64,AAAA")
      false
  """
  @spec dangerous_url?(String.t()) :: boolean()
  def dangerous_url?(url), do: MDEx.ParserChoice.parser().dangerous_url?(url)

  # TODO: remove in v1.0
  @spec pop_deprecated_document_option(Document.options()) :: {String.t() | Document.t() | nil | InvalidInputError.input(), Document.options()}
  defp pop_deprecated_document_option(options) do
    {document, options} = Keyword.pop(options, :document)

    if !is_nil(document) do
      IO.warn("option :document is deprecated, use :markdown instead")
    end

    {document, options}
  end

  # TODO: remove in v1.0
  @spec maybe_apply_document_option(Document.t(), String.t() | Document.t() | nil | InvalidInputError.input()) ::
          {:ok, Document.t()} | {:error, NimbleOptions.ValidationError.t()}
  defp maybe_apply_document_option(document, markdown) when markdown in [nil, ""] do
    {:ok, document}
  end

  defp maybe_apply_document_option(document, markdown) when is_binary(markdown) do
    {:ok, Document.put_markdown(document, markdown)}
  end

  defp maybe_apply_document_option(document, %Document{} = new_document) do
    {:ok, %{document | nodes: new_document.nodes}}
  end

  defp maybe_apply_document_option(_document, other) do
    {:error,
     %NimbleOptions.ValidationError{
       key: :document,
       value: other,
       message: "invalid value for :document option: expected string or %MDEx.Document{}, got: #{inspect(other)}"
     }}
  end

  @spec xml_source(String.t() | Document.t() | InvalidInputError.input()) ::
          {:ok, String.t() | Document.t()} | {:error, NimbleOptions.ValidationError.t()}
  defp xml_source(source) when is_binary(source) or is_struct(source, Document), do: {:ok, source}

  defp xml_source(other) do
    {:error,
     %NimbleOptions.ValidationError{
       key: :document,
       value: other,
       message: "invalid value for :document option: expected string or %MDEx.Document{}, got: #{inspect(other)}"
     }}
  end

  @doc false
  def merge_options(kw1, kw2) do
    Keyword.merge(kw1, kw2, fn _key, v1, v2 ->
      if is_list(v1) and is_list(v2), do: Keyword.merge(v1, v2), else: v2
    end)
  end
end
