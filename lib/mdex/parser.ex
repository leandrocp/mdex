defmodule MDEx.Parser do
  @moduledoc false

  # The contract between MDEx and the package that parses, renders and
  # sanitizes Markdown for it. `config :mdex, parser: MDExNative` names that
  # package by its root module; MDEx reads the setting once, at compile time,
  # and calls the adapter that implements this behaviour for it.

  @typedoc "The `%Options{}` struct of `options_module/0`, built by `MDEx.Document.rust_options!/1`."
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
  The module that validates options from the package's copy of MDEx's
  `priv/options.exs` and returns the `%Options{}` struct every callback takes,
  such as `MDExNative.Options`.
  """
  @callback options_module() :: module()

  @adapters %{MDExNative => MDEx.Parser.Native, MDExPure => MDEx.Parser.Pure}

  @parser Application.compile_env(:mdex, :parser, MDExNative)

  @adapter (case Map.fetch(@adapters, @parser) do
              {:ok, adapter} ->
                adapter

              :error ->
                raise ArgumentError,
                      "invalid `config :mdex, parser: #{inspect(@parser)}`, expected one of: " <>
                        Enum.map_join(Map.keys(@adapters), ", ", &inspect/1)
            end)

  unless Code.ensure_loaded?(@parser) do
    raise ArgumentError, "`config :mdex, parser: #{inspect(@parser)}` is set, but #{inspect(@parser)} is not available. Add its package to your deps"
  end

  @doc """
  The adapter selected by `config :mdex, parser: module`.
  """
  @spec adapter() :: module()
  def adapter, do: @adapter
end
