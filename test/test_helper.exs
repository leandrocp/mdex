Application.put_env(:mdex, :inspect_format, :struct)

exclude = if MDEx.ParserChoice.parser() == MDExPure, do: [:syntax_highlight, :sanitize_url_rewrite, :budget], else: []
ExUnit.start(exclude: exclude)
