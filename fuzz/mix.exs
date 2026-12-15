defmodule MDExFuzz.MixProject do
  use Mix.Project

  def project do
    [
      app: :mdex_fuzz,
      version: "0.1.0",
      deps: [
        {:mdex, path: ".."},
        {:ex_fuzz, "~> 0.2", only: :test}
      ]
    ]
  end
end
