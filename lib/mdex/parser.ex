defmodule MDEx.Parser do
  @moduledoc false

  # The contract between MDEx and the package that parses, renders and
  # sanitizes Markdown for it. MDEx uses mdex_native. The private, undocumented
  # `MDEX_PARSER=pure` environment variable, read when MDEx compiles, selects
  # mdex_pure instead.

  @typedoc "The `%Options{}` struct of `options_module/0`."
  @type options :: struct()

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
  The package's options module, such as `MDExNative.Options`.
  """
  @callback options_module() :: module()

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

  @doc """
  The adapter of the selected parser package.
  """
  @spec adapter() :: module()
  def adapter, do: @adapter
end
