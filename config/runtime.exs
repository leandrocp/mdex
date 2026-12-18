import Config

if config_env() == :test do
  case System.get_env("MDEX_PARSER", "native") do
    "native" -> config :mdex, parser: MDExNative
    "pure" -> config :mdex, parser: MDExPure
    other -> raise "MDEX_PARSER must be native or pure, got: #{inspect(other)}"
  end
end
