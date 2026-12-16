defmodule MDEx.InvalidInputError do
  @moduledoc """
  Given input is invalid.

  Usually this means that the input is not a string or a MDEx.Document struct,
  or that the Markdown is not valid UTF-8.
  """

  defexception [:found]

  @type t() :: %__MODULE__{found: term()}

  @spec message(t()) :: String.t()
  def message(%__MODULE__{found: found}) do
    """
    #{reason(found)}

    Got:

      #{inspect(found)}

    """
  end

  @spec reason(String.t() | nil | MDEx.Parser.document()) :: String.t()
  defp reason(found) when is_binary(found) do
    if String.valid?(found), do: reason(nil), else: "Markdown is not valid UTF-8"
  end

  defp reason(_found), do: "expected either a Markdown string or a MDEx.Document struct"
end

defmodule MDEx.DecodeError do
  @moduledoc """
  Failed to decode a Document.

  Usually this means that a `MDEx.Document` is invalid and cannot be decoded.
  """

  defexception [:document, :error]

  @type t() :: %__MODULE__{document: term(), error: Exception.t()}

  @spec message(t()) :: String.t()
  def message(%__MODULE__{document: document, error: error}) when is_nil(error) do
    """
    failed to decode the following Document

    Document:

      #{inspect(document)}

    """
  end

  def message(%__MODULE__{document: document, error: error}) do
    """
    failed to decode the following Document

    Document:

      #{inspect(document)}

    Got:

      #{inspect(error)}

    """
  end
end

# credo:disable-for-next-line Credo.Check.Consistency.ExceptionNames
defmodule MDEx.InvalidSelector do
  @moduledoc """
  Invalid Access key selector.
  """

  defexception [:selector]

  @type t() :: %__MODULE__{selector: term()}

  @spec message(t()) :: String.t()
  def message(%__MODULE__{selector: selector}) do
    """
    invalid Access key selector

    Got:

      #{inspect(selector)}

    """
  end
end

defmodule MDEx.ParseTimeExceededError do
  @moduledoc """
  Markdown parsing ran past the `budget: [parse_time: milliseconds]` option.

  `:parse_time` is the limit that was exceeded, in milliseconds.
  """

  defexception [:parse_time]

  @type t() :: %__MODULE__{parse_time: pos_integer()}

  @impl true
  @spec message(t()) :: String.t()
  def message(%__MODULE__{parse_time: parse_time}) do
    "Markdown parsing exceeded its #{parse_time} ms time limit"
  end
end

defmodule MDEx.ParseMemoryExceededError do
  @moduledoc """
  Markdown parsing held more memory than the `budget: [parse_memory: bytes]` option allows.

  `:parse_memory` is the limit that was exceeded, in bytes.
  """

  defexception [:parse_memory]

  @type t() :: %__MODULE__{parse_memory: pos_integer()}

  @impl true
  @spec message(t()) :: String.t()
  def message(%__MODULE__{parse_memory: parse_memory}) do
    "Markdown parsing exceeded its #{parse_memory} byte memory limit"
  end
end

defmodule MDEx.SyntaxHighlightError do
  @moduledoc """
  Syntax highlighting failed, or the requested highlighter is not available.
  """

  defexception [:message]

  @type t() :: %__MODULE__{message: String.t()}
end

defmodule MDEx.UnsupportedOptionError do
  @moduledoc """
  The parser does not have an option that was set, such as `syntax_highlight:`.

  `:option` is the option and `:parser` the module of the parser.
  """

  defexception [:option, :parser]

  @type t() :: %__MODULE__{option: atom(), parser: module()}

  @impl true
  @spec message(t()) :: String.t()
  def message(%__MODULE__{option: option, parser: parser}) do
    "#{inspect(parser)} does not support the #{inspect(option)} option yet"
  end
end
