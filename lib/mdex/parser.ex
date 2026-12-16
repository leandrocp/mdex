defmodule MDEx.Parser do
  @moduledoc false

  # The contract between MDEx and the package that parses, renders and
  # sanitizes Markdown for it. MDEx uses mdex_native.

  @typedoc "The options MDEx passes to the parser package."
  @type options :: keyword() | struct()

  @typedoc "A document struct in the adapter's `node_namespace/0`."
  @type document :: struct()

  @callback parse_document(markdown :: String.t(), options()) :: {:ok, document()} | {:error, Exception.t()}
  @callback markdown_to_html(markdown :: String.t(), options()) :: {:ok, String.t()} | {:error, Exception.t()}
  @callback document_to_html(document(), options()) :: {:ok, String.t()} | {:error, Exception.t()}
  @callback markdown_to_xml(markdown :: String.t(), options()) :: {:ok, String.t()} | {:error, Exception.t()}
  @callback document_to_xml(document(), options()) :: {:ok, String.t()} | {:error, Exception.t()}
  @callback document_to_commonmark(document(), options()) :: {:ok, String.t()} | {:error, Exception.t()}
  @callback anchorize(text :: String.t()) :: String.t()
  @callback dangerous_url?(url :: String.t()) :: boolean()
  @callback safe_html(html :: String.t(), options :: keyword()) :: String.t()

  @doc """
  The module under which the package defines its node structs, such as
  `MDExNative.Comrak` for `MDExNative.Comrak.Heading`.
  """
  @callback node_namespace() :: module()

  @doc """
  The adapter of the parser package.
  """
  @spec adapter() :: module()
  def adapter, do: MDEx.Parser.Native
end
