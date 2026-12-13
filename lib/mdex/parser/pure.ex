if Code.ensure_loaded?(MDExPure) do
  defmodule MDEx.Parser.Pure do
    @moduledoc false

    # Adapter for `:mdex_pure`, the port of comrak to Elixir.

    @behaviour MDEx.Parser

    @impl true
    def parse_document(markdown, options), do: with(:ok <- supported(options), do: MDExPure.parse_document(markdown, options))

    @impl true
    def markdown_to_html(markdown, options), do: with(:ok <- supported(options), do: MDExPure.markdown_to_html(markdown, options))

    @impl true
    def markdown_to_xml(markdown, options), do: with(:ok <- supported(options), do: MDExPure.markdown_to_xml(markdown, options))

    @impl true
    defdelegate document_to_html(document, options), to: MDExPure

    @impl true
    defdelegate document_to_xml(document, options), to: MDExPure

    @impl true
    defdelegate document_to_commonmark(document, options), to: MDExPure

    @impl true
    defdelegate anchorize(text), to: MDExPure

    @impl true
    defdelegate dangerous_url?(url), to: MDExPure

    @impl true
    defdelegate safe_html(html, options), to: MDExPure

    @impl true
    def node_namespace, do: MDExPure

    # mdex_pure cannot limit a parse yet. A caller who sets a budget to bound
    # untrusted input gets an error, never a parse without the limit.
    defp supported(%{budget: budget}) do
      if Enum.any?(budget || [], fn {_limit, value} -> value not in [nil, 0] end),
        do: {:error, %MDEx.UnsupportedOptionError{option: :budget, parser: MDExPure}},
        else: :ok
    end
  end
end
