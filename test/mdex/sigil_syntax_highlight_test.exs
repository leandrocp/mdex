unless "syntax_highlight" in String.split(System.get_env("MDEX_PARSER_EXCLUDE", ""), ",") do
  defmodule MDEx.SigilSyntaxHighlightTest do
    use ExUnit.Case, async: true

    @moduletag :syntax_highlight

    defmodule WithLegacyLumis do
      use MDEx, syntax_highlight: [formatter: :html_inline]

      def render do
        ~MD|```elixir highlight_lines=2
        defmodule Test do
          @langs [:elixir, :rust]
        end
        ```|HTML
      end
    end

    test "highlight_lines decorates the highlighted lines of a ~MD code block" do
      html = WithLegacyLumis.render()

      assert html =~ "<span class=\"l-line\" data-line=\"1\">"

      assert html =~
               "<span class=\"l-line\" style=\"display: inline-block; width: 100%; min-height: 1lh; vertical-align: top; background-color: #3b4252;\" data-line=\"2\">"
    end
  end
end
