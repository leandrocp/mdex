# MDEx Agent Guidelines

- Use Elixir's standard library first, then Erlang/OTP. Write custom code only as a last resort.
- `MDEx.Parser`, the node structs, the exceptions and `priv/options.exs` live in the `mdex_core` dependency (https://github.com/leandrocp/mdex_core). Change them there.
- `priv/options.exs` of `mdex_core` is the contract for the comrak options (`extension`, `parse`, `render`, `budget`): each option's type, default and description. `lib/mdex/document.ex` builds its schema and docs from it, and every parser builds its `Options` module from it.
- MDEx calls the parser set by `config :mdex, parser:`, else the installed mdex_native or mdex_pure, only at runtime: `validate_options/1` returns the parser's `%Options{}` struct, which MDEx passes to the other callbacks. Never call the parser in a module body.
- `mix test` runs the suite on mdex_native. `MDEX_PARSER=pure mix test` runs it on mdex_pure in the same `_build/test`; `config/runtime.exs` reads `MDEX_PARSER` only in the `:test` env. `MDEX_PURE_PATH` and `MDEX_NATIVE_PATH` point the suite at local mdex_pure and mdex_native checkouts.
