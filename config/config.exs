import Config

config :mdex_native, syntax_highlighter: :lumis

if config_env() == :test_pure, do: import_config("test_pure.exs")
