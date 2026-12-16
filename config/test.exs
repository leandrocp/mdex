import Config

if parser = System.get_env("MDEX_PARSER") do
  config :mdex, parser: Module.concat([parser])
end
