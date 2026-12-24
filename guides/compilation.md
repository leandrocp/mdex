### Precompiled binaries

`:mdex_native` downloads a precompiled NIF for these targets, so Rust is not needed:

- `aarch64-apple-darwin`
- `aarch64-unknown-linux-gnu`
- `aarch64-unknown-linux-musl`
- `arm-unknown-linux-gnueabihf`
- `riscv64gc-unknown-linux-gnu`
- `x86_64-apple-darwin`
- `x86_64-pc-windows-gnu`
- `x86_64-pc-windows-msvc`
- `x86_64-unknown-freebsd`
- `x86_64-unknown-linux-gnu`
- `x86_64-unknown-linux-musl`

The `x86_64` and `aarch64` Linux binaries need glibc 2.28 or newer. On older systems, compile manually.

For CPUs without modern features, use the legacy binaries:

```elixir
config :mdex_native, use_legacy_artifacts: true
```

### Compile manually

Install [Rust](https://www.rust-lang.org/tools/install) and a C compiler, such as `build-essential` on Ubuntu, and add `:rustler` to your deps:

```elixir
{:rustler, ">= 0.0.0", optional: true}
```

Then run:

```sh
export MDEX_NATIVE_BUILD=1
mix deps.get
mix compile
```

### Syntax highlighting

`:mdex_native` has no syntax highlighter by default. Pick one before dependencies compile:

```elixir
config :mdex_native, syntax_highlighter: :lumis
```

Or `:syntect`. `engine: :makeup` needs neither, only the `:makeup` package and [its lexers](https://mdex.hexdocs.pm/makeup.html).

With `:mdex_pure` 0.1.3 and later, add `{:lumis, "~> 0.10"}` to your deps instead of this config. It doesn't support Syntect.

Then pass `:syntax_highlight` options to highlight a render. With `syntax_highlight: nil`, code blocks keep their language class and are not highlighted.

Lumis loads each language from its own [`lumis_wasm_*`](https://hex.pm/packages?search=lumis_wasm_) package, and a language without its package renders as plain text:

```elixir
{:lumis_wasm_elixir, "~> 0.26"},
{:lumis_wasm_rust, "~> 0.26"}
```

Also install the languages a document injects, such as `css` and `javascript` for HTML and `comment` for Elixir, or a bundle such as `{:lumis_wasm_bundle_web, "~> 0.1"}`. The [language catalog](https://docs.lumis.sh/reference/languages) lists every package.

Languages compile on first use and are cached on disk. When the project depends on `:lumis`, the cache is in `config :lumis, :data_dir`, then `LUMIS_DATA_DIR`, then the `priv` of `:lumis`; otherwise it is in the `priv` of `:mdex_native`. Set `LUMIS_DATA_DIR` to keep the cache across deploys.

### Libraries that use `~MD`

`~MD` parses when its module compiles, so a library that uses it lists both parsers as optional dependencies. The parser of the application then compiles first:

```elixir
def deps do
  [
    {:mdex, "~> 0.16"},
    {:mdex_native, "~> 0.5", optional: true},
    {:mdex_pure, "~> 0.1", optional: true}
  ]
end
```

With a third-party parser, the library lists that parser as an optional dependency too.

Set `config :mdex, parser:` in `config/config.exs`. `~MD` compiles before Mix reads `config/runtime.exs`, so a key set only there changes function calls and not sigils.

Mix compiles every `~MD` again, in the application and its libraries, when `config :mdex, parser:` changes or `mix deps.update` changes the parser. After replacing one parser package with another, run `mix deps.clean --unused`. One case needs a forced compile: an application without the key that adds mdex_native next to mdex_pure. Calls move to mdex_native, and sigils keep the output of mdex_pure. Set the key, or run `mix compile --force` and `mix deps.compile my_library --force`.
