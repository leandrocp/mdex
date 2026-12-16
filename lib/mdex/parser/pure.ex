defmodule MDEx.Parser.Pure do
  @moduledoc false

  # Adapter for `:mdex_pure`, the port of comrak to Elixir. Compiled only when
  # `MDEX_PARSER=pure` selects it, so MDEx builds without mdex_pure.

  if MDEx.Parser.adapter() == __MODULE__ do
    @behaviour MDEx.Parser

    @impl true
    def parse_document(markdown, options),
      do: with(:ok <- supported(options), do: markdown |> MDExPure.parse_document(options) |> markdown_result(markdown))

    @impl true
    def markdown_to_html(markdown, options) do
      with :ok <- supported(options), :ok <- supported_in_html(options) do
        markdown |> MDExPure.markdown_to_html(options) |> markdown_result(markdown)
      end
    end

    @impl true
    def markdown_to_xml(markdown, options),
      do: with(:ok <- supported(options), do: markdown |> MDExPure.markdown_to_xml(options) |> markdown_result(markdown))

    @impl true
    def document_to_html(document, options),
      do: with(:ok <- supported_in_html(options), do: document |> MDExPure.document_to_html(options) |> decoded())

    @impl true
    def document_to_xml(document, options), do: document |> MDExPure.document_to_xml(options) |> decoded()

    @impl true
    def document_to_commonmark(document, options), do: document |> MDExPure.document_to_commonmark(options) |> decoded()

    @impl true
    defdelegate anchorize(text), to: MDExPure

    @impl true
    defdelegate dangerous_url?(url), to: MDExPure

    @impl true
    def safe_html(html, options) do
      if options[:sanitize], do: raise(MDEx.UnsupportedOptionError, option: :sanitize, parser: MDExPure)
      MDExPure.safe_html(html, options)
    end

    @impl true
    def node_namespace, do: MDExPure

    @impl true
    def options_module, do: MDExPure.Options

    defp markdown_result({:error, %MDExPure.InvalidInputError{reason: :invalid_utf8}}, markdown),
      do: {:error, %MDEx.InvalidInputError{found: markdown}}

    defp markdown_result(result, _markdown), do: result

    # MDEx fills in the document it could not decode.
    defp decoded({:error, %MDExPure.InvalidInputError{reason: :invalid_document}}), do: {:error, %MDEx.DecodeError{}}
    defp decoded(result), do: result

    # mdex_pure cannot limit a parse yet. A caller who sets a budget to bound
    # untrusted input gets an error, never a parse without the limit.
    defp supported(%{budget: budget}) do
      if Enum.any?(budget || [], fn {_limit, value} -> value not in [nil, 0] end),
        do: {:error, %MDEx.UnsupportedOptionError{option: :budget, parser: MDExPure}},
        else: :ok
    end

    # mdex_pure has no sanitizer or syntax highlighter yet. Only HTML output
    # changes with them, so only the HTML functions refuse them.
    defp supported_in_html(%{sanitize: sanitize}) when sanitize not in [nil, false],
      do: {:error, %MDEx.UnsupportedOptionError{option: :sanitize, parser: MDExPure}}

    defp supported_in_html(%{syntax_highlight: syntax_highlight}) when syntax_highlight not in [nil, false],
      do: {:error, %MDEx.UnsupportedOptionError{option: :syntax_highlight, parser: MDExPure}}

    defp supported_in_html(_options), do: :ok
  end
end
