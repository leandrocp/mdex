### Pre-compilation

When the application installs `:mdex_native`, MDEx uses it for its Rust-backed Markdown parser, HTML sanitizer, and syntax highlighter. Precompiled binaries are available for these targets, so Rust is not required in the common case:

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

**Note:** The pre-compiled binaries for Linux are compiled using Ubuntu 22 on libc 2.35, which requires minimum Ubuntu 22, Debian Bookworm or a system with a compatible libc version. For older Linux systems, you'll need to compile manually.

### Compile manually

If you need to compile the native dependency yourself:

1. [Install Rust](https://www.rust-lang.org/tools/install)

2. Install a C compiler or build packages

It depends on your OS, for example in Ubuntu you can install the `build-essential` package.

3. Run:

```sh
export MDEX_NATIVE_BUILD=1
mix deps.get
mix compile
```

To enable syntax highlighting with Lumis, add a parser package for each language you
highlight to your deps:

```elixir
{:lumis_wasm_elixir, "~> 0.26"},
{:lumis_wasm_rust, "~> 0.26"}
```

Then configure `:mdex_native` before compiling dependencies:

```elixir
config :mdex_native, syntax_highlighter: :lumis
```

### Parsers are dependencies

Since Lumis v0.9 a parser is a WebAssembly module published as its own
[`lumis_wasm_*`](https://hex.pm/packages?search=lumis_wasm_) package. Nothing is compiled
into the NIF and nothing is downloaded at runtime, so a language you haven't installed
renders as plain text.

Documents inject languages too: HTML reaches `css` and `javascript`, Elixir reaches
`comment`. Install those as well. A bundle covers a set at once:

```elixir
{:lumis_wasm_bundle_web, "~> 0.1"}
```

The [language catalog](https://docs.lumis.sh/reference/languages) lists every package name.

Parsers compile on first use, and the compiled modules are cached on disk, so a restart
doesn't compile them again. The cache is where the `:lumis` package keeps its own when
your project also depends on it: `config :lumis, :data_dir`, then `LUMIS_DATA_DIR`, then
its `priv`. Without `:lumis` it is in `:mdex_native`'s `priv`. Set `LUMIS_DATA_DIR` to keep
it on a volume that survives deploys.

To use Syntect instead:

```elixir
config :mdex_native, syntax_highlighter: :syntect
```

Disable with `nil` to download a minimal NIF without any syntax highlighter:


```elixir
config :mdex_native, syntax_highlighter: nil
```

Syntax highlighting is disabled by default in MDEx. Even after compiling `:mdex_native` with Lumis or Syntect, pass `:syntax_highlight` options to enable highlighting for a render.

With `syntax_highlight: nil`, MDEx still adds the language class for code blocks but does not syntax highlight them.

### Legacy CPUs

Modern CPU features are enabled by default in `:mdex_native`. If your environment has an older CPU,
you can use legacy artifacts by adding the following configuration to your `config.exs`:

```elixir
config :mdex_native, use_legacy_artifacts: true
```

### Libraries that use `~MD`

A `~MD` sigil parses its Markdown when its module compiles, so a parser must be loaded then. A library that uses `~MD` lists both parsers as optional dependencies in its own `mix.exs`, so the parser of the application compiles before the library:

```elixir
def deps do
  [
    {:mdex, "~> 0.16"},
    {:mdex_native, "~> 0.4.1", optional: true},
    {:mdex_pure, "~> 0.1.0", optional: true}
  ]
end
```

With a third-party parser, the application sets `config :mdex, parser: MyParser`, and the library lists that parser as an optional dependency too, so `mix deps.compile my_library --force` finds it.

Set the key in `config/config.exs` or a file it imports. Function calls and `~MD` sigils use it, and Mix compiles the sigils again when it changes. A key set only in `config/runtime.exs` changes the parser of function calls, but `~MD` sigils compile before Mix reads `config/runtime.exs`, so they use the installed mdex_native or mdex_pure. An application with `~MD` sets the key in `config/config.exs`. When `config/runtime.exs` sets a different value, a release of that application stops at start with Elixir's error that the application `:mdex` has a different value set for key `:parser`. Under `mix run`, `mix phx.server` or `mix test`, the same two files give no error: `~MD` sigils use the value from `config/config.exs`, and function calls use the value from `config/runtime.exs`.

A sigil keeps the output of the parser in its compiled module. Mix compiles every `~MD` sigil again, in the application and in its libraries, when `config :mdex, parser:` changes and when `mix deps.update` changes any module of the parser. When the application replaces one parser package with another, run `mix deps.clean --unused`: it removes the old package from `_build`, and Mix then compiles the sigils of the application and of its libraries again. One change needs a forced compile: an application without the key that adds a second first-party parser, such as mdex_native next to mdex_pure. Calls move to mdex_native, and its sigils keep the output of mdex_pure. Set the key, which compiles them again, or run `mix compile --force` and `mix deps.compile my_library --force` for each library that uses `~MD`.
