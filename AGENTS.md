# MDEx Agent Guidelines

- Use Elixir's standard library first, then Erlang/OTP. Write custom code only as a last resort.
- A release pull request, such as the one `leandrocp/github-actions/elixir-release` opens, ends its description with `Diff: [vPREV...SHA](https://github.com/OWNER/REPO/compare/vPREV...SHA)`, a compare link from the previous release tag to the head commit of the release pull request. The release action writes that line on every run; never remove it.
