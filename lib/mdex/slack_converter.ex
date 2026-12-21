defmodule MDEx.SlackConverter do
  @moduledoc false

  alias MDEx.Document

  @typedoc "Conversion options"
  @type options :: keyword()

  @spec convert(Document.t(), options()) :: {:ok, String.t()} | {:error, :invalid_nodes}
  def convert(%Document{nodes: nodes}, options) do
    context = %{list_depth: 0, link_label: false, quoted: false, unsafe: Keyword.get(options, :unsafe, false), styles: MapSet.new()}
    {:ok, nodes |> render_nodes(context) |> IO.iodata_to_binary()}
  catch
    :invalid_nodes -> {:error, :invalid_nodes}
  end

  defp render_nodes([], _context), do: []
  defp render_nodes([node | nodes], context), do: [render_node(node, context) | render_nodes(nodes, context)]
  defp render_nodes(_nodes, _context), do: throw(:invalid_nodes)

  defp render_node(node, context)

  defp render_node(%MDEx.Document{nodes: nodes}, context), do: render_nodes(nodes, context)
  defp render_node(%MDEx.Paragraph{nodes: nodes}, context), do: [render_nodes(nodes, context), "\n"]
  defp render_node(%MDEx.Text{literal: text}, _context), do: escape_text(text)
  defp render_node(%MDEx.Strong{nodes: nodes}, context), do: render_style(:strong, "*", nodes, context)
  defp render_node(%MDEx.Emph{nodes: nodes}, context), do: render_style(:emph, "_", nodes, context)
  defp render_node(%MDEx.Code{literal: code}, _context), do: ["`", escape_text(code), "`"]

  # Slack ends a code block at the next ``` anywhere, so split backtick runs with a zero-width space.
  defp render_node(%MDEx.CodeBlock{literal: code}, _context) do
    code = code |> escape_text() |> IO.iodata_to_binary() |> String.trim_trailing("\n") |> String.replace("``", "`\u200B`")
    ["```\n", code, "\n```\n"]
  end

  defp render_node(%MDEx.Heading{nodes: nodes}, context), do: [render_style(:strong, "*", nodes, context), "\n"]

  defp render_node(%MDEx.Link{url: url, nodes: nodes}, context) do
    label = render_nodes(nodes, %{context | link_label: true})

    case render_url(url, context) do
      nil -> label
      url -> ["<", escape_link_part(url), "|", label, ">"]
    end
  end

  defp render_node(%MDEx.WikiLink{url: url, nodes: nodes}, context) do
    label = render_nodes(nodes, %{context | link_label: true})

    case render_url(url, context) do
      nil -> label
      url -> ["<", escape_link_part(url), "|", label, ">"]
    end
  end

  defp render_node(%MDEx.Strikethrough{nodes: nodes}, context), do: render_style(:strike, "~", nodes, context)
  defp render_node(%MDEx.Underline{nodes: nodes}, context), do: render_nodes(nodes, context)
  defp render_node(%MDEx.Highlight{nodes: nodes}, context), do: render_nodes(nodes, context)
  defp render_node(%MDEx.Insert{nodes: nodes}, context), do: render_nodes(nodes, context)
  defp render_node(%MDEx.Subscript{nodes: nodes}, context), do: render_nodes(nodes, context)
  defp render_node(%MDEx.Superscript{nodes: nodes}, context), do: render_nodes(nodes, context)
  defp render_node(%MDEx.Subtext{nodes: nodes}, context), do: render_nodes(nodes, context)
  defp render_node(%MDEx.SpoileredText{nodes: nodes}, context), do: render_nodes(nodes, context)

  defp render_node(%MDEx.BlockQuote{nodes: nodes}, context), do: render_quote(nodes, context)
  defp render_node(%MDEx.MultilineBlockQuote{nodes: nodes}, context), do: render_quote(nodes, context)

  defp render_node(%MDEx.List{nodes: items}, context), do: render_list(items, context)

  defp render_node(%MDEx.ListItem{} = item, context), do: render_list_item(item, context, "- ")

  defp render_node(%MDEx.TaskItem{checked: checked, nodes: nodes}, context) do
    marker = if checked, do: "[x] ", else: "[ ] "
    render_list_item(%MDEx.ListItem{nodes: nodes}, context, "- " <> marker)
  end

  defp render_node(%MDEx.SoftBreak{}, _context), do: " "
  defp render_node(%MDEx.LineBreak{}, _context), do: "\n"
  defp render_node(%MDEx.ThematicBreak{}, _context), do: "---\n"

  defp render_node(%MDEx.Image{url: url, title: title, nodes: nodes}, context) do
    label = if title in [nil, ""], do: render_nodes(nodes, %{context | link_label: true}), else: escape_text(title)

    case render_url(url, context) do
      nil -> label
      url -> ["<", escape_link_part(url), "|", label, ">"]
    end
  end

  defp render_node(%MDEx.HtmlBlock{literal: html}, _context), do: [escape_text(html), "\n"]
  defp render_node(%MDEx.HtmlInline{literal: html}, _context), do: escape_text(html)
  defp render_node(%MDEx.HeexBlock{literal: heex}, _context), do: [escape_text(heex), "\n"]
  defp render_node(%MDEx.HeexInline{literal: heex}, _context), do: escape_text(heex)
  defp render_node(%MDEx.Raw{literal: content}, _context), do: escape_text(content)
  defp render_node(%MDEx.ShortCode{emoji: emoji}, _context) when is_binary(emoji), do: emoji
  defp render_node(%MDEx.ShortCode{}, _context), do: throw(:invalid_nodes)
  defp render_node(%MDEx.Math{literal: math}, _context), do: escape_text(math)
  defp render_node(%MDEx.MathBlock{literal: math}, _context), do: [math |> escape_text() |> IO.iodata_to_binary() |> String.trim_trailing("\n"), "\n"]
  defp render_node(%MDEx.BlockId{}, _context), do: ""
  defp render_node(%MDEx.LinkReferenceDefinition{}, _context), do: ""
  defp render_node(%MDEx.CommentInline{}, _context), do: ""
  defp render_node(%MDEx.MultilineComment{}, _context), do: ""
  defp render_node(%MDEx.FrontMatter{}, _context), do: ""
  defp render_node(%MDEx.FootnoteReference{name: name}, _context), do: ["[^", escape_text(name), "]"]
  defp render_node(%MDEx.FootnoteDefinition{nodes: nodes}, context), do: render_nodes(nodes, context)
  defp render_node(%MDEx.Alert{title: title, nodes: nodes}, context), do: render_alert(title, nodes, context)
  defp render_node(%MDEx.Table{nodes: rows}, context), do: render_nodes(rows, context)
  defp render_node(%MDEx.TableRow{nodes: cells}, context), do: [cells |> render_nodes(context) |> Enum.intersperse(" | "), "\n"]
  defp render_node(%MDEx.TableCell{nodes: nodes}, context), do: render_nodes(nodes, context)
  defp render_node(%MDEx.GridTable{nodes: rows}, context), do: render_nodes(rows, context)
  defp render_node(%MDEx.GridTableRow{nodes: cells}, context), do: [cells |> render_nodes(context) |> Enum.intersperse(" | "), "\n"]

  # Grid table cells hold blocks; join them onto the row's line.
  defp render_node(%MDEx.GridTableCell{nodes: nodes}, context) do
    nodes |> render_nodes(%{context | quoted: false}) |> IO.iodata_to_binary() |> String.trim_trailing("\n") |> String.replace("\n", " ")
  end

  defp render_node(%MDEx.DescriptionList{nodes: nodes}, context), do: render_nodes(nodes, context)
  defp render_node(%MDEx.DescriptionItem{nodes: nodes}, context), do: render_nodes(nodes, context)
  defp render_node(%MDEx.DescriptionTerm{nodes: nodes}, context), do: [render_nodes(nodes, context), "\n"]
  defp render_node(%MDEx.DescriptionDetails{nodes: nodes}, context), do: [": ", render_nodes(nodes, context), "\n"]
  defp render_node(%MDEx.Escaped{}, _context), do: ""
  defp render_node(%MDEx.EscapedTag{literal: literal}, _context), do: escape_text(literal)
  defp render_node(%MDEx.BlockDirective{info: info, nodes: nodes}, context), do: ["*", escape_text(info), "*\n", render_nodes(nodes, context)]

  defp render_node(node, context) do
    cond do
      not Document.fragment?(node) or not is_struct(node) -> throw(:invalid_nodes)
      is_binary(Map.get(node, :literal)) -> escape_text(node.literal)
      Map.has_key?(node, :nodes) -> render_nodes(node.nodes, context)
      true -> ""
    end
  end

  # Every quote level prefixes each non-empty line of its content with "> ". Quotes nested in a quote
  # return `{:quote, iodata}` and the outermost quote expands them in one pass, instead of
  # re-splitting the whole subtree at each level.
  defp render_quote(nodes, %{quoted: true} = context), do: {:quote, render_nodes(nodes, context)}

  defp render_quote(nodes, context) do
    {acc, 0, 0} = expand_quote({:quote, render_nodes(nodes, %{context | quoted: true})}, {[], 0, 0})
    Enum.reverse(acc)
  end

  # State is `{acc, depth, pending}`: `pending` counts the innermost quotes whose current line
  # has no content yet; each adds "> " when the line gets content.
  defp expand_quote({:quote, iodata}, {acc, depth, pending}) do
    {acc, _depth, pending} = expand_quote(iodata, {acc, depth + 1, pending + 1})
    {acc, depth, max(pending - 1, 0)}
  end

  defp expand_quote([head | tail], state), do: expand_quote(tail, expand_quote(head, state))
  defp expand_quote([], state), do: state
  defp expand_quote(<<>>, state), do: state

  defp expand_quote(binary, {acc, depth, pending}) when is_binary(binary) do
    case :binary.split(binary, "\n") do
      ["", rest] -> expand_quote(rest, {["\n" | acc], depth, depth})
      [line, rest] -> expand_quote(rest, {["\n", line, String.duplicate("> ", pending) | acc], depth, depth})
      [line] -> {[line, String.duplicate("> ", pending) | acc], depth, 0}
    end
  end

  defp render_alert(title, nodes, context) do
    title = if title in [nil, ""], do: [], else: ["*", escape_text(title), "*\n"]
    [title, render_quote(nodes, context)]
  end

  defp render_list(items, context), do: render_list(items, 1, context)

  defp render_list([], _index, _context), do: []

  defp render_list([%MDEx.ListItem{list_type: :ordered} = item | items], index, context),
    do: [render_list_item(item, context, "#{index}. ") | render_list(items, index + 1, context)]

  defp render_list([item | items], index, context), do: [render_node(item, context) | render_list(items, index + 1, context)]
  defp render_list(_items, _index, _context), do: throw(:invalid_nodes)

  defp render_list_item(%{nodes: children}, context, marker) do
    {content, nested_lists} = split_lists(children, [], [])
    indent = String.duplicate("  ", context.list_depth)

    text =
      content
      |> Enum.map(fn
        %MDEx.Paragraph{nodes: paragraph_nodes} -> render_nodes(paragraph_nodes, context)
        node -> render_node(node, context)
      end)

    nested_context = %{context | list_depth: context.list_depth + 1}
    nested = render_nodes(nested_lists, nested_context)

    [indent, marker, text, "\n", nested]
  end

  @spec split_lists([MDEx.Document.md_node()] | MDEx.InvalidInputError.input(), [MDEx.Document.md_node()], [MDEx.List.t()]) ::
          {[MDEx.Document.md_node()], [MDEx.List.t()]}
  defp split_lists([], content, lists), do: {Enum.reverse(content), Enum.reverse(lists)}
  defp split_lists([%MDEx.List{} = list | nodes], content, lists), do: split_lists(nodes, content, [list | lists])
  defp split_lists([node | nodes], content, lists), do: split_lists(nodes, [node | content], lists)
  defp split_lists(_nodes, _content, _lists), do: throw(:invalid_nodes)

  defp render_style(style, marker, nodes, context) do
    if context.link_label or MapSet.member?(context.styles, style) do
      render_nodes(nodes, context)
    else
      context = %{context | styles: MapSet.put(context.styles, style)}
      [marker, render_nodes(nodes, context), marker]
    end
  end

  defp escape_text(text) when is_binary(text), do: escape_text(text, [])
  defp escape_text(_text), do: throw(:invalid_nodes)

  defp escape_text(<<>>, acc), do: Enum.reverse(acc)
  defp escape_text(<<"&", rest::binary>>, acc), do: escape_text(rest, ["&amp;" | acc])
  defp escape_text(<<"<", rest::binary>>, acc), do: escape_text(rest, ["&lt;" | acc])
  defp escape_text(<<">", rest::binary>>, acc), do: escape_text(rest, ["&gt;" | acc])
  defp escape_text(<<char, rest::binary>>, acc), do: escape_text(rest, [<<char>> | acc])

  defp escape_link_part(text), do: escape_link_part(text, [])

  defp escape_link_part(<<>>, acc), do: Enum.reverse(acc)
  defp escape_link_part(<<"&", rest::binary>>, acc), do: escape_link_part(rest, ["&amp;" | acc])
  defp escape_link_part(<<"<", rest::binary>>, acc), do: escape_link_part(rest, ["&lt;" | acc])
  defp escape_link_part(<<">", rest::binary>>, acc), do: escape_link_part(rest, ["&gt;" | acc])
  defp escape_link_part(<<"|", rest::binary>>, acc), do: escape_link_part(rest, ["%7C" | acc])
  defp escape_link_part(<<char, rest::binary>>, acc), do: escape_link_part(rest, [<<char>> | acc])

  defp render_url(url, context) when is_binary(url) do
    url = if context.unsafe, do: url, else: normalize_url(url)

    cond do
      # Slack reads `<!...>`, `<@...>` and `<#...>` as broadcasts, mentions and channel links.
      String.starts_with?(String.trim_leading(url), ["!", "@", "#"]) -> nil
      context.unsafe -> url
      MDEx.ParserChoice.parser().dangerous_url?(url) -> nil
      true -> url
    end
  end

  defp render_url(_url, _context), do: throw(:invalid_nodes)

  # WHATWG URL preprocessing: browsers trim leading/trailing C0 controls and spaces
  # and remove ASCII tab/newline anywhere, so `java&#9;script:` runs as `javascript:`.
  defp normalize_url(url) do
    String.replace(url, ~r/\A[\x00-\x20]+|[\x00-\x20]+\z|[\t\n\r]/, "")
  end
end
