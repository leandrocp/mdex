# Changelog

## [0.16.0](https://github.com/leandrocp/mdex/compare/v0.15.4...v0.16.0) (2026-12-24)

### Breaking Changes

- Require Elixir 1.16 in [\#560](https://github.com/leandrocp/mdex/pull/560)
- Take nodes and exceptions from mdex_core in [\#534](https://github.com/leandrocp/mdex/pull/534). To migrate, match on the `:reason` of `MDEx.InvalidInputError` instead of comparing `:found` with the input.
- Call the parser through `MDEx.Parser` and take the comrak and sanitize options from mdex_core in [\#576](https://github.com/leandrocp/mdex/pull/576). To migrate, add `{:mdex_native, "~> 0.5"}` or `{:mdex_pure, "~> 0.1"}`, match on the `MDEx` exceptions instead of the `MDExNative` ones, match on `key` instead of `keys_path`, and follow the error message for sanitize options that ammonia cannot combine.
- Return bad options and sources as errors in [\#577](https://github.com/leandrocp/mdex/pull/577). To migrate, match on `{:error, %NimbleOptions.ValidationError{}}`, rescue `NimbleOptions.ValidationError` instead of `ArgumentError`, and leave `escape:` out of `MDEx.safe_html/2` for the defaults.
- `sanitize: nil` turns off the `MDEx.safe_html/2` sanitizer, as in `to_html/2`, in [\#602](https://github.com/leandrocp/mdex/pull/602). To migrate, leave `sanitize:` out for the default sanitize options.

### Features

- Highlight code with makeup through `syntax_highlight: [engine: :makeup]`. Add `{:makeup, "~> 1.2"}` and a lexer package per language, such as `{:makeup_elixir, "~> 1.0"}`, and the CSS of `Makeup.stylesheet/2` to the page.
- Recompile modules that render `~MD` at compile time when the parser changes in [\#589](https://github.com/leandrocp/mdex/pull/589)
- Renderers accept MDEx.Root maps in [\#578](https://github.com/leandrocp/mdex/pull/578)
- Accept an `MDEx.Options` struct in `parse_document/2`, `to_html/2`, `to_xml/2` and `to_markdown/2` in [\#591](https://github.com/leandrocp/mdex/pull/591)

### Bug Fixes

- With `config :mdex, inspect_format: :struct`, `inspect/1` of a `MDEx.Document` prints the struct on the first call too, where it printed `#Inspect.Error<...>` until `Inspect.Map` was loaded, as under `mix run`, `iex -S mix` and `mix test`.
- Keep the root position in sourcepos in [\#580](https://github.com/leandrocp/mdex/pull/580)
- Return DecodeError from to_json and to_slack in [\#581](https://github.com/leandrocp/mdex/pull/581)
- Run plugin steps once in each renderer in [\#582](https://github.com/leandrocp/mdex/pull/582)
- Take invalid UTF-8 in anchorize/1 and dangerous_url?/1 in [\#583](https://github.com/leandrocp/mdex/pull/583)
- Raise plugin halt errors in MDEx.stream/2 in [\#584](https://github.com/leandrocp/mdex/pull/584)
- Keep struct options in documents that parse_document/2 parses in [\#595](https://github.com/leandrocp/mdex/pull/595)

### Code Refactoring

- Use `MDEx.Fragment` for lone nodes in [\#579](https://github.com/leandrocp/mdex/pull/579)

### Documentation

- Install a parser next to mdex in [\#587](https://github.com/leandrocp/mdex/pull/587)
- Correct the glibc floor and install a parser with Igniter in [\#592](https://github.com/leandrocp/mdex/pull/592)
- Say that an MDEx.Options struct replaces a document's options in [\#594](https://github.com/leandrocp/mdex/pull/594)
- Say which sanitizer each parser runs in [\#608](https://github.com/leandrocp/mdex/pull/608)
- Mark mdex_pure syntax highlighting in the README comparison in [\#610](https://github.com/leandrocp/mdex/pull/610)

### Features

- Call the parser through MDEx.Parser
- Call the parser through MDEx.Parser in [\#576](https://github.com/leandrocp/mdex/pull/576)
- Recompile ~MD modules when the parser changes
- Recompile ~MD modules when the parser changes in [\#589](https://github.com/leandrocp/mdex/pull/589)
- Return bad options and sources as errors
- Return bad options and sources as errors in [\#577](https://github.com/leandrocp/mdex/pull/577)
- Render the document map a parser returns
- To_html/2 and the other renderers accept MDEx.Root maps in [\#578](https://github.com/leandrocp/mdex/pull/578)
- Parse_document, to_html, to_xml and to_markdown accept MDEx.Options
- MDEx accepts an MDEx.Options struct in [\#591](https://github.com/leandrocp/mdex/pull/591)
- Add the :makeup syntax highlight engine in [\#600](https://github.com/leandrocp/mdex/pull/600)

### Bug Fixes

- Keep the input in InvalidInputError :found for :invalid_type
- Print documents on their first inspect in [\#564](https://github.com/leandrocp/mdex/pull/564)
- Accept a sanitize update that is valid with the stored options
- Keep main's handling of unknown safe_html/2 options
- Keep the root position in sourcepos
- Keep the root position in sourcepos in [\#580](https://github.com/leandrocp/mdex/pull/580)
- DecodeError from to_json and to_slack
- DecodeError from to_json and to_slack in [\#581](https://github.com/leandrocp/mdex/pull/581)
- Run plugin steps once in each renderer
- Run plugin steps once in each renderer in [\#582](https://github.com/leandrocp/mdex/pull/582)
- Invalid UTF-8 in anchorize, dangerous_url?
- Invalid UTF-8 in anchorize, dangerous_url? in [\#583](https://github.com/leandrocp/mdex/pull/583)
- Raise plugin halt errors in MDEx.stream/2
- Raise plugin halt errors in MDEx.stream/2 in [\#584](https://github.com/leandrocp/mdex/pull/584)
- Keep struct options in parsed documents
- Write struct sanitize and syntax_highlight as keyword lists
- Keep struct options in parsed documents in [\#595](https://github.com/leandrocp/mdex/pull/595)
- Safe_html/2 sanitizes only when given sanitize:
- Keep the safe_html/2 default and read sanitize: nil as off
- Read safe_html/2 sanitize: nil as off in [\#602](https://github.com/leandrocp/mdex/pull/602)

### Code Refactoring

- Take nodes and exceptions from mdex_core
- Take nodes and exceptions from mdex_core in [\#534](https://github.com/leandrocp/mdex/pull/534)
- Use MDEx.Fragment for lone nodes
- Use MDEx.Fragment for lone nodes in [\#579](https://github.com/leandrocp/mdex/pull/579)
- Bind the codefence document inside the with body

### Documentation

- One short changelog line for #560, #534
- Deprecate functions only with @deprecated
- One behaviour per test
- Release pull requests end with the release diff
- Release pull requests end with the release diff in [\#570](https://github.com/leandrocp/mdex/pull/570)
- Changelog line for #576
- Changelog line for #589
- Changelog line for #577
- Changelog line for #578
- Changelog line for #579
- Changelog line for #580
- Changelog line for #581
- Changelog line for #582
- Changelog line for #583
- Changelog line for #584
- Install a parser next to mdex
- Changelog line for #587
- Shorter installation and compilation guides
- {:mdex_pure, "~\> 0.1"} in the install examples
- Link mdex_native and mdex_pure in the README installation
- Install a parser next to mdex in [\#587](https://github.com/leandrocp/mdex/pull/587)
- Glibc 2.28 and installing a parser with Igniter
- Changelog line for #592
- Glibc 2.28 and Igniter with a parser in [\#592](https://github.com/leandrocp/mdex/pull/592)
- Changelog line for #591
- Shorter MDEx.Options paragraph in to_html/2
- Changelog line for #595
- Struct options replace a document's options
- Struct options are not used to render a document's own options
- Struct options replace document options in [\#594](https://github.com/leandrocp/mdex/pull/594)
- **Breaking:** Changelog for 0.16.0
- Changelog for 0.16.0 in [\#596](https://github.com/leandrocp/mdex/pull/596)
- Add mdex_pure to the README comparison
- Note what mdex_pure doesn't support in the comparison
- Add mdex_pure to the README comparison in [\#597](https://github.com/leandrocp/mdex/pull/597)
- Show only the small Markdown to HTML benchmark
- Drop the README columns sentence from the benchmark
- Show only the small HTML benchmark in [\#598](https://github.com/leandrocp/mdex/pull/598)
- Drop the changelog line for the Hex switch
- Changelog line for #602
- Say which sanitizer each parser runs
- Changelog line for #608
- Say how each function reports an unsupported rewrite
- Name the first mdex_pure release that sanitizes
- Say which sanitizer each parser runs in [\#608](https://github.com/leandrocp/mdex/pull/608)
- Mark mdex_pure syntax highlighting in the README comparison in [\#610](https://github.com/leandrocp/mdex/pull/610)

### Dependencies

- Update mdex_native to 0.5.0 in [\#615](https://github.com/leandrocp/mdex/pull/615)

### Other Changes

- Require Elixir 1.16 in [\#560](https://github.com/leandrocp/mdex/pull/560)
- Merge branch 'main' into core-nodes

# Conflicts:

# CHANGELOG.md

# mix.exs

- Merge branch 'main' into core-nodes

# Conflicts:

# CHANGELOG.md

- Merge branch 'main' into core-nodes

# Conflicts:

# AGENTS.md

- Hand-built documents can return DecodeError in [\#585](https://github.com/leandrocp/mdex/pull/585)
- Run the suite on mdex_pure in [\#586](https://github.com/leandrocp/mdex/pull/586)
- :document warnings and a to_slack map test in [\#593](https://github.com/leandrocp/mdex/pull/593)
- Merge remote-tracking branch 'origin/mdex-options-struct' into rb-13-bench
- Merge remote-tracking branches 'origin/main' and 'origin/mdex-options-struct' into rb-13-bench
- Merge remote-tracking branch 'origin/main' into rb-13-bench
- Benchmark MDEx on both parsers in [\#588](https://github.com/leandrocp/mdex/pull/588)
- Take mdex_core and mdex_pure from Hex in [\#599](https://github.com/leandrocp/mdex/pull/599)
- Lock mdex_native main and mdex_pure 0.1.1 in [\#606](https://github.com/leandrocp/mdex/pull/606)
- Run sanitize tests on mdex_pure in [\#607](https://github.com/leandrocp/mdex/pull/607)
- Lock mdex_core 0.2.1, mdex_pure 0.1.2 and mdex_native main in [\#609](https://github.com/leandrocp/mdex/pull/609)
- Lock mdex_native 7ba3f1f in [\#614](https://github.com/leandrocp/mdex/pull/614)

## [0.15.4](https://github.com/leandrocp/mdex/compare/v0.15.3...v0.15.4) (2026-12-22)

### Bug Fixes

- Require mdex_native 0.4.1 in [\#603](https://github.com/leandrocp/mdex/pull/603)

## [0.15.3](https://github.com/leandrocp/mdex/compare/v0.15.2...v0.15.3) (2026-12-19)

### Breaking Changes

- Options that mdex_native rejects, such as a negative `width`, now return `{:error, %NimbleOptions.ValidationError{}}` instead of raising `ArgumentError`, and bang functions raise it. To migrate, fix the option based on the error message.

### Bug Fixes

- Keep an empty block quote with greentext in to_markdown in [\#522](https://github.com/leandrocp/mdex/pull/522)
- Require mdex_native 0.4.0 in [\#538](https://github.com/leandrocp/mdex/pull/538)

## [0.15.2](https://github.com/leandrocp/mdex/compare/v0.15.1...v0.15.2) (2026-12-13)
 
### Features

- Add parse leave_link_reference_definitions option in [\#509](https://github.com/leandrocp/mdex/pull/509)
- Add render grid_table_width_unit option in [\#518](https://github.com/leandrocp/mdex/pull/518)

### Bug Fixes

- Run no steps on an already halted document in [\#508](https://github.com/leandrocp/mdex/pull/508)
- Return an error for valid JSON that is not a document in [\#511](https://github.com/leandrocp/mdex/pull/511)
- Hold back a trailing \< in to_xml with auto_close in [\#512](https://github.com/leandrocp/mdex/pull/512)
- Keep trailing Unicode whitespace in rendered output in [\#513](https://github.com/leandrocp/mdex/pull/513)
- Return errors for invalid input in [\#514](https://github.com/leandrocp/mdex/pull/514)
- Expose and default :filter_style_properties in sanitize options by @rubas in [\#516](https://github.com/leandrocp/mdex/pull/516). Pass `filter_style_properties: nil` for the previous behavior.

### Documentation

- Add the mdex CLI to the README
- Add CLI to the README comparison table
- Add AGENTS.md rule to prefer stdlib and OTP functions in [\#519](https://github.com/leandrocp/mdex/pull/519)

### Dependencies

- Update mdex_native to 0.3.8 in [\#521](https://github.com/leandrocp/mdex/pull/521)

## [0.15.1](https://github.com/leandrocp/mdex/compare/v0.15.0...v0.15.1) (2026-12-04)

### Features

- Render the Lumis `:header` option around each code block, as `Lumis.highlight!/2` does, in [\#498](https://github.com/leandrocp/mdex/pull/498)

### Bug Fixes

- Write collected nodes with the document's extensions in [\#503](https://github.com/leandrocp/mdex/pull/503)
- Keep footnotes collected separately from their definitions in [\#504](https://github.com/leandrocp/mdex/pull/504)

### Compatibility

- Requires mdex_native 0.3.6 (Comrak 1.3, lumis-core 6.5.0) in [\#506](https://github.com/leandrocp/mdex/pull/506):
  - Comrak 1.3 fixes [GHSA-4ph3-gfgp-5p93](https://github.com/kivikakk/comrak/security/advisories/GHSA-4ph3-gfgp-5p93) and [GHSA-3cq8-vvcj-gq29](https://github.com/kivikakk/comrak/security/advisories/GHSA-3cq8-vvcj-gq29). See the [Comrak changelog](https://github.com/kivikakk/comrak/blob/main/CHANGELOG.md).
  - lumis-core parses code block decorators; a malformed decorator now drops only itself.

### Documentation

- Describe how code block decorators are read in [\#485](https://github.com/leandrocp/mdex/pull/485)

## [0.15.0](https://github.com/leandrocp/mdex/compare/v0.14.9...v0.15.0) (2026-11-30)

### Features

- **Breaking:** Remove the deprecated ~m sigil in [\#496](https://github.com/leandrocp/mdex/pull/496)

### Bug Fixes

- **fragment_parser:** Faster auto-close on long inputs in [\#499](https://github.com/leandrocp/mdex/pull/499)
- **delta:** Normalize URLs and speed up nested block quotes in [\#501](https://github.com/leandrocp/mdex/pull/501)
- **slack:** Escape code blocks, mention-like links, and nested quotes in [\#500](https://github.com/leandrocp/mdex/pull/500)

### Documentation

- Clarify how documents and HEEx templates handle content in [\#494](https://github.com/leandrocp/mdex/pull/494)

## [0.14.9](https://github.com/leandrocp/mdex/compare/v0.14.8...v0.14.9) (2026-11-25)

### Features

- Support Comrak 1.2 through mdex_native:
  - `extension: [grid_table: true]` parses Pandoc-style grid tables into `MDEx.GridTable`, `MDEx.GridTableRow`, `MDEx.GridTableCell`, and `MDEx.GridTableColumn`, whose cells hold blocks and span columns and rows. `render: [grid_table_widths: true]` writes a `<colgroup>` with the column widths.
  - `extension: [math_dollars: true, math_dollars_block: true]` parses lines between `$$` fences as `MDEx.MathBlock`.
  - `extension: [ofm_block_ids: true]` parses a trailing `^name` as `MDEx.BlockId`; HTML renders it as `id="^name"` on its block.
  - `render: [unsafe: true, attributes: true]` renders parsed attributes on headings, code blocks, and code spans, not only links and images.
- The new nodes survive traversal, native conversion, JSON, XML, and Markdown. Slack and Delta omit block IDs, render math blocks as display math, and flatten grid table cells.

### Compatibility

- Requires mdex_native 0.3.4, which upgrades Comrak to 1.2. See the [Comrak changelog](https://github.com/kivikakk/comrak/blob/main/CHANGELOG.md) for parsing changes and other details in Comrak 1.x.

### Documentation

- Add front matter example in [\#492](https://github.com/leandrocp/mdex/pull/492)

## [0.14.8](https://github.com/leandrocp/mdex/compare/v0.14.7...v0.14.8) (2026-11-23)

### Bug Fixes

- Require mdex_native 0.3.3 in [\#488](https://github.com/leandrocp/mdex/pull/488)

## [0.14.7](https://github.com/leandrocp/mdex/compare/v0.14.6...v0.14.7) (2026-11-14)

### Bug Fixes

- `MDEx.stream/2` crash on fence lines inside an open fence

### Performance

- Cut MDEx's own work around native calls: `MDEx.to_html/2` now runs close to the raw native call, and `MDEx.parse_document/2`, rendering an `MDEx.Document`, and expanding `~MD` are several times faster. See [benchmarks/RESULTS.md](benchmarks/RESULTS.md).

### Documentation

- Publish agent skills in `skills/` in [\#479](https://github.com/leandrocp/mdex/pull/479)
- Add MDEx brand kit and arcana to Used By

### Compatibility

- Requires mdex_native 0.3.2, whose precompiled Linux GNU NIFs load on glibc 2.28 in [\#484](https://github.com/leandrocp/mdex/pull/484)

## [0.14.6](https://github.com/leandrocp/mdex/compare/v0.14.5...v0.14.6) (2026-10-31)

### Features

- Add `budget: [parse_memory: bytes]` to cap the heap a native Markdown parse can use in [\#472](https://github.com/leandrocp/mdex/pull/472)
- Highlight inline code with Lumis, e.g. `` `IO.puts(1){:elixir}` ``, in [\#474](https://github.com/leandrocp/mdex/pull/474)

### Compatibility

- `extension: [inline_code_attributes: true]` is now the default
- Requires mdex_native 0.3.1

## [0.14.5](https://github.com/leandrocp/mdex/compare/v0.14.4...v0.14.5) (2026-10-29)

### Features

- Expose Comrak 0.59's Obsidian comments and callouts through `extension: [ofm_comments: true, ofm_callouts: true]`. Preserve their AST nodes through traversal, native conversion, JSON, XML, and Markdown. HTML, Slack, and Delta omit comment contents; Slack and Delta flatten callout title/body content. In [\#467](https://github.com/leandrocp/mdex/pull/467).
- Preserve `![[url]]` embeds in `WikiLink.embed`. HTML, Slack, and Delta render them as links. Use `:wikilinks_ignore_embeds` with a wikilink title option to keep embed syntax literal.
- Add a top-level `budget: [parse_time: milliseconds]` option that bounds each native Markdown parse. Running out returns `{:error, %MDExNative.ParseTimeExceededError{}}`. In [\#468](https://github.com/leandrocp/mdex/pull/468).

### Compatibility

- Requires the companion mdex_native Comrak 0.59 update.
- Wikilink XML now includes the `embed` flag. Callout folding is exposed as metadata and requires application CSS/JavaScript.

## [0.14.4](https://github.com/leandrocp/mdex/compare/v0.14.3...v0.14.4) (2026-10-28)

### Documentation

- Clarify Lumis first-use latency in [\#462](https://github.com/leandrocp/mdex/pull/462)

### Dependencies

- **deps:** Bump mdex_native to 0.2.14 in [\#466](https://github.com/leandrocp/mdex/pull/466)

## [0.14.3](https://github.com/leandrocp/mdex/compare/v0.14.2...v0.14.3) (2026-10-23)

### Features

- Customize incomplete links and images in [\#457](https://github.com/leandrocp/mdex/pull/457)
- Lumis highlight doesn't require the :lumis dependency in [\#449](https://github.com/leandrocp/mdex/pull/449)

### Dependencies

- Update mdex_native to 0.2.12 in [\#454](https://github.com/leandrocp/mdex/pull/454)

## [0.14.2](https://github.com/leandrocp/mdex/compare/v0.14.1...v0.14.2) (2026-10-04)

### Bug Fixes

- Only append a table delimiter row when the table lacks one in [\#437](https://github.com/leandrocp/mdex/pull/437)
- Don't render partial link URLs while auto-closing in [\#440](https://github.com/leandrocp/mdex/pull/440)
- Preserve asterisk list markers during auto-close in [\#445](https://github.com/leandrocp/mdex/pull/445)
- Prevent partial reference URLs in block quotes in [\#447](https://github.com/leandrocp/mdex/pull/447)
- Require mdex_native 0.2.11 and document Lumis budgets in [\#450](https://github.com/leandrocp/mdex/pull/450)

### Documentation

- Warn against auto-closing each incoming chunk in [\#446](https://github.com/leandrocp/mdex/pull/446)

## [0.14.1](https://github.com/leandrocp/mdex/compare/v0.14.0...v0.14.1) (2026-09-29)

### Features

- Update Lumis to 0.10 by @leandrocp in [#435](https://github.com/leandrocp/mdex/pull/435)

### Bug Fixes

- Raise validation errors for invalid built-in option values by @leandrocp in [#423](https://github.com/leandrocp/mdex/pull/423)
- Validate :assigns and :auto_close option values by @leandrocp in [#427](https://github.com/leandrocp/mdex/pull/427)
- Default Link and Image title to an empty string by @leandrocp in [#428](https://github.com/leandrocp/mdex/pull/428)
- Disable sanitization with sanitize: false by @leandrocp in [#429](https://github.com/leandrocp/mdex/pull/429)
- Handle document root fragments consistently by @leandrocp in [#432](https://github.com/leandrocp/mdex/pull/432)
- Fill in sanitize defaults for partial :sanitize options by @leandrocp in [#433](https://github.com/leandrocp/mdex/pull/433)

### Documentation

- Emit plugin HTML as MDEx.Raw in plugin examples by @leandrocp in [#425](https://github.com/leandrocp/mdex/pull/425)
- Expand the plugin authoring guide and document the HTML node trade-off by @leandrocp in [#431](https://github.com/leandrocp/mdex/pull/431)

## [0.14.0](https://github.com/leandrocp/mdex/compare/v0.13.5...v0.14.0) (2026-09-25)

### ⚠ BREAKING CHANGES

* require `mdex_native >= 0.2.9` and `lumis ~> 0.9`

#### Lumis parsers

Lumis v0.9 stopped auto loading languages. Each one is its own Hex package now, and a
fence in a language you haven't installed comes out as plain text.

```elixir
# mix.exs
{:lumis, "~> 0.9"},
{:lumis_wasm_elixir, "~> 0.26"},
{:lumis_wasm_rust, "~> 0.26"}
```

Documents inject languages too: HTML reaches `css` and `javascript`, Elixir reaches
`comment`. Install those as well. Bundles like `{:lumis_wasm_bundle_web, "~> 0.1"}` cover
a set at once, and the [language catalog](https://docs.lumis.sh/reference/languages) has
every package name.

Config and render options are unchanged.

Parsers compile on first use. Calling `Lumis.Languages.async_load(~w(elixir rust))` from
your `start/2` moves that off the first request.

Two rendering changes may break snapshot tests: an unterminated final line no longer gets
a newline before `</div>`, and adjacent tokens sharing a scope now collapse into one
`<span>`.

### Features

- Update lumis to v0.7 by @leandrocp in [#393](https://github.com/leandrocp/mdex/pull/393)
- Introduce Stream API by @leandrocp in [#397](https://github.com/leandrocp/mdex/pull/397)
- Add :auto_close option to close open Markdown syntax by @leandrocp in [#403](https://github.com/leandrocp/mdex/pull/403)
- Lumis 0.9 with parsers from Hex by @leandrocp in [#415](https://github.com/leandrocp/mdex/pull/415)
- **Breaking:** Require lumis ~> 0.9 and mdex_native >= 0.2.9 by @leandrocp

### Bug Fixes

- Do not append a table row when a blank line closed the table by @leandrocp in [#402](https://github.com/leandrocp/mdex/pull/402)
- Preserve escaped AST children by @leandrocp in [#413](https://github.com/leandrocp/mdex/pull/413)

### Performance Improvements

- Skip AST struct conversion when rendering Markdown by @leandrocp in [#404](https://github.com/leandrocp/mdex/pull/404)

### Documentation

- Add plugin mdex_multiline_cells by @leandrocp

### Other Changes

- Bump mdex_native and fix tests by @leandrocp in [#389](https://github.com/leandrocp/mdex/pull/389)
- Clean up CHANGELOG.md by @leandrocp in [#400](https://github.com/leandrocp/mdex/pull/400)

## [0.13.5](https://github.com/leandrocp/mdex/compare/v0.13.4...v0.13.5) (2026-07-29)


### Bug Fixes

 * LiveView 1.2 deprecation warnings( EEx.compile ) ([#380](https://github.com/leandrocp/mdex/issues/380)) ([b4c8247](https://github.com/leandrocp/mdex/commit/b4c8247666c0f521bf459aee02f8f74e9b4bc2bc)) by @vitocal
* relax phoenix_live_view version ([572d30d](https://github.com/leandrocp/mdex/commit/572d30df5f343497a8169c04943a89501d92f3ca))

## [0.13.4](https://github.com/leandrocp/mdex/compare/v0.13.3...v0.13.4) (2026-07-17)

### Changes

* require mdex_native >= 0.2.6

### Features

* update mdex_native and comrak ([#377](https://github.com/leandrocp/mdex/issues/377)) ([7739bf5](https://github.com/leandrocp/mdex/commit/7739bf5f51c609dd927905efb2939eaebf61d1b3)) and ([#382](https://github.com/leandrocp/mdex/issues/382)) ([f782966](https://github.com/leandrocp/mdex/commit/f782966f379a0d92f4543331af58e07be4bc43dc))
  - Add LaTeX-style math delimiters with `extension: [math_latex: true]`.
  - Add attribute parsing for headings, fenced code blocks, inline code, links, and images. Enable it with the `:header_attributes`, `:fenced_code_attributes`, `:inline_code_attributes`, and `:link_attributes` extension options. Parsed attributes are available in the document AST as `%MDEx.Attributes{}`.
  - Add semantic HTML for alerts with `render: [alert_style: :semantic]`.
  - Heading anchors generated by `:header_id_prefix` now appear after the heading content, include an accessible `aria-label`, and are no longer hidden from assistive technology.

* update lumis ([#377](https://github.com/leandrocp/mdex/issues/377)) ([7739bf5](https://github.com/leandrocp/mdex/commit/7739bf5f51c609dd927905efb2939eaebf61d1b3))

## [0.13.3](https://github.com/leandrocp/mdex/compare/v0.13.2...v0.13.3) (2026-07-03)


### Bug Fixes

* preserve curly braces ([#374](https://github.com/leandrocp/mdex/issues/374)) ([73d9b52](https://github.com/leandrocp/mdex/commit/73d9b526f306e4c4a7e2641bb96ec11bbb6642c1))

## [0.13.2](https://github.com/leandrocp/mdex/compare/v0.13.1...v0.13.2) (2026-06-29)


### Features

* **deps:** bump mdex_native ([34d68d4](https://github.com/leandrocp/mdex/commit/34d68d4da0eba380667d674ec87dbbb89a3e9da0))


### Bug Fixes

* **delta:** omit dangerous URL by default ([2817147](https://github.com/leandrocp/mdex/commit/2817147f5b87ce7186aa604c9ee72499485b8f2f))
* **json:** safe parser_document with json input ([00fddf4](https://github.com/leandrocp/mdex/commit/00fddf444220a1f1cc0af0a1cab6738804878387))


### Documentation

* add slack in readme ([#371](https://github.com/leandrocp/mdex/issues/371)) ([67feca3](https://github.com/leandrocp/mdex/commit/67feca383e1ec1d08d4267d5e411d9c810578c3a))

## [0.13.1](https://github.com/leandrocp/mdex/compare/v0.13.0...v0.13.1) (2026-06-19)


### Features

* add Slack mrkdwn converter (to_slack/2) ([#366](https://github.com/leandrocp/mdex/issues/366)) ([0be090a](https://github.com/leandrocp/mdex/commit/0be090a78dbe587a90814a7481b039d10996863c)), closes [#333](https://github.com/leandrocp/mdex/issues/333) by @mvanhorn


### Documentation

* earmark migration guide ([d35ef3d](https://github.com/leandrocp/mdex/commit/d35ef3d5bee03d32143b648f6a273b22b047da95))
* migration instructions on usage-rules.md ([8f7c556](https://github.com/leandrocp/mdex/commit/8f7c556730a510e7aa7c9b9792c909f9d3bd61ff))
* remove unused install block from syntax highlight ([2e44278](https://github.com/leandrocp/mdex/commit/2e442787525ed640d6a79e7ef8bc8e3852208273))

## [0.13.0](https://github.com/leandrocp/mdex/compare/v0.12.5...v0.13.0) (2026-06-09)


### ⚠ BREAKING CHANGES

* optional lumis and disable syntax highlighting by default ([#362](https://github.com/leandrocp/mdex/issues/362))

#### Syntax Highlighting Migration Guide

Syntax highlighting is no longer enabled by default. If you use Lumis, add it in deps and opt in before compiling dependencies:

```elixir
# mix.exs
defp deps do
  [
    {:lumis, "~> 0.1"}
  ]
end

# config/config.exs
import Config
config :mdex_native, syntax_highlighter: :lumis
```

The old Lumis-only `:syntax_highlight` API still works but is no longer recommended:

```elixir
MDEx.to_html!(markdown,
  syntax_highlight: [formatter: {:html_inline, theme: "github_light"}]
)
```

For new code, prefer `engine: :lumis` and move Lumis options under `opts:`:

```diff
- MDEx.to_html!(markdown,
-   syntax_highlight: [formatter: {:html_inline, theme: "github_light"}]
- )
+ MDEx.to_html!(markdown,
+   syntax_highlight: [
+     engine: :lumis,
+     opts: [formatter: {:html_inline, theme: "github_light"}]
+   ]
+ )
```

For `~MD`, pass the same options to `use MDEx`, and the old Lumis-only shape still works:

```diff
- use MDEx,
-   syntax_highlight: [formatter: {:html_inline, theme: "github_light"}]
+ use MDEx,
+   syntax_highlight: [
+     engine: :lumis,
+     opts: [formatter: {:html_inline, theme: "github_light"}]
+   ]
```

To keep syntax highlighting disabled, remove `:syntax_highlight` or set it to `nil` or `false`.

### Documentation

* fix examples ([94a879d](https://github.com/leandrocp/mdex/commit/94a879dc5e7843c4038e03c0c53e4debc924d6e2))



## [0.12.5](https://github.com/leandrocp/mdex/compare/v0.12.4...v0.12.5) (2026-06-08)


### Features

* mdex_native with syntect build ([#359](https://github.com/leandrocp/mdex/issues/359)) ([42728ee](https://github.com/leandrocp/mdex/commit/42728eeb75459d7d9910f2105137650925331c1d))

## [0.12.4](https://github.com/leandrocp/mdex/compare/v0.12.3...v0.12.4) (2026-06-06)


### Features

* add syntect engine on syntax highlighting ([#358](https://github.com/leandrocp/mdex/issues/358)) ([7aa8a0a](https://github.com/leandrocp/mdex/commit/7aa8a0afcf44a7f16d59eea2838ec59a931762b7))
* support :engine in syntax highlighter ([#357](https://github.com/leandrocp/mdex/issues/357)) ([9a18f3f](https://github.com/leandrocp/mdex/commit/9a18f3f54e5fb7d1f50e071429c41b445873de7a))


### Bug Fixes

* disable syntax highlight with `syntax_highlight: false` ([#355](https://github.com/leandrocp/mdex/issues/355)) ([c5d28bb](https://github.com/leandrocp/mdex/commit/c5d28bb1ca41394842d1858ed5bd834e3041b0f8))


### Documentation

* improve syntax highlight example ([cf5f5a6](https://github.com/leandrocp/mdex/commit/cf5f5a6361cdb01458bccf8187d4f2ff0a7a8eeb))
* syntax highlight options in example ([#356](https://github.com/leandrocp/mdex/issues/356)) ([16c555a](https://github.com/leandrocp/mdex/commit/16c555a25075b30f0289695f974cc9a03b4242e1))

## [0.12.3](https://github.com/leandrocp/mdex/compare/v0.12.2...v0.12.3) (2026-06-05)


### Features

* extract mdex native into mdex_native ([#351](https://github.com/leandrocp/mdex/issues/351)) ([6ed94d9](https://github.com/leandrocp/mdex/commit/6ed94d905f97af188323f042698ae841c02293b4))


### Bug Fixes

* [Streaming] Preserve chunk boundaries without synthetic newlines across flushes ([#348](https://github.com/leandrocp/mdex/issues/348)) by @martosaur
* [Streaming] Preserve incomplete HTML across flushes ([#347](https://github.com/leandrocp/mdex/issues/347)) by @martosaur
* ~MD outside modules ([#352](https://github.com/leandrocp/mdex/issues/352)) ([a203937](https://github.com/leandrocp/mdex/commit/a203937d8e3ea687d4d0d58dfd360a7c7a2a4a2d))

## [0.12.2](https://github.com/leandrocp/mdex/compare/v0.12.1...v0.12.2) (2026-04-22)


### Features

* update lumis ([#337](https://github.com/leandrocp/mdex/issues/337)) ([7cf3a44](https://github.com/leandrocp/mdex/commit/7cf3a44731aea3a85f1fb383cd0b79f47b2867e3))

## [0.12.1](https://github.com/leandrocp/mdex/compare/v0.12.0...v0.12.1) (2026-04-06)

### Features
* **document**: add `compact_html`([#328](https://github.com/leandrocp/mdex/issues/328)) ([830c9b0](https://github.com/leandrocp/mdex/commit/830c9b09abdadeee23f2807b7cbe4510e4c87393)) by @bfolkens
* **document**: add `block_directive`, `sourcepos_chars`, `header_id_prefix` and `header_id_prefix_in_href` ([#329](https://github.com/leandrocp/mdex/issues/329)) ([50168c139264c833a8d9ded8543f26b54b17e470](https://github.com/leandrocp/mdex/commit/50168c1)) 

### Deprecated

* **document**: deprecate `:header_ids` in favor of `header_id_prefix` and `header_id_prefix_in_href` ([#329](https://github.com/leandrocp/mdex/issues/329)) ([50168c139264c833a8d9ded8543f26b54b17e470](https://github.com/leandrocp/mdex/commit/50168c1)) 

### Bug Fixes

* **streaming**: stop incomplete link completion at newlines ([#325](https://github.com/leandrocp/mdex/issues/325)) ([1ed11ee](https://github.com/leandrocp/mdex/commit/1ed11ee1bb20b06e217891a7373ca88d485639e8))


### Dependencies

* update lumis v0.6 ([#332](https://github.com/leandrocp/mdex/issues/332)) ([e9c0d82](https://github.com/leandrocp/mdex/commit/e9c0d829f19b0a7ff24bf11b6d63022cf486107e))

## [0.12.0](https://github.com/leandrocp/mdex/compare/v0.11.7...v0.12.0) (2026-03-29)

This version introduces a `:sourcepos` field in all nodes which might cause breaking changes
if you match or depend on the fields of those structs, for example in tests.

### Features

* Add sourcepos (line:column) in all nodes ([#320](https://github.com/leandrocp/mdex/issues/320)) ([eab8050](https://github.com/leandrocp/mdex/commit/eab80502501169a752f0ab876f513c8612a188e1))

## 0.11.7 - 2026-03-20

### Changed
- [Streaming] Improve performance
- [Docs] Add mdex_mermex plugin
- [Docs] Update `usage-rules.md`
- [Docs] Add Streaming guide

### Fixed
- [Streaming] Handle more edge cases

## 0.11.6 - 2026-02-24

### Added
- [Option] Add  `:codefence_renderers` to customize code fence rendering (@neilberkman)

### Fixed
- [Syntax Highlighter] Do not wrap plaintext code in `<span>` tags (@stewart)
- [Streaming] Several fixes to fragment parser: insert/highlight completion, handle incomplete links, prevent false positives on $ tokens (@neilberkman)

### Changed
- [Deps] Update `lumis` to v0.1.3 - renamed classes/prefix from `athl` to `lumis` so it could cause small breaking changes if you were relying on the old class names for any reason

## 0.11.5 - 2026-02-21

### Added
- Add `insert` extension (https://github.com/kivikakk/comrak/pull/754) by @neilberkman

### Fixed
- Add missing protocol definitions for `MDEx.Highlight` and `MDEx.Subtext` nodes

### Changed
- Update comrak to revision [fdc1ffb8e55201a8dfea79742ac494125ec861ce](https://github.com/kivikakk/comrak/commit/fdc1ffb8e55201a8dfea79742ac494125ec861ce) by @neilberkman

## 0.11.4 - 2026-02-19

### Changed
- Bump comrak to revision [2d6339ce02bfc11082063eab39696ab8d843ab74](https://github.com/kivikakk/comrak/commit/2d6339ce02bfc11082063eab39696ab8d843ab74)
- Bump lumis to v0.1.1
- [Docs] Include mdex_custom_heading_id and mdex_video_embed into plugins list (created by @halostatue)

### Fixed
- [HEEx] Parse and identify nested components boundaries

## 0.11.3 - 2026-01-27

### Changed
- Replace `autumn` and `autumnus` with the unified `lumis` package.
  Could be a small breaking change if you were using `%Autumn{}` directly, see https://github.com/leandrocp/autumn/blob/main/CHANGELOG.md#070---2026-01-27

## 0.11.2 - 2026-01-21

### Changed
- Pass options to `use MDEx` to allow modifying the `~MD` sigil behaviour

### Fixed
- [Docs] Fix examples

## 0.11.1 - 2026-01-19

### Changed
- Add `use MDEx` macro to set up MDEx in a module (optional)
- [HEEx] Add `to_heex/2` and `to_heex!/2` macros to convert Markdown, `MDEx.Document`, or HTML to HEEx with Phoenix component support
- [HEEx] Add support for `Phoenix.LiveView.Rendered` in `to_html/2` to convert rendered HEEx to HTML string
- Add `:assigns` option to pass assigns to HEEx templates
- [Document] Add `MDEx.Document.assign/2` and `MDEx.Document.assign/3` to set assigns on a document
- [Document] Add `MDEx.Document.put_plugins/2` to attach plugins to a document
- [Plugins] Add `:plugins` option to `MDEx.to_*` functions for one-off conversions with plugins

### Fixed
- [Docs] Indent sigil modifiers items (@gmile)
- [Plugins] Add `:plugins` to `MDEx.new/1` options to configure multiple plugins at once (@halostatue)
- [Deps] Make `:rustler`  optional (@scrogson)
- [Parser] Fix HEEx parsing on mixed components/markdown (ref https://github.com/kivikakk/comrak/commit/0b327a31ad1fe7b41a9b870ebfffa0e52c06e397)

## 0.11.0 - 2026-01-09

### Changed
- [Sigil] **Minor breaking change** Returns `%MDEx.HeexInline{}` instead of `%MDEx.Text{}` for Elixir expressions in the AST
- [Deps] Update `autumn` to v0.6.0

### Added
- [Sigil] `HEEX` modifier for Phoenix LiveView components and Elixir expressions in Markdown
- [Syntax Highlighter] Support multi (light/dark) themes

### Fixed
- Preserve HTML entities in output

## 0.10.0 - 2025-11-13

### Changed
- **BREAKING** Move `:ignore_setext` from render to parse options
- **BREAKING** Update `comrak` to v0.48.0 with breaking changes:
  - Added `closed` field to `MDEx.CodeBlock` (indicates if code block was explicitly closed)
  - Added `closed` field to `MDEx.Heading` (indicates if ATX heading had closing hashes)
  - Added `texts` field to `MDEx.FootnoteReference` (stores original text elements with positions)
  - Changed `MDEx.Table` `num_rows` calculation: now includes the header row in the count
  - NUL byte handling changed: no longer translated to replacement character during parsing
  - No virtual newline appended at EOF when missing
- Overall performance optimizations in parsing and syntax highlighting
- Add extension option `:highlight` for ==highlighted text== (renders as `<mark>` tags)
- Add extension option `:inline_footnotes`
- Add extension option `:subtext` for Discord-style subtext
- Add parse option `:tasklist_in_table` for tasklist items in table cells
- Add parse option `:leave_footnote_definitions` to keep footnotes inline
- Add parse option `:escaped_char_spans` for tracking escaped characters with source positions
- Update `autumnus` to v0.7.8

## 0.9.4 - 2025-10-10

### Changed
- Add usage-rules.md for LLMs
- Update `autumn` to v0.5.6
- Update `autumnus` to v0.7.5
- Update `comrak` to v0.43.0
- Update `rustler` to v0.37.0

## 0.9.3 - 2025-10-04

### Added
- [Document] Initial (experimental) streaming support. Disabled by default, can be enabled with option `streaming: true`.
- [Options] Added `:streaming` option to enable fragments streaming.

### Fixed
- [Document] Flush buffered markdown between pipeline steps

## 0.9.2 - 2025-10-02

### Added
- [Document] Add `MDEx.Document.put_markdown/3` to append or prepend markdown chunks to document buffer

### Changed
- [Document] Introduce buffering to accumulate markdown chunks before parsing
- Fixed pipeline execution when `:markdown` is passed in `MDEx.new/1`
- **DEPRECATED** `MDEx.Document.parse_markdown/2` and `MDEx.Document.parse_markdown!/2` in favor of `MDEx.parse_document/2` or `MDEx.Document.put_markdown/1`

### Deprecated

## 0.9.1 - 2025-09-30

### Added
- [Sigil] Support assigns in `MD` sigil modifier
- [Docs] Document assigns support in `HTML` and `MD` modifiers

### Changed
- [Deps] Update `comrak` to v0.42.0
- [Deps] Update `autumnus` to v0.7.4
- [Deps] Update `autumn` to v0.5.5

## 0.9.0 (2025-09-22)

**BREAKING CHANGES**

This version introduces breaking changes to the public API. Please follow the upgrade guide below to migrate your code.

#### Upgrade Guide

1. Replace `%MDEx.Pipe{}` with `%MDEx.Document{}`

The `MDEx.Document` module now provides an unified API to create, manipulate, and render Markdown documents.

```diff
- %MDEx.Pipe{} = pipe = MDEx.new()
- MDEx.Pipe.run(pipe)
+ %MDEx.Document{} = document = MDEx.new()
+ MDEx.Document.run(document)
```

See examples https://github.com/leandrocp/mdex_gfm/pull/7/files and https://github.com/leandrocp/mdex_mermaid/pull/13/files

2. Move types from `MDEx` to `MDEx.Document`

```diff
- @spec my_function(MDEx.options()) :: any()
+ @spec my_function(MDEx.Document.options()) :: any()
```

3. Replace the `:features` option with explicit `:syntax_highlight` and `:sanitize` options

```diff
- MDEx.new(features: [syntax_highlight_theme: "github_light", sanitize: true])
+ MDEx.new(
+   syntax_highlight: [formatter: {:html_inline, theme: "github_light"}],
+   sanitize: MDEx.Document.default_sanitize_options()
+ )
```

### Added
  - [Document] Add `MDEx.Document.default_options/0` to get all default options
  - [Document] Add `MDEx.Document.parse_markdown/2` to replace `MDEx.Document` with new Markdown content
  - [Document] Add extra fields in `%MDEx.Document{}` to store options, private data, and pipeline state. Use functions in `MDEx.Document` to manipulate these fields.
  - [Document] Add config `Application.put_env(:mdex, :inspect_format, :struct)` to enable inspecting the raw `%MDEx.Document{}` struct

### Changed
  - [Deps] Require `autumnus >= 0.5.4`
  - **BREAKING** Remove `MDEx.Pipe` in favour of unifying all functionality in `MDEx.Document`
  - **BREAKING** Return `%MDEx.Document{}` in `MDEx.new/1` instead of `%MDEx.Pipe{}`
  - **BREAKING** Move type definitions from `MDEx` to `MDEx.Document` (`extension_options`, `parse_options`, `render_options`, `syntax_highlight_options`, `sanitize_options`, `options`)
  - **BREAKING** Remove the `:features` option and support only explicit `:syntax_highlight` / `:sanitize` entries
  - **DEPRECATED** Rename `:document` to `:markdown` in `MDEx.new/1`
  - **DEPRECATED** Soft-removed `:document` option from `MDEx.to_*/2` functions
  - **DEPRECATED** Move `MDEx.default_extension_options/0`, `MDEx.default_parse_options/0`, `MDEx.default_render_options/0`, `MDEx.default_syntax_highlight_options/0`, and `MDEx.default_sanitize_options/0` to `MDEx.Document`

## 0.8.6 (2025-09-19)

### Changed
  - [Deps] Require `autumnus >= 0.5.3`

### Fixed

### Added
  - [Document] Pretty print the `MDEx.Document` AST
  - [Document] Add access by integer index for nodes in depth-first traversal order

### Changes
  - [Deps] Update `comrak` to v0.41.0

### Fixed
  - [Collectable] Fix inline node merging

## 0.8.4 (2025-09-09

### Changes
  - [Delta] Support extra newlines between consecutive paragraphs (@Valian)

### Fixed
  - [Delta] Correct escape characters in table entries (@Valian)

## 0.8.3 (2025-09-08)

### Added
  - Add `MDEx.to_delta/2` and `MDEx.to_delta!/2` functions to convert Markdown to Quill Delta format (@Valian)
  - Support for all MDEx node types in Delta conversion with comprehensive attribute mappings (@Valian)
  - Custom converter system for Delta format allowing node-specific behavior overrides (@Valian)

### Changed
  - [Document] Collect (`Enum.into/2`) nodes into documents respecting nested structures and inline/block rules
  - [Document] Merge documents using `Enum.into/2`

## 0.8.2 (2025-08-20)

### Added
  - Add new `extension` option `cjk_friendly_emphasis`
  - [Docs] Add Custom Theme example
  - [Docs] Add Code Block Decorators guide
  - [Docs] Add mdex_gfm plugin

### Changed
  - [Deps] Update `autumnus` to v0.7.3
  - [Deps] Update `autumn` to v0.5.2

## 0.8.1 (2025-07-29)

### Added
  - [Sigil] Enable Code Block Decorators in `~MD` sigil

### Changed
  - [Docs] Add Livebook examples
  - [Docs] Reorganize docs to make it easier to navigate

## 0.8.0 (2025-07-26)

### Added
  - [Syntax Highlighter] Add support for Code Block Decorators
  - [Syntax Highlighter] Add language `caddy` and `fish`

### Changed
  - [Deps] Require `autumnn >= 0.5.0`
  - [Deps] Update `autumnus` to v0.7.0

### Breaking Changes
  - [Syntax Highlighter] Replace line tags `<span>` with `<div>`

## 0.7.5 (2025-07-02)

### Fixed
  - Match all nodes in `MDEx.Pipe.update_nodes/3`

## 0.7.4 (2025-07-02)

### Fixed
  - Accept the soft deprecated `:unsafe_` in `:render` options

## 0.7.3 (2025-06-24)

### Added
  - Add `MDEx.anchorize/1` to format text as an anchor (@paradox460)

### Changed
  - Build `x86_64-pc-windows-msvc` target on `windows-2022` instead of unsupported `windows-2019`

## 0.7.2 (2025-06-23)

### Fixed
  - Make sure `:syntax_highlight` is decoded with latest `autumn` version

## 0.7.1 (2025-06-20)

### Added
  - [Syntax Highlighter] Allow to disable the built-in syntax highlighter
  - [Options] Limited support for `:image_url_rewriter` extension
  - [Options] Limited support for `:link_url_rewriter` extension

### Changed
  - [Sigil] Disable `autolink` to avoid conflicts on HEEx templates
  - [Options] Rename `:unsafe_` to `:unsafe` in `:render` options. The old `:unsafe_` option still works.
  - [Syntax Highlighter] Update `autumnus` to v0.4.0 with new languages and themes

### Fixed
  - [Sigils] Remove `smart: true` option to avoid automatic conversion of punctuation.
  - [Docs] Update image in Dockerfile example

## 0.7.0 (2025-05-21)

This versions introduces a new sigil `~MD` that supersedes the `~M` and `~m` sigils.

To migrate from `~M` to `~MD`, you can simply replace `~M` with `~MD` in your code.

To migrate from `~m` to `~MD`, you should define an `assigns` map with the values you want to expose:

```elixir
# before
lang = ":elixir"
~m|`lang = #{lang}`|

# after
assigns = %{lang: ":elixir"}
~MD|`lang = <%= @lang %>`|
```

### Breaking Changes
  * Minimum required Elixir version is now v1.15

### Deprecations
  * Deprecate `~M` sigil in favor of `~MD`
  * Deprecate `~m` sigil in favor of `~MD`

### Enhancements
  * Introduce the `~MD` sigil

## 0.6.2 (2025-05-13)

### Enhancements
  * [Deps] Update comrak to v0.39
  * [Deps] Move doc dependencies to `:doc` group to avoid unnecessary downloads
  * [Sanitize] Added the following tag attribute rules by default:
    - code: class translate tabindex
    - pre: class style
    - span: class style data-line
  * [Pipe] Added `MDEx.Pipe.is_sanitize_enabled/1`
  * [Pipe] Added `MDEx.Pipe.get_sanitize_option/3`

### Breaking Changes
  * [comrak] Removed option `:experimental_inline_sourcepos`. It's included by default now.

### Fixes
  * [Syntax Highlight] Class and style are applied when sanitize is enabled

### Docs
  * Add comparison table with other libraries

## 0.6.1 (2025-04-18)

### Changes
  * [Syntax Highlighter] Defaults to `[formatter: [{:html_inline, theme: "onedark"}]]`

## 0.6.0 (2025-04-18)

This version introduces some minor breaking changes and some deprecations, see the change log below.

The biggest change is the migration from [Inkjet](https://crates.io/crates/inkjet) to [Autumnus](https://autumnus.dev) for the syntax highlighter,
which can cause breaking changes in the syntax highlighter output, for example a missing theme or different class names or styles.
Please open an issue if you find any problems.

### Breaking Changes
  * [Syntax Highlighter] Renamed `<pre>` tag class from "autumn-hl" to "athl"
  * [Syntax Highlighter] Changed `<span>` tag class from "ahl-{token}" to "{token}", for eg: "ahl-punctuation" changed to "punctuation"
  * Removed type `t:MDEx.features_option/0`
  * Removed function `MDEx.default_features_options/0`
  * Removed function `MDEx.Pipe.put_features_options/2`

### Deprecations
  * Option `:features` is deprecated in favor of `:syntax_highlight` and `:sanitize`

### Enhancements
  * Lines are now wrapped in `<span>` tags as `<span class="line" data-line="{line_number}">`, for eg: `<span class="line" data-line="12">...`
  * Added `tabindex="0"` attribute into `<code>` tag for better accessibility
  * Added function `MDEx.Pipe.put_syntax_highlight_options/2`
  * Added function `MDEx.Pipe.put_sanitize_options/2`

### Changes
  * Replaced Inkjet with Autumnus in the Syntax Highlighter adapter

## 0.5.0 (2025-03-31)

### Enhancements
  * Introduce `MDEx.Pipe` - a Req-like pipeline to manipulate Markdown documents and write plugins
  * Added `JSON` modifier to `~m` and `~M` sigils
  * Added `MDEx.Document.wrap/1`

### Fixes
  * Revert to NIF 2.15 only

### Changes
  * Updated `comrak` to v0.37.0

## 0.4.3 (2025-03-29)

### Enhancements
  * New logo
  * Custom sanitization options by @kivikakk
  * Added `to_json/1` and `to_json/2` to convert Markdown or MDEx.Document to JSON
  * Added support to parse JSON to MDEx.Document in `parse_document/1` and `parse_document/2`
  * Document and validate all options (comrak and ammonia)

### Fixes
  * Fix `:unsafe_` options in sigils, effectively enabling them
  * [Docs] Tag `Alert` node as Document Node

### Breaking changes
  * Bump minimum required Elixir version to 1.14
  * Sigils now properly enable the `:unsafe_` option, which may cause breaking changes to some users

### Deprecations
  * Renamed `to_commonmark/1` and `to_commonmark/2` to `to_markdown/1` and `to_markdown/2`
  * Renamed `to_commonmark!/1` and `to_commonmark!/2` to `to_markdown!/1` and `to_markdown!/2`

## 0.4.2 (2025-03-25)

### Enhancements
  * Added target `riscv64gc-unknown-linux-gnu target`
  * Added binaries for NIF version 2.16

### Fixes
  * Fixed glibc version mismatch on `x86_64-unknown-linux-gnu` target

### Docs
  * Added section Pre-compilation listing all targets, how to compile the project,
    and how to enable targets for legacy CPUs.
  * Added example in `MDEx.Document` on how to bump Heading levels

## 0.4.1 (2025-03-24)

### Enhancements
  * Added target `arm-unknown-linux-gnueabihf` used by Raspberry Pi

## 0.4.0 (2025-03-10)

### Enhancements
  * Added support for [GitHub](https://docs.github.com/en/get-started/writing-on-github/getting-started-with-writing-and-formatting-on-github/basic-writing-and-formatting-syntax#alerts)
    and [GitLab](https://docs.gitlab.com/user/markdown/#alerts) alerts.
  * Process alerts by default in Sigils.
  * Added `:experimental_minimize_commonmark` render option.

### Docs
  * Add nimble_publisher example by @PJUllrich

### Chores
  * Add sample Dockerfile for debugging

## 0.3.3 (2025-02-03)

### Fixes
  * Fix `MDEx.Document.fetch/2` spec

## 0.3.2 (2025-01-11)

### Enhancements
  * Add `MDEx.safe_html/2` utility function to sanitize and escape HTML content

### Fixes
  * HTML: encode `{` and `}` only inside `<code>` tags to avoid disabling LiveView expressions

## 0.3.1 (2025-01-08)

### Enhancements
  * HTML: encode `{` and `}` as `&lbrace;` and `&rbrace;` to avoid LiveView syntax errors in HEEx templates

## 0.3.0 (2024-12-16)

Be aware, this version introduces major breaking changes:
- AST format has changed
- Sigils `~m` and `~M` now returns `%MDEx.Document{}` instead of a Markdown string (use the `MD` modifier to have the old behavior)

These changes enables the implementation of protocols to improve the manipulation of the AST,
see the [MDEx.Document](https://hexdocs.pm/mdex/MDEx.Document.html) module and [examples](https://github.com/leandrocp/mdex/tree/main/examples) for more info.

### Breaking changes
  * Changed the AST format from `{name, attributes, children}` to structs as `%MDEx.Heading{level: 1, nodes: [%MDEx.Text{literal: "Hello"}]}`
  * Sigils `~m` and `~M` now returns `%MDEx.Document{}` instead of a Markdown string
  * Removed `MDEx.attribute/2` in favor of pattern matching key/value pairs in node structs

### Enhancements
  * New AST format based on structs
  * Introduced modifiers `HTML`, `XML`, and `MD` for both sigils `~m` and `~M`
  * Introduced `MDEx.traverse_and_update/3` with the `acc` argument
  * Updated autumn to properly escape curly braces in HEEx template on LiveView 1.0
  * Updated comrak to v0.31
      - New node `MDEx.Subscript`
      - New attr `is_task_item` in list nodes
      - New option `render.figure_with_caption`
      - New option `render.tasklist_classes`
      - New option `render.ol_width`

## 0.2.0 (2024-10-09)

### Breaking changes
  * `to_html/1` and `to_html/2` now returns `{:ok, String.t()}` or `{:error, %MDEx.DecodeError{}}` instead of just `String.t()`.
    The reason is because now they may accept an AST as input which may cause decoding errors.
    Replace with `to_html!/1` and `to_html!/2` to have the same behavior as before.

### Fixes
  * Fix misspelling of `thematic` causing render errors - [#73](https://github.com/leandrocp/mdex/pull/73) by @jonklein

### Enhancements
  * Added `to_commonmark/1` and `to_commonmark/2` to convert an AST to CommonMark - [#70](https://github.com/leandrocp/mdex/pull/70) by @jonklein
  * Added `~M` sigil (no interpolation) with `AST` and `MD` modifiers (defaults to HTML without the modifier)
  * Added `~m` sigil (supports interpolation and escaping) with `AST` and `MD` modifiers (defaults to HTML without the modifier)
  * Added `parse_document/1` and `parse_document/2` to parse Markdown to AST
  * Added low-level functions `traverse_and_update/2` and `attribute/2` to manipulate AST
  * Added `to_html!/1` and `to_html!/2`, the raising version of `to_html/1` and `to_html/2` (similar to previous `to_html/1` and `to_html/2`)
  * Changed `to_html/1` and `to_html/2` to accept AST as input
  * Added examples directory to show how to use the new APIs

## 0.1.18 (2024-07-13)

### Enhancements
  * Bump comrak from [0.24.1 to 0.26.0](https://github.com/kivikakk/comrak/blob/9f4d391abe2857031f993c4cdddf1ebba7cdbc7d/changelog.txt#L1-L60)
  * Add new `extension` options: underline, spoiler, greentext
  * Add new `render` options: experimental_inline_sourcepos, escaped_char_spans, ignore_setext, ignore_empty_links, gfm_quirks, prefer_fenced

## 0.1.17 (2024-06-19)

### Enhancements
  * Relax minimum required Elixir version to 1.13
  * Bump comrak to 0.24.1
  * Bump ammonia to 4.0
  * Add new `extension` options: multiline_block_quotes, math_dollars, math_code, shortcodes, wikilinks_title_after_pipe, wikilinks_title_before_pipe
  * Add new `render` option: escaped_char_spans
  * Add new option `features.syntax_highlight_inline_style` to control whether to embed inline styles or not. Default is `true`.

### Changed
  * Build binaries on MacOS 12

## 0.1.16 (2024-04-29)

### Enhancements
  * Added language `objc` to syntax highlighter.

## 0.1.15 (2024-04-16)

### Enhancements
  * Update rustler to `~> 0.32`
  * Update rustler_precompiled `~> 0.7`
  * Added legacy targets

### Backwards incompatible changes
  * Minimum required Elixir version is now 1.14
  * Removed target `arm-unknown-linux-gnueabihf`
  * Removed target `riscv64gc-unknown-linux-gnu`

## 0.1.14 (2024-04-11)

### Backwards incompatible changes
  * [Syntax Highlight] Renamed parent `<pre>` class from `autumn-highlight` to `autumn-hl`
  * [Syntax Highlight] Added prefix `ahl-` to each scope class

### Enhancements
  * Update autumn to 0.2.2 (#33)
  * Update comrak to 0.20.0 (#27) - @supernintendo

## 0.1.13 (2023-11-20)

### Enhancements
  * Update autumn themes to add base16-tomorrow and base16-tomorrow-night - @paradox460

## 0.1.12 (2023-11-06)

### Fixes
  * Comrak docs links

### Enhancements
  * Add languages: jsx, tsx, vim
  * Bump injket v0.10.2

## 0.1.11 (2023-10-25)

### Fixes
  * Syntax highlighting - remove newlines to avoid formatting incorrectly

## 0.1.10 (2023-10-24)

### Enhancements
  * Add translate="no" attr in `<code>` tag

### Fixes
  * Fix Javascript syntax highlight
  * Fix Typescript syntax highlight

## 0.1.9 (2023-09-29)

### Enhancements
  * Add logo
  * Add icon

## 0.1.8 (2023-09-29)

### Enhancements
  * Fallback to plain text on invalid language
  * Syntax highlight injections
  * Add samples

## 0.1.7 (2023-09-27)

### Enhancements
  * Syntax highlight code using tree-sitter and helix editor themes. Use https://github.com/leandrocp/autumn/tree/main/native/inkjet_nif under the hood.

## 0.1.6 (2023-09-14)

### Enhancements
  * Load extra themes and syntaxes with https://crates.io/crates/two-face

## 0.1.5 (2023-09-12)

### Enhancements
  * Sanitize output with https://crates.io/crates/ammonia
  * Syntax Highlight with https://crates.io/crates/syntect

## 0.1.4 (2023-09-11)

### Fixes
  * Compile on Ubuntu 20 to fix libc version mismatch

## 0.1.3 (2023-09-11)

### Enhancements
  * NIF version 2.15

## 0.1.2 (2023-09-11)

### Enhancements
  * Guard markdown arg

### Fixes
  * specs

## 0.1.1 (2023-09-11)

### Enhancements
  * Update Rust to edition 2021
  * Add `@spec` to public functions

## 0.1.0 (2023-09-11)

### Enhancements
  * `MDEx.to_html/1` to convert Markdown to HTML using default options.
  * `MDEx.to_html/2` to convert Markdown to HTML using custom options.
