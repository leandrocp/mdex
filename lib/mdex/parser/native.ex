defmodule MDEx.Parser.Native do
  @moduledoc false

  # Adapter for `:mdex_native`, the Rust NIF built on comrak, ammonia and lumis.

  @behaviour MDEx.Parser

  alias MDExNative.Ammonia
  alias MDExNative.Comrak

  @impl true
  def parse_document(markdown, options), do: markdown |> Comrak.parse_document(options) |> markdown_result(markdown)

  @impl true
  def markdown_to_html(markdown, options), do: markdown |> Comrak.markdown_to_html(options) |> markdown_result(markdown)

  @impl true
  def document_to_html(document, options), do: document |> Comrak.document_to_html(options) |> decoded()

  @impl true
  def markdown_to_xml(markdown, options), do: markdown |> Comrak.markdown_to_xml(options) |> markdown_result(markdown)

  @impl true
  def document_to_xml(document, options), do: document |> Comrak.document_to_xml(options) |> decoded()

  @impl true
  def document_to_commonmark(document, options), do: document |> Comrak.document_to_commonmark(options) |> decoded()

  @impl true
  defdelegate anchorize(text), to: Comrak

  @impl true
  defdelegate dangerous_url?(url), to: Comrak

  @impl true
  defdelegate safe_html(html, options), to: Ammonia

  @impl true
  def node_namespace, do: Comrak

  @impl true
  def options_module, do: MDExNative.Options

  # Every parser package reports these failures with the same `MDEx` exceptions.
  defp result({:error, %MDExNative.ParseTimeExceededError{parse_time: parse_time}}),
    do: {:error, %MDEx.ParseTimeExceededError{parse_time: parse_time}}

  defp result({:error, %MDExNative.ParseMemoryExceededError{parse_memory: parse_memory}}),
    do: {:error, %MDEx.ParseMemoryExceededError{parse_memory: parse_memory}}

  defp result({:error, %MDExNative.SyntaxHighlightError{message: message}}),
    do: {:error, %MDEx.SyntaxHighlightError{message: message}}

  defp result(result), do: result

  defp markdown_result({:error, %MDExNative.InvalidInputError{reason: :invalid_utf8}}, markdown),
    do: {:error, %MDEx.InvalidInputError{found: markdown}}

  defp markdown_result(result, _markdown), do: result(result)

  # MDEx fills in the document it could not decode.
  defp decoded({:error, %MDExNative.InvalidInputError{}}), do: {:error, %MDEx.DecodeError{}}
  defp decoded(result), do: result(result)
end
