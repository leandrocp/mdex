unless "sanitize" in String.split(System.get_env("MDEX_PARSER_EXCLUDE", ""), ",") do
  defmodule MDEx.SigilSanitizeTest do
    use ExUnit.Case, async: true

    @moduletag :sanitize

    defmodule ConfiguredSigil do
      use MDEx,
        extension: [strikethrough: true],
        render: [unsafe: true],
        sanitize: MDEx.Document.default_sanitize_options()

      def to_html do
        ~MD|~~enabled~~ <script>attack()</script>|HTML
      end
    end

    test "use MDEx options apply to the ~MD sigil" do
      html = ConfiguredSigil.to_html()

      assert html =~ "<del>enabled</del>"
      refute html =~ "attack()"
      refute html =~ "<script"
    end
  end
end
