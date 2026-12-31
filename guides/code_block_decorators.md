Code block decorators are Lumis syntax highlighting options for individual code blocks. Add them to the info string, the part after the opening backticks.

### Prerequisites

Code block decorators need Lumis highlighting and a parser package for each language you
highlight. These dependencies cover the examples below:

```elixir
[
  {:lumis_wasm_elixir, "~> 0.26"},
  {:lumis_wasm_javascript, "~> 0.26"},
  {:lumis_wasm_python, "~> 0.26"},
  {:lumis_wasm_ruby, "~> 0.26"},
  {:lumis_wasm_rust, "~> 0.26"},
  {:lumis_wasm_typescript, "~> 0.26"}
]
```

Configure `:mdex_native` before compiling dependencies:

```elixir
config :mdex_native, syntax_highlighter: :lumis
```

With `:mdex_pure` 0.1.3 and later, add `{:lumis, "~> 0.10"}` to your deps instead of this config.

Lumis no longer ships parsers. See [Compilation](compilation.md) for how languages are
installed and warmed up.

To use code block decorators, you must enable both `:render` options:

```elixir
render: [
  github_pre_lang: true,
  full_info_string: true
]
```

And enable Lumis for the render:

```elixir
syntax_highlight: [engine: :lumis, opts: [formatter: {:html_inline, theme: "onedark"}]]
```

### Available Decorators

| Decorator | Description | Supported Lumis Formatters | Example |
|-----------|-------------|---------------------|---------|
| `theme` | Override the syntax highlighting theme | HTML inline and HTML multi themes | `theme=github_dark` |
| `pre_class` | Add custom CSS classes to `<pre>` element | All | `pre_class="my-class"` |
| `highlight_lines` | Highlight single and/or range of lines | All | `highlight_lines="1,3-5"` |
| `highlight_lines_style` | Custom inline styles for highlighted lines | HTML inline only | `highlight_lines_style="background: yellow"` |
| `highlight_lines_class` | Custom CSS class for highlighted lines | All | `highlight_lines_class="emphasis"` |
| `include_highlights` | Add syntax token names as data attributes | All | `include_highlights` |

### Examples

_Following examples assume `render: [github_pre_lang: true, full_info_string: true]` is set._

You can find a Livebook at [Examples / Code Block Decorators](https://hexdocs.pm/mdex/code_block_decorators-1.html)

#### Override Theme

Change the syntax highlighting theme for a specific code block:

````md
```elixir theme=github_dark
def hello do
  "Hello, world!"
end
```
````

Output: `<pre class="lumis" style="color: #c9d1d9; background-color: #0d1117;">...`

#### Add Custom CSS Classes

Add your own CSS classes to the `<pre>` element:

````md
```javascript pre_class="code-example interactive"
console.log("Hello!");
```
````

Output: `<pre class="lumis code-example interactive">...`

#### Highlight Specific Lines

Highlight individual lines or ranges (inclusive):

````md
# Highlight lines 1, 4, 5, and 6

```python highlight_lines="1,4-6"
import math

def calculate(x):
    result = x * 2
    # return calculated result
    return math.sqrt(x)
```
````

With `:html_inline` formatter, lines get styles from the theme's highlight color, for eg:

```html
<span class="l-line" style="display: inline-block; width: 100%; min-height: 1lh; vertical-align: top; background-color: #dae9f9;" data-line="1">...
```

With `:html_linked` formatter, the class `highlighted` is added to the highlighted lines, for eg:

```html
<span class="l-line highlighted" data-line="1">...
```

#### Custom Highlight Styling

Use either `highlight_lines_style` or `highlight_lines_class` to customize the appearance of highlighted lines:

````md
```ruby highlight_lines="2" highlight_lines_style="background: #ffeb3b; font-weight: bold;"
class User
  def initialize(name)
    @name = name
  end
end
```
````

#### Include Syntax Token Information

Add syntax token names in `data-highlight` attributes, useful for debugging or custom styling:

````md
```rust include_highlights
let x: i32 = 42;
```
````

Output: `<span data-highlight="keyword">let</span>`

#### Combine Multiple Decorators

Use multiple decorators together:

````md
```typescript theme=github_light pre_class="example" highlight_lines="2-3" include_highlights
interface User {
  name: string;    // highlighted
  email: string;   // highlighted
  age?: number;
}
```
````

### Important Notes

1. **Formatter Support**: Not all decorators work with all formatters:
   - `highlight_lines_style` only works with `:html_inline` formatter
   - `theme` only works with `:html_inline` and `:html_multi_themes` formatters. With `:html_multi_themes`, a code block that sets `theme` renders as `:html_inline` with that theme, so its colors are the same in light and dark mode. This needs `:mdex_native` 0.5.2 or later, or `:mdex_pure` 0.1.6 or later

2. **CSS Classes**: The `lumis` class is always added to `<pre>` elements when using syntax highlighting

3. **Line Numbers**: The `data-line` attribute is added to each line for reference

4. **Order**: It's expected the first word of the code fence info string to be the language name, followed by decorators.
   - For example, `elixir theme=github_dark` is valid, but `theme=github_dark elixir` is not.

5. **Performance**: Decorators are processed at render time, so using many decorators may impact performance

### How Decorators Are Read

Lumis reads decorators the same way in every runtime. See [Code fence options](https://docs.lumis.sh/reference/code-fence-meta) for the full rules.

- Quote a value that contains spaces, with `"..."` or `'...'`. Inside double quotes, `\"` is a quote and `\\` is a backslash; every other backslash is kept.
- Markdown applies its own backslash escapes to the info string first, removing a backslash before punctuation. Double each backslash Lumis should see: `pre_class="one \\\"two three\\\""` sets the class `one "two three"`.
- A quote that is never closed is ordinary text, so `title=Don't theme=dracula` still applies `theme`.
- When a decorator appears twice, the last one wins. An empty value, such as `theme=`, counts as unset, so `theme=dracula theme=` falls back to the formatter's theme.
- A malformed part of `highlight_lines` is skipped on its own: `highlight_lines="1, oops, 3-5"` highlights lines 1 and 3 to 5. If no part is valid, the formatter's own `highlight_lines` applies.
- `include_highlights=false` turns off the formatter's `include_highlights`.
- Words that are not decorators, such as `title="app.ex"` or `{1,3}`, are ignored.
