# MDEx Agent Guidelines

- Use Elixir's standard library first, then Erlang/OTP. Write custom code only as a last resort.
- `MDEx.Parser`, the node structs, the exceptions and `priv/options.exs` live in the `mdex_core` dependency (https://github.com/leandrocp/mdex_core). Change them there.
- `priv/options.exs` of `mdex_core` is the contract for the comrak options (`extension`, `parse`, `render`, `budget`): each option's type, default and description. `lib/mdex/document.ex` builds its schema and docs from it, and every parser builds its `Options` module from it.
- MDEx calls the parser set by `config :mdex, parser:`, else the installed mdex_native or mdex_pure, only at runtime: `validate_options/1` returns the parser's `%Options{}` struct, which MDEx passes to the other callbacks. Never call the parser in a module body.
- Call functions directly, in a pipe when it reads better, as in `markdown |> MDExNative.parse_document(options) |> comrak_result()`. Never dispatch on an atom that names the function, as in `apply(parser, :to_html, args)` or `call(:parse_document, input, options)`.
