defmodule MDEx.FragmentParser do
  @moduledoc false

  import NimbleParsec

  @ws_chars [9, 10, 11, 12, 13, 32]
  @bullet_markers ["* ", "*\t", "+ ", "+\t", "- ", "-\t"]
  @task_markers ["- [ ] ", "- [ ]\t", "- [x] ", "- [x]\t", "- [X] ", "- [X]\t"]
  @ordered_delims [". ", ".\t", ") ", ")\t"]
  @tokens ["**", "__", "~~", "*", "_", "~"]
  @fence_chars ["`", "~"]
  @void_html_tags ~w(area base basefont bgsound br col embed hr img input keygen link meta param source track wbr)
  @raw_text_html_tags ~w(script style textarea title)
  @incomplete_link_url "mdex:incomplete-link"
  # Stands in for a completed link while the text before it is completed.
  @link_atom <<0>>
  @link_definition ~r/\G {0,3}\[(?!\^)(?:\\.|[^\\\[\]])+\]:/
  @block_quote_prefix ~r/\A(?: {0,3}> ?)+/
  @html_block_delimiters [{"<!--", "-->"}, {"<?", "?>"}, {"<![CDATA[", "]]>"}, {"<!", ">"}]
  @atx_heading ~r/\G {0,3}\#{1,6}(?:[ \t][^\n]*)?(?:\n|\z)/
  @list_marker ~r/(?:\A|\n)[ \t]*(?:[-+*]|\d{1,9}[.)])[ \t]+\z/
  @autolink_schemes ["http", "https", "ftp"]
  # `](` plus a link destination, a `<...>` autolink, or a bare URL in the capture.
  @url ~r/\]\((?:<[^<>\n]*>|(?:[^\s()]|\([^\s()]*\))+)|<[A-Za-z][^<>\s]*>|((?:https?|ftp):\/\/[^\s<]+|www\.[^\s<]+)/

  defcombinatorp(:space_prefix, ascii_string([32], min: 0, max: 3))
  defcombinatorp(:bullet_marker, choice(Enum.map(@bullet_markers, &string/1)))
  defcombinatorp(:task_marker, choice(Enum.map(@task_markers, &string/1)))

  defcombinatorp(
    :ordered_marker,
    ascii_string([?0..?9], min: 1)
    |> concat(choice(Enum.map(@ordered_delims, &string/1)))
  )

  defcombinatorp(
    :list_marker_prefix,
    parsec(:space_prefix)
    |> concat(choice([parsec(:task_marker), parsec(:bullet_marker), parsec(:ordered_marker)]))
  )

  defparsecp(:list_prefix_parser, parsec(:list_marker_prefix))

  defmodule State do
    @moduledoc false
    defstruct last_unclosed_token: nil, last_flush_ended_with_newline: true, pending_html: nil

    @type t() :: %__MODULE__{
            last_unclosed_token: String.t() | nil,
            last_flush_ended_with_newline: boolean(),
            pending_html: String.t() | nil
          }
  end

  @spec complete_with_state(String.t(), State.t() | nil, keyword()) :: {String.t(), State.t()}
  def complete_with_state(raw_fragment, state, options \\ []) do
    state = state || %State{}
    prefix = state.last_unclosed_token || ""
    fragment = (state.pending_html || "") <> raw_fragment
    options = [prefix: prefix, preserve_pending_html: true] ++ options
    {completed, pending_html} = complete_fragment(fragment, options)

    # Detect what token we closed (if any) to pass as prefix next time
    new_unclosed = extract_unclosed_token(fragment, prefix)

    new_state = %{
      state
      | last_unclosed_token: new_unclosed,
        last_flush_ended_with_newline: trailing_newline?(raw_fragment),
        pending_html: pending_html
    }

    {completed, new_state}
  end

  defp trailing_newline?(<<>>), do: false
  defp trailing_newline?(binary), do: :binary.last(binary) in [?\n, ?\r]

  defp extract_unclosed_token(fragment, prefix) do
    full = if prefix != "", do: prefix <> fragment, else: fragment
    suffix = unmatched_suffix(full)
    if suffix != "", do: suffix, else: nil
  end

  @spec complete(String.t(), keyword()) :: String.t()
  def complete(fragment, options \\ []) do
    {completed, _pending_html} = complete_fragment(fragment, options)
    completed
  end

  defp complete_fragment(fragment, options) do
    prefix = options[:prefix] || ""

    if list_marker_line?(fragment) do
      {trailing_ws, core_with_leading} = split_trailing_ws(fragment)
      {completed, flag, pending_html} = complete_core(core_with_leading, prefix, trailing_ws, options)
      {completed <> adjust_trailing(trailing_ws, flag), pending_html}
    else
      {leading, core, trailing} = split_ws(fragment)
      leading = maybe_preserve_leading(leading)
      {completed, flag, pending_html} = complete_core(core, prefix, trailing, options)
      {leading <> completed <> adjust_trailing(trailing, flag), pending_html}
    end
  end

  defp split_trailing_ws(binary) do
    {core, trailing} = take_trailing_ws(binary)
    {trailing, core}
  end

  defp split_ws(binary) do
    {leading, rest} = take_leading_ws(binary)
    {core, trailing} = take_trailing_ws(rest)
    {leading, core, trailing}
  end

  defp take_leading_ws(binary) do
    size = byte_size(binary)
    leading_size = leading_ws_size(binary, size, 0)

    {
      binary_part(binary, 0, leading_size),
      binary_part(binary, leading_size, size - leading_size)
    }
  end

  defp take_trailing_ws(binary) do
    size = byte_size(binary)
    trailing_size = trailing_ws_size(binary, size - 1, 0)
    core_size = size - trailing_size

    {
      binary_part(binary, 0, core_size),
      binary_part(binary, core_size, trailing_size)
    }
  end

  defp adjust_trailing(trailing, {:consume_trailing, consumed}) when consumed != "" do
    if String.starts_with?(trailing, consumed) do
      drop_prefix(trailing, consumed)
    else
      trailing
    end
  end

  defp adjust_trailing(trailing, _flag), do: trailing

  defp complete_core("", _prefix, _trailing, _options), do: {"", :none, nil}

  defp complete_core(core, prefix, trailing, options) do
    {completed, flag} =
      with nil <- maybe_complete_fence(core, trailing, options),
           nil <- maybe_complete_table(core, trailing),
           nil <- maybe_complete_math(core, trailing) do
        complete_core_text(core, prefix, trailing, options)
      end

    {completed, pending_html} = strip_incomplete_html(completed, options[:preserve_pending_html] == true)
    {completed, flag, pending_html}
  end

  defp complete_core_text(core, prefix, trailing, options) do
    line = last_line(core)

    cond do
      skip_completion?(core, line) ->
        {core, :none}

      unmatched_backtick?(core) ->
        complete_backtick(core, prefix)

      true ->
        case incomplete_link(core, trailing, options) do
          nil -> complete_inline(core, prefix, line)
          {:definition, completed} -> {completed, :none}
          {start, stop, link} -> complete_inline_around_link(core, start, stop, link, prefix)
        end
    end
  end

  # Completes the text around a link that is still arriving and then puts the
  # completed link back, so `**[a](htt` closes as `**[a](...)**`.
  defp complete_inline_around_link(core, start, stop, link, prefix) do
    before = binary_part(core, 0, start)
    after_link = binary_part(core, stop, byte_size(core) - stop)

    if :binary.match(core, @link_atom) == :nomatch do
      text = before <> @link_atom <> after_link
      {completed, flag} = complete_inline(text, prefix, last_line(text))
      {String.replace(completed, @link_atom, link), flag}
    else
      {before <> link <> after_link, :none}
    end
  end

  defp complete_backtick(core, prefix) do
    if prefix_has_open_backtick?(prefix) and String.ends_with?(core, "`") do
      {prefix <> core, :none}
    else
      {core <> "`", :backtick_appended}
    end
  end

  defp complete_inline(core, prefix, line) do
    line_suffix = unmatched_suffix(line)
    opening_append = opening_completion_append(core, line_suffix)

    cond do
      list_marker_line?(line) -> {complete_list_line(core, line), :none}
      opening_append != "" -> {core <> opening_append, :none}
      closer = closing_token(core) -> close_with_prefix(core, prefix, closer)
      true -> {core <> line_suffix, :none}
    end
  end

  defp close_with_prefix(core, prefix, closer) do
    if prefix != "" and prefix == closer do
      {prefix <> core, :none}
    else
      {core, :none}
    end
  end

  defp maybe_complete_fence(core, trailing, _options) do
    case unclosed_fence_info(core) do
      nil ->
        nil

      info ->
        complete_fence(core, trailing, info, fence_partial_closing_gap(core, info))
    end
  end

  defp complete_fence(core, _trailing, _info, {:append, append}), do: {core <> append, :none}

  defp complete_fence(core, trailing, %{indent: indent, char: char, run: run}, :none) do
    # reuse a trailing newline when available so the appended delimiter matches expectations
    {consumed, _remaining?} = consume_trailing_for_fence(trailing)

    closing_line = indent <> String.duplicate(char, run)
    append = fence_leading_segment(core, consumed) <> closing_line
    flag = if consumed == "", do: :none, else: {:consume_trailing, consumed}

    {core <> append, flag}
  end

  defp fence_leading_segment(_core, consumed) when consumed != "", do: consumed
  defp fence_leading_segment(core, _consumed), do: if(String.ends_with?(core, "\n"), do: "", else: "\n")

  defp fence_partial_closing_gap(core, %{indent: indent, char: char, run: run}) do
    case parse_fence_line(last_line(core)) do
      %{indent: ^indent, char: ^char, run: partial_run, rest: rest}
      when partial_run > 0 and partial_run < run ->
        if only_spaces?(rest) do
          missing = run - partial_run
          {:append, String.duplicate(char, missing)}
        else
          :none
        end

      _ ->
        :none
    end
  end

  defp unclosed_fence_info(core) do
    core
    |> String.split("\n", trim: false)
    |> find_unclosed_fence(0, nil)
    |> normalize_fence_info()
  end

  defp find_unclosed_fence([], _index, open_fence), do: open_fence

  defp find_unclosed_fence([line | rest], index, open_fence) do
    case parse_fence_line(line) do
      %{run: run} = info when run >= 3 ->
        updated_info = Map.merge(info, %{line_index: index, has_body: false})

        cond do
          open_fence == nil ->
            find_unclosed_fence(rest, index + 1, updated_info)

          closes_open_fence?(updated_info, open_fence) ->
            find_unclosed_fence(rest, index + 1, nil)

          # Any other fence line inside an open fence is part of its content.
          true ->
            find_unclosed_fence(rest, index + 1, maybe_mark_body(open_fence, index))
        end

      _ ->
        open_fence = maybe_mark_body(open_fence, index)
        find_unclosed_fence(rest, index + 1, open_fence)
    end
  end

  defp maybe_mark_body(nil, _index), do: nil

  defp maybe_mark_body(%{line_index: line_index} = info, index) when index > line_index do
    Map.put(info, :has_body, true)
  end

  defp maybe_mark_body(info, _index), do: info

  defp normalize_fence_info(nil), do: nil

  defp normalize_fence_info(%{has_body: false}), do: nil

  defp normalize_fence_info(info), do: Map.drop(info, [:has_body])

  # A closing fence uses the opening fence's character, is at least as long,
  # and may be indented up to 3 spaces regardless of the opening fence's indent.
  defp closes_open_fence?(%{char: char, run: run, rest: rest}, %{char: char, run: open_run}) do
    run >= open_run and only_spaces?(rest)
  end

  defp closes_open_fence?(_line, _open_fence), do: false

  defp parse_fence_line(line) do
    {indent, rest} = take_fence_indent(line)

    with <<char_code, _::binary>> <- rest,
         char = <<char_code>>,
         true <- char in @fence_chars do
      run = count_byte_run(rest, char_code, 0)
      remainder = binary_part(rest, run, byte_size(rest) - run)
      %{indent: indent, char: char, run: run, rest: remainder}
    else
      _ -> nil
    end
  end

  defp take_fence_indent(line), do: take_fence_indent(line, 0)

  defp take_fence_indent(<<" "::utf8, rest::binary>>, count) when count < 3 do
    take_fence_indent(rest, count + 1)
  end

  defp take_fence_indent(rest, count) do
    {String.duplicate(" ", count), rest}
  end

  defp count_byte_run(<<char_code, rest::binary>>, char_code, acc) do
    count_byte_run(rest, char_code, acc + 1)
  end

  defp count_byte_run(_rest, _char_code, acc), do: acc

  defp only_spaces?(""), do: true
  defp only_spaces?(<<char, rest::binary>>) when char in [32, 9], do: only_spaces?(rest)
  defp only_spaces?(_), do: false

  defp consume_trailing_for_fence(trailing) do
    case trailing do
      <<?\n, rest::binary>> -> {"\n", rest}
      _ -> {"", trailing}
    end
  end

  defp drop_prefix(binary, prefix) do
    prefix_size = byte_size(prefix)
    binary_part(binary, prefix_size, byte_size(binary) - prefix_size)
  end

  @doc false
  def merge_stream_buffer(existing_markdown, buffer, last_node, state \\ %State{}) do
    existing_markdown
    |> maybe_strip_trailing_fence(last_node)
    |> prepare_stream_boundary(state)
    |> append_buffer(buffer)
  end

  defp maybe_strip_trailing_fence(markdown, %{__struct__: MDEx.CodeBlock, fenced: true} = block) do
    closing_line = closing_fence_line(block)
    trim_trailing_line(markdown, closing_line)
  end

  defp maybe_strip_trailing_fence(markdown, _), do: markdown

  defp prepare_stream_boundary(markdown, %State{last_flush_ended_with_newline: false}) do
    trim_trailing_newline(markdown)
  end

  defp prepare_stream_boundary(markdown, _state), do: ensure_trailing_newline(markdown)

  defp ensure_trailing_newline(<<>>), do: ""

  defp ensure_trailing_newline(binary) do
    case :binary.last(binary) do
      ?\n -> binary
      _ -> binary <> "\n"
    end
  end

  defp trim_trailing_newline(binary) do
    cond do
      String.ends_with?(binary, "\r\n") -> binary_part(binary, 0, byte_size(binary) - 2)
      String.ends_with?(binary, "\n") -> binary_part(binary, 0, byte_size(binary) - 1)
      true -> binary
    end
  end

  defp append_buffer(existing, buffer) do
    IO.iodata_to_binary([existing | Enum.reverse(buffer)])
  end

  defp closing_fence_line(%{fence_char: char, fence_length: length, fence_offset: offset}) do
    indent = if offset > 0, do: String.duplicate(" ", offset), else: ""
    indent <> String.duplicate(char, length)
  end

  defp trim_trailing_line(markdown, closing_line) do
    newline_closing = "\n" <> closing_line
    nc_size = byte_size(newline_closing)
    nc_nl_size = nc_size + 1

    cond do
      String.ends_with?(markdown, newline_closing <> "\n") ->
        binary_part(markdown, 0, byte_size(markdown) - nc_nl_size)

      String.ends_with?(markdown, newline_closing) ->
        binary_part(markdown, 0, byte_size(markdown) - nc_size)

      true ->
        markdown
    end
  end

  defp whitespace_char?(char), do: char in @ws_chars

  defp leading_ws_size(_binary, size, size), do: size

  defp leading_ws_size(binary, size, index) do
    char = :binary.at(binary, index)

    if whitespace_char?(char) do
      leading_ws_size(binary, size, index + 1)
    else
      index
    end
  end

  defp trailing_ws_size(_binary, index, count) when index < 0, do: count

  defp trailing_ws_size(binary, index, count) do
    char = :binary.at(binary, index)

    if whitespace_char?(char) do
      trailing_ws_size(binary, index - 1, count + 1)
    else
      count
    end
  end

  defp maybe_preserve_leading(""), do: ""

  defp maybe_preserve_leading(leading) do
    if preserve_leading?(leading) do
      leading
    else
      ""
    end
  end

  defp preserve_leading?(leading) do
    contains_line_break?(leading) or code_block_indented?(leading)
  end

  defp contains_line_break?(leading) do
    :binary.match(leading, <<10>>) != :nomatch or :binary.match(leading, <<13>>) != :nomatch
  end

  defp code_block_indented?(leading) do
    :binary.match(leading, <<9>>) != :nomatch or final_space_run(leading) >= 4
  end

  defp final_space_run(binary), do: final_space_run(binary, 0)

  defp final_space_run(<<>>, count), do: count
  defp final_space_run(<<10, rest::binary>>, _count), do: final_space_run(rest, 0)
  defp final_space_run(<<13, rest::binary>>, _count), do: final_space_run(rest, 0)
  defp final_space_run(<<32, rest::binary>>, count), do: final_space_run(rest, count + 1)
  defp final_space_run(<<_char, rest::binary>>, count), do: final_space_run(rest, count)

  defp maybe_complete_table(core, trailing) do
    case trailing do
      <<?\n, rest::binary>> ->
        line = last_line(core)

        if table_header_line?(line) and not blank_line_follows?(rest) and
             not table_delimited?(core) do
          separator = generate_table_separator(line)
          {core <> "\n" <> separator, {:consume_trailing, "\n"}}
        else
          nil
        end

      _ ->
        nil
    end
  end

  defp blank_line_follows?(rest), do: :binary.match(rest, "\n") != :nomatch

  defp table_header_line?(line) do
    trimmed = String.trim(line)
    String.starts_with?(trimmed, "|") and String.ends_with?(trimmed, "|")
  end

  defp table_delimited?(core) do
    core
    |> String.split("\n")
    |> Enum.reverse()
    |> Enum.take_while(&table_row_line?/1)
    |> Enum.any?(&table_delimiter_line?/1)
  end

  # Outer pipes are optional on any row, so the scan back through the table
  # cannot require them the way the final-line check does.
  defp table_row_line?(line), do: String.contains?(line, "|")

  defp table_delimiter_line?(line) do
    cells =
      line
      |> String.trim()
      |> String.trim("|")
      |> String.split("|")

    Enum.all?(cells, fn cell ->
      trimmed = String.trim(cell)
      trimmed != "" and String.match?(trimmed, ~r/^:?-+:?$/)
    end)
  end

  defp generate_table_separator(line) do
    pipe_count = count_char(line, ?|)

    if pipe_count > 1 do
      columns = pipe_count - 1

      columns
      |> build_table_separator(["|"])
      |> IO.iodata_to_binary()
    else
      ""
    end
  end

  defp build_table_separator(0, acc), do: acc

  defp build_table_separator(columns, acc) do
    build_table_separator(columns - 1, [acc, " - |"])
  end

  defp maybe_complete_math(core, trailing) do
    cond do
      has_unclosed_delimiter?(core, "$$") ->
        suffix =
          if String.ends_with?(core, "$") and not String.ends_with?(core, "$$") do
            "$"
          else
            "$$"
          end

        case trailing do
          <<?\n, _::binary>> ->
            {core <> "\n" <> suffix, {:consume_trailing, "\n"}}

          _ ->
            {core <> suffix, :none}
        end

      has_unclosed_delimiter?(core, "$") ->
        {core <> "$", :none}

      true ->
        nil
    end
  end

  defp has_unclosed_delimiter?(text, "$") do
    count = count_math_dollars(text)
    rem(count, 2) == 1
  end

  defp has_unclosed_delimiter?(text, delimiter) do
    count = count_occurrences(text, delimiter)
    rem(count, 2) == 1
  end

  # Counts `$` not escaped by a backslash and not followed by a digit (`$5`).
  defp count_math_dollars(text) do
    last = byte_size(text) - 1

    text
    |> :binary.matches("$")
    |> Enum.count(fn {pos, _} ->
      (pos == 0 or :binary.at(text, pos - 1) != ?\\) and (pos == last or :binary.at(text, pos + 1) not in ?0..?9)
    end)
  end

  defp complete_list_line(core, line) do
    case extract_list_content(line) do
      {prefix, content} when content != "" -> complete_list_content(core, prefix, content)
      _ -> core
    end
  end

  defp complete_list_content(core, prefix, content) do
    case unmatched_suffix(content) do
      suffix when suffix != "" ->
        replace_last_line(core, prefix <> content <> suffix)

      "" ->
        core
    end
  end

  defp skip_completion?(core, line) do
    fence_candidate?(core) or fence_line_start?(line)
  end

  defp unmatched_suffix(text) do
    # Collect all unmatched suffixes with the position of their last opening delimiter,
    # then sort by position descending so innermost (latest) closes first.
    text
    |> mask_inline_code_spans()
    |> mask_urls()
    |> do_unmatched_suffix([{"*", "**"}, {"_", "__"}, {"~", "~~"}, {"+", "++"}, {"=", "=="}], [])
  end

  # `_` and `*` inside link destinations and URLs are not emphasis.
  defp mask_urls(text) do
    case Regex.scan(@url, text, return: :index) do
      [] -> text
      matches -> matches |> mask_url_spans(text, 0, []) |> IO.iodata_to_binary()
    end
  end

  defp mask_url_spans([], text, from, acc), do: Enum.reverse([binary_part(text, from, byte_size(text) - from) | acc])

  defp mask_url_spans([[{start, size} | bare_url] | matches], text, from, acc) do
    # trailing punctuation is not part of a bare URL
    masked = if bare_url == [], do: size, else: byte_size(autolink_text(binary_part(text, start, size)))
    acc = [String.duplicate("x", masked), binary_part(text, from, start - from) | acc]
    mask_url_spans(matches, text, start + masked, acc)
  end

  defp mask_inline_code_spans(text) do
    text
    |> mask_inline_code_spans([])
    |> IO.iodata_to_binary()
  end

  defp mask_inline_code_spans("", acc), do: Enum.reverse(acc)

  defp mask_inline_code_spans(text, acc) do
    case :binary.match(text, "`") do
      :nomatch ->
        Enum.reverse([text | acc])

      {position, 1} ->
        before = binary_part(text, 0, position)
        opener_and_rest = binary_part(text, position, byte_size(text) - position)
        opener_length = count_byte_run(opener_and_rest, ?`, 0)
        rest = binary_part(opener_and_rest, opener_length, byte_size(opener_and_rest) - opener_length)

        case take_through_matching_backticks(rest, opener_length, 0) do
          :nomatch ->
            Enum.reverse([String.duplicate(" ", byte_size(opener_and_rest)), before | acc])

          {:match, span_length, remaining} ->
            masked = String.duplicate(" ", opener_length + span_length)
            mask_inline_code_spans(remaining, [masked, before | acc])
        end
    end
  end

  defp take_through_matching_backticks(text, opener_length, consumed) do
    case :binary.match(text, "`") do
      :nomatch ->
        :nomatch

      {position, 1} ->
        candidate_and_rest = binary_part(text, position, byte_size(text) - position)
        candidate_length = count_byte_run(candidate_and_rest, ?`, 0)
        rest = binary_part(candidate_and_rest, candidate_length, byte_size(candidate_and_rest) - candidate_length)
        consumed = consumed + position + candidate_length

        if candidate_length == opener_length do
          {:match, consumed, rest}
        else
          take_through_matching_backticks(rest, opener_length, consumed)
        end
    end
  end

  defp do_unmatched_suffix(_text, [], []), do: ""
  defp do_unmatched_suffix(_text, [], [{_pos, suffix}]), do: suffix

  defp do_unmatched_suffix(_text, [], acc) do
    acc
    |> Enum.sort_by(fn {pos, _} -> pos end, :desc)
    |> Enum.map_join("", fn {_, suffix} -> suffix end)
  end

  defp do_unmatched_suffix(text, [{single, double} | rest], acc) do
    case unmatched_emph_suffix(text, single, double) do
      suffix when suffix != "" ->
        pos = last_unmatched_opening_pos(text, single, double)
        do_unmatched_suffix(text, rest, [{pos, suffix} | acc])

      _ ->
        do_unmatched_suffix(text, rest, acc)
    end
  end

  @double_only_delimiters ["+", "="]
  @double_only_delimiters_set MapSet.new(@double_only_delimiters)

  defp last_unmatched_opening_pos(text, single, double) do
    if MapSet.member?(@double_only_delimiters_set, single) do
      last_match_pos(text, double)
    else
      # Find all single-char positions that aren't part of doubles
      single_byte = :binary.first(single)
      double_positions = binary_match_positions(text, double)
      all_single = binary_match_positions(text, <<single_byte>>)

      # Filter out positions that are part of double delimiters
      standalone = reject_double_occupied(all_single, double_positions)

      case standalone do
        [] -> last_match_pos(text, double)
        positions -> List.last(positions)
      end
    end
  end

  # Reject single positions that overlap with any double delimiter position
  defp reject_double_occupied(singles, []), do: singles

  defp reject_double_occupied(singles, doubles) do
    occupied =
      Enum.reduce(doubles, MapSet.new(), fn pos, acc ->
        acc |> MapSet.put(pos) |> MapSet.put(pos + 1)
      end)

    Enum.reject(singles, &MapSet.member?(occupied, &1))
  end

  defp last_match_pos(text, token) do
    case :binary.matches(text, token) do
      [] -> 0
      matches -> elem(List.last(matches), 0)
    end
  end

  defp binary_match_positions(text, token) do
    case :binary.matches(text, token) do
      [] -> []
      matches -> Enum.map(matches, fn {pos, _} -> pos end)
    end
  end

  defp opening_completion_append(core, line_suffix) do
    with token when token != nil <- opening_token(core),
         append when append != "" <- missing_trailing_for(core, token),
         true <- rem(count_occurrences(mask_urls(core), token), 2) == 1,
         # Don't use opening_append if there are other unclosed delimiters
         # that need to close first (nesting order matters)
         false <- line_suffix != "" and line_suffix != append do
      append
    else
      _ -> ""
    end
  end

  defp opening_token(bin) do
    Enum.find(@tokens, &String.starts_with?(bin, &1))
  end

  defp closing_token(bin) do
    Enum.find(@tokens, &String.ends_with?(bin, &1))
  end

  defp missing_trailing_for(bin, token) do
    token_byte = :binary.first(token)
    needed = byte_size(token)
    present = trailing_byte_run(bin, token_byte)

    if present < needed do
      String.duplicate(<<token_byte>>, needed - present)
    else
      ""
    end
  end

  # Count how many consecutive occurrences of `byte` are at the end of `bin`
  defp trailing_byte_run(bin, byte) do
    trailing_byte_run(bin, byte, byte_size(bin) - 1, 0)
  end

  defp trailing_byte_run(_bin, _byte, index, count) when index < 0, do: count

  defp trailing_byte_run(bin, byte, index, count) do
    if :binary.at(bin, index) == byte do
      trailing_byte_run(bin, byte, index - 1, count + 1)
    else
      count
    end
  end

  defp unmatched_backtick?(bin), do: rem(count_char(bin, ?`), 2) == 1

  defp prefix_has_open_backtick?(""), do: false
  defp prefix_has_open_backtick?(prefix), do: unmatched_backtick?(prefix)

  defp unmatched_emph_suffix(core, single, double) do
    double_count = count_occurrences(core, double)
    unmatched_double = rem(double_count, 2)

    if single in @double_only_delimiters do
      unmatched_double_only_suffix(core, double)
    else
      calculate_unmatched_mixed_suffix(core, single, double, double_count, unmatched_double)
    end
  end

  defp unmatched_double_only_suffix(core, double) do
    flanking = count_flanking_delimiters(core, double)
    if rem(flanking, 2) == 1, do: double, else: ""
  end

  defp calculate_unmatched_mixed_suffix(core, single, double, double_count, unmatched_double) do
    single_code = :binary.first(single)
    total = count_emphasis_char(core, single_code)
    unmatched_single = rem(max(total - double_count * 2, 0), 2)

    unmatched_mixed_suffix(core, single, double, unmatched_double, unmatched_single)
  end

  defp unmatched_mixed_suffix(core, single, double, 1, 1) do
    if String.ends_with?(core, single) and not String.ends_with?(core, double) do
      single
    else
      double <> single
    end
  end

  defp unmatched_mixed_suffix(_core, _single, double, 1, _unmatched_single), do: double
  defp unmatched_mixed_suffix(_core, single, _double, _unmatched_double, 1), do: single
  defp unmatched_mixed_suffix(_core, _single, _double, _unmatched_double, _unmatched_single), do: ""

  # Count occurrences of a double delimiter (like ++ or ==) that appear in
  # flanking position — preceded by whitespace/SOL or followed by whitespace/EOL.
  # This prevents false positives like "C++17" or "x==1".
  defp count_flanking_delimiters(bin, delim) do
    delim_size = byte_size(delim)
    do_count_flanking(bin, delim, delim_size, 0)
  end

  defp do_count_flanking(bin, delim, delim_size, acc) do
    case :binary.match(bin, delim) do
      :nomatch ->
        acc

      {pos, _len} ->
        before_ok = pos == 0 or non_alnum_at?(bin, pos - 1)
        after_pos = pos + delim_size
        after_ok = after_pos >= byte_size(bin) or non_alnum_at?(bin, after_pos)

        new_acc = if before_ok or after_ok, do: acc + 1, else: acc
        rest_start = pos + delim_size
        rest = binary_part(bin, rest_start, byte_size(bin) - rest_start)
        do_count_flanking(rest, delim, delim_size, new_acc)
    end
  end

  defp non_alnum_at?(bin, pos) do
    char = :binary.at(bin, pos)
    not (char in ?0..?9 or char in ?A..?Z or char in ?a..?z)
  end

  defp count_emphasis_char(bin, ?*), do: count_emphasis_asterisk(bin)
  defp count_emphasis_char(bin, ?_), do: count_emphasis_underscore(bin)
  defp count_emphasis_char(bin, char), do: count_char(bin, char)

  defp count_char(bin, char) when is_integer(char) do
    count_token_matches(bin, <<char>>, 0)
  end

  defp count_occurrences(bin, token) do
    count_token_matches(bin, token, 0)
  end

  defp count_token_matches(bin, token, acc) do
    case :binary.match(bin, token) do
      :nomatch ->
        acc

      {pos, len} ->
        next = pos + len
        rest = binary_part(bin, next, byte_size(bin) - next)
        count_token_matches(rest, token, acc + 1)
    end
  end

  defp count_emphasis_asterisk(bin) do
    count_emphasis_asterisk(bin, :boundary, 0)
  end

  defp count_emphasis_asterisk(<<>>, _prev_type, acc), do: acc

  defp count_emphasis_asterisk(<<char, rest::binary>>, prev_type, acc) do
    cond do
      char == ?* ->
        next_type = next_char_type_ws(rest)
        new_acc = if prev_type == :space and next_type == :space, do: acc, else: acc + 1
        count_emphasis_asterisk(rest, :asterisk, new_acc)

      char in @ws_chars ->
        count_emphasis_asterisk(rest, :space, acc)

      true ->
        count_emphasis_asterisk(rest, :non_space, acc)
    end
  end

  defp next_char_type_ws(<<>>), do: :boundary
  defp next_char_type_ws(<<char, _rest::binary>>) when char in [9, 10, 11, 12, 13, 32], do: :space
  defp next_char_type_ws(_), do: :non_space

  defp count_emphasis_underscore(bin) do
    count_emphasis_underscore(bin, :boundary, 0)
  end

  defp count_emphasis_underscore(<<>>, _prev_type, acc), do: acc

  defp count_emphasis_underscore(<<char::utf8, rest::binary>>, prev_type, acc) do
    if char == ?_ do
      next_type = next_char_type(rest)
      eligible? = not (prev_type == :word and next_type == :word)
      new_acc = if eligible?, do: acc + 1, else: acc
      count_emphasis_underscore(rest, :underscore, new_acc)
    else
      count_emphasis_underscore(rest, char_type(char), acc)
    end
  end

  defp count_emphasis_underscore(<<_byte, rest::binary>>, _prev_type, acc) do
    count_emphasis_underscore(rest, :boundary, acc)
  end

  defp next_char_type(<<>>), do: :boundary
  defp next_char_type(<<char::utf8, _rest::binary>>), do: char_type(char)
  defp next_char_type(_invalid_utf8), do: :boundary

  defp char_type(char) when char in ?0..?9, do: :word
  defp char_type(char) when char in ?A..?Z, do: :word
  defp char_type(char) when char in ?a..?z, do: :word
  defp char_type(_char), do: :boundary

  defp strip_incomplete_html(text, preserve_pending_html) do
    case last_byte_pos(text, ?<) do
      nil -> {text, nil}
      pos -> strip_incomplete_html_at(text, preserve_pending_html, pos)
    end
  end

  defp strip_incomplete_html_at(text, preserve_pending_html, pos) do
    after_lt_size = byte_size(text) - pos

    if :binary.match(text, ">", [{:scope, {pos, after_lt_size}}]) != :nomatch do
      {text, nil}
    else
      after_lt = binary_part(text, pos, after_lt_size)
      incomplete_html_result(text, preserve_pending_html, pos, after_lt)
    end
  end

  defp incomplete_html_result(text, preserve_pending_html, pos, after_lt) do
    cond do
      preserve_pending_html and after_lt == "<" and not inside_inline_code?(text, pos) ->
        strip_pending_html(text, pos, after_lt)

      tag_start?(after_lt) ->
        strip_tag_start(text, pos, after_lt)

      true ->
        {text, nil}
    end
  end

  defp strip_tag_start(text, pos, after_lt) do
    if inside_inline_code?(text, pos), do: {text, nil}, else: strip_pending_html(text, pos, after_lt)
  end

  defp strip_pending_html(text, pos, after_lt) do
    {String.trim_trailing(binary_part(text, 0, pos)), after_lt}
  end

  defp last_byte_pos(text, byte) do
    case :binary.matches(text, <<byte>>) do
      [] -> nil
      matches -> matches |> List.last() |> elem(0)
    end
  end

  defp tag_start?(<<"<", char, _rest::binary>>) when char in ?a..?z or char in ?A..?Z or char == ?/, do: true
  defp tag_start?(_), do: false

  @doc false
  def continue_html_context(context, %MDEx.HtmlBlock{literal: literal}) do
    scan_html(literal, context)
  end

  def continue_html_context(context, %MDEx.HtmlInline{literal: literal}) do
    scan_html(literal, context)
  end

  def continue_html_context(context, %{nodes: nodes}) when is_list(nodes) do
    Enum.reduce(nodes, context, &continue_html_context(&2, &1))
  end

  def continue_html_context(context, _node), do: context

  defp scan_html("", context), do: context

  defp scan_html(html, [{tag, _open_tags} | _rest] = context) when tag in @raw_text_html_tags do
    scan_raw_text_html(html, context, tag)
  end

  defp scan_html(<<"<!--", rest::binary>>, context), do: scan_after(rest, "-->", context)
  defp scan_html(<<"<![CDATA[", rest::binary>>, context), do: scan_after(rest, "]]>", context)
  defp scan_html(<<"<?", rest::binary>>, context), do: scan_after(rest, "?>", context)
  defp scan_html(<<"<!", rest::binary>>, context), do: scan_after(rest, ">", context)
  defp scan_html(<<"</", rest::binary>>, context), do: scan_closing_html_tag(rest, context)

  defp scan_html(<<"<", char, _rest::binary>> = html, context) when char in ?a..?z or char in ?A..?Z do
    scan_opening_html_tag(html, context)
  end

  defp scan_html(<<_char, rest::binary>>, context), do: scan_html(rest, context)

  defp scan_after(html, terminator, context) do
    case :binary.match(html, terminator) do
      {position, length} ->
        rest_start = position + length
        rest = binary_part(html, rest_start, byte_size(html) - rest_start)
        scan_html(rest, context)

      :nomatch ->
        context
    end
  end

  defp scan_opening_html_tag(<<"<", rest::binary>>, context) do
    {tag, rest} = take_html_tag_name(rest)

    case take_html_tag_end(rest, nil, nil) do
      {:ok, self_closing?, rest} ->
        tag = String.downcase(tag)

        context =
          if self_closing? or tag in @void_html_tags do
            context
          else
            [{tag, Map.put(open_html_tags(context), tag, true)} | context]
          end

        scan_html(rest, context)

      :incomplete ->
        context
    end
  end

  defp scan_closing_html_tag(html, context) do
    {tag, rest} = take_html_tag_name(html)

    case take_html_tag_end(rest, nil, nil) do
      {:ok, _self_closing?, rest} ->
        scan_html(rest, close_html_tag(context, String.downcase(tag)))

      :incomplete ->
        context
    end
  end

  defp scan_raw_text_html(<<"</", rest::binary>>, context, tag) do
    {closing_tag, rest} = take_html_tag_name(rest)

    case take_html_tag_end(rest, nil, nil) do
      {:ok, _self_closing?, rest} ->
        if String.downcase(closing_tag) == tag do
          scan_html(rest, tl(context))
        else
          scan_raw_text_html(rest, context, tag)
        end

      :incomplete ->
        context
    end
  end

  defp scan_raw_text_html(<<_char, rest::binary>>, context, tag) do
    scan_raw_text_html(rest, context, tag)
  end

  defp scan_raw_text_html("", context, _tag), do: context

  defp take_html_tag_name(html), do: take_html_tag_name(html, html, 0)

  defp take_html_tag_name(source, <<char, rest::binary>>, length)
       when char in ?a..?z or char in ?A..?Z or char in ?0..?9 or char == ?- do
    take_html_tag_name(source, rest, length + 1)
  end

  defp take_html_tag_name(source, rest, length) do
    {binary_part(source, 0, length), rest}
  end

  defp take_html_tag_end("", _quote, _last_nonspace), do: :incomplete

  defp take_html_tag_end(<<quote, rest::binary>>, quote, last_nonspace) do
    take_html_tag_end(rest, nil, last_nonspace)
  end

  defp take_html_tag_end(<<_char, rest::binary>>, quote, last_nonspace) when not is_nil(quote) do
    take_html_tag_end(rest, quote, last_nonspace)
  end

  defp take_html_tag_end(<<quote, rest::binary>>, nil, last_nonspace) when quote in [?", ?'] do
    take_html_tag_end(rest, quote, last_nonspace)
  end

  defp take_html_tag_end(<<">", rest::binary>>, nil, last_nonspace) do
    {:ok, last_nonspace == ?/, rest}
  end

  defp take_html_tag_end(<<char, rest::binary>>, nil, last_nonspace) when char in @ws_chars do
    take_html_tag_end(rest, nil, last_nonspace)
  end

  defp take_html_tag_end(<<char, rest::binary>>, nil, _last_nonspace) do
    take_html_tag_end(rest, nil, char)
  end

  # Each context entry is `{tag, open_tags}`, where `open_tags` holds every tag
  # open at or below it, so a closer without a matching opener is skipped
  # without walking the whole stack.
  defp close_html_tag(context, tag) do
    if Map.has_key?(open_html_tags(context), tag) do
      [_tag | rest] = Enum.drop_while(context, &(elem(&1, 0) != tag))
      rest
    else
      context
    end
  end

  defp open_html_tags([{_tag, open_tags} | _rest]), do: open_tags
  defp open_html_tags([]), do: %{}

  defp inside_inline_code?(text, pos) do
    prefix = binary_part(text, 0, pos)
    rem(count_char(prefix, ?`), 2) == 1
  end

  defp fence_candidate?(""), do: false

  defp fence_candidate?(bin) do
    not String.contains?(bin, "\n") and has_fence_start?(bin)
  end

  defp fence_line_start?(line) do
    has_fence_start?(line)
  end

  # Check if a line starts with >= 3 consecutive fence chars
  defp has_fence_start?(bin) do
    case bin do
      <<"```", _::binary>> -> true
      <<"~~~", _::binary>> -> true
      _ -> false
    end
  end

  defp last_line(""), do: ""

  defp last_line(bin) do
    case find_last_newline(bin, byte_size(bin) - 1) do
      nil ->
        bin

      index ->
        start = index + 1
        binary_part(bin, start, byte_size(bin) - start)
    end
  end

  defp replace_last_line("", new_line), do: new_line

  defp replace_last_line(bin, new_line) do
    case find_last_newline(bin, byte_size(bin) - 1) do
      nil ->
        new_line

      index ->
        binary_part(bin, 0, index + 1) <> new_line
    end
  end

  defp find_last_newline(_binary, index) when index < 0, do: nil

  defp find_last_newline(binary, index) do
    case :binary.at(binary, index) do
      ?\n -> index
      _ -> find_last_newline(binary, index - 1)
    end
  end

  defp list_marker_line?(line) do
    match?({:ok, _, _, _, _, _}, list_prefix_parser(line))
  end

  defp extract_list_content(line) do
    case list_prefix_parser(line) do
      {:ok, parts, rest, _, _, _} -> {Enum.join(parts), rest}
      _ -> {"", line}
    end
  end

  # A link, image or autolink still arriving at the end of `core` uses its
  # completion policy until its URL is complete, so a partial URL never renders.
  # Returns the span of `core` the link takes and its completed Markdown.
  defp incomplete_link(core, trailing, options) do
    lines = normalize_line_endings(core)
    start = paragraph_start(lines)
    paragraph = binary_part(lines, start, byte_size(lines) - start)
    trailing = normalize_line_endings(trailing)

    case incomplete_link_definition(paragraph, trailing) do
      nil ->
        incomplete_paragraph_link(paragraph, start, byte_size(core), trailing, options)

      {:placeholder, colon_end} ->
        {:definition, binary_part(core, 0, start + colon_end) <> " " <> @incomplete_link_url}

      definition_end ->
        {:definition, binary_part(core, 0, start + definition_end)}
    end
  end

  # Link scanning only looks for `\n`, so `\r\n` and `\r` become line endings
  # of the same byte size and offsets still point into the source.
  defp normalize_line_endings(text) do
    if :binary.match(text, "\r") == :nomatch do
      text
    else
      text |> :binary.replace("\r\n", " \n", [:global]) |> :binary.replace("\r", "\n", [:global])
    end
  end

  defp incomplete_paragraph_link(paragraph, start, stop, trailing, options) do
    masked = mask_inline_code_spans(paragraph)

    case open_link(masked, 0, [], {0, 0}, options) do
      {:closed, closed_end} ->
        with {offset, link_stop, link} <-
               incomplete_autolink(paragraph, mask_inline_html(masked), closed_end, trailing, options) do
          {start + offset, start + link_stop, link}
        end

      open ->
        with {offset, link} <- incomplete_inline_link(paragraph, open, trailing, options) do
          {start + offset, stop, link}
        end
    end
  end

  # Autolinks don't apply inside raw HTML or `<...>` autolinks.
  defp mask_inline_html(text) do
    Regex.replace(~r/<[A-Za-z\/!?][^<>]*>/, text, &String.duplicate(" ", byte_size(&1)))
  end

  # Walks back to the line after the last blank line.
  defp paragraph_start(core), do: paragraph_start(core, byte_size(core) - 1, nil, false)

  defp paragraph_start(_core, index, _line_end, _blank?) when index < 0, do: 0

  defp paragraph_start(core, index, line_end, blank?) do
    case :binary.at(core, index) do
      ?\n when line_end != nil and blank? -> line_end + 1
      ?\n -> paragraph_start(core, index - 1, index, true)
      char when char in [?\s, ?\t, ?\r] -> paragraph_start(core, index - 1, line_end, blank?)
      _ -> paragraph_start(core, index - 1, line_end, false)
    end
  end

  # `[label]: url` still arriving at the end of a paragraph that so far holds
  # only link reference definitions and headings. Definitions can't interrupt
  # a paragraph, and labels and titles may span lines, so they are read one
  # after another from the paragraph start.
  defp incomplete_link_definition(paragraph, trailing) do
    with false <- String.contains?(trailing, "\n"),
         {text, lines, quote_start} = unquote_definition_lines(paragraph),
         start = max(quote_start, paragraph_start(text)),
         true <- text == paragraph or quoted_definition_context?(binary_part(text, 0, start)),
         {:open, colon_end, url} <- link_definitions(text, start) do
      case definition_end(colon_end, url, trailing) do
        {:placeholder, index} -> {:placeholder, definition_source_offset(lines, index)}
        index -> definition_source_offset(lines, index)
      end
    else
      _ -> nil
    end
  end

  # A quoted blank line does not end a fenced code block or raw HTML block.
  defp quoted_definition_context?(prefix) do
    is_nil(unclosed_fence_info(prefix)) and
      not Enum.any?(scan_html(prefix, []), &(elem(&1, 0) in ~w(script pre style textarea))) and
      not Enum.any?(@html_block_delimiters, fn {opening, closing} ->
        case :binary.matches(prefix, opening) |> List.last() do
          nil -> false
          {start, size} -> :binary.match(prefix, closing, scope: {start + size, byte_size(prefix) - start - size}) == :nomatch
        end
      end)
  end

  # Parse quoted definitions as their contents, but keep each line's original
  # byte offset so completion preserves quote markers, labels and line endings.
  defp unquote_definition_lines(paragraph) do
    if :binary.match(paragraph, ">") == :nomatch do
      {paragraph, [{paragraph, 0}], 0}
    else
      {lines, {_source_offset, _text_offset, _depth, quote_start}} =
        paragraph
        |> String.split("\n")
        |> Enum.map_reduce({0, 0, 0, 0}, &unquote_definition_line/2)

      {Enum.map_join(lines, "\n", &elem(&1, 0)), lines, quote_start}
    end
  end

  defp unquote_definition_line(line, {source_offset, text_offset, previous_depth, quote_start}) do
    {content, offset, depth} = unquote_definition_line(line)
    # A new quote can interrupt prose, unlike a reference definition.
    quote_start = if depth > previous_depth, do: text_offset, else: quote_start
    next = {source_offset + byte_size(line) + 1, text_offset + byte_size(content) + 1, depth, quote_start}
    {{content, source_offset + offset}, next}
  end

  defp unquote_definition_line(line) do
    {prefix, rest} = expand_quote_prefix(line, 0, [])
    prefix_size = match_at(@block_quote_prefix, prefix, 0) || 0

    if prefix_size == 0 do
      {line, 0, 0}
    else
      indent = binary_part(prefix, prefix_size, byte_size(prefix) - prefix_size)
      offset = byte_size(line) - byte_size(rest) - byte_size(indent)
      depth = prefix |> binary_part(0, prefix_size) |> count_char(?>)
      {indent <> rest, offset, depth}
    end
  end

  # Tabs advance to four-column stops. A tab after `>` can leave indentation
  # behind, which must still count when distinguishing definitions from code.
  defp expand_quote_prefix(<<char, rest::binary>>, column, acc) when char in [?\s, ?\t, ?>] do
    size = if char == ?\t, do: 4 - rem(column, 4), else: 1
    expanded = if char == ?>, do: ">", else: String.duplicate(" ", size)
    expand_quote_prefix(rest, column + size, [acc | expanded])
  end

  defp expand_quote_prefix(rest, _column, acc), do: {IO.iodata_to_binary(acc), rest}

  defp definition_source_offset([{line, offset} | rest], index) do
    if index <= byte_size(line) do
      offset + index
    else
      definition_source_offset(rest, index - byte_size(line) - 1)
    end
  end

  # Where the completed definition ends, or `{:placeholder, colon_end}`.
  defp definition_end(_colon_end, {:keep, keep_end}, _trailing), do: keep_end

  # Whitespace, including the one still trailing, ends a bare URL.
  defp definition_end(_colon_end, {:url, url_end}, trailing) when trailing != "", do: url_end

  defp definition_end(colon_end, _url, _trailing), do: {:placeholder, colon_end}

  defp link_definitions(text, index) do
    cond do
      index >= byte_size(text) -> nil
      heading = match_at(@atx_heading, text, index) -> link_definitions(text, index + heading)
      label = match_at(@link_definition, text, index) -> link_definition(text, index + label)
      true -> nil
    end
  end

  defp match_at(regex, text, index) do
    case Regex.run(regex, text, return: :index, offset: index) do
      [{^index, size}] -> size
      _ -> nil
    end
  end

  # Reads the URL and title after `[label]:`. Returns `{:open, colon_end, url}`
  # when the input ends inside the definition, where `url` is `:placeholder`,
  # `{:url, url_end}` while a bare URL may still grow, or `{:keep, index}`
  # once the URL is complete.
  defp link_definition(text, colon_end) do
    case definition_url_end(text, skip_link_whitespace(text, colon_end)) do
      :open -> {:open, colon_end, :placeholder}
      :invalid -> nil
      {:url, url_end} -> {:open, colon_end, {:url, url_end}}
      url_end -> next_link_definition(definition_title(text, url_end), text, colon_end, url_end)
    end
  end

  defp next_link_definition({:closed, next}, text, _colon_end, _url_end), do: link_definitions(text, next)
  defp next_link_definition({:open, keep_end}, _text, colon_end, _url_end), do: {:open, colon_end, {:keep, keep_end}}
  defp next_link_definition(:open, _text, colon_end, url_end), do: {:open, colon_end, {:keep, url_end}}
  defp next_link_definition(:invalid, _text, _colon_end, _url_end), do: nil

  defp definition_url_end(text, url_start) do
    case byte_at(text, url_start) do
      nil -> :open
      ?< -> angle_url_end(text, url_start + 1)
      _ -> bare_url_end(text, url_start)
    end
  end

  defp angle_url_end(text, index) do
    case byte_at(text, index) do
      nil -> :open
      ?\\ -> angle_url_end(text, index + 2)
      ?> -> index + 1
      char when char in [?<, ?\n] -> :invalid
      _ -> angle_url_end(text, index + 1)
    end
  end

  defp bare_url_end(text, index) do
    case byte_at(text, index) do
      nil -> {:url, index}
      char when char in @ws_chars -> index
      _ -> bare_url_end(text, index + 1)
    end
  end

  # A title may follow on the URL's line or start on the next one. Returns
  # `{:closed, next_line}`, `{:open, keep_end}` for a title that closed at the
  # end of the input, `:open` while a title arrives, or `:invalid`.
  defp definition_title(text, url_end) do
    index = skip_spaces(text, url_end)

    case byte_at(text, index) do
      nil -> :open
      ?\n -> next_line_title(text, index + 1)
      char when char in ~c"\"'(" and index > url_end -> title_line_end(text, index)
      _ -> :invalid
    end
  end

  # A title on the next line that turns out invalid leaves the definition
  # ending at the URL, with that line as paragraph text.
  defp next_line_title(text, line_start) do
    index = skip_spaces(text, line_start)

    if byte_at(text, index) in ~c"\"'(" do
      case title_line_end(text, index) do
        :invalid -> {:closed, line_start}
        result -> result
      end
    else
      {:closed, line_start}
    end
  end

  # Only spaces may follow a title on its line.
  defp title_line_end(text, index) do
    case link_title_close(text, index + 1, title_closer(:binary.at(text, index))) do
      nil -> :open
      title_end -> title_rest(text, title_end, skip_spaces(text, title_end))
    end
  end

  defp title_rest(text, title_end, index) do
    case byte_at(text, index) do
      nil -> {:open, title_end}
      ?\n -> {:closed, index + 1}
      _ -> :invalid
    end
  end

  defp title_closer(?(), do: ?)
  defp title_closer(quote), do: quote

  defp link_title_close(text, index, close) do
    case byte_at(text, index) do
      nil -> nil
      ?\\ -> link_title_close(text, index + 2, close)
      ^close -> index + 1
      _ -> link_title_close(text, index + 1, close)
    end
  end

  defp skip_spaces(text, index) do
    if byte_at(text, index) in [?\s, ?\t], do: skip_spaces(text, index + 1), else: index
  end

  defp incomplete_inline_link(paragraph, {:wikilink, start}, trailing, options) do
    rest = binary_part(paragraph, start, byte_size(paragraph) - start)

    if not String.starts_with?(trailing, "\n") and not String.contains?(rest, "\n") do
      {start, complete_wikilink(rest, options)}
    end
  end

  # In `[a [b]` the closed brackets belong to the outer label.
  defp incomplete_inline_link(paragraph, {:after_label, {_start, :link}, [outer | openers]}, trailing, options) do
    incomplete_inline_link(paragraph, {:label, outer, openers}, trailing, options)
  end

  defp incomplete_inline_link(paragraph, open, trailing, options) do
    {start, type} = elem(open, 1)
    outer = elem(open, tuple_size(open) - 1)
    rest = binary_part(paragraph, start, byte_size(paragraph) - start)

    with false <- task_marker?(paragraph, open),
         link when is_binary(link) <- complete_link(open, rest, trailing, options) do
      close_enclosing_link(paragraph, type, outer, start, link, options)
    else
      _ -> nil
    end
  end

  defp complete_link({:destination, {start, type}, url_start, tail, _outer}, rest, trailing, options) do
    # a blank line after the destination ends the paragraph, so it stays text
    if count_char(trailing, ?\n) < 2 do
      case tail do
        :url when trailing != "" -> rest <> ")"
        {:keep, url_end} -> binary_part(rest, 0, url_end - start) <> ")"
        _ -> complete_label({:after_label, {start, type}, []}, binary_part(rest, 0, url_start - start - 1), options)
      end
    end
  end

  defp complete_link(open, rest, trailing, options) do
    if not String.starts_with?(trailing, "\n") and not String.contains?(rest, "\n") do
      complete_label(open, rest, options)
    end
  end

  # `- [ ]` is a task list marker, not a link.
  defp task_marker?(paragraph, {:after_label, {start, :link}, _outer}) do
    binary_part(paragraph, start, byte_size(paragraph) - start) in ["[ ]", "[x]", "[X]"] and
      Regex.match?(@list_marker, binary_part(paragraph, 0, start))
  end

  defp task_marker?(_paragraph, _open), do: false

  defp complete_label({:label, {_start, type}, _outer}, rest, options) do
    label = drop_trailing_backslash(rest)
    opener_size = if type == :image, do: 2, else: 1
    content = binary_part(label, opener_size, byte_size(label) - opener_size)

    suffix_source =
      if completion_policy(type, options) == :text do
        Regex.replace(~r/\\[[:punct:]]/, text_label(content), "")
      else
        content
      end

    pending_link(content <> unmatched_suffix(suffix_source), type, options)
  end

  defp complete_label({:after_label, {_start, type}, _outer}, rest, options) do
    opener_size = if type == :image, do: 2, else: 1
    pending_link(binary_part(rest, opener_size, byte_size(rest) - opener_size - 1), type, options)
  end

  defp complete_label({:reference, {start, type}, reference_start, outer}, rest, options) do
    complete_label({:after_label, {start, type}, outer}, binary_part(rest, 0, reference_start - start), options)
  end

  # An image still arriving inside a link label, as in `[![badge](...)](...)`,
  # closes the link around it too.
  defp close_enclosing_link(paragraph, :image, [{outer_start, :link} | _outer], start, link, options) do
    if String.contains?(binary_part(paragraph, outer_start, start - outer_start), "\n") do
      {start, link}
    else
      label = binary_part(paragraph, outer_start + 1, start - outer_start - 1) <> link
      {outer_start, pending_link(label, :link, options)}
    end
  end

  defp close_enclosing_link(_paragraph, _type, _outer, start, link, _options), do: {start, link}

  defp pending_link(label, type, options) do
    case completion_policy(type, options) do
      :text -> text_label(label)
      policy -> if(type == :image, do: "![", else: "[") <> label <> "](" <> placeholder_url(policy) <> ")"
    end
  end

  defp text_label(label) do
    # Only the first and last lines lose delimiters. Middle lines already had
    # their normal block interpretation inside the original Markdown.
    delimiter = ~r/\A(?:=+|-+|(?:\*[ \t]*){3,}|(?:_[ \t]*){3,}|(?:-[ \t]*){3,}|\|?[ \t]*:?-+:?[ \t]*(?:\|[ \t]*:?-+:?[ \t]*)*\|?)\z/

    escape_delimiter = fn line ->
      if Regex.match?(delimiter, String.trim(line)), do: escape_punctuation(line), else: line
    end

    # Split with `:binary` rather than regexes ending in `\z`, which retry
    # from every offset and turn a long line quadratic.
    label =
      case :binary.match(label, "\n") do
        :nomatch ->
          escape_delimiter.(label)

        {first_end, 1} ->
          last = last_line(label)
          middle = binary_part(label, first_end, byte_size(label) - first_end - byte_size(last))
          escape_delimiter.(binary_part(label, 0, first_end)) <> middle <> escape_delimiter.(last)
      end

    tildes = trailing_byte_run(label, ?~)

    label =
      if tildes >= 3 and Regex.match?(~r/\A[ \t]*~{3,}/, label) do
        text_size = byte_size(label) - tildes
        binary_part(label, 0, text_size) <> escape_punctuation(binary_part(label, text_size, tildes))
      else
        label
      end

    marker = ~r/\A([ \t]*)(\#{1,6}(?=[ \t]|\z)|>|[-+*](?=[ \t]|\z)|[0-9]{1,9}[.)](?=[ \t]|\z)|~{3,})/
    label = Regex.replace(marker, label, fn _, spaces, marker -> spaces <> escape_punctuation(marker) end)

    label =
      Enum.reduce(@html_block_delimiters, label, fn {opening, closing}, text ->
        if String.starts_with?(String.trim_leading(text), opening) and not String.contains?(text, closing) do
          String.replace(text, "<", "&lt;", global: false)
        else
          text
        end
      end)

    # An entity preserves leading whitespace without introducing an indented code block.
    Regex.replace(~r/\A[ \t]/, label, fn <<char>> -> "&##{char};" end)
  end

  defp completion_policy(type, options) do
    case options[:auto_close] do
      policies when is_list(policies) -> Keyword.get(policies, if(type == :image, do: :images, else: :links), :placeholder)
      _ -> :placeholder
    end
  end

  defp placeholder_url(:placeholder), do: @incomplete_link_url

  defp placeholder_url({:placeholder, url}) do
    # Keep the destination inside Markdown/wiki delimiters, and prevent entity decoding.
    url
    |> URI.encode(fn char -> char > 32 and char != 127 and char not in ~c"\\<>[]|()" end)
    |> String.replace("&", "&amp;")
  end

  defp complete_wikilink(rest, options) do
    content =
      rest
      |> binary_part(2, byte_size(rest) - 2)
      |> String.trim_trailing("]")
      |> drop_trailing_backslash()

    title =
      case {wikilinks(options), String.split(content, "|", parts: 2)} do
        {:title_after_pipe, [_url, title]} -> title
        {_, [title | _]} -> title
      end

    case {completion_policy(:link, options), wikilinks(options)} do
      {:text, _} -> escape_punctuation(title)
      {policy, :title_after_pipe} -> "[[" <> placeholder_url(policy) <> "|" <> title <> "]]"
      {policy, :title_before_pipe} -> "[[" <> title <> "|" <> placeholder_url(policy) <> "]]"
    end
  end

  defp drop_trailing_backslash(text) do
    if rem(trailing_byte_run(text, ?\\), 2) == 1 do
      binary_part(text, 0, byte_size(text) - 1)
    else
      text
    end
  end

  # Finds the innermost link still open at the end of `text`, or where the last
  # closed link ends. Openers are `{start, :link | :image}`, innermost first; a
  # closed link deactivates the link openers before it, since links cannot
  # contain links. `closed` is `{closed_end, link_end}`: where the last link or
  # image closed, and where the last link closed.
  defp open_link(text, index, openers, {closed, _link_end}, _options) when index >= byte_size(text) do
    case openers do
      [{_start, :footnote} | _outer] -> {:closed, closed}
      [opener | outer] -> {:label, opener, outer}
      [] -> {:closed, closed}
    end
  end

  defp open_link(text, index, openers, closed, options) do
    case :binary.at(text, index) do
      ?\\ -> open_link(text, index + 2, openers, closed, options)
      ?< -> skip_inline_html(text, index, openers, closed, options)
      ?! -> open_image(text, index, openers, closed, options)
      ?[ -> open_bracket(text, index, openers, closed, options)
      ?] -> close_bracket(text, index, openers, closed, options)
      _ -> open_link(text, index + 1, openers, closed, options)
    end
  end

  defp skip_inline_html(text, index, openers, closed, options) do
    case Regex.run(~r/\G<[A-Za-z\/!?][^<>]*>/, text, return: :index, offset: index) do
      [{^index, size}] -> open_link(text, index + size, openers, closed, options)
      _ -> open_link(text, index + 1, openers, closed, options)
    end
  end

  defp open_image(text, index, openers, closed, options) do
    if byte_at(text, index + 1) == ?[ do
      open_link(text, index + 2, [{index, :image} | openers], closed, options)
    else
      open_link(text, index + 1, openers, closed, options)
    end
  end

  defp open_bracket(text, index, openers, closed, options) do
    next = byte_at(text, index + 1)

    cond do
      next == ?[ and wikilinks(options) != nil ->
        from = index + 2

        case :binary.match(text, "]]", scope: {from, byte_size(text) - from}) do
          {close, 2} -> open_link(text, close + 2, openers, put_elem(closed, 0, close + 2), options)
          :nomatch -> {:wikilink, index}
        end

      # `[^note]` is a footnote reference, not a link
      next == ?^ and options[:extension][:footnotes] == true ->
        open_link(text, index + 1, [{index, :footnote} | openers], closed, options)

      true ->
        open_link(text, index + 1, [{index, :link} | openers], closed, options)
    end
  end

  defp close_bracket(text, index, [], closed, options), do: open_link(text, index + 1, [], closed, options)

  defp close_bracket(text, index, [{_start, :footnote} | openers], closed, options) do
    open_link(text, index + 1, openers, closed, options)
  end

  defp close_bracket(text, index, [opener | openers], closed, options) do
    next = index + 1
    scan = {text, next, opener, openers, closed, options}

    case byte_at(text, next) do
      nil -> {:after_label, opener, openers}
      ?( -> close_inline_link(link_tail(text, next + 1), scan)
      ?[ -> close_reference_link(reference_label(text, next + 1), scan)
      _ -> open_link(text, next, openers, closed, options)
    end
  end

  defp close_inline_link({:open, tail}, {_text, next, opener, openers, _closed, _options}) do
    {:destination, opener, next + 1, tail, openers}
  end

  defp close_inline_link(result, scan), do: continue_after_link(result, scan)

  defp close_reference_link(:open, {_text, next, opener, openers, _closed, _options}) do
    {:reference, opener, next, openers}
  end

  defp close_reference_link({:closed, index}, {text, next, opener, openers, _closed, _options})
       when index == byte_size(text) do
    {:reference, opener, next, openers}
  end

  defp close_reference_link(result, scan), do: continue_after_link(result, scan)

  defp continue_after_link(:invalid, {text, next, _opener, openers, closed, options}) do
    open_link(text, next, openers, closed, options)
  end

  # Openers from before the previous closed link were already reduced to images,
  # so only the ones opened since then need filtering.
  defp continue_after_link({:closed, index}, {text, _next, {_start, :link}, openers, {_closed, link_end}, options}) do
    {recent, earlier} = Enum.split_while(openers, fn {start, _type} -> start >= link_end end)
    open_link(text, index, Enum.filter(recent, &match?({_start, :image}, &1)) ++ earlier, {index, index}, options)
  end

  defp continue_after_link({:closed, index}, {text, _next, {_start, :image}, openers, {_closed, link_end}, options}) do
    open_link(text, index, openers, {index, link_end}, options)
  end

  defp reference_label(text, index) do
    case byte_at(text, index) do
      nil -> :open
      ?\\ -> reference_label(text, index + 2)
      ?] -> {:closed, index + 1}
      char when char in [?[, ?\n] -> :invalid
      _ -> reference_label(text, index + 1)
    end
  end

  # Parses the destination and title after `](`. While more input could still
  # close the link it returns `{:open, tail}`: `:url` while a bare URL may still
  # grow, `:placeholder` while the URL can't be used yet, or `{:keep, index}`
  # once the URL is complete and only a title or `)` is missing.
  defp link_tail(text, index) do
    index = skip_link_whitespace(text, index)

    case byte_at(text, index) do
      nil -> {:open, :placeholder}
      ?) -> {:closed, index + 1}
      ?< -> angle_destination(text, index + 1)
      _ -> bare_destination(text, index, 0)
    end
  end

  defp angle_destination(text, index) do
    case byte_at(text, index) do
      nil -> {:open, :placeholder}
      ?\\ -> angle_destination(text, index + 2)
      ?> -> link_title(text, index + 1, index + 1)
      char when char in [?<, ?\n] -> :invalid
      _ -> angle_destination(text, index + 1)
    end
  end

  defp bare_destination(text, index, depth) do
    case byte_at(text, index) do
      nil when depth == 0 -> {:open, :url}
      nil -> {:open, :placeholder}
      ?\\ -> bare_destination_escape(text, index, depth)
      ?( -> bare_destination_open(text, index, depth)
      ?) when depth == 0 -> {:closed, index + 1}
      ?) -> bare_destination(text, index + 1, depth - 1)
      char when char in @ws_chars -> bare_destination_end(text, index, depth)
      _ -> bare_destination(text, index + 1, depth)
    end
  end

  # Like comrak, more than 32 nested parentheses is not a destination.
  defp bare_destination_open(_text, _index, 32), do: :invalid
  defp bare_destination_open(text, index, depth), do: bare_destination(text, index + 1, depth + 1)

  defp bare_destination_escape(text, index, depth) when index + 1 < byte_size(text) do
    bare_destination(text, index + 2, depth)
  end

  defp bare_destination_escape(_text, _index, _depth), do: {:open, :placeholder}

  defp bare_destination_end(text, index, 0), do: link_title(text, index, index)
  defp bare_destination_end(_text, _index, _depth), do: :invalid

  defp link_title(text, index, url_end) do
    index = skip_link_whitespace(text, index)

    case byte_at(text, index) do
      nil -> {:open, {:keep, url_end}}
      ?) -> {:closed, index + 1}
      ?" -> link_title_end(text, index + 1, ?", url_end)
      ?' -> link_title_end(text, index + 1, ?', url_end)
      ?( -> link_title_end(text, index + 1, ?), url_end)
      _ -> :invalid
    end
  end

  defp link_title_end(text, index, close, url_end) do
    case byte_at(text, index) do
      nil -> {:open, {:keep, url_end}}
      ?\\ -> link_title_end(text, index + 2, close, url_end)
      # A `(...)` title can't contain an unescaped `(`.
      ?( when close == ?) -> :invalid
      ^close -> link_close(text, index + 1)
      _ -> link_title_end(text, index + 1, close, url_end)
    end
  end

  defp link_close(text, index) do
    index = skip_link_whitespace(text, index)

    case byte_at(text, index) do
      nil -> {:open, {:keep, index}}
      ?) -> {:closed, index + 1}
      _ -> :invalid
    end
  end

  # The paragraph has no blank lines, so this skips at most one line ending.
  defp skip_link_whitespace(text, index) do
    case byte_at(text, index) do
      char when char in @ws_chars -> skip_link_whitespace(text, index + 1)
      _ -> index
    end
  end

  # A bare URL or email at the very end may still be arriving, so with the
  # autolink extension it links to the placeholder, keeping its text.
  defp incomplete_autolink(paragraph, masked, closed_end, "", options) do
    token_start = token_start(masked, byte_size(masked) - 1)
    token = binary_part(masked, token_start, byte_size(masked) - token_start)

    with true <- options[:extension][:autolink] == true,
         false <- open_html_tag?(masked),
         offset when offset != nil <- autolink_start(token, options[:parse][:relaxed_autolinks] == true),
         start = token_start + offset,
         true <- start >= closed_end,
         url when url != "" <- autolink_text(binary_part(paragraph, start, byte_size(paragraph) - start)) do
      {start, start + byte_size(url), pending_link(escape_punctuation(url), :link, options)}
    else
      _ -> nil
    end
  end

  defp incomplete_autolink(_paragraph, _masked, _closed_end, _trailing, _options), do: nil

  defp token_start(_text, index) when index < 0, do: 0

  defp token_start(text, index) do
    if :binary.at(text, index) in @ws_chars, do: index + 1, else: token_start(text, index - 1)
  end

  defp open_html_tag?(text), do: Regex.match?(~r/<[A-Za-z\/!?][^<>]*\z/, text)

  defp autolink_start(token, relaxed?) do
    [url_autolink_start(token, relaxed?), www_autolink_start(token), email_autolink_start(token)]
    |> Enum.reject(&is_nil/1)
    |> Enum.min(fn -> nil end)
  end

  defp url_autolink_start(token, relaxed?) do
    case :binary.match(token, "://") do
      {colon, _} ->
        start = alpha_run_start(token, colon)
        if relaxed? or binary_part(token, start, colon - start) in @autolink_schemes, do: start

      :nomatch ->
        nil
    end
  end

  defp www_autolink_start(token) do
    token
    |> :binary.matches("www.")
    |> Enum.find_value(fn {pos, _} -> if pos == 0 or :binary.at(token, pos - 1) in ~c"*_~([", do: pos end)
  end

  defp email_autolink_start(token) do
    with {at, _} <- :binary.match(token, "@"),
         start when start < at <- email_local_start(token, at),
         true <- Regex.match?(~r/\.[[:alnum:]]/, binary_part(token, at, byte_size(token) - at)) do
      email_protocol_start(token, start)
    else
      _ -> nil
    end
  end

  # comrak links `mailto:` and `xmpp:` along with the email.
  defp email_protocol_start(token, start) do
    Enum.find_value(["mailto:", "xmpp:"], start, fn protocol ->
      size = byte_size(protocol)
      if start >= size and binary_part(token, start - size, size) == protocol, do: start - size
    end)
  end

  defp alpha_run_start(text, index) do
    if index > 0 and alpha?(:binary.at(text, index - 1)), do: alpha_run_start(text, index - 1), else: index
  end

  defp email_local_start(text, index) do
    if index > 0 and email_char?(:binary.at(text, index - 1)), do: email_local_start(text, index - 1), else: index
  end

  defp alpha?(char), do: char in ?a..?z or char in ?A..?Z
  defp email_char?(char), do: alpha?(char) or char in ?0..?9 or char in ~c".+-_"

  # Trailing punctuation is not part of an autolink, as in comrak's `autolink_delim`.
  defp autolink_text(candidate) do
    size =
      case :binary.match(candidate, "<") do
        {pos, _} -> pos
        :nomatch -> byte_size(candidate)
      end

    binary_part(candidate, 0, autolink_size(candidate, size, nil))
  end

  # `parens` holds the `(` and `)` counts of the remaining URL, counted once at
  # the first trailing `)` and adjusted as each one is trimmed.
  defp autolink_size(_text, 0, _parens), do: 0

  defp autolink_size(text, size, parens) do
    case :binary.at(text, size - 1) do
      char when char in ~c"?!.,:*_~'\"" ->
        autolink_size(text, size - 1, parens)

      ?) ->
        {opening, closing} = parens || paren_counts(binary_part(text, 0, size))
        if closing > opening, do: autolink_size(text, size - 1, {opening, closing - 1}), else: size

      _ ->
        size
    end
  end

  defp paren_counts(url), do: {count_char(url, ?(), count_char(url, ?))}

  defp escape_punctuation(text), do: Regex.replace(~r/[[:punct:]]/, text, "\\\\\\0")

  defp wikilinks(options) do
    cond do
      options[:extension][:wikilinks_title_after_pipe] -> :title_after_pipe
      options[:extension][:wikilinks_title_before_pipe] -> :title_before_pipe
      true -> nil
    end
  end

  defp byte_at(text, index) when index < byte_size(text), do: :binary.at(text, index)
  defp byte_at(_text, _index), do: nil
end
