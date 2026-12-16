defmodule MDEx.DeltaConverter do
  @moduledoc false

  alias MDEx.Document

  @parser Application.compile_env(:mdex, :parser, MDExNative)
  @compile {:no_warn_undefined, @parser}

  @typedoc "Delta operation map"
  @type delta_op :: %{
          required(:insert) => String.t(),
          optional(:attributes) => map()
        }

  @typedoc "Complete Delta document"
  @type delta :: %{ops: [delta_op()]}

  @typedoc "Conversion options"
  @type options :: keyword()

  @omitted_url ""

  @doc """
  Convert an MDEx document to Quill Delta format.

  ## Examples

      iex> doc = %MDEx.Document{nodes: [%MDEx.Text{literal: "Hello"}]}
      iex> MDEx.DeltaConverter.convert(doc, %{})
      {:ok, [%{"insert" => "Hello"}]}

  """
  @spec convert(Document.t(), options()) :: {:ok, [delta_op()]} | {:error, term()}
  def convert(%Document{nodes: nodes}, options) do
    # Initialize list_depth if not provided
    options = Keyword.put_new(options, :list_depth, 0)
    ops = convert_nodes(nodes, [], options)
    {:ok, ops}
  rescue
    error -> {:error, error}
  catch
    error -> {:error, error}
  end

  # Convert a list of nodes, accumulating operations and current formatting state
  @spec convert_nodes([term()], [map()], options()) :: [delta_op()]
  defp convert_nodes([], _current_attrs, _options), do: []

  # A single child needs no `++`, which would walk its ops again at every nesting level
  defp convert_nodes([node], current_attrs, options), do: convert_node(node, current_attrs, options)

  defp convert_nodes(nodes, current_attrs, options) do
    nodes
    |> Enum.map(&{&1, convert_node(&1, current_attrs, options)})
    |> join_converted(options)
  end

  defp join_converted([{_node, ops}], _options), do: ops

  # Add extra newline between consecutive paragraphs only. Link reference
  # definitions that convert to nothing don't separate them.
  defp join_converted([{%MDEx.Paragraph{}, ops} | rest], options) do
    case Enum.drop_while(rest, fn {node, node_ops} -> is_struct(node, MDEx.LinkReferenceDefinition) and node_ops == [] end) do
      [{%MDEx.Paragraph{}, _} | _] -> ops ++ block_format([%{"insert" => "\n"}], options) ++ join_converted(rest, options)
      _ -> ops ++ join_converted(rest, options)
    end
  end

  defp join_converted([{_node, ops} | rest], options), do: ops ++ join_converted(rest, options)

  # Convert individual nodes to delta operations
  @spec convert_node(term(), [map()], options()) :: [delta_op()]
  defp convert_node(node, current_attrs, options) do
    # Check for custom converters first
    custom_converters = Keyword.get(options, :custom_converters, %{})

    case Map.get(custom_converters, node.__struct__) do
      converter when is_function(converter, 2) ->
        case converter.(node, options) do
          :skip -> []
          {:error, reason} -> throw({:custom_converter_error, reason})
          ops when is_list(ops) -> block_format(ops, options)
          other -> throw({:custom_converter_error, "Custom converter returned invalid value: #{inspect(other)}"})
        end

      nil ->
        # Use default conversion
        default_convert_node(node, current_attrs, options)
    end
  end

  # Default conversion for all node types
  @spec default_convert_node(term(), [map()], options()) :: [delta_op()]
  defp default_convert_node(node, current_attrs, options)

  # Document - process child nodes
  defp default_convert_node(%MDEx.Document{nodes: nodes}, current_attrs, options) do
    convert_nodes(nodes, current_attrs, options)
  end

  # Paragraph - process children, add paragraph break at end
  defp default_convert_node(%MDEx.Paragraph{nodes: nodes}, current_attrs, options) do
    child_ops = convert_nodes(nodes, current_attrs, options)
    child_ops ++ block_format([%{"insert" => "\n"}], options)
  end

  # Text - insert literal content
  defp default_convert_node(%MDEx.Text{literal: text}, current_attrs, options) do
    attrs = merge_attributes(current_attrs)

    if map_size(attrs) == 0 do
      block_format([%{"insert" => text}], options)
    else
      block_format([%{"insert" => text, "attributes" => attrs}], options)
    end
  end

  # Strong (bold) - add bold attribute to children
  defp default_convert_node(%MDEx.Strong{nodes: nodes}, current_attrs, options) do
    new_attrs = [%{"bold" => true} | current_attrs]
    convert_nodes(nodes, new_attrs, options)
  end

  # Emph (italic) - add italic attribute to children
  defp default_convert_node(%MDEx.Emph{nodes: nodes}, current_attrs, options) do
    new_attrs = [%{"italic" => true} | current_attrs]
    convert_nodes(nodes, new_attrs, options)
  end

  # Code (inline) - add code attribute to children
  defp default_convert_node(%MDEx.Code{literal: code}, current_attrs, options) do
    attrs = merge_attributes([%{"code" => true} | current_attrs])
    block_format([%{"insert" => code, "attributes" => attrs}], options)
  end

  # Headings - process children with header attribute on line break
  defp default_convert_node(%MDEx.Heading{nodes: nodes, level: level}, current_attrs, options) do
    child_ops = convert_nodes(nodes, current_attrs, options)
    header_attrs = merge_attributes([%{"header" => level} | current_attrs])
    child_ops ++ block_format([%{"insert" => "\n", "attributes" => header_attrs}], options)
  end

  # SoftBreak - insert space (Quill doesn't distinguish soft/hard breaks in plain text)
  defp default_convert_node(%MDEx.SoftBreak{}, _current_attrs, _options) do
    [%{"insert" => " "}]
  end

  # LineBreak - insert explicit line break
  defp default_convert_node(%MDEx.LineBreak{}, _current_attrs, options) do
    block_format([%{"insert" => "\n"}], options)
  end

  # Phase 2: Exotic Nodes with Custom Attributes

  # Strikethrough - add strike attribute to children
  defp default_convert_node(%MDEx.Strikethrough{nodes: nodes}, current_attrs, options) do
    new_attrs = [%{"strike" => true} | current_attrs]
    convert_nodes(nodes, new_attrs, options)
  end

  # Underline - add underline attribute to children
  defp default_convert_node(%MDEx.Underline{nodes: nodes}, current_attrs, options) do
    new_attrs = [%{"underline" => true} | current_attrs]
    convert_nodes(nodes, new_attrs, options)
  end

  # Link - add link attribute to children
  defp default_convert_node(%MDEx.Link{url: url, nodes: nodes}, current_attrs, options) do
    new_attrs = [%{"link" => render_url(url, options)} | current_attrs]
    convert_nodes(nodes, new_attrs, options)
  end

  # Image - use custom insert object
  defp default_convert_node(%MDEx.Image{url: url, title: title}, _current_attrs, options) do
    image_data = %{"image" => render_url(url, options)}
    image_data = if title, do: Map.put(image_data, "alt", title), else: image_data
    [%{"insert" => image_data}]
  end

  # BlockQuote - apply blockquote attribute to newlines
  defp default_convert_node(%MDEx.BlockQuote{nodes: nodes}, current_attrs, options) do
    convert_nodes(nodes, current_attrs, push_block_attributes(options, %{"blockquote" => true}))
  end

  # CodeBlock - insert code with code-block attribute
  defp default_convert_node(%MDEx.CodeBlock{literal: code, info: info}, _current_attrs, options) do
    attrs = %{"code-block" => true}
    attrs = if info && info != "", do: Map.put(attrs, "code-block-lang", info), else: attrs

    block_format(
      [
        %{"insert" => code},
        %{"insert" => "\n", "attributes" => attrs}
      ],
      options
    )
  end

  # ThematicBreak (HR) - convert to text representation
  defp default_convert_node(%MDEx.ThematicBreak{}, _current_attrs, _options) do
    [%{"insert" => "***\n"}]
  end

  # Lists - support for bullet and ordered
  defp default_convert_node(%MDEx.List{nodes: items}, current_attrs, options) do
    convert_nodes(items, current_attrs, options)
  end

  defp default_convert_node(%MDEx.ListItem{list_type: list_type, nodes: children}, current_attrs, options) do
    current_depth = Keyword.get(options, :list_depth, 0)

    # Separate paragraph content from nested lists
    {paragraph_content, nested_lists} =
      Enum.split_with(children, fn node ->
        not match?(%MDEx.List{}, node)
      end)

    # Process paragraph content first
    paragraph_ops =
      Enum.flat_map(paragraph_content, fn
        %MDEx.Paragraph{nodes: paragraph_children} ->
          convert_nodes(paragraph_children, current_attrs, options)

        node ->
          convert_node(node, current_attrs, options)
      end)

    # Create list attributes with proper indent
    list_attr =
      case list_type do
        :bullet -> "bullet"
        :ordered -> "ordered"
        _ -> "bullet"
      end

    list_attrs = %{"list" => list_attr}

    list_attrs =
      if current_depth > 0 do
        Map.put(list_attrs, "indent", current_depth)
      else
        list_attrs
      end

    # Add the list item newline
    list_item_ops = paragraph_ops ++ block_format([%{"insert" => "\n", "attributes" => list_attrs}], options)

    # Process nested lists after the current item with increased depth
    nested_ops =
      Enum.flat_map(nested_lists, fn nested_list ->
        nested_options = Keyword.put(options, :list_depth, current_depth + 1)
        convert_node(nested_list, current_attrs, nested_options)
      end)

    list_item_ops ++ nested_ops
  end

  # TaskItem - block-level attribute on newline
  defp default_convert_node(%MDEx.TaskItem{checked: checked, nodes: children}, current_attrs, options) do
    # Extract content from children (usually paragraphs)
    child_ops =
      Enum.flat_map(children, fn
        %MDEx.Paragraph{nodes: paragraph_children} ->
          convert_nodes(paragraph_children, current_attrs, options)

        node ->
          convert_node(node, current_attrs, options)
      end)

    # Apply task attribute as block-level on the newline
    task_attrs = %{"list" => "bullet", "task" => checked}
    child_ops ++ block_format([%{"insert" => "\n", "attributes" => task_attrs}], options)
  end

  # FootnoteReference - inline attribute
  defp default_convert_node(%MDEx.FootnoteReference{name: name}, current_attrs, _options) do
    attrs = merge_attributes([%{"footnote_ref" => name} | current_attrs])
    [%{"insert" => "[^#{name}]", "attributes" => attrs}]
  end

  # FootnoteDefinition - block-level attribute on newline
  defp default_convert_node(%MDEx.FootnoteDefinition{name: name, nodes: children}, current_attrs, options) do
    child_ops = convert_nodes(children, current_attrs, options)

    # Apply footnote definition to the final newline
    case List.last(child_ops) do
      %{"insert" => "\n", "attributes" => attrs} ->
        List.replace_at(child_ops, -1, %{
          "insert" => "\n",
          "attributes" => Map.put(attrs, "footnote_definition", name)
        })

      %{"insert" => "\n"} ->
        List.replace_at(child_ops, -1, %{
          "insert" => "\n",
          "attributes" => %{"footnote_definition" => name}
        })

      _ ->
        # No trailing newline, add one with the attribute
        child_ops ++ block_format([%{"insert" => "\n", "attributes" => %{"footnote_definition" => name}}], options)
    end
  end

  # Subscript and superscript - inline attributes
  defp default_convert_node(%MDEx.Subscript{nodes: children}, current_attrs, options) do
    new_attrs = [%{"subscript" => true} | current_attrs]
    convert_nodes(children, new_attrs, options)
  end

  defp default_convert_node(%MDEx.Superscript{nodes: children}, current_attrs, options) do
    new_attrs = [%{"superscript" => true} | current_attrs]
    convert_nodes(children, new_attrs, options)
  end

  # Math - inline attribute with type
  defp default_convert_node(%MDEx.Math{literal: math, display_math: display?}, current_attrs, options) do
    math_type = if display?, do: "display", else: "inline"
    attrs = merge_attributes([%{"math" => math_type} | current_attrs])
    block_format([%{"insert" => math, "attributes" => attrs}], options)
  end

  defp default_convert_node(%MDEx.MathBlock{literal: math}, _current_attrs, options) do
    block_format([%{"insert" => String.trim_trailing(math, "\n"), "attributes" => %{"math" => "display"}}, %{"insert" => "\n"}], options)
  end

  # Block IDs label their block in HTML (`id="^name"`) and are not text.
  defp default_convert_node(%MDEx.BlockId{}, _current_attrs, _options), do: []

  # Links already hold the definition's url and title, so the definition adds no text.
  defp default_convert_node(%MDEx.LinkReferenceDefinition{}, _current_attrs, _options), do: []

  # Alerts - custom attributes for type and styling
  defp default_convert_node(%MDEx.Alert{alert_type: type, title: title, nodes: children}, current_attrs, options) do
    alert_attrs = %{"alert" => Atom.to_string(type)}
    alert_attrs = if title, do: Map.put(alert_attrs, "alert_title", title), else: alert_attrs

    convert_nodes(children, current_attrs, push_block_attributes(options, alert_attrs))
  end

  # SpoileredText - inline attribute
  defp default_convert_node(%MDEx.SpoileredText{nodes: children}, current_attrs, options) do
    new_attrs = [%{"spoiler" => true} | current_attrs]
    convert_nodes(children, new_attrs, options)
  end

  # WikiLinks - link with wikilink attribute
  defp default_convert_node(%MDEx.WikiLink{url: url, nodes: children}, current_attrs, options) do
    new_attrs = [%{"link" => render_url(url, options), "wikilink" => true} | current_attrs]
    convert_nodes(children, new_attrs, options)
  end

  # Tables - standard Quill Delta format with table-cell-line, table-row, and table attributes
  defp default_convert_node(%MDEx.Table{nodes: rows}, current_attrs, options) do
    # Process all rows and collect their ops
    row_ops =
      rows
      |> Enum.with_index()
      |> Enum.flat_map(fn {row, row_index} ->
        row_id = "row-#{row_index + 1}"
        convert_table_row(row, row_id, current_attrs, options)
      end)

    # Add final table newline
    row_ops ++ block_format([%{"insert" => "\n", "attributes" => %{"table" => true}}], options)
  end

  # ShortCode - already processed to emoji, treat as text
  defp default_convert_node(%MDEx.ShortCode{emoji: emoji}, current_attrs, options) do
    attrs = merge_attributes(current_attrs)

    if map_size(attrs) == 0 do
      block_format([%{"insert" => emoji}], options)
    else
      block_format([%{"insert" => emoji, "attributes" => attrs}], options)
    end
  end

  # Raw - pass through as-is
  defp default_convert_node(%MDEx.Raw{literal: content}, current_attrs, options) do
    attrs = merge_attributes(current_attrs)

    if map_size(attrs) == 0 do
      block_format([%{"insert" => content}], options)
    else
      block_format([%{"insert" => content, "attributes" => attrs}], options)
    end
  end

  # Obsidian comments are source-only content, not rendered text.
  defp default_convert_node(%MDEx.CommentInline{}, _current_attrs, _options), do: []
  defp default_convert_node(%MDEx.MultilineComment{}, _current_attrs, _options), do: []

  # FrontMatter - block-level attribute
  defp default_convert_node(%MDEx.FrontMatter{literal: content}, _current_attrs, options) do
    block_format(
      [
        %{"insert" => content},
        %{"insert" => "\n", "attributes" => %{"front_matter" => true}}
      ],
      options
    )
  end

  # HTML nodes - block vs inline attributes
  defp default_convert_node(%MDEx.HtmlBlock{literal: html}, _current_attrs, options) do
    block_format(
      [
        %{"insert" => html},
        %{"insert" => "\n", "attributes" => %{"html" => "block"}}
      ],
      options
    )
  end

  defp default_convert_node(%MDEx.HtmlInline{literal: html}, current_attrs, options) do
    attrs = merge_attributes([%{"html" => "inline"} | current_attrs])
    block_format([%{"insert" => html, "attributes" => attrs}], options)
  end

  # Fallback for unknown node types
  defp default_convert_node(node, current_attrs, options) do
    # Unknown node type - try to extract text content or skip
    extract_text_content(node, current_attrs, options)
  end

  # Helper to extract text content from unknown nodes
  defp extract_text_content(%{literal: text}, current_attrs, options) when is_binary(text) do
    attrs = merge_attributes(current_attrs)

    if map_size(attrs) == 0 do
      block_format([%{"insert" => text}], options)
    else
      block_format([%{"insert" => text, "attributes" => attrs}], options)
    end
  end

  defp extract_text_content(%{nodes: nodes}, current_attrs, options) when is_list(nodes) do
    # Try to process child nodes for containers we don't explicitly handle
    convert_nodes(nodes, current_attrs, options)
  end

  defp extract_text_content(_node, _current_attrs, _options) do
    # Unknown node structure - skip it
    []
  end

  defp render_url(url, options) when is_binary(url) do
    if Keyword.get(options, :unsafe, false) do
      url
    else
      url = normalize_url(url)
      if dangerous_url?(url), do: @omitted_url, else: url
    end
  end

  defp render_url(url, _options), do: url

  defp dangerous_url?(url) do
    @parser.dangerous_url?(url)
  end

  # WHATWG URL preprocessing: browsers trim leading/trailing C0 controls and spaces
  # and remove ASCII tab/newline anywhere, so `java&#9;script:` runs as `javascript:`.
  defp normalize_url(url) do
    String.replace(url, ~r/\A[\x00-\x20]+|[\x00-\x20]+\z|[\t\n\r]/, "")
  end

  # Helper function to convert table rows with proper IDs
  defp convert_table_row(%MDEx.TableRow{header: _is_header, nodes: cells}, row_id, current_attrs, options) do
    # Process all cells in the row
    cell_ops =
      cells
      |> Enum.with_index()
      |> Enum.flat_map(fn {cell, cell_index} ->
        cell_id = "cell-#{cell_index + 1}"
        convert_table_cell(cell, row_id, cell_id, current_attrs, options)
      end)

    # Add row-ending newline
    cell_ops ++ block_format([%{"insert" => "\n", "attributes" => %{"table-row" => row_id}}], options)
  end

  # Helper function to convert table cells with proper attributes
  defp convert_table_cell(%MDEx.TableCell{nodes: children}, row_id, cell_id, current_attrs, options) do
    # Process cell content recursively for formatting
    cell_content = convert_nodes(children, current_attrs, options)

    # Add table-cell-line attribute to the cell content newline
    # If the cell content ends with a newline (from paragraph), modify it
    case List.last(cell_content) do
      %{"insert" => "\n", "attributes" => attrs} ->
        List.replace_at(cell_content, -1, %{
          "insert" => "\n",
          "attributes" => Map.put(attrs, "table-cell-line", %{"row" => row_id, "cell" => cell_id})
        })

      %{"insert" => "\n"} ->
        List.replace_at(cell_content, -1, %{
          "insert" => "\n",
          "attributes" => %{"table-cell-line" => %{"row" => row_id, "cell" => cell_id}}
        })

      _ ->
        # No trailing newline, add one with table-cell-line attribute
        cell_content ++
          block_format(
            [
              %{
                "insert" => "\n",
                "attributes" => %{"table-cell-line" => %{"row" => row_id, "cell" => cell_id}}
              }
            ],
            options
          )
    end
  end

  # Merge attribute maps from the attribute stack
  @spec merge_attributes([map()]) :: map()
  defp merge_attributes(attr_list) do
    Enum.reduce(attr_list, %{}, fn attrs, acc ->
      Map.merge(acc, attrs)
    end)
  end

  # Blockquote and alert attributes are passed down in options and applied once to each
  # newline op when it is created, instead of rewriting every descendant op at each nesting level.
  # Outer blocks take precedence, as when their attributes were merged last.
  defp push_block_attributes(options, block_attributes) do
    Keyword.put(options, :block_attributes, Map.merge(block_attributes, Keyword.get(options, :block_attributes, %{})))
  end

  defp block_format(ops, options) do
    case Keyword.get(options, :block_attributes, %{}) do
      block_attributes when map_size(block_attributes) == 0 -> ops
      block_attributes -> apply_block_format(ops, block_attributes)
    end
  end

  # Apply block formatting to newline characters
  @spec apply_block_format([delta_op()], map()) :: [delta_op()]
  defp apply_block_format(ops, block_attributes) do
    Enum.map(ops, fn op ->
      case op do
        %{"insert" => "\n", "attributes" => attrs} ->
          %{"insert" => "\n", "attributes" => Map.merge(attrs, block_attributes)}

        %{"insert" => "\n"} ->
          %{"insert" => "\n", "attributes" => block_attributes}

        other ->
          other
      end
    end)
  end
end
