defmodule MDEx.Document.Traversal do
  @moduledoc false
  # traverse_and_update/{2,3} based on https://github.com/philss/floki/blob/96955f925d62989b6f0bfaf09ce6505e67e04fbb/lib/floki/traversal.ex

  @typep tree :: MDEx.Parser.document() | MDEx.Parser.md_node()

  @spec traverse_and_update(tree(), (tree() -> tree() | :pop | nil)) :: tree() | :pop | nil
  def traverse_and_update(%{nodes: nodes} = doc, fun) do
    fun.(%{doc | nodes: do_traverse_and_update(nodes, fun)})
  end

  def traverse_and_update(doc, fun) do
    fun.(doc)
  end

  @spec do_traverse_and_update([MDEx.Parser.md_node()] | MDEx.Parser.md_node(), (tree() -> tree() | :pop | nil)) ::
          [MDEx.Parser.md_node()] | tree() | :pop | nil
  defp do_traverse_and_update([], _fun), do: []

  defp do_traverse_and_update([node | rest], fun) do
    case do_traverse_and_update(node, fun) do
      :pop ->
        do_traverse_and_update(rest, fun)

      nil ->
        do_traverse_and_update(rest, fun)

      mapped_node ->
        [mapped_node | do_traverse_and_update(rest, fun)]
    end
  end

  defp do_traverse_and_update(%{nodes: nodes} = node, fun) do
    fun.(%{node | nodes: do_traverse_and_update(nodes, fun)})
  end

  defp do_traverse_and_update(%{} = node, fun) do
    fun.(node)
  end

  @spec traverse_and_update(tree(), acc, (tree(), acc -> {tree() | :pop | nil, acc})) :: {tree() | :pop | nil, acc}
        when acc: var
  def traverse_and_update(%{nodes: nodes} = doc, acc, fun) do
    {mapped_nodes, new_acc} = do_traverse_and_update(nodes, acc, fun)
    fun.(%{doc | nodes: mapped_nodes}, new_acc)
  end

  def traverse_and_update(doc, acc, fun) do
    {node, new_acc} = do_traverse_and_update(doc, acc, fun)
    fun.(node, new_acc)
  end

  @spec do_traverse_and_update(
          [MDEx.Parser.md_node()] | tree(),
          acc,
          (tree(), acc -> {tree() | :pop | nil, acc})
        ) :: {[MDEx.Parser.md_node()] | tree() | :pop | nil, acc}
        when acc: var
  defp do_traverse_and_update([], acc, _fun), do: {[], acc}

  defp do_traverse_and_update([node | rest], acc, fun) do
    case do_traverse_and_update(node, acc, fun) do
      {:pop, new_acc} ->
        do_traverse_and_update(rest, new_acc, fun)

      {nil, new_acc} ->
        do_traverse_and_update(rest, new_acc, fun)

      {mapped_node, new_acc} ->
        {mapped_rest, new_acc_rest} = do_traverse_and_update(rest, new_acc, fun)
        {[mapped_node | mapped_rest], new_acc_rest}
    end
  end

  defp do_traverse_and_update(%{nodes: nodes} = node, acc, fun) do
    {mapped_nodes, new_acc} = do_traverse_and_update(nodes, acc, fun)
    fun.(%{node | nodes: mapped_nodes}, new_acc)
  end

  defp do_traverse_and_update(%{} = node, acc, fun) do
    fun.(node, acc)
  end

  @spec reduce(MDEx.Parser.md_node() | MDEx.Parser.document(), Enumerable.acc(), Enumerable.reducer()) :: Enumerable.result()
  def reduce(_node, {:halt, acc}, _fun), do: {:halted, acc}
  def reduce(node, {:suspend, acc}, fun), do: {:suspended, acc, &reduce(node, &1, fun)}

  def reduce(%{nodes: nodes} = node, {:cont, acc}, fun) do
    reduce_nodes(nodes, fun.(node, acc), fun)
  end

  @spec reduce_nodes([MDEx.Parser.md_node()], Enumerable.acc(), Enumerable.reducer()) :: Enumerable.result()
  defp reduce_nodes([], acc, _fun), do: acc

  defp reduce_nodes([%{nodes: inner_nodes} = node | tail], {:cont, acc}, fun) do
    case reduce_nodes(inner_nodes, fun.(node, acc), fun) do
      {:cont, acc} -> reduce_nodes(tail, {:cont, acc}, fun)
      result -> result
    end
  end

  defp reduce_nodes([%{nodes: _inner_nodes} = node | tail], {:suspend, acc}, fun) do
    {:suspended, acc, &reduce_nodes([node | tail], &1, fun)}
  end

  defp reduce_nodes([%{nodes: _inner_nodes} = _node | _tail], acc, _fun), do: acc

  defp reduce_nodes([node | tail], {:cont, acc}, fun) do
    reduce_nodes(tail, fun.(node, acc), fun)
  end

  defp reduce_nodes([node | tail], {:suspend, acc}, fun) do
    {:suspended, acc, &reduce_nodes([node | tail], &1, fun)}
  end

  defp reduce_nodes([_node | _tail], acc, _fun), do: acc
end
