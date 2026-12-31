defmodule MDExFuzz.MixProject do
  use Mix.Project

  def project do
    [
      app: :mdex_fuzz,
      version: "0.1.0",
      deps: [
        {:mdex, path: ".."},
        {:mdex_core, github: "leandrocp/mdex_core", branch: "multi-themes-fence-theme", override: true},
        mdex_native_dep(),
        {:ex_fuzz, "~> 0.2", only: :test}
      ]
    ]
  end

  defp mdex_native_dep do
    if path = System.get_env("MDEX_NATIVE_PATH") do
      {:mdex_native, path: path}
    else
      {:mdex_native, github: "leandrocp/mdex_native", branch: "multi-themes-fence-theme"}
    end
  end
end
