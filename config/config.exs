import Config

config :mdex_native, syntax_highlighter: :lumis

if System.get_env("MDEX_PARSER") == "pure" do
  config :mdex, parser: MDExPure
end
