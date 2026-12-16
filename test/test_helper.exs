Application.put_env(:mdex, :inspect_format, :struct)

exclude =
  "MDEX_PARSER_EXCLUDE"
  |> System.get_env("")
  |> String.split(",", trim: true)
  |> Enum.map(&String.to_atom/1)

ExUnit.start(exclude: exclude)
