defmodule MDEx.MakeupTest do
  use ExUnit.Case, async: false

  @cases :mdex_core |> Application.app_dir("priv/makeup.exs") |> Code.eval_file() |> elem(0)
  @markdown "```elixir\n:ok\n```"

  defmodule Sigil do
    use MDEx, syntax_highlight: [engine: :makeup]

    def render do
      ~MD"""
      ```elixir
      :ok
      ```
      """HTML
    end
  end

  test "engine: :makeup writes makeup's classes" do
    assert MDEx.to_html!(@markdown, syntax_highlight: [engine: :makeup]) == """
           <pre class="highlight"><code class="language-elixir"><span class="ss">:ok</span><span class="w">
           </span></code></pre>\
           """
  end

  test "~MD highlights with makeup" do
    assert Sigil.render() ==
             ~s(<pre class="highlight" lang="elixir"><code><span class="ss">:ok</span><span class="w">\n</span></code></pre>)
  end

  test "legacy :formatter syntax raises with engine: :makeup" do
    assert_raise ArgumentError, ~r/legacy :formatter syntax/, fn ->
      MDEx.to_html!(@markdown, syntax_highlight: [engine: :makeup, formatter: :html_linked])
    end
  end

  test "mdex_native and mdex_pure return the same bytes for every entry of priv/makeup.exs" do
    parser = Application.fetch_env!(:mdex, :parser)
    on_exit(fn -> Application.put_env(:mdex, :parser, parser) end)

    for {markdown, options, _html} <- @cases do
      options = if is_map(options[:syntax_highlight]), do: MDEx.Options.validate!(options), else: options

      [native, pure] =
        for parser <- [MDExNative, MDExPure] do
          Application.put_env(:mdex, :parser, parser)
          MDEx.to_html!(markdown, options)
        end

      assert {markdown, options, pure} == {markdown, options, native}
    end
  end
end
