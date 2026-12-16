defmodule MDEx.Parser.Native do
  @moduledoc false

  # Adapter for `:mdex_native`, the Rust NIF built on comrak, ammonia and lumis.

  @behaviour MDEx.Parser

  alias MDExNative.Ammonia
  alias MDExNative.Comrak

  @impl true
  defdelegate parse_document(markdown, options), to: Comrak

  @impl true
  defdelegate markdown_to_html(markdown, options), to: Comrak

  @impl true
  defdelegate document_to_html(document, options), to: Comrak

  @impl true
  defdelegate markdown_to_xml(markdown, options), to: Comrak

  @impl true
  defdelegate document_to_xml(document, options), to: Comrak

  @impl true
  defdelegate document_to_commonmark(document, options), to: Comrak

  @impl true
  defdelegate anchorize(text), to: Comrak

  @impl true
  defdelegate dangerous_url?(url), to: Comrak

  @impl true
  defdelegate safe_html(html, options), to: Ammonia

  @impl true
  def node_namespace, do: Comrak
end
