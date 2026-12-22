MDEx employs 4 mechanisms to handle safety: omitting, escaping, sanitizing, and unsafe rendering.

TL;DR is if you trust the input then just use the `render: [unsafe: true]` option to render raw HTML,
otherwise consider using `render: [unsafe: true], sanitize: MDEx.Document.default_sanitize_options()` to allows untrusted data
but sanitize it on rendering.

### Omitting/Removing unsafe content (default)

For security reasons, MDEx does not render raw HTML by default:

```elixir
iex> MDEx.to_html!("<h1>Hello</h1>")
"<!-- raw HTML omitted -->"
```

But that's not very useful for most cases, so you have a few other options:

### Escape

The most basic is render raw HTML but escape it:

```elixir
iex> MDEx.to_html!("<h1>Hello</h1>", render: [escape: true])
"&lt;h1&gt;Hello&lt;/h1&gt;"
```

### Sanitize

But if the input is provided by external sources, it might be a good idea to sanitize it:

```elixir
iex> MDEx.to_html!("<a href=https://elixir-lang.org>Elixir</a>", render: [unsafe: true], sanitize: MDEx.Document.default_sanitize_options())
"<p><a href=\"https://elixir-lang.org\" rel=\"noopener noreferrer\">Elixir</a></p>"
```

Note that you must pass the `unsafe: true` option to first generate the raw HTML in order to sanitize it.

The parser runs the sanitizer: mdex_native runs [ammonia](https://crates.io/crates/ammonia), and mdex_pure 0.1.1 and later run its Elixir port of ammonia.
mdex_pure doesn't support `url_relative: {:rewrite_with_base, url}` and `url_relative: {:rewrite_with_root, {root, path}}` yet:
`MDEx.to_html/2` returns `{:error, %MDEx.UnsupportedOptionError{option: :sanitize}}` for them, and `MDEx.safe_html/2` raises it.

A document's `:sanitize` doesn't run when the call passes an `MDEx.Options` struct, so the struct must carry `sanitize:` itself.

It does clean HTML with a [conservative set of defaults](https://docs.rs/ammonia/latest/ammonia/fn.clean.html)
that works for most cases, allowing `style` attributes on `code`, `div`, `pre`, and `span` for inline syntax highlighting while restricting CSS properties via [`:filter_style_properties`](MDEx.Document.html#default_sanitize_options/0). You can overwrite those rules for further customization.

For example, let's modify the [link rel](https://docs.rs/ammonia/latest/ammonia/struct.Builder.html#method.link_rel) attribute
to add `"nofollow"` into the `rel` attribute:

```elixir
iex> MDEx.to_html!("<a href=https://someexternallink.com>External</a>", render: [unsafe: true], sanitize: [link_rel: "nofollow noopener noreferrer"])
"<p><a href=\"https://someexternallink.com\" rel=\"nofollow noopener noreferrer\">External</a></p>"
```

In this case the default rule set is still applied but the `link_rel` rule is overwritten.

### Style attributes

`style` attributes keep only the CSS properties in the default `:filter_style_properties` list,
which leaves out properties such as `position` and `background-image`. To add or remove properties, change that list:

```elixir
properties = MDEx.Document.default_sanitize_options()[:filter_style_properties]
MDEx.to_html!(markdown, sanitize: [filter_style_properties: properties ++ ["margin"]])
MDEx.to_html!(markdown, sanitize: [filter_style_properties: properties -- ["width"]])
```

Set it to `nil` to allow every CSS property.

With the Lumis `:html_multi_themes` formatter, the theme color variables it writes, such as `--lumis-dark`
and `--lumis-dark-bg`, are also kept so highlighted code keeps its colors.

### Unsafe

If those rules are too strict and you really trust the input, or you really need to render raw HTML,
then you can just render it directly without escaping nor sanitizing:

```elixir
iex> MDEx.to_html!("<script>alert('hello')</script>", render: [unsafe: true])
"<script>alert('hello')</script>"
```

### Attributes

The `:header_attributes`, `:fenced_code_attributes`, `:inline_code_attributes`, and `:link_attributes` extensions
parse `{#id .class key=value}` into the document. Attributes can run script like raw HTML can, for example
through `onclick`, so they follow the same rule: they are omitted by default and written only with `render: [unsafe: true]`.

`unsafe: true` alone writes them on links, images, and code spans highlighted with `syntax_highlight` (see the
[Lumis guide](https://mdex.hexdocs.pm/lumis.html#inline-code)):

```elixir
iex> MDEx.to_html!(~S|[Elixir](https://elixir-lang.org){onclick="alert(1)"}|, extension: [link_attributes: true], render: [unsafe: true])
"<p><a href=\"https://elixir-lang.org\" onclick=\"alert(1)\">Elixir</a></p>"
```

Adding `attributes: true` also writes them on headings, code blocks (on the `<pre>`), and every code span:

```elixir
iex> MDEx.to_html!(~S|# Hi {onclick="alert(1)"}|, extension: [header_attributes: true], render: [unsafe: true, attributes: true])
"<h1 onclick=\"alert(1)\">Hi</h1>"
```

For untrusted input, sanitize the output, which removes attributes outside the allowed set:

```elixir
iex> MDEx.to_html!(~S|# Hi {onclick="alert(1)"}|, extension: [header_attributes: true], render: [unsafe: true, attributes: true], sanitize: MDEx.Document.default_sanitize_options())
"<h1>Hi</h1>"
```

### Documents and templates

The rules above apply to Markdown. A `MDEx.Document` built in code or loaded with
`MDEx.parse_document({:json, json})` renders as it is: `MDEx.Raw` nodes are written verbatim
whatever `:unsafe` and `:escape` are set to. Sanitize documents that come from untrusted sources:

```elixir
iex> doc = %MDEx.Document{nodes: [%MDEx.Raw{literal: "<script>alert(1)</script><p>Hi</p>"}]}
iex> MDEx.to_html!(doc, sanitize: MDEx.Document.default_sanitize_options())
"<p>Hi</p>"
```

`MDEx.to_heex/2` and the `~MD` sigil compile their content as HEEx templates, where `<%= ... %>` and `{...}` run as Elixir code.
Only use them with content you control.
