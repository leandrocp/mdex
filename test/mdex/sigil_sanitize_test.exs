unless :sanitize in ExUnit.configuration()[:exclude] do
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

    defmodule CleanSigil do
      use MDEx, render: [unsafe: true], sanitize: :clean

      def to_html do
        ~MD|<span class="y" style="color: red">s</span> <script>attack()</script>|HTML
      end
    end

    test "use MDEx with sanitize: :clean applies ammonia's own allowlists to the ~MD sigil" do
      assert CleanSigil.to_html() == "<p><span>s</span> </p>"
    end

    test "use MDEx options apply to the ~MD sigil" do
      html = ConfiguredSigil.to_html()

      assert html =~ "<del>enabled</del>"
      refute html =~ "attack()"
      refute html =~ "<script"
    end
  end
end
