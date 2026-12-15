# MDEx Agent Guidelines

- Use Elixir's standard library first, then Erlang/OTP. Write custom code only as a last resort.
- `priv/options.exs` is the contract for the comrak options (`extension`, `parse`, `render`, `budget`): each option's type, default and description. Add or change an option there. `lib/mdex/document.ex` builds its schema and docs from it.
- Every parser package builds its `Options` module from a copy of that file. MDEx validates with `validate/1` of `MDEx.Parser.adapter().options_module()` and passes the `%Options{}` struct it returns to the parser.
- After changing the file, update the copy in every parser package before releasing MDEx.
- Name a parser package other than mdex_native only where the code needs it: `lib/mdex/parser.ex`, its adapter in `lib/mdex/parser/`, `mix.exs` and `config/config.exs`. Everywhere else, such as docs, guides, the changelog and comments in other files, write "parser package".
