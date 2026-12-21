# MDEx Agent Guidelines

- Use Elixir's standard library first, then Erlang/OTP. Write custom code only as a last resort.
- `MDEx.Parser`, the node structs, the exceptions and `priv/options.exs` live in the `mdex_core` dependency (https://github.com/leandrocp/mdex_core). Change them there.
- `priv/options.exs` of `mdex_core` is the contract for the comrak options (`extension`, `parse`, `render`, `budget`): each option's type, default and description. `lib/mdex/document.ex` builds its schema and docs from it, and every parser builds its `Options` module from it.
- MDEx calls the parser set by `config :mdex, parser:`, else the installed mdex_native or mdex_pure, only at runtime: `validate_options/1` returns the parser's `%Options{}` struct, which MDEx passes to the other callbacks. Never call the parser in a module body.
- A deprecated function says so only through `@deprecated "Use X instead."` on the function, so every caller gets a compile warning. Never write a deprecation note for a function in a `@moduledoc`, a `@doc`, a `@typedoc` or the README. Only a whole deprecated module keeps `@moduledoc deprecated:`, because Elixir has no `@deprecated` for modules.
- Each test checks one behaviour, and its name says that behaviour. Never put several scenarios in one test.
- A release pull request, such as the one `leandrocp/github-actions/elixir-release` opens, ends its description with `Diff: [vPREV...SHA](https://github.com/OWNER/REPO/compare/vPREV...SHA)`, a compare link from the previous release tag to the head commit of the release pull request. The release action writes that line on every run; never remove it.
- `mix test` runs the suite on mdex_native. `MDEX_PARSER=pure mix test` runs it on mdex_pure in the same `_build/test`; `config/runtime.exs` reads `MDEX_PARSER` only in the `:test` env. `MDEX_PURE_PATH` and `MDEX_NATIVE_PATH` point the suite at local mdex_pure and mdex_native checkouts.
- Call functions directly, in a pipe when it reads better, as in `markdown |> MDExNative.parse_document(options) |> comrak_result()`. Never dispatch on an atom that names the function, as in `apply(parser, :to_html, args)` or `call(:parse_document, input, options)`.
