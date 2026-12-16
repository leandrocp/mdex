defmodule MDExCore.MixProject do
  use Mix.Project

  def project do
    [
      app: :mdex_core,
      version: "0.1.0-dev",
      elixir: "~> 1.15",
      deps: [{:nimble_options, "~> 1.0"}],
      description: "The MDEx parser behaviour, node structs, exceptions and options contract"
    ]
  end

  def application, do: [extra_applications: []]
end
