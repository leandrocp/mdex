import Config

config :mdex, parser: MDExNative
config :mdex_native, syntax_highlighter: :lumis

if config_env() == :test, do: import_config("test.exs")
