# MDEx

<!-- MDOC -->

<div align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/leandrocp/mdex/main/assets/brand/banners/readme-banner-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="https://raw.githubusercontent.com/leandrocp/mdex/main/assets/brand/banners/readme-banner-light.svg">
    <img src="https://raw.githubusercontent.com/leandrocp/mdex/main/assets/brand/banners/readme-banner-light.svg" alt="MDEx: Markdown for Elixir. Fast. Extensible. Phoenix-native. AI-ready." width="640">
  </picture>
  <br>

  <a href="https://hex.pm/packages/mdex">
    <img alt="Hex Version" src="https://img.shields.io/hexpm/v/mdex">
  </a>

  <a href="https://hexdocs.pm/mdex">
    <img alt="Hex Docs" src="https://img.shields.io/badge/hex.pm-docs-green.svg?style=flat">
  </a>

  <a href="https://opensource.org/licenses/MIT">
    <img alt="MIT" src="https://img.shields.io/hexpm/l/mdex">
  </a>

  <p align="center">Fast and Extensible Markdown for Elixir.</p>
</div>

## Features

- Fast
- Compliant with the [CommonMark spec](https://commonmark.org)
- [Plugins](https://hexdocs.pm/mdex/plugins.html)
- Formats:
  - Markdown (CommonMark)
  - HTML
  - [Phoenix HEEx](https://hexdocs.pm/phoenix_live_view/Phoenix.LiveView.Rendered.html)
  - JSON
  - XML
  - [Quill Delta](https://quilljs.com/docs/delta/)
  - [Slack mrkdwn](https://docs.slack.dev/messaging/formatting-message-text)
- Floki-like [Document AST](https://hexdocs.pm/mdex/MDEx.Document.html)
- Req-like [Document pipeline API](https://hexdocs.pm/mdex/MDEx.Document.html)
- [GitHub Flavored Markdown](https://docs.github.com/en/get-started/writing-on-github/getting-started-with-writing-and-formatting-on-github/basic-writing-and-formatting-syntax)
- [GitLab Flavored Markdown](https://docs.gitlab.com/user/markdown)
- Discord Flavored Markdown (Partial)
- Wiki-style links
- Phoenix HEEx components and expressions
- Native Elixir [Stream](https://hexdocs.pm/mdex/streaming.html) for Markdown chunks
- [Emoji](https://www.webfx.com/tools/emoji-cheat-sheet) shortcodes
- Built-in Syntax Highlighting with [Lumis](https://mdex.hexdocs.pm/lumis.html) or [Syntect](https://mdex.hexdocs.pm/syntect.html)
- [Code Block Decorators](https://hexdocs.pm/mdex/code_block_decorators-2.html)
- HTML sanitization
- [~MD Sigil](https://hexdocs.pm/mdex/MDEx.Sigil.html) for Markdown, HTML, HEEx, JSON, XML, and Quill Delta
- [`mdex` CLI](https://github.com/leandrocp/mdex_cli) to render Markdown in the terminal or convert it from the shell

## Plugins

- [mdex_gfm](https://hex.pm/packages/mdex_gfm) - Enable [GitHub Flavored Markdown](https://github.github.com/gfm) (GFM)
- [mdex_mermaid](https://hex.pm/packages/mdex_mermaid) - Render [Mermaid](https://mermaid.js.org) diagrams in code blocks
- [mdex_katex](https://hex.pm/packages/mdex_katex) - Render math formulas using [KaTeX](https://katex.org)
- [mdex_video_embed](https://hex.pm/packages/mdex_video_embed) - Privacy-respecting video embeds from code blocks
- [mdex_custom_heading_id](https://hex.pm/packages/mdex_custom_heading_id) - Custom heading IDs for markdown headings
- [mdex_mermex](https://hex.pm/packages/mdex_mermex) - Render [Mermaid](https://mermaid.js.org) diagrams server-side using Mermex (Rust NIF)
- [mdex_multiline_cells](https://hex.pm/packages/mdex_multiline_cells) - Multi-line cells in Markdown tables with inline/block Markdown rendering

## Installation

Add `:mdex` and a parser. mdex_native parses and renders with [comrak](https://crates.io/crates/comrak):

```elixir
def deps do
  [
    {:mdex, "~> 0.16"},
    {:mdex_native, "~> 0.4.1"}
  ]
end
```

Without `config :mdex, parser:`, MDEx uses the parser installed by the application. When both mdex_native and mdex_pure are installed, MDEx uses mdex_native and prints a warning at its first call. With no parser, the first call raises an error that lists both packages. To use another parser, add its package and select it in `config/config.exs`:

```elixir
config :mdex, parser: MyParser
```

Set the key in `config/config.exs` or a file it imports. Function calls and `~MD` sigils use it, and Mix compiles the sigils again when it changes. A key set only in `config/runtime.exs` changes the parser of function calls, but `~MD` sigils compile before Mix reads `config/runtime.exs`, so they use the installed mdex_native or mdex_pure. An application with `~MD` sets the key in `config/config.exs`. When `config/runtime.exs` sets a different value, a release of that application stops at start with Elixir's error that the application `:mdex` has a different value set for key `:parser`. Under `mix run`, `mix phx.server` or `mix test`, the same two files give no error: `~MD` sigils use the value from `config/config.exs`, and function calls use the value from `config/runtime.exs`.

Or use [Igniter](https://hexdocs.pm/igniter):

```sh
mix igniter.install mdex
```

## Usage

#### Convert to HTML
```elixir
iex> MDEx.to_html!("# Hello :smile:", extension: [shortcodes: true])
"<h1>Hello 😄</h1>"
```

#### Syntax Highlighting

Syntax highlight code blocks using either [Lumis](https://mdex.hexdocs.pm/lumis.html) or [Syntect](https://mdex.hexdocs.pm/syntect.html),
for example to use Lumis:

```elixir
def deps do
  [
    {:mdex, "~> 0.16"},
    {:mdex_native, "~> 0.4.1"},
    # one package per language you highlight, or a `lumis_wasm_bundle_*` package
    {:lumis_wasm_elixir, "~> 0.26"}
  ]
end
```

Lumis no longer downloads parsers at runtime, so a language is only highlighted when its
package is a dependency. See the [Lumis languages reference](https://docs.lumis.sh/reference/languages)
for the full catalog and the available bundles.

```elixir
config :mdex_native, syntax_highlighter: :lumis
```

#### GitHub Flavored Markdown (GFM)

_Using the `:html_multi_themes` syntax highlighting formatter is not required but you get light/dark using it._

````elixir
Mix.install(
  [
    {:mdex_gfm, "~> 0.1"},
    {:mdex_native, "~> 0.4.1"},
    {:lumis_wasm_elixir, "~> 0.26"}
  ],
  config: [mdex_native: [syntax_highlighter: :lumis]]
)

markdown = """
- [x] Set up project
- [ ] Write docs

```elixir
spawn(fn -> send(current, {self(), 1 + 2}) end)
```
"""

MDEx.new(
  markdown: markdown,
  syntax_highlight: [
    engine: :lumis,
    opts: [
      formatter: {:html_multi_themes,
        themes: [light: "github_light", dark: "github_dark"],
        default_theme: "light-dark()"}
    ]
  ]
)
|> MDExGFM.attach()
|> MDEx.to_html!()
````

#### Sigils
```elixir
iex> import MDEx.Sigil
iex> ~MD[# Hello :smile:]HTML
"<h1>Hello 😄</h1>"
```

```elixir
iex> import MDEx.Sigil
iex> assigns = %{project: "MDEx"}
iex> ~MD[# {@project}]HEEX
%Phoenix.LiveView.Rendered{...}
```

```elixir
iex> import MDEx.Sigil
iex> ~MD[# Hello :smile:]
#MDEx.Document(3 nodes)<
├── 1 [heading] level: 1, setext: false
│   ├── 2 [text] literal: "Hello "
│   └── 3 [short_code] code: "smile", emoji: "😄"
>
```

#### Streaming

```elixir
iex> ["# Install **MD", "Ex**\n\n`{:mdex,", " \"~> 0.12\"}`\n\n", "Enjoy!"]
...> |> MDEx.stream()
...> |> Enum.map(fn {id, document} -> {id, MDEx.to_html!(document)} end)
[
  {0, "<h1>Install <strong>MD</strong></h1>"},
  {0, "<h1>Install <strong>MDEx</strong></h1>"},
  {1, "<p><code>{:mdex,</code></p>"},
  {1, "<p><code>{:mdex, &quot;~&gt; 0.12&quot;}</code></p>"},
  {2, "<p>Enjoy!</p>"}
]
```

[Streaming guide](https://hexdocs.pm/mdex/streaming.html)

## Examples and Guides

In docs you can find [Livebook examples](https://hexdocs.pm/mdex/gfm.html) covering options and usage, and [Guides](https://hexdocs.pm/mdex/plugins.html) for more info.

## Agent Skills

Install the [mdex](https://github.com/leandrocp/mdex/blob/main/skills/mdex/SKILL.md) skill so coding agents use MDEx correctly:

```sh
npx skills add leandrocp/mdex
```

Writing a plugin or contributing to MDEx? Install the [mdex-write-plugin](https://github.com/leandrocp/mdex/blob/main/skills/mdex-write-plugin/SKILL.md) skill:

```sh
npx skills add leandrocp/mdex --skill mdex-write-plugin
```

The same rules ship in the Hex package as `usage-rules.md` for [usage_rules](https://hex.pm/packages/usage_rules).

## CLI

The [`mdex`](https://github.com/leandrocp/mdex_cli) CLI renders Markdown in the terminal, or converts it to HTML, XML, JSON, CommonMark, Quill Delta or Slack mrkdwn. It is a single binary for macOS and Linux and does not need Elixir:

```sh
curl -fsSL https://mdelixir.dev/install-cli.sh | sh
```

```sh
mdex README.md
mdex --to html --unsafe README.md -o README.html
```

![mdex rendering a Markdown file in the terminal](https://raw.githubusercontent.com/leandrocp/mdex_cli/main/assets/demo.gif)

## Foundation

The library is built on top of:

- [comrak](https://crates.io/crates/comrak) - a fast Rust port of [GitHub's CommonMark parser](https://github.com/github/cmark-gfm)
- [ammonia](https://crates.io/crates/ammonia) for HTML Sanitization
- [lumis](https://crates.io/crates/lumis) for Syntax Highlighting

<!-- MDOC -->

## Used By

- [00](https://github.com/technomancy-dev/00)
- [Algora](https://github.com/algora-io/algora)
- [Arcana](https://github.com/georgeguimaraes/arcana)
- [Ash AI](https://github.com/ash-project/ash_ai)
- [BeaconCMS](https://github.com/BeaconCMS/beacon)
- [BeamLens Web](https://github.com/beamlens/beamlens_web)
- [Bonfire](https://github.com/bonfire-networks/bonfire-app)
- [Canada Navigator](https://github.com/canada-ca/navigator)
- [Conpipe](https://github.com/andyl/conpipe)
- [Exmeralda](https://github.com/bitcrowd/exmeralda)
- [Hexpm](https://github.com/hexpm/hexpm)
- [Jido](https://github.com/agentjido/jido)
- [Loomkin](https://github.com/bleuropa/loomkin)
- [Phoenix SEO](https://github.com/dbernheisel/phoenix_seo)
- [Phoenix Storybook](https://github.com/phenixdigital/phoenix_storybook)
- [Plural Console](https://github.com/pluralsh/console)
- [Prosody](https://github.com/halostatue/prosody)
- [Reposit](https://github.com/reposit-bot/reposit)
- [Sagents Live Debugger](https://github.com/sagents-ai/sagents_live_debugger)
- [Sayfa](https://github.com/furkanural/sayfa)
- [Tableau](https://github.com/elixir-tools/tableau)
- [Teiserver](https://github.com/beyond-all-reason/teiserver)
- [TermUI](https://github.com/pcharbon70/term_ui)
- [Tuist](https://github.com/tuist/tuist)
- [Valentine](https://github.com/maxneuvians/valentine)
- [Wraft](https://github.com/wraft/wraft)
- And [more...](https://github.com/search?q=lang%3Aelixir+%3Amdex&type=code)

_Are you using MDEx and want to list your project here? Please send a PR!_

## Sponsors

💜 **Support MDEx Development**

If you or your company find MDEx useful, please consider sponsoring its development.

➡️ **[GitHub Sponsors](https://github.com/sponsors/leandrocp)**

Your support helps maintain and improve MDEx for the entire Elixir community!

**Current and previous sponsors**

<a href="https://dockyard.com" target="_blank"><img src="assets/images/dockyard_logo.svg" width="200" alt="DockYard" /></a>

## Motivation

MDEx was born out of the necessity of parsing CommonMark files, to parse hundreds of files quickly, and to be easily extensible by consumers of the library.

- [earmark](https://hex.pm/packages/earmark) is extensible but [can't parse](https://github.com/RobertDober/earmark_parser/issues/126) all kinds of documents and is slow to convert hundreds of markdowns.
- [md](https://hex.pm/packages/md) is very extensible but the doc says "If one needs to perfectly parse the common markdown, Md is probably not the correct choice" and CommonMark was a requirement to parse many existing files.
- [markdown](https://hex.pm/packages/markdown) is not precompiled and has not received updates in a while.
- [cmark](https://hex.pm/packages/cmark) is a fast CommonMark parser but it requires compiling the C library, is hard to extend, and was archived on Apr 2024.

## Comparison

|Feature|MDEx|mdex_native|Earmark|md|cmark|erlang-markdown|
| --- | --- | --- | --- | --- | --- | --- |
|Active|✅|✅|⚠️⁵|✅|❌|✅|
|Pure Elixir|⚠️⁶|❌|✅|✅|❌|✅|
|Extensible|✅|❌|✅|✅|❌|⚠️⁹|
|Syntax Highlighting|✅|✅|❌|❌|❌|❌|
|Code Block Decorators|✅|❌|❌|❌|❌|❌|
|Streaming (fragments)|✅|❌|❌|❌|❌|❌|
|Phoenix HEEx components|✅|❌|❌|❌|❌|❌|
|CLI|✅|❌|✅|✅|❌|❌|
|MDX (JS)|❌|❌|❌|❌|❌|✅|
|Kramdown attributes|❌|❌|✅⁸|❌|❌|❌|
|EEx support|✅|❌|✅|❌|❌|❌|
|Custom syntax DSL|❌|❌|❌|✅|❌|❌|
|AST|✅|✅|✅|✅|❌|✅|
|AST to Markdown|✅|✅|⚠️⁷|❌|❌|❌|
|To HTML|✅|✅|✅|✅|✅|✅|
|To JSON|✅|❌|❌|❌|❌|❌|
|To XML|✅|✅|❌|❌|✅|❌|
|To Manpage|❌|❌|❌|❌|✅|❌|
|To LaTeX|❌|❌|❌|❌|✅|❌|
|To Quill Delta|✅|❌|❌|❌|❌|❌|
|To Slack|✅|❌|❌|❌|❌|❌|
|Emoji|✅|✅|❌|❌|❌|❌|
|GFM²|✅|✅|✅|❌|❌|✅|
|GLFM³|✅|✅|❌|❌|❌|❌|
|Discord⁴|⚠️¹|⚠️¹|❌|❌|❌|❌|

1. Partial support
2. GitHub Flavored Markdown
3. GitLab Flavored Markdown
4. Discord Flavored Markdown
5. Earmark is currently marked as retired
6. MDEx is Elixir and parses with the parser installed by the application. [mdex_native](https://hex.pm/packages/mdex_native) uses Rustler
7. Possible with [earmark_reversal](https://hex.pm/packages/earmark_reversal)
8. EarmarkParser supports Kramdown-style attributes
9. No custom plugin API

## Benchmark

The [benchmark](benchmarks/benchmark.exs) compares MDEx, its parsers and the other Elixir and Erlang Markdown libraries. [RESULTS.md](benchmarks/RESULTS.md) has every library, input and operation. Median time per call, run on 2026-12-17 on an Intel Xeon @ 2.60GHz with 2 logical CPUs, Elixir 1.18.3 and Erlang/OTP 27:

| Operation | Input | mdex_native | mdex_pure | mdex_pure / mdex_native | MDEx / mdex_native |
|---|---|---:|---:|---:|---:|
| Markdown → HTML, defaults | small (540 B) | 14 µs | 201 µs | 14x | 1.13x |
| | medium (13 KB) | 145 µs | 3.04 ms | 21x | 1.05x |
| | large (204 KB) | 3.72 ms | 50.5 ms | 14x | 1.01x |
| Markdown → HTML, GFM options | small | 19 µs | 262 µs | 14x | 1.47x |
| | medium | 278 µs | 4.29 ms | 15x | 1.05x |
| | large | 4.40 ms | 61.3 ms | 14x | 1.02x |
| Markdown → AST | small | 53 µs | 140 µs | 2.6x | 1.03x |
| | medium | 310 µs | 2.05 ms | 6.6x | 1.02x |
| | large | 4.16 ms | 42.4 ms | 10x | 1.00x |
| AST → HTML | small | 56 µs | 54 µs | 1.0x | 1.03x |
| | medium | 326 µs | 524 µs | 1.6x | 1.00x |
| | large | 4.57 ms | 11.7 ms | 2.6x | 1.00x |

Each library runs in its own BEAM, so ratios between libraries on small inputs move with the load on the machine. MDEx calls mdex_native, so the last column times MDEx against the mdex_native call of the same row, alternating call by call in one BEAM. On the large input MDEx adds 2% or less. On the small input it adds 3% to the AST rows, and 13% with defaults, because MDEx passes mdex_native its full options while `MDExNative.markdown_to_html(md)` passes none. With GFM options as a keyword list, MDEx adds about 8 µs on the small input: about 4 µs for `MDEx.new/1` and about 4 µs to convert the options for the parser on every call.

When the same options convert many documents, validate them once and reuse the result. With MDEx, building the document once saves about 4 µs per call on the small input, about 13% of the call. A parser saves about 1 to 2 µs per call, and on larger inputs the difference is lost in the conversion. [RESULTS.md](benchmarks/RESULTS.md) has the paired timings.

```elixir
gfm = [extension: [table: true, strikethrough: true], render: [unsafe: true]]

# MDEx: build the document with its options once, then put each Markdown into it
document = MDEx.new(gfm)
document |> MDEx.Document.put_markdown(markdown) |> MDEx.to_html()

# A parser directly: validate_options!/1 returns options it doesn't check again
options = MDExNative.validate_options!(gfm)
MDExNative.markdown_to_html(markdown, options)
```

The most performance gain is using the `~MD` sigil to compile the Markdown instead of parsing it at runtime,
prefer using it when possible.

To finish, a friendly reminder that all libs have their own strengths and trade-offs so use the one that better suits your needs.

## Acknowledgements

- [comrak](https://crates.io/crates/comrak) crate for all the heavy work on parsing Markdown and rendering HTML
- [Floki](https://hex.pm/packages/floki) for the AST
- [Req](https://hex.pm/packages/req) for the pipeline API
- Logo based on [markdown-mark](https://github.com/dcurtis/markdown-mark)
