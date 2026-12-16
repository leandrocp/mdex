Application.put_env(:mdex, :inspect_format, :struct)

exclude = if Mix.env() == :test_pure, do: [:syntax_highlight, :sanitize, :budget], else: []
ExUnit.start(exclude: exclude)
