# MDEx Agent Guidelines

- Use Elixir's standard library first, then Erlang/OTP. Write custom code only as a last resort.
- A deprecated function says so only through `@deprecated "Use X instead."` on the function, so every caller gets a compile warning. Never write a deprecation note for a function in a `@moduledoc`, a `@doc`, a `@typedoc` or the README. Only a whole deprecated module keeps `@moduledoc deprecated:`, because Elixir has no `@deprecated` for modules.
- Each test checks one behaviour, and its name says that behaviour. Never put several scenarios in one test.
- A release pull request, such as the one `leandrocp/github-actions/elixir-release` opens, ends its description with `Diff: [vPREV...SHA](https://github.com/OWNER/REPO/compare/vPREV...SHA)`, a compare link from the previous release tag to the head commit of the release pull request. The release action writes that line on every run; never remove it.
