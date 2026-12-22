defmodule MDEx.DocumentTest do
  use ExUnit.Case, async: true
  import MDEx.Sigil
  alias MDEx.Document

  @parser Application.compile_env(:mdex, :parser, MDExNative)

  doctest MDEx.Document, import: true, except: [:moduledoc, sanitize_options: 0]

  @document ~MD"""
  # Languages

    ## Elixir
    `elixir`

    ## Rust
    `rust`

  more
  """

  describe "Access behaviour" do
    test "fetch with empty document" do
      empty_doc = %MDEx.Document{nodes: []}

      assert empty_doc[MDEx.Code] == nil
      assert empty_doc[:code] == nil
      assert empty_doc[%MDEx.Text{literal: "test"}] == nil

      assert empty_doc[
               fn
                 %MDEx.Document{} -> true
                 _ -> false
               end
             ] == [empty_doc]

      assert empty_doc[fn _node -> false end] == nil
    end

    test "fetch with non-existent selector" do
      assert @document[MDEx.Table] == nil
      assert @document[:table] == nil
      assert @document[%MDEx.Text{literal: "nonexistent"}] == nil
      assert @document[fn _node -> false end] == nil
    end

    test "fetch with invalid atom selector" do
      assert_raise MDEx.InvalidSelector, fn ->
        @document[nil]
      end

      assert_raise FunctionClauseError, fn ->
        @document["string"]
      end
    end

    test "get_in" do
      assert get_in(@document, [:document, Access.all(), :code]) ==
               [
                 [
                   %MDEx.Code{literal: "elixir", num_backticks: 1, sourcepos: %MDEx.Sourcepos{start: {4, 3}, end: {4, 10}}},
                   %MDEx.Code{literal: "rust", num_backticks: 1, sourcepos: %MDEx.Sourcepos{start: {7, 3}, end: {7, 8}}}
                 ]
               ]

      assert get_in(@document, [:document, Access.all(), %MDEx.Text{literal: "more"}]) ==
               [[%MDEx.Text{literal: "more", sourcepos: %MDEx.Sourcepos{start: {9, 1}, end: {9, 4}}}]]
    end

    test "update_in" do
      assert %MDEx.Document{
               nodes: [
                 %MDEx.Heading{
                   nodes: [%MDEx.Text{literal: "Languages", sourcepos: %MDEx.Sourcepos{start: {1, 3}, end: {1, 11}}}],
                   level: 1,
                   setext: false,
                   closed: false,
                   sourcepos: %MDEx.Sourcepos{start: {1, 1}, end: {1, 11}}
                 },
                 %MDEx.Heading{
                   nodes: [%MDEx.Text{literal: "Elixir", sourcepos: %MDEx.Sourcepos{start: {3, 6}, end: {3, 11}}}],
                   level: 2,
                   setext: false,
                   closed: false,
                   sourcepos: %MDEx.Sourcepos{start: {3, 3}, end: {3, 11}}
                 },
                 %MDEx.Paragraph{
                   nodes: [%MDEx.Code{literal: "ELIXIR", num_backticks: 1, sourcepos: %MDEx.Sourcepos{start: {4, 3}, end: {4, 10}}}],
                   sourcepos: %MDEx.Sourcepos{start: {4, 3}, end: {4, 10}}
                 },
                 %MDEx.Heading{
                   nodes: [%MDEx.Text{literal: "Rust", sourcepos: %MDEx.Sourcepos{start: {6, 6}, end: {6, 9}}}],
                   level: 2,
                   setext: false,
                   closed: false,
                   sourcepos: %MDEx.Sourcepos{start: {6, 3}, end: {6, 9}}
                 },
                 %MDEx.Paragraph{
                   nodes: [%MDEx.Code{literal: "rust", num_backticks: 1, sourcepos: %MDEx.Sourcepos{start: {7, 3}, end: {7, 8}}}],
                   sourcepos: %MDEx.Sourcepos{start: {7, 3}, end: {7, 8}}
                 },
                 %MDEx.Paragraph{
                   nodes: [%MDEx.Text{literal: "more", sourcepos: %MDEx.Sourcepos{start: {9, 1}, end: {9, 4}}}],
                   sourcepos: %MDEx.Sourcepos{start: {9, 1}, end: {9, 4}}
                 }
               ]
             } =
               update_in(@document, [:code, Access.key!(:literal)], fn literal ->
                 String.upcase(literal)
               end)
    end

    test "update_in all nested" do
      assert %MDEx.Document{
               nodes: [
                 %MDEx.Heading{
                   nodes: [%MDEx.Text{literal: "Languages", sourcepos: %MDEx.Sourcepos{start: {1, 3}, end: {1, 11}}}],
                   level: 1,
                   setext: false,
                   closed: false,
                   sourcepos: %MDEx.Sourcepos{start: {1, 1}, end: {1, 11}}
                 },
                 %MDEx.Heading{
                   nodes: [%MDEx.Text{literal: "Elixir", sourcepos: %MDEx.Sourcepos{start: {3, 6}, end: {3, 11}}}],
                   level: 2,
                   setext: false,
                   closed: false,
                   sourcepos: %MDEx.Sourcepos{start: {3, 3}, end: {3, 11}}
                 },
                 %MDEx.Paragraph{
                   nodes: [%MDEx.Code{num_backticks: 1, literal: "ELIXIR", sourcepos: %MDEx.Sourcepos{start: {4, 3}, end: {4, 10}}}],
                   sourcepos: %MDEx.Sourcepos{start: {4, 3}, end: {4, 10}}
                 },
                 %MDEx.Heading{
                   nodes: [%MDEx.Text{literal: "Rust", sourcepos: %MDEx.Sourcepos{start: {6, 6}, end: {6, 9}}}],
                   level: 2,
                   setext: false,
                   closed: false,
                   sourcepos: %MDEx.Sourcepos{start: {6, 3}, end: {6, 9}}
                 },
                 %MDEx.Paragraph{
                   nodes: [%MDEx.Code{num_backticks: 1, literal: "RUST", sourcepos: %MDEx.Sourcepos{start: {7, 3}, end: {7, 8}}}],
                   sourcepos: %MDEx.Sourcepos{start: {7, 3}, end: {7, 8}}
                 },
                 %MDEx.Paragraph{
                   nodes: [%MDEx.Text{literal: "more", sourcepos: %MDEx.Sourcepos{start: {9, 1}, end: {9, 4}}}],
                   sourcepos: %MDEx.Sourcepos{start: {9, 1}, end: {9, 4}}
                 }
               ]
             } =
               update_in(@document, [:document, Access.key!(:nodes), Access.all(), :code, Access.key!(:literal)], fn literal ->
                 String.upcase(literal)
               end)
    end

    test "fetch by struct" do
      assert @document[%MDEx.Text{literal: "more"}] == [%MDEx.Text{literal: "more", sourcepos: %MDEx.Sourcepos{start: {9, 1}, end: {9, 4}}}]
    end

    test "fetch by module" do
      assert @document[MDEx.Code] == [
               %MDEx.Code{num_backticks: 1, literal: "elixir", sourcepos: %MDEx.Sourcepos{start: {4, 3}, end: {4, 10}}},
               %MDEx.Code{num_backticks: 1, literal: "rust", sourcepos: %MDEx.Sourcepos{start: {7, 3}, end: {7, 8}}}
             ]
    end

    test "fetch by atom shortcut" do
      assert @document[:code] == [
               %MDEx.Code{num_backticks: 1, literal: "elixir", sourcepos: %MDEx.Sourcepos{start: {4, 3}, end: {4, 10}}},
               %MDEx.Code{num_backticks: 1, literal: "rust", sourcepos: %MDEx.Sourcepos{start: {7, 3}, end: {7, 8}}}
             ]
    end

    test "fetch by function" do
      assert @document[&Map.has_key?(&1, :literal)] == [
               %MDEx.Text{literal: "Languages", sourcepos: %MDEx.Sourcepos{start: {1, 3}, end: {1, 11}}},
               %MDEx.Text{literal: "Elixir", sourcepos: %MDEx.Sourcepos{start: {3, 6}, end: {3, 11}}},
               %MDEx.Code{literal: "elixir", num_backticks: 1, sourcepos: %MDEx.Sourcepos{start: {4, 3}, end: {4, 10}}},
               %MDEx.Text{literal: "Rust", sourcepos: %MDEx.Sourcepos{start: {6, 6}, end: {6, 9}}},
               %MDEx.Code{literal: "rust", num_backticks: 1, sourcepos: %MDEx.Sourcepos{start: {7, 3}, end: {7, 8}}},
               %MDEx.Text{literal: "more", sourcepos: %MDEx.Sourcepos{start: {9, 1}, end: {9, 4}}}
             ]
    end

    test "get and update by struct key" do
      assert {
               %MDEx.Text{literal: "more", sourcepos: %MDEx.Sourcepos{start: {9, 1}, end: {9, 4}}},
               %MDEx.Document{
                 nodes: [
                   %MDEx.Heading{
                     nodes: [%MDEx.Text{literal: "Languages", sourcepos: %MDEx.Sourcepos{start: {1, 3}, end: {1, 11}}}],
                     level: 1,
                     setext: false,
                     closed: false,
                     sourcepos: %MDEx.Sourcepos{start: {1, 1}, end: {1, 11}}
                   },
                   %MDEx.Heading{
                     nodes: [%MDEx.Text{literal: "Elixir", sourcepos: %MDEx.Sourcepos{start: {3, 6}, end: {3, 11}}}],
                     level: 2,
                     setext: false,
                     closed: false,
                     sourcepos: %MDEx.Sourcepos{start: {3, 3}, end: {3, 11}}
                   },
                   %MDEx.Paragraph{
                     nodes: [%MDEx.Code{literal: "elixir", num_backticks: 1, sourcepos: %MDEx.Sourcepos{start: {4, 3}, end: {4, 10}}}],
                     sourcepos: %MDEx.Sourcepos{start: {4, 3}, end: {4, 10}}
                   },
                   %MDEx.Heading{
                     nodes: [%MDEx.Text{literal: "Rust", sourcepos: %MDEx.Sourcepos{start: {6, 6}, end: {6, 9}}}],
                     level: 2,
                     setext: false,
                     closed: false,
                     sourcepos: %MDEx.Sourcepos{start: {6, 3}, end: {6, 9}}
                   },
                   %MDEx.Paragraph{
                     nodes: [%MDEx.Code{literal: "rust", num_backticks: 1, sourcepos: %MDEx.Sourcepos{start: {7, 3}, end: {7, 8}}}],
                     sourcepos: %MDEx.Sourcepos{start: {7, 3}, end: {7, 8}}
                   },
                   %MDEx.Paragraph{
                     nodes: [%MDEx.Text{literal: "MORE", sourcepos: %MDEx.Sourcepos{start: {9, 1}, end: {9, 4}}}],
                     sourcepos: %MDEx.Sourcepos{start: {9, 1}, end: {9, 4}}
                   }
                 ]
               }
             } =
               MDEx.Document.get_and_update(@document, %MDEx.Text{literal: "more"}, fn node ->
                 {node, %{node | literal: String.upcase(node.literal)}}
               end)

      assert {
               %MDEx.Code{literal: "rust", num_backticks: 1, sourcepos: %MDEx.Sourcepos{start: {7, 3}, end: {7, 8}}},
               %MDEx.Document{
                 nodes: [
                   %MDEx.Heading{
                     nodes: [%MDEx.Text{literal: "Languages", sourcepos: %MDEx.Sourcepos{start: {1, 3}, end: {1, 11}}}],
                     level: 1,
                     setext: false,
                     closed: false,
                     sourcepos: %MDEx.Sourcepos{start: {1, 1}, end: {1, 11}}
                   },
                   %MDEx.Heading{
                     nodes: [%MDEx.Text{literal: "Elixir", sourcepos: %MDEx.Sourcepos{start: {3, 6}, end: {3, 11}}}],
                     level: 2,
                     setext: false,
                     closed: false,
                     sourcepos: %MDEx.Sourcepos{start: {3, 3}, end: {3, 11}}
                   },
                   %MDEx.Paragraph{
                     nodes: [%MDEx.Code{literal: "elixir", num_backticks: 1, sourcepos: %MDEx.Sourcepos{start: {4, 3}, end: {4, 10}}}],
                     sourcepos: %MDEx.Sourcepos{start: {4, 3}, end: {4, 10}}
                   },
                   %MDEx.Heading{
                     nodes: [%MDEx.Text{literal: "Rust", sourcepos: %MDEx.Sourcepos{start: {6, 6}, end: {6, 9}}}],
                     level: 2,
                     setext: false,
                     closed: false,
                     sourcepos: %MDEx.Sourcepos{start: {6, 3}, end: {6, 9}}
                   },
                   %MDEx.Paragraph{
                     nodes: [%MDEx.Code{literal: "RUST", num_backticks: 1, sourcepos: %MDEx.Sourcepos{start: {7, 3}, end: {7, 8}}}],
                     sourcepos: %MDEx.Sourcepos{start: {7, 3}, end: {7, 8}}
                   },
                   %MDEx.Paragraph{
                     nodes: [%MDEx.Text{literal: "more", sourcepos: %MDEx.Sourcepos{start: {9, 1}, end: {9, 4}}}],
                     sourcepos: %MDEx.Sourcepos{start: {9, 1}, end: {9, 4}}
                   }
                 ]
               }
             } =
               MDEx.Document.get_and_update(@document, %MDEx.Code{num_backticks: 1, literal: "rust"}, fn node ->
                 {node, %{node | literal: String.upcase(node.literal)}}
               end)
    end

    test "get and update by module key" do
      assert {%MDEx.Text{literal: "Languages", sourcepos: %MDEx.Sourcepos{start: {1, 3}, end: {1, 11}}},
              %MDEx.Document{
                nodes: [
                  %MDEx.Heading{
                    nodes: [%MDEx.Text{literal: "LANGUAGES", sourcepos: %MDEx.Sourcepos{start: {1, 3}, end: {1, 11}}}],
                    level: 1,
                    setext: false,
                    closed: false,
                    sourcepos: %MDEx.Sourcepos{start: {1, 1}, end: {1, 11}}
                  },
                  %MDEx.Heading{
                    nodes: [%MDEx.Text{literal: "Elixir", sourcepos: %MDEx.Sourcepos{start: {3, 6}, end: {3, 11}}}],
                    level: 2,
                    setext: false,
                    closed: false,
                    sourcepos: %MDEx.Sourcepos{start: {3, 3}, end: {3, 11}}
                  },
                  %MDEx.Paragraph{
                    nodes: [%MDEx.Code{num_backticks: 1, literal: "elixir", sourcepos: %MDEx.Sourcepos{start: {4, 3}, end: {4, 10}}}],
                    sourcepos: %MDEx.Sourcepos{start: {4, 3}, end: {4, 10}}
                  },
                  %MDEx.Heading{
                    nodes: [%MDEx.Text{literal: "Rust", sourcepos: %MDEx.Sourcepos{start: {6, 6}, end: {6, 9}}}],
                    level: 2,
                    setext: false,
                    closed: false,
                    sourcepos: %MDEx.Sourcepos{start: {6, 3}, end: {6, 9}}
                  },
                  %MDEx.Paragraph{
                    nodes: [%MDEx.Code{num_backticks: 1, literal: "rust", sourcepos: %MDEx.Sourcepos{start: {7, 3}, end: {7, 8}}}],
                    sourcepos: %MDEx.Sourcepos{start: {7, 3}, end: {7, 8}}
                  },
                  %MDEx.Paragraph{
                    nodes: [%MDEx.Text{literal: "more", sourcepos: %MDEx.Sourcepos{start: {9, 1}, end: {9, 4}}}],
                    sourcepos: %MDEx.Sourcepos{start: {9, 1}, end: {9, 4}}
                  }
                ]
              }} =
               MDEx.Document.get_and_update(@document, MDEx.Text, fn node ->
                 {node, %{node | literal: String.upcase(node.literal)}}
               end)

      assert {%MDEx.Code{num_backticks: 1, literal: "elixir", sourcepos: %MDEx.Sourcepos{start: {4, 3}, end: {4, 10}}},
              %MDEx.Document{
                nodes: [
                  %MDEx.Heading{
                    nodes: [%MDEx.Text{literal: "Languages", sourcepos: %MDEx.Sourcepos{start: {1, 3}, end: {1, 11}}}],
                    level: 1,
                    setext: false,
                    closed: false,
                    sourcepos: %MDEx.Sourcepos{start: {1, 1}, end: {1, 11}}
                  },
                  %MDEx.Heading{
                    nodes: [%MDEx.Text{literal: "Elixir", sourcepos: %MDEx.Sourcepos{start: {3, 6}, end: {3, 11}}}],
                    level: 2,
                    setext: false,
                    closed: false,
                    sourcepos: %MDEx.Sourcepos{start: {3, 3}, end: {3, 11}}
                  },
                  %MDEx.Paragraph{
                    nodes: [%MDEx.Code{num_backticks: 1, literal: "ELIXIR", sourcepos: %MDEx.Sourcepos{start: {4, 3}, end: {4, 10}}}],
                    sourcepos: %MDEx.Sourcepos{start: {4, 3}, end: {4, 10}}
                  },
                  %MDEx.Heading{
                    nodes: [%MDEx.Text{literal: "Rust", sourcepos: %MDEx.Sourcepos{start: {6, 6}, end: {6, 9}}}],
                    level: 2,
                    setext: false,
                    closed: false,
                    sourcepos: %MDEx.Sourcepos{start: {6, 3}, end: {6, 9}}
                  },
                  %MDEx.Paragraph{
                    nodes: [%MDEx.Code{num_backticks: 1, literal: "rust", sourcepos: %MDEx.Sourcepos{start: {7, 3}, end: {7, 8}}}],
                    sourcepos: %MDEx.Sourcepos{start: {7, 3}, end: {7, 8}}
                  },
                  %MDEx.Paragraph{
                    nodes: [%MDEx.Text{literal: "more", sourcepos: %MDEx.Sourcepos{start: {9, 1}, end: {9, 4}}}],
                    sourcepos: %MDEx.Sourcepos{start: {9, 1}, end: {9, 4}}
                  }
                ]
              }} =
               MDEx.Document.get_and_update(@document, MDEx.Code, fn node ->
                 {node, %{node | literal: String.upcase(node.literal)}}
               end)
    end

    test "get and update by atom key" do
      assert {
               %MDEx.Code{literal: "elixir", num_backticks: 1, sourcepos: %MDEx.Sourcepos{start: {4, 3}, end: {4, 10}}},
               %MDEx.Document{
                 nodes: [
                   %MDEx.Heading{
                     nodes: [%MDEx.Text{literal: "Languages", sourcepos: %MDEx.Sourcepos{start: {1, 3}, end: {1, 11}}}],
                     level: 1,
                     setext: false,
                     closed: false,
                     sourcepos: %MDEx.Sourcepos{start: {1, 1}, end: {1, 11}}
                   },
                   %MDEx.Heading{
                     nodes: [%MDEx.Text{literal: "Elixir", sourcepos: %MDEx.Sourcepos{start: {3, 6}, end: {3, 11}}}],
                     level: 2,
                     setext: false,
                     closed: false,
                     sourcepos: %MDEx.Sourcepos{start: {3, 3}, end: {3, 11}}
                   },
                   %MDEx.Paragraph{
                     nodes: [%MDEx.Code{literal: "ELIXIR", num_backticks: 1, sourcepos: %MDEx.Sourcepos{start: {4, 3}, end: {4, 10}}}],
                     sourcepos: %MDEx.Sourcepos{start: {4, 3}, end: {4, 10}}
                   },
                   %MDEx.Heading{
                     nodes: [%MDEx.Text{literal: "Rust", sourcepos: %MDEx.Sourcepos{start: {6, 6}, end: {6, 9}}}],
                     level: 2,
                     setext: false,
                     closed: false,
                     sourcepos: %MDEx.Sourcepos{start: {6, 3}, end: {6, 9}}
                   },
                   %MDEx.Paragraph{
                     nodes: [%MDEx.Code{literal: "rust", num_backticks: 1, sourcepos: %MDEx.Sourcepos{start: {7, 3}, end: {7, 8}}}],
                     sourcepos: %MDEx.Sourcepos{start: {7, 3}, end: {7, 8}}
                   },
                   %MDEx.Paragraph{
                     nodes: [%MDEx.Text{literal: "more", sourcepos: %MDEx.Sourcepos{start: {9, 1}, end: {9, 4}}}],
                     sourcepos: %MDEx.Sourcepos{start: {9, 1}, end: {9, 4}}
                   }
                 ]
               }
             } =
               MDEx.Document.get_and_update(@document, :code, fn node ->
                 {node, %{node | literal: String.upcase(node.literal)}}
               end)
    end

    test "get and update by function key" do
      assert {%MDEx.Text{literal: "more", sourcepos: %MDEx.Sourcepos{start: {9, 1}, end: {9, 4}}},
              %MDEx.Document{
                nodes: [
                  %MDEx.Heading{
                    nodes: [%MDEx.Text{literal: "Languages", sourcepos: %MDEx.Sourcepos{start: {1, 3}, end: {1, 11}}}],
                    level: 1,
                    setext: false,
                    closed: false,
                    sourcepos: %MDEx.Sourcepos{start: {1, 1}, end: {1, 11}}
                  },
                  %MDEx.Heading{
                    nodes: [%MDEx.Text{literal: "Elixir", sourcepos: %MDEx.Sourcepos{start: {3, 6}, end: {3, 11}}}],
                    level: 2,
                    setext: false,
                    closed: false,
                    sourcepos: %MDEx.Sourcepos{start: {3, 3}, end: {3, 11}}
                  },
                  %MDEx.Paragraph{
                    nodes: [%MDEx.Code{literal: "elixir", num_backticks: 1, sourcepos: %MDEx.Sourcepos{start: {4, 3}, end: {4, 10}}}],
                    sourcepos: %MDEx.Sourcepos{start: {4, 3}, end: {4, 10}}
                  },
                  %MDEx.Heading{
                    nodes: [%MDEx.Text{literal: "Rust", sourcepos: %MDEx.Sourcepos{start: {6, 6}, end: {6, 9}}}],
                    level: 2,
                    setext: false,
                    closed: false,
                    sourcepos: %MDEx.Sourcepos{start: {6, 3}, end: {6, 9}}
                  },
                  %MDEx.Paragraph{
                    nodes: [%MDEx.Code{literal: "rust", num_backticks: 1, sourcepos: %MDEx.Sourcepos{start: {7, 3}, end: {7, 8}}}],
                    sourcepos: %MDEx.Sourcepos{start: {7, 3}, end: {7, 8}}
                  },
                  %MDEx.Paragraph{
                    nodes: [%MDEx.Text{literal: "MORE", sourcepos: %MDEx.Sourcepos{start: {9, 1}, end: {9, 4}}}],
                    sourcepos: %MDEx.Sourcepos{start: {9, 1}, end: {9, 4}}
                  }
                ]
              }} =
               MDEx.Document.get_and_update(@document, &(Map.get(&1, :literal) == "more"), fn node ->
                 {node, %{node | literal: String.upcase(node.literal)}}
               end)
    end

    test "pop by struct key" do
      assert {
               :default,
               %MDEx.Document{
                 nodes: [
                   %MDEx.Heading{
                     nodes: [%MDEx.Text{literal: "Languages", sourcepos: %MDEx.Sourcepos{start: {1, 3}, end: {1, 11}}}],
                     level: 1,
                     setext: false,
                     closed: false,
                     sourcepos: %MDEx.Sourcepos{start: {1, 1}, end: {1, 11}}
                   },
                   %MDEx.Heading{
                     nodes: [%MDEx.Text{literal: "Elixir", sourcepos: %MDEx.Sourcepos{start: {3, 6}, end: {3, 11}}}],
                     level: 2,
                     setext: false,
                     closed: false,
                     sourcepos: %MDEx.Sourcepos{start: {3, 3}, end: {3, 11}}
                   },
                   %MDEx.Paragraph{
                     nodes: [%MDEx.Code{literal: "elixir", num_backticks: 1, sourcepos: %MDEx.Sourcepos{start: {4, 3}, end: {4, 10}}}],
                     sourcepos: %MDEx.Sourcepos{start: {4, 3}, end: {4, 10}}
                   },
                   %MDEx.Heading{
                     nodes: [%MDEx.Text{literal: "Rust", sourcepos: %MDEx.Sourcepos{start: {6, 6}, end: {6, 9}}}],
                     level: 2,
                     setext: false,
                     closed: false,
                     sourcepos: %MDEx.Sourcepos{start: {6, 3}, end: {6, 9}}
                   },
                   %MDEx.Paragraph{
                     nodes: [%MDEx.Code{literal: "rust", num_backticks: 1, sourcepos: %MDEx.Sourcepos{start: {7, 3}, end: {7, 8}}}],
                     sourcepos: %MDEx.Sourcepos{start: {7, 3}, end: {7, 8}}
                   },
                   %MDEx.Paragraph{
                     nodes: [%MDEx.Text{literal: "more", sourcepos: %MDEx.Sourcepos{start: {9, 1}, end: {9, 4}}}],
                     sourcepos: %MDEx.Sourcepos{start: {9, 1}, end: {9, 4}}
                   }
                 ]
               }
             } = MDEx.Document.pop(@document, %MDEx.List{}, :default)

      assert {
               %MDEx.Text{literal: "more", sourcepos: %MDEx.Sourcepos{start: {9, 1}, end: {9, 4}}},
               %MDEx.Document{
                 nodes: [
                   %MDEx.Heading{
                     nodes: [%MDEx.Text{literal: "Languages", sourcepos: %MDEx.Sourcepos{start: {1, 3}, end: {1, 11}}}],
                     level: 1,
                     setext: false,
                     closed: false,
                     sourcepos: %MDEx.Sourcepos{start: {1, 1}, end: {1, 11}}
                   },
                   %MDEx.Heading{
                     nodes: [%MDEx.Text{literal: "Elixir", sourcepos: %MDEx.Sourcepos{start: {3, 6}, end: {3, 11}}}],
                     level: 2,
                     setext: false,
                     closed: false,
                     sourcepos: %MDEx.Sourcepos{start: {3, 3}, end: {3, 11}}
                   },
                   %MDEx.Paragraph{
                     nodes: [%MDEx.Code{literal: "elixir", num_backticks: 1, sourcepos: %MDEx.Sourcepos{start: {4, 3}, end: {4, 10}}}],
                     sourcepos: %MDEx.Sourcepos{start: {4, 3}, end: {4, 10}}
                   },
                   %MDEx.Heading{
                     nodes: [%MDEx.Text{literal: "Rust", sourcepos: %MDEx.Sourcepos{start: {6, 6}, end: {6, 9}}}],
                     level: 2,
                     setext: false,
                     closed: false,
                     sourcepos: %MDEx.Sourcepos{start: {6, 3}, end: {6, 9}}
                   },
                   %MDEx.Paragraph{
                     nodes: [%MDEx.Code{literal: "rust", num_backticks: 1, sourcepos: %MDEx.Sourcepos{start: {7, 3}, end: {7, 8}}}],
                     sourcepos: %MDEx.Sourcepos{start: {7, 3}, end: {7, 8}}
                   },
                   %MDEx.Paragraph{nodes: [], sourcepos: %MDEx.Sourcepos{start: {9, 1}, end: {9, 4}}}
                 ]
               }
             } = MDEx.Document.pop(@document, %MDEx.Text{literal: "more"})
    end

    test "pop by module key" do
      assert {
               %MDEx.Code{literal: "elixir", num_backticks: 1, sourcepos: %MDEx.Sourcepos{start: {4, 3}, end: {4, 10}}},
               %MDEx.Document{
                 nodes: [
                   %MDEx.Heading{
                     nodes: [%MDEx.Text{literal: "Languages", sourcepos: %MDEx.Sourcepos{start: {1, 3}, end: {1, 11}}}],
                     level: 1,
                     setext: false,
                     closed: false,
                     sourcepos: %MDEx.Sourcepos{start: {1, 1}, end: {1, 11}}
                   },
                   %MDEx.Heading{
                     nodes: [%MDEx.Text{literal: "Elixir", sourcepos: %MDEx.Sourcepos{start: {3, 6}, end: {3, 11}}}],
                     level: 2,
                     setext: false,
                     closed: false,
                     sourcepos: %MDEx.Sourcepos{start: {3, 3}, end: {3, 11}}
                   },
                   %MDEx.Paragraph{nodes: [], sourcepos: %MDEx.Sourcepos{start: {4, 3}, end: {4, 10}}},
                   %MDEx.Heading{
                     nodes: [%MDEx.Text{literal: "Rust", sourcepos: %MDEx.Sourcepos{start: {6, 6}, end: {6, 9}}}],
                     level: 2,
                     setext: false,
                     closed: false,
                     sourcepos: %MDEx.Sourcepos{start: {6, 3}, end: {6, 9}}
                   },
                   %MDEx.Paragraph{
                     nodes: [%MDEx.Code{literal: "rust", num_backticks: 1, sourcepos: %MDEx.Sourcepos{start: {7, 3}, end: {7, 8}}}],
                     sourcepos: %MDEx.Sourcepos{start: {7, 3}, end: {7, 8}}
                   },
                   %MDEx.Paragraph{
                     nodes: [%MDEx.Text{literal: "more", sourcepos: %MDEx.Sourcepos{start: {9, 1}, end: {9, 4}}}],
                     sourcepos: %MDEx.Sourcepos{start: {9, 1}, end: {9, 4}}
                   }
                 ]
               }
             } = MDEx.Document.pop(@document, MDEx.Code)
    end

    test "pop by atom key" do
      assert {
               %MDEx.Code{literal: "elixir", num_backticks: 1, sourcepos: %MDEx.Sourcepos{start: {4, 3}, end: {4, 10}}},
               %MDEx.Document{
                 nodes: [
                   %MDEx.Heading{
                     nodes: [%MDEx.Text{literal: "Languages", sourcepos: %MDEx.Sourcepos{start: {1, 3}, end: {1, 11}}}],
                     level: 1,
                     setext: false,
                     closed: false,
                     sourcepos: %MDEx.Sourcepos{start: {1, 1}, end: {1, 11}}
                   },
                   %MDEx.Heading{
                     nodes: [%MDEx.Text{literal: "Elixir", sourcepos: %MDEx.Sourcepos{start: {3, 6}, end: {3, 11}}}],
                     level: 2,
                     setext: false,
                     closed: false,
                     sourcepos: %MDEx.Sourcepos{start: {3, 3}, end: {3, 11}}
                   },
                   %MDEx.Paragraph{nodes: [], sourcepos: %MDEx.Sourcepos{start: {4, 3}, end: {4, 10}}},
                   %MDEx.Heading{
                     nodes: [%MDEx.Text{literal: "Rust", sourcepos: %MDEx.Sourcepos{start: {6, 6}, end: {6, 9}}}],
                     level: 2,
                     setext: false,
                     closed: false,
                     sourcepos: %MDEx.Sourcepos{start: {6, 3}, end: {6, 9}}
                   },
                   %MDEx.Paragraph{
                     nodes: [%MDEx.Code{literal: "rust", num_backticks: 1, sourcepos: %MDEx.Sourcepos{start: {7, 3}, end: {7, 8}}}],
                     sourcepos: %MDEx.Sourcepos{start: {7, 3}, end: {7, 8}}
                   },
                   %MDEx.Paragraph{
                     nodes: [%MDEx.Text{literal: "more", sourcepos: %MDEx.Sourcepos{start: {9, 1}, end: {9, 4}}}],
                     sourcepos: %MDEx.Sourcepos{start: {9, 1}, end: {9, 4}}
                   }
                 ]
               }
             } = MDEx.Document.pop(@document, :code)
    end

    test "pop with empty document" do
      empty_doc = %MDEx.Document{nodes: []}
      assert MDEx.Document.pop(empty_doc, MDEx.Code, :default) == {:default, empty_doc}
      assert MDEx.Document.pop(empty_doc, :code) == {nil, empty_doc}
    end

    test "pop with non-existent key" do
      assert MDEx.Document.pop(@document, MDEx.Table, :default) == {:default, @document}
      assert MDEx.Document.pop(@document, :table) == {nil, @document}
    end

    test "pop by integer index" do
      assert MDEx.Document.pop(@document, 2) == {%MDEx.Text{literal: "Languages", sourcepos: %MDEx.Sourcepos{start: {1, 3}, end: {1, 11}}}, @document}
      assert MDEx.Document.pop(@document, 100) == {nil, @document}
      assert MDEx.Document.pop(@document, 100, :default) == {:default, @document}
    end

    test "get_and_update with empty document" do
      empty_doc = %MDEx.Document{nodes: []}

      assert MDEx.Document.get_and_update(empty_doc, MDEx.Code, fn node ->
               {node, %{node | literal: "updated"}}
             end) == {nil, empty_doc}

      assert MDEx.Document.get_and_update(empty_doc, :code, fn node ->
               {node, %{node | literal: "updated"}}
             end) == {nil, empty_doc}
    end

    test "get_and_update with non-existent key" do
      assert MDEx.Document.get_and_update(@document, MDEx.Table, fn node ->
               {node, node}
             end) == {nil, @document}

      assert MDEx.Document.get_and_update(@document, :table, fn node ->
               {node, node}
             end) == {nil, @document}
    end

    test "get_and_update by integer index" do
      assert MDEx.Document.get_and_update(@document, 2, fn node ->
               {node, %{node | literal: String.upcase(node.literal)}}
             end) == {%MDEx.Text{literal: "Languages", sourcepos: %MDEx.Sourcepos{start: {1, 3}, end: {1, 11}}}, @document}

      assert MDEx.Document.get_and_update(@document, 100, fn node ->
               {node, node}
             end) == {nil, @document}
    end

    test "fetch by integer index" do
      assert @document[0] == @document

      assert @document[1] == %MDEx.Heading{
               nodes: [%MDEx.Text{literal: "Languages", sourcepos: %MDEx.Sourcepos{start: {1, 3}, end: {1, 11}}}],
               level: 1,
               setext: false,
               closed: false,
               sourcepos: %MDEx.Sourcepos{start: {1, 1}, end: {1, 11}}
             }

      assert @document[2] == %MDEx.Text{literal: "Languages", sourcepos: %MDEx.Sourcepos{start: {1, 3}, end: {1, 11}}}
      assert @document[12] == %MDEx.Text{literal: "more", sourcepos: %MDEx.Sourcepos{start: {9, 1}, end: {9, 4}}}
    end

    test "fetch by integer index out of bounds" do
      assert @document[100] == nil
      assert @document[-1] == %MDEx.Text{literal: "more", sourcepos: %MDEx.Sourcepos{start: {9, 1}, end: {9, 4}}}
      assert @document[-100] == nil
    end

    test "access with complex function selectors" do
      complex_selector = fn
        %MDEx.Code{literal: literal} when byte_size(literal) > 4 -> true
        _ -> false
      end

      assert @document[complex_selector] == [%MDEx.Code{num_backticks: 1, literal: "elixir", sourcepos: %MDEx.Sourcepos{start: {4, 3}, end: {4, 10}}}]

      never_match = fn _ -> false end
      assert @document[never_match] == nil

      guarded_selector = fn
        %struct{literal: "rust"} when struct == MDEx.Code -> true
        _ -> false
      end

      assert @document[guarded_selector] == [%MDEx.Code{num_backticks: 1, literal: "rust", sourcepos: %MDEx.Sourcepos{start: {7, 3}, end: {7, 8}}}]
    end

    test "access nested document operations" do
      nested_doc = ~MD"""
      # Main
      > Quote level 1
      >> Quote level 2
      >>> Quote level 3
      """

      quotes = nested_doc[MDEx.BlockQuote]
      assert length(quotes) == 3

      texts = nested_doc[MDEx.Text]
      assert length(texts) == 4
    end

    test "get_and_update function edge cases" do
      assert_raise MatchError, fn ->
        MDEx.Document.get_and_update(@document, MDEx.Code, fn _node ->
          :invalid_return
        end)
      end
    end
  end

  describe "traverse and update" do
    test "modify existing nodes" do
      assert %MDEx.Document{
               nodes: [
                 %MDEx.Heading{
                   nodes: [%MDEx.Text{literal: "Languages", sourcepos: %MDEx.Sourcepos{start: {1, 3}, end: {1, 11}}}],
                   level: 1,
                   setext: false,
                   closed: false,
                   sourcepos: %MDEx.Sourcepos{start: {1, 1}, end: {1, 11}}
                 },
                 %MDEx.Heading{
                   nodes: [%MDEx.Text{literal: "Elixir", sourcepos: %MDEx.Sourcepos{start: {3, 6}, end: {3, 11}}}],
                   level: 2,
                   setext: false,
                   closed: false,
                   sourcepos: %MDEx.Sourcepos{start: {3, 3}, end: {3, 11}}
                 },
                 %MDEx.Paragraph{
                   nodes: [%MDEx.Code{literal: "ex", num_backticks: 1, sourcepos: %MDEx.Sourcepos{start: {4, 3}, end: {4, 10}}}],
                   sourcepos: %MDEx.Sourcepos{start: {4, 3}, end: {4, 10}}
                 },
                 %MDEx.Heading{
                   nodes: [%MDEx.Text{literal: "Rust", sourcepos: %MDEx.Sourcepos{start: {6, 6}, end: {6, 9}}}],
                   level: 2,
                   setext: false,
                   closed: false,
                   sourcepos: %MDEx.Sourcepos{start: {6, 3}, end: {6, 9}}
                 },
                 %MDEx.Paragraph{
                   nodes: [%MDEx.Code{literal: "rs", num_backticks: 1, sourcepos: %MDEx.Sourcepos{start: {7, 3}, end: {7, 8}}}],
                   sourcepos: %MDEx.Sourcepos{start: {7, 3}, end: {7, 8}}
                 },
                 %MDEx.Paragraph{
                   nodes: [%MDEx.Text{literal: "more", sourcepos: %MDEx.Sourcepos{start: {9, 1}, end: {9, 4}}}],
                   sourcepos: %MDEx.Sourcepos{start: {9, 1}, end: {9, 4}}
                 }
               ]
             } =
               MDEx.traverse_and_update(@document, fn
                 %MDEx.Code{literal: "elixir"} = node ->
                   %{node | literal: "ex"}

                 %MDEx.Code{literal: "rust"} = node ->
                   %{node | literal: "rs"}

                 node ->
                   node
               end)
    end

    test "append child" do
      assert %MDEx.Document{
               nodes: [
                 %MDEx.Heading{
                   nodes: [%MDEx.Text{literal: "Test", sourcepos: %MDEx.Sourcepos{start: {1, 3}, end: {1, 6}}}],
                   level: 1,
                   setext: false,
                   closed: false,
                   sourcepos: %MDEx.Sourcepos{start: {1, 1}, end: {1, 6}}
                 },
                 %MDEx.Code{num_backticks: 1, literal: "foo = 1", sourcepos: %MDEx.Sourcepos{start: {1, 1}, end: {1, 9}}}
               ]
             } =
               MDEx.traverse_and_update(~MD[# Test], fn
                 %MDEx.Document{nodes: nodes} = node ->
                   new = MDEx.parse_fragment!("`foo = 1`")
                   %{node | nodes: nodes ++ [new]}

                 node ->
                   node
               end)
    end

    test "pop existing node" do
      assert %MDEx.Document{
               nodes: [
                 %MDEx.Heading{
                   nodes: [%MDEx.Text{literal: "Languages", sourcepos: %MDEx.Sourcepos{start: {1, 3}, end: {1, 11}}}],
                   level: 1,
                   setext: false,
                   closed: false,
                   sourcepos: %MDEx.Sourcepos{start: {1, 1}, end: {1, 11}}
                 },
                 %MDEx.Heading{
                   nodes: [%MDEx.Text{literal: "Elixir", sourcepos: %MDEx.Sourcepos{start: {3, 6}, end: {3, 11}}}],
                   level: 2,
                   setext: false,
                   closed: false,
                   sourcepos: %MDEx.Sourcepos{start: {3, 3}, end: {3, 11}}
                 },
                 %MDEx.Paragraph{nodes: [], sourcepos: %MDEx.Sourcepos{start: {4, 3}, end: {4, 10}}},
                 %MDEx.Heading{
                   nodes: [%MDEx.Text{literal: "Rust", sourcepos: %MDEx.Sourcepos{start: {6, 6}, end: {6, 9}}}],
                   level: 2,
                   setext: false,
                   closed: false,
                   sourcepos: %MDEx.Sourcepos{start: {6, 3}, end: {6, 9}}
                 },
                 %MDEx.Paragraph{nodes: [], sourcepos: %MDEx.Sourcepos{start: {7, 3}, end: {7, 8}}},
                 %MDEx.Paragraph{
                   nodes: [%MDEx.Text{literal: "more", sourcepos: %MDEx.Sourcepos{start: {9, 1}, end: {9, 4}}}],
                   sourcepos: %MDEx.Sourcepos{start: {9, 1}, end: {9, 4}}
                 }
               ]
             } =
               MDEx.traverse_and_update(@document, fn
                 %MDEx.Code{} -> :pop
                 node -> node
               end)
    end
  end

  describe "traverse and update with accumulator" do
    test "modify existing nodes" do
      document = ~MD"""
      # Lang: `elixir`

      # Lang: `rust`

      more
      """

      assert {%MDEx.Document{
                nodes: [
                  %MDEx.Heading{
                    nodes: [
                      %MDEx.Text{literal: "Lang: ", sourcepos: %MDEx.Sourcepos{start: {1, 3}, end: {1, 8}}},
                      %MDEx.Code{num_backticks: 1, literal: "ex", sourcepos: %MDEx.Sourcepos{start: {1, 9}, end: {1, 16}}}
                    ],
                    level: 1,
                    setext: false,
                    closed: false,
                    sourcepos: %MDEx.Sourcepos{start: {1, 1}, end: {1, 16}}
                  },
                  %MDEx.Heading{
                    nodes: [
                      %MDEx.Text{literal: "Lang: ", sourcepos: %MDEx.Sourcepos{start: {3, 3}, end: {3, 8}}},
                      %MDEx.Code{num_backticks: 1, literal: "rs", sourcepos: %MDEx.Sourcepos{start: {3, 9}, end: {3, 14}}}
                    ],
                    level: 1,
                    setext: false,
                    closed: false,
                    sourcepos: %MDEx.Sourcepos{start: {3, 1}, end: {3, 14}}
                  },
                  %MDEx.Paragraph{
                    nodes: [%MDEx.Text{literal: "more", sourcepos: %MDEx.Sourcepos{start: {5, 1}, end: {5, 4}}}],
                    sourcepos: %MDEx.Sourcepos{start: {5, 1}, end: {5, 4}}
                  }
                ]
              }, 2} =
               MDEx.traverse_and_update(document, 0, fn
                 %MDEx.Code{literal: "elixir"} = node, acc ->
                   node = %{node | literal: "ex"}
                   {node, acc + 1}

                 %MDEx.Code{literal: "rust"} = node, acc ->
                   node = %{node | literal: "rs"}
                   {node, acc + 1}

                 node, acc ->
                   {node, acc}
               end)
    end

    test "control processing continuation" do
      document = ~MD"""
      # Lang: `elixir`

      # Lang: `rust`

      more
      """

      assert {%MDEx.Document{
                nodes: [
                  %MDEx.Heading{
                    nodes: [
                      %MDEx.Text{literal: "Lang: ", sourcepos: %MDEx.Sourcepos{start: {1, 3}, end: {1, 8}}},
                      %MDEx.Code{num_backticks: 1, literal: "ex", sourcepos: %MDEx.Sourcepos{start: {1, 9}, end: {1, 16}}}
                    ],
                    level: 1,
                    setext: false,
                    closed: false,
                    sourcepos: %MDEx.Sourcepos{start: {1, 1}, end: {1, 16}}
                  },
                  %MDEx.Heading{
                    nodes: [
                      %MDEx.Text{literal: "Lang: ", sourcepos: %MDEx.Sourcepos{start: {3, 3}, end: {3, 8}}},
                      %MDEx.Code{num_backticks: 1, literal: "rust", sourcepos: %MDEx.Sourcepos{start: {3, 9}, end: {3, 14}}}
                    ],
                    level: 1,
                    setext: false,
                    closed: false,
                    sourcepos: %MDEx.Sourcepos{start: {3, 1}, end: {3, 14}}
                  },
                  %MDEx.Paragraph{
                    nodes: [%MDEx.Text{literal: "more", sourcepos: %MDEx.Sourcepos{start: {5, 1}, end: {5, 4}}}],
                    sourcepos: %MDEx.Sourcepos{start: {5, 1}, end: {5, 4}}
                  }
                ]
              }, :halted} =
               MDEx.traverse_and_update(document, :cont, fn
                 node, :halted ->
                   {node, :halted}

                 %MDEx.Code{literal: "elixir"} = node, :cont ->
                   node = %{node | literal: "ex"}
                   {node, :halted}

                 %MDEx.Code{literal: "rust"} = node, acc ->
                   node = %{node | literal: "rs"}
                   {node, acc}

                 node, acc ->
                   {node, acc}
               end)
    end
  end

  describe "String.Chars protocol" do
    test "to_string formats sigil to commonmark" do
      assert to_string(~MD[# Hello]) == "# Hello"
    end

    test "to_string formats document to commonmark" do
      assert to_string(%MDEx.Document{}) == ""

      doc = %MDEx.Document{nodes: [%MDEx.BlockQuote{nodes: [%MDEx.Paragraph{nodes: [%MDEx.Text{literal: "MDEx"}]}]}]}
      assert to_string(doc) == "> MDEx"
    end

    test "to_string formats fragment to commonmark" do
      assert to_string(%MDEx.Text{literal: "Hello"}) == "Hello"
    end
  end

  describe "Enumerable protocol" do
    test "empty document enumeration" do
      empty_doc = %MDEx.Document{nodes: []}

      assert Enum.count(empty_doc) == 1
      assert Enum.to_list(empty_doc) == [empty_doc]
      assert Enum.find(empty_doc, fn _node -> true end) == empty_doc
      assert Enum.member?(empty_doc, %MDEx.Text{literal: "test"}) == false
      assert Enum.member?(empty_doc, empty_doc) == true

      assert Enum.reduce(empty_doc, 0, fn _node, acc -> acc + 1 end) == 1
    end

    test "single node document enumeration" do
      doc = %MDEx.Document{nodes: [%MDEx.Text{literal: "single"}]}

      assert Enum.count(doc) == 2
      assert Enum.to_list(doc) == [doc, %MDEx.Text{literal: "single"}]
      assert Enum.at(doc, 0) == doc
      assert Enum.at(doc, 1) == %MDEx.Text{literal: "single"}
      assert Enum.at(doc, 2) == nil
    end

    test "deeply nested structure enumeration" do
      nested_doc = ~MD"""
      # Top
      > Quote
      >> Nested Quote
      """

      count = Enum.count(nested_doc)
      list = Enum.to_list(nested_doc)

      assert length(list) == count
      assert Enum.at(nested_doc, 0) == nested_doc
      assert Enum.at(nested_doc, count - 1) != nil
      assert Enum.at(nested_doc, count) == nil
    end

    test "enumeration with large document" do
      large_content = Enum.map_join(1..10, "\n", fn i -> "# Heading #{i}\nContent #{i}\n" end)
      large_doc = MDEx.parse_document!(large_content)

      count = Enum.count(large_doc)
      assert count > 20

      first_items = Enum.take(large_doc, 5)
      assert length(first_items) == 5
      assert hd(first_items) == large_doc

      last_item = Enum.at(large_doc, count - 1)
      assert last_item != nil
    end

    test "enumeration halting behavior" do
      result =
        Enum.reduce_while(@document, [], fn
          %MDEx.Code{}, acc -> {:halt, [:found_code | acc]}
          node, acc -> {:cont, [node | acc]}
        end)

      assert [:found_code | _] = result
    end

    test "enumeration with early termination" do
      first_text =
        Enum.find(@document, fn
          %MDEx.Text{} -> true
          _ -> false
        end)

      assert first_text == %MDEx.Text{literal: "Languages", sourcepos: %MDEx.Sourcepos{start: {1, 3}, end: {1, 11}}}
    end

    test "slice behavior for enumeration" do
      slice = Enum.slice(@document, 2..4)
      assert length(slice) == 3
      assert Enum.at(@document, 2) == hd(slice)
      assert Enum.at(@document, 4) == List.last(slice)
    end

    test "reduce" do
      assert Enum.reduce(@document, 0, fn
               %{literal: _literal}, acc ->
                 acc + 1

               _node, acc ->
                 acc
             end) == 6
    end

    test "map" do
      assert Enum.map(@document, fn %node{} ->
               inspect(node)
             end) == [
               "MDEx.Document",
               "MDEx.Heading",
               "MDEx.Text",
               "MDEx.Heading",
               "MDEx.Text",
               "MDEx.Paragraph",
               "MDEx.Code",
               "MDEx.Heading",
               "MDEx.Text",
               "MDEx.Paragraph",
               "MDEx.Code",
               "MDEx.Paragraph",
               "MDEx.Text"
             ]
    end

    test "count" do
      assert Enum.count(@document) == 13
    end

    test "find" do
      assert Enum.find(@document, nil, fn
               %MDEx.Text{literal: "more"} -> true
               _ -> false
             end) == %MDEx.Text{literal: "more", sourcepos: %MDEx.Sourcepos{start: {9, 1}, end: {9, 4}}}
    end

    test "member?" do
      assert Enum.any?(@document, &match?(%MDEx.Code{literal: "elixir", num_backticks: 1}, &1))
      assert Enum.any?(@document, &match?(%MDEx.Text{literal: "more"}, &1))
    end

    test "suspended" do
      assert [
               {%MDEx.Document{
                  nodes: [
                    %MDEx.Heading{
                      nodes: [%MDEx.Text{literal: "Languages", sourcepos: %MDEx.Sourcepos{start: {1, 3}, end: {1, 11}}}],
                      level: 1,
                      setext: false,
                      closed: false,
                      sourcepos: %MDEx.Sourcepos{start: {1, 1}, end: {1, 11}}
                    },
                    %MDEx.Heading{
                      nodes: [%MDEx.Text{literal: "Elixir", sourcepos: %MDEx.Sourcepos{start: {3, 6}, end: {3, 11}}}],
                      level: 2,
                      setext: false,
                      closed: false,
                      sourcepos: %MDEx.Sourcepos{start: {3, 3}, end: {3, 11}}
                    },
                    %MDEx.Paragraph{
                      nodes: [%MDEx.Code{num_backticks: 1, literal: "elixir", sourcepos: %MDEx.Sourcepos{start: {4, 3}, end: {4, 10}}}],
                      sourcepos: %MDEx.Sourcepos{start: {4, 3}, end: {4, 10}}
                    },
                    %MDEx.Heading{
                      nodes: [%MDEx.Text{literal: "Rust", sourcepos: %MDEx.Sourcepos{start: {6, 6}, end: {6, 9}}}],
                      level: 2,
                      setext: false,
                      closed: false,
                      sourcepos: %MDEx.Sourcepos{start: {6, 3}, end: {6, 9}}
                    },
                    %MDEx.Paragraph{
                      nodes: [%MDEx.Code{num_backticks: 1, literal: "rust", sourcepos: %MDEx.Sourcepos{start: {7, 3}, end: {7, 8}}}],
                      sourcepos: %MDEx.Sourcepos{start: {7, 3}, end: {7, 8}}
                    },
                    %MDEx.Paragraph{
                      nodes: [%MDEx.Text{literal: "more", sourcepos: %MDEx.Sourcepos{start: {9, 1}, end: {9, 4}}}],
                      sourcepos: %MDEx.Sourcepos{start: {9, 1}, end: {9, 4}}
                    }
                  ]
                }, 1}
             ] = Enum.zip(@document, [1])
    end
  end

  describe "Enum.at/3" do
    test "traversal order with Enum.at/2" do
      assert Enum.at(@document, 0) == @document

      assert Enum.at(@document, 1) == %MDEx.Heading{
               nodes: [%MDEx.Text{literal: "Languages", sourcepos: %MDEx.Sourcepos{start: {1, 3}, end: {1, 11}}}],
               level: 1,
               setext: false,
               closed: false,
               sourcepos: %MDEx.Sourcepos{start: {1, 1}, end: {1, 11}}
             }

      assert Enum.at(@document, 2) == %MDEx.Text{literal: "Languages", sourcepos: %MDEx.Sourcepos{start: {1, 3}, end: {1, 11}}}
      assert Enum.at(@document, 6) == %MDEx.Code{num_backticks: 1, literal: "elixir", sourcepos: %MDEx.Sourcepos{start: {4, 3}, end: {4, 10}}}
      assert Enum.at(@document, 12) == %MDEx.Text{literal: "more", sourcepos: %MDEx.Sourcepos{start: {9, 1}, end: {9, 4}}}
    end

    test "simple nested structure traversal" do
      doc = ~MD"""
      # Main
      Para
      """

      assert Enum.at(doc, 0) == doc

      assert Enum.at(doc, 1) == %MDEx.Heading{
               nodes: [%MDEx.Text{literal: "Main", sourcepos: %MDEx.Sourcepos{start: {1, 3}, end: {1, 6}}}],
               level: 1,
               setext: false,
               closed: false,
               sourcepos: %MDEx.Sourcepos{start: {1, 1}, end: {1, 6}}
             }

      assert Enum.at(doc, 2) == %MDEx.Text{literal: "Main", sourcepos: %MDEx.Sourcepos{start: {1, 3}, end: {1, 6}}}

      assert Enum.at(doc, 3) == %MDEx.Paragraph{
               nodes: [%MDEx.Text{literal: "Para", sourcepos: %MDEx.Sourcepos{start: {2, 1}, end: {2, 4}}}],
               sourcepos: %MDEx.Sourcepos{start: {2, 1}, end: {2, 4}}
             }

      assert Enum.at(doc, 4) == %MDEx.Text{literal: "Para", sourcepos: %MDEx.Sourcepos{start: {2, 1}, end: {2, 4}}}
    end

    test "complex nested structure traversal" do
      doc = ~MD"""
      # Title
      - Item 1
      - Item 2
      """

      assert Enum.at(doc, 0) == doc

      assert Enum.at(doc, 1) == %MDEx.Heading{
               nodes: [%MDEx.Text{literal: "Title", sourcepos: %MDEx.Sourcepos{start: {1, 3}, end: {1, 7}}}],
               level: 1,
               setext: false,
               closed: false,
               sourcepos: %MDEx.Sourcepos{start: {1, 1}, end: {1, 7}}
             }

      assert Enum.at(doc, 2) == %MDEx.Text{literal: "Title", sourcepos: %MDEx.Sourcepos{start: {1, 3}, end: {1, 7}}}

      list_node = Enum.at(doc, 3)
      assert %MDEx.List{} = list_node
      assert list_node.list_type == :bullet

      first_item = Enum.at(doc, 4)
      assert %MDEx.ListItem{} = first_item

      assert Enum.at(doc, 5) == %MDEx.Paragraph{
               nodes: [%MDEx.Text{literal: "Item 1", sourcepos: %MDEx.Sourcepos{start: {2, 3}, end: {2, 8}}}],
               sourcepos: %MDEx.Sourcepos{start: {2, 3}, end: {2, 8}}
             }

      assert Enum.at(doc, 6) == %MDEx.Text{literal: "Item 1", sourcepos: %MDEx.Sourcepos{start: {2, 3}, end: {2, 8}}}

      second_item = Enum.at(doc, 7)
      assert %MDEx.ListItem{} = second_item

      assert Enum.at(doc, 8) == %MDEx.Paragraph{
               nodes: [%MDEx.Text{literal: "Item 2", sourcepos: %MDEx.Sourcepos{start: {3, 3}, end: {3, 8}}}],
               sourcepos: %MDEx.Sourcepos{start: {3, 3}, end: {3, 8}}
             }

      assert Enum.at(doc, 9) == %MDEx.Text{literal: "Item 2", sourcepos: %MDEx.Sourcepos{start: {3, 3}, end: {3, 8}}}
    end

    test "mixed content structure traversal" do
      doc = ~MD"""
      # Code Examples

      `inline`

      ```elixir
      def hello, do: :world
      ```
      """

      assert Enum.at(doc, 0) == doc

      assert Enum.at(doc, 1) == %MDEx.Heading{
               nodes: [%MDEx.Text{literal: "Code Examples", sourcepos: %MDEx.Sourcepos{start: {1, 3}, end: {1, 15}}}],
               level: 1,
               setext: false,
               closed: false,
               sourcepos: %MDEx.Sourcepos{start: {1, 1}, end: {1, 15}}
             }

      assert Enum.at(doc, 2) == %MDEx.Text{literal: "Code Examples", sourcepos: %MDEx.Sourcepos{start: {1, 3}, end: {1, 15}}}

      assert Enum.at(doc, 3) == %MDEx.Paragraph{
               nodes: [%MDEx.Code{num_backticks: 1, literal: "inline", sourcepos: %MDEx.Sourcepos{start: {3, 1}, end: {3, 8}}}],
               sourcepos: %MDEx.Sourcepos{start: {3, 1}, end: {3, 8}}
             }

      assert Enum.at(doc, 4) == %MDEx.Code{num_backticks: 1, literal: "inline", sourcepos: %MDEx.Sourcepos{start: {3, 1}, end: {3, 8}}}

      code_block = Enum.at(doc, 5)
      assert %MDEx.CodeBlock{info: "elixir", literal: "def hello, do: :world\n"} = code_block
    end

    test "out of bounds returns nil" do
      assert Enum.at(@document, 100) == nil
    end

    test "traversal consistency with other Enum functions" do
      nodes = Enum.to_list(@document)

      assert Enum.at(@document, 0) == Enum.at(nodes, 0)
      assert Enum.at(@document, 5) == Enum.at(nodes, 5)
      assert Enum.at(@document, 12) == Enum.at(nodes, 12)

      assert length(nodes) == Enum.count(@document)
    end

    test "negative index behavior" do
      total_count = Enum.count(@document)
      assert Enum.at(@document, -1) == Enum.at(@document, total_count - 1)
      assert Enum.at(@document, -2) == Enum.at(@document, total_count - 2)

      assert Enum.at(@document, -100) == nil
    end

    test "boundary index behavior" do
      total_count = Enum.count(@document)

      assert Enum.at(@document, total_count - 1) != nil
      assert Enum.at(@document, total_count) == nil

      assert Enum.at(@document, 0) == @document

      assert Enum.at(@document, 1000) == nil
    end
  end

  describe "Collectable protocol" do
    test "merge documents" do
      second = %MDEx.Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.Text{literal: "second"}]}]}

      assert %MDEx.Document{
               nodes: [
                 %MDEx.Paragraph{nodes: [%MDEx.Text{literal: "first"}]},
                 %MDEx.Paragraph{nodes: [%MDEx.Text{literal: "second"}]}
               ]
             } =
               Enum.into(
                 second,
                 %MDEx.Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.Text{literal: "first"}]}]}
               )
               |> Document.run()
    end

    test "collect top-level nodes" do
      nodes = [
        %MDEx.Paragraph{nodes: [%MDEx.Code{literal: "elixir", num_backticks: 1}]},
        %MDEx.Paragraph{nodes: [%MDEx.Code{num_backticks: 1, literal: "rust"}]},
        %MDEx.Paragraph{nodes: [%MDEx.Text{literal: "more"}]}
      ]

      assert %MDEx.Document{
               nodes: [
                 %MDEx.Paragraph{nodes: [%MDEx.Text{literal: "first"}]},
                 %MDEx.Paragraph{
                   nodes: [
                     %MDEx.Code{num_backticks: 1, literal: "elixir"},
                     %MDEx.SoftBreak{},
                     %MDEx.Code{num_backticks: 1, literal: "rust"},
                     %MDEx.SoftBreak{},
                     %MDEx.Text{literal: "more"}
                   ]
                 }
               ]
             } =
               Enum.into(
                 nodes,
                 %MDEx.Document{nodes: [%MDEx.Paragraph{nodes: [%MDEx.Text{literal: "first"}]}]}
               )
               |> MDEx.Document.run()
    end

    test "into empty document" do
      nodes = [%MDEx.Text{literal: "test"}, %MDEx.Code{literal: "code", num_backticks: 1}]

      assert %MDEx.Document{
               nodes: [
                 %MDEx.Paragraph{
                   nodes: [
                     %MDEx.Text{literal: "test"},
                     %MDEx.Code{num_backticks: 1, literal: "code"}
                   ]
                 }
               ]
             } = Enum.into(nodes, %MDEx.Document{nodes: []}) |> Document.run()
    end

    test "collect callout after inline content" do
      nodes = [
        %MDEx.Text{literal: "before"},
        %MDEx.Callout{callout_type: "warning", nodes: [%MDEx.Paragraph{nodes: [%MDEx.Text{literal: "body"}]}]}
      ]

      assert %MDEx.Document{
               nodes: [
                 %MDEx.Paragraph{nodes: [%MDEx.Text{literal: "before"}]},
                 %MDEx.Callout{callout_type: "warning", nodes: [%MDEx.Paragraph{nodes: [%MDEx.Text{literal: "body"}]}]}
               ]
             } = Enum.into(nodes, MDEx.new(extension: [ofm_callouts: true])) |> Document.run()
    end

    test "collect footnote references and their definition as separate chunks" do
      reference = %MDEx.FootnoteReference{name: "a", ref_num: 1, ix: 1, texts: [{"a", 1}]}

      nodes = [
        %MDEx.Paragraph{nodes: [%MDEx.Text{literal: "One"}, reference]},
        %MDEx.Paragraph{nodes: [%MDEx.Text{literal: "Two"}, reference]},
        %MDEx.FootnoteDefinition{name: "a", total_references: 2, nodes: [%MDEx.Paragraph{nodes: [%MDEx.Text{literal: "note"}]}]}
      ]

      document = Enum.into(nodes, MDEx.new(extension: [footnotes: true])) |> Document.run()

      assert [%MDEx.FootnoteReference{name: "a"}, %MDEx.FootnoteReference{name: "a"}] = document[MDEx.FootnoteReference]

      assert [%MDEx.FootnoteDefinition{name: "a", nodes: [%MDEx.Paragraph{nodes: [%MDEx.Text{literal: "note"}]}]}] =
               document[MDEx.FootnoteDefinition]
    end

    test "into document with empty collection" do
      initial_doc = %MDEx.Document{nodes: [%MDEx.Text{literal: "existing"}]}
      result = Enum.into([], initial_doc)
      assert result == initial_doc
    end

    test "into document with mixed node types" do
      mixed_nodes = [
        %MDEx.Text{literal: "text"},
        %MDEx.Code{literal: "code", num_backticks: 1},
        %MDEx.Heading{nodes: [%MDEx.Text{literal: "heading"}], level: 2, setext: false}
      ]

      assert %MDEx.Document{
               nodes: [
                 %MDEx.Paragraph{
                   nodes: [
                     %MDEx.Text{literal: "existing"},
                     %MDEx.SoftBreak{},
                     %MDEx.Text{literal: "text"},
                     %MDEx.Code{num_backticks: 1, literal: "code"}
                   ]
                 },
                 %MDEx.Heading{nodes: [%MDEx.Text{literal: "heading"}], level: 2, setext: false}
               ]
             } =
               Enum.into(
                 mixed_nodes,
                 %MDEx.Document{nodes: [%MDEx.Text{literal: "existing"}]}
               )
               |> Document.run()
    end
  end

  test "modulefy!" do
    assert_raise MDEx.InvalidSelector, fn ->
      MDEx.Document.Access.modulefy!(nil)
    end

    assert MDEx.Document.Access.modulefy!(:code) == MDEx.Code
    assert MDEx.Document.Access.modulefy!(:code_block) == MDEx.CodeBlock
  end

  describe "wrap" do
    test "document" do
      document = MDEx.new(markdown: "# Heading")
      assert MDEx.Document.wrap(document) == document
    end

    test "nodes" do
      node = %MDEx.Heading{nodes: [%MDEx.Text{literal: "Wrapped"}], level: 2, setext: false}
      assert %{nodes: [^node]} = MDEx.Document.wrap(node)
    end
  end

  describe "put_options" do
    setup do
      [document: MDEx.new()]
    end

    test "update existing nested values", %{document: document} do
      document = Document.register_options(document, [:test])
      document = Document.put_options(document, test: 1, render: [escape: false, unsafe: true], extension: [table: true])

      assert get_in(document.options, [:test]) == 1
      refute get_in(document.options, [:render, :escape])
      assert get_in(document.options, [:render, :unsafe])
      assert get_in(document.options, [:extension, :table])
    end

    test "validate registered options", %{document: document} do
      document = Document.register_options(document, [:test])

      assert_raise NimbleOptions.ValidationError, "unknown option :testt. Did you mean :test?", fn ->
        Document.put_options(document, testt: 1)
      end
    end

    test "validate an unknown built-in option", %{document: document} do
      assert_raise NimbleOptions.ValidationError, "unknown option :invalid", fn -> Document.put_options(document, invalid: 1) end
    end

    test "validate options that are an atom", %{document: document} do
      assert_raise NimbleOptions.ValidationError, "expected options to be a keyword list, got: :x", fn -> Document.put_options(document, :x) end
    end

    test "validate options that are a list of integers", %{document: document} do
      assert_raise NimbleOptions.ValidationError, "expected options to be a keyword list, got: [1]", fn -> Document.put_options(document, [1]) end
    end

    test "validate options with a string key", %{document: document} do
      assert_raise NimbleOptions.ValidationError, ~s(expected options to be a keyword list, got: [{"render", []}]), fn ->
        Document.put_options(document, [{"render", []}])
      end
    end

    test "validate a plugin that is an unknown atom", %{document: document} do
      assert_raise NimbleOptions.ValidationError, fn -> Document.put_options(document, plugins: [:not_a_module]) end
    end

    test "validate a plugin that is a string", %{document: document} do
      assert_raise NimbleOptions.ValidationError, fn -> Document.put_options(document, plugins: ["MDExGFM"]) end
    end

    test "validate an unknown render option", %{document: document} do
      assert_raise NimbleOptions.ValidationError, fn -> Document.put_options(document, render: [foo: 1]) end
    end

    test "refuses extension: nil", %{document: document} do
      error = assert_raise NimbleOptions.ValidationError, fn -> Document.put_options(document, extension: nil) end
      assert {error.key, error.value} == {:extension, nil}
    end

    test "refuses extension: [:table]", %{document: document} do
      error = assert_raise NimbleOptions.ValidationError, fn -> Document.put_options(document, extension: [:table]) end
      assert {error.key, error.value} == {:extension, [:table]}
    end

    test "refuses parse: :smart", %{document: document} do
      error = assert_raise NimbleOptions.ValidationError, fn -> Document.put_options(document, parse: :smart) end
      assert {error.key, error.value} == {:parse, :smart}
    end

    test "refuses parse: [:smart]", %{document: document} do
      error = assert_raise NimbleOptions.ValidationError, fn -> Document.put_options(document, parse: [:smart]) end
      assert {error.key, error.value} == {:parse, [:smart]}
    end

    test ~s(refuses render: "unsafe"), %{document: document} do
      error = assert_raise NimbleOptions.ValidationError, fn -> Document.put_options(document, render: "unsafe") end
      assert {error.key, error.value} == {:render, "unsafe"}
    end

    test "refuses render: [:unsafe]", %{document: document} do
      error = assert_raise NimbleOptions.ValidationError, fn -> Document.put_options(document, render: [:unsafe]) end
      assert {error.key, error.value} == {:render, [:unsafe]}
    end

    test "refuses render: [{:unsafe_, true}, :hardbreaks]", %{document: document} do
      error = assert_raise NimbleOptions.ValidationError, fn -> Document.put_options(document, render: [{:unsafe_, true}, :hardbreaks]) end
      assert {error.key, error.value} == {:render, [{:unsafe_, true}, :hardbreaks]}
    end

    test "refuses syntax_highlight: true", %{document: document} do
      error = assert_raise NimbleOptions.ValidationError, fn -> Document.put_options(document, syntax_highlight: true) end
      assert {error.key, error.value} == {:syntax_highlight, true}
    end

    test "refuses syntax_highlight: [:html_inline]", %{document: document} do
      error = assert_raise NimbleOptions.ValidationError, fn -> Document.put_options(document, syntax_highlight: [:html_inline]) end
      assert {error.key, error.value} == {:syntax_highlight, [:html_inline]}
    end

    test "refuses sanitize: :bogus", %{document: document} do
      error = assert_raise NimbleOptions.ValidationError, fn -> Document.put_options(document, sanitize: :bogus) end
      assert {error.key, error.value} == {:sanitize, :bogus}
    end

    test "refuses sanitize: [:default]", %{document: document} do
      error = assert_raise NimbleOptions.ValidationError, fn -> Document.put_options(document, sanitize: [:default]) end
      assert {error.key, error.value} == {:sanitize, [:default]}
    end

    test "refuses budget: 1_000", %{document: document} do
      error = assert_raise NimbleOptions.ValidationError, fn -> Document.put_options(document, budget: 1_000) end
      assert {error.key, error.value} == {:budget, 1_000}
    end

    test "refuses budget: [parse_time: -1]", %{document: document} do
      error = assert_raise NimbleOptions.ValidationError, fn -> Document.put_options(document, budget: [parse_time: -1]) end
      assert {error.key, error.value} == {:budget, [parse_time: -1]}
    end

    test "refuses budget: [parse_memory: -1]", %{document: document} do
      error = assert_raise NimbleOptions.ValidationError, fn -> Document.put_options(document, budget: [parse_memory: -1]) end
      assert {error.key, error.value} == {:budget, [parse_memory: -1]}
    end

    test "refuses auto_close: nil", %{document: document} do
      error = assert_raise NimbleOptions.ValidationError, fn -> Document.put_options(document, auto_close: nil) end
      assert {error.key, error.value} == {:auto_close, nil}
    end

    test ~s(refuses auto_close: "no"), %{document: document} do
      error = assert_raise NimbleOptions.ValidationError, fn -> Document.put_options(document, auto_close: "no") end
      assert {error.key, error.value} == {:auto_close, "no"}
    end

    test "refuses streaming: nil", %{document: document} do
      error = assert_raise NimbleOptions.ValidationError, fn -> Document.put_options(document, streaming: nil) end
      assert {error.key, error.value} == {:streaming, nil}
    end

    test ~s(refuses assigns: "x"), %{document: document} do
      error = assert_raise NimbleOptions.ValidationError, fn -> Document.put_options(document, assigns: "x") end
      assert {error.key, error.value} == {:assigns, "x"}
    end

    test "refuses assigns: [:name]", %{document: document} do
      error = assert_raise NimbleOptions.ValidationError, fn -> Document.put_options(document, assigns: [:name]) end
      assert {error.key, error.value} == {:assigns, [:name]}
    end

    test "refuses plugins: MyPlugin", %{document: document} do
      error = assert_raise NimbleOptions.ValidationError, fn -> Document.put_options(document, plugins: MyPlugin) end
      assert {error.key, error.value} == {:plugins, MyPlugin}
    end

    test "refuses codefence_renderers: []", %{document: document} do
      error = assert_raise NimbleOptions.ValidationError, fn -> Document.put_options(document, codefence_renderers: []) end
      assert {error.key, error.value} == {:codefence_renderers, []}
    end

    test "put_built_in_options" do
      document = %Document{options: [render: [escape: true]]}
      document = Document.register_options(document, [:test])

      refute Document.put_built_in_options(document, render: [escape: false]).options[:render][:escape]
      refute Document.put_built_in_options(document, test: 1).options[:test]
    end

    test "put_user_options" do
      document = %Document{options: [render: [escape: true]]}
      document = Document.register_options(document, [:test])

      assert Document.put_user_options(document, render: [escape: false]).options[:render][:escape]
      assert Document.put_user_options(document, test: 1).options[:test] == 1
    end
  end

  describe "put_extension_options" do
    setup do
      [document: %Document{options: [extension: [table: true]]}]
    end

    test "update existing value", %{document: document} do
      document = Document.put_extension_options(document, table: false)
      refute get_in(document.options, [:extension, :table])
    end

    test "validate schema", %{document: document} do
      assert_raise NimbleOptions.ValidationError, fn ->
        Document.put_extension_options(document, foo: 1)
      end
    end

    test "validation errors name the option", %{document: document} do
      assert_raise NimbleOptions.ValidationError, ~r/:table option/, fn ->
        Document.put_extension_options(document, table: 1)
      end
    end

    test "unknown option errors list every valid option", %{document: document} do
      error = assert_raise NimbleOptions.ValidationError, fn -> Document.put_extension_options(document, foo: 1) end

      for key <- Keyword.keys(Document.default_extension_options()) -- [:header_ids] do
        assert error.message =~ "#{inspect(key)}," or error.message =~ "#{inspect(key)}]"
      end
    end

    test "new/1 refuses a key given twice in extension:" do
      assert_raise NimbleOptions.ValidationError, ~r/unknown options/, fn -> MDEx.new(extension: [table: true, table: false]) end
    end

    test "new/1 refuses a key given twice in parse:" do
      assert_raise NimbleOptions.ValidationError, ~r/unknown options/, fn -> MDEx.new(parse: [smart: true, smart: false]) end
    end

    test "new/1 refuses a key given twice in render:" do
      assert_raise NimbleOptions.ValidationError, ~r/unknown options/, fn -> MDEx.new(render: [unsafe: true, unsafe: false]) end
    end

    test "refuses a header_ids that is not UTF-8", %{document: document} do
      assert_raise NimbleOptions.ValidationError, ~r/:header_ids option/, fn ->
        Document.put_extension_options(document, header_ids: <<255>>)
      end
    end

    test "keep other options groups" do
      document = %Document{options: [extension: [table: true], render: [escape: true]]}
      document = Document.put_extension_options(document, table: false)
      refute get_in(document.options, [:extension, :table])
      assert get_in(document.options, [:render, :escape])
    end
  end

  describe "put_render_options" do
    test "multiple options" do
      document = Document.put_render_options(%Document{}, hardbreaks: true, escape: true)
      assert get_in(document.options, [:render, :hardbreaks])
      assert get_in(document.options, [:render, :escape])
    end

    test "accept soft-deprecated unsafe_" do
      document = Document.put_render_options(%Document{}, unsafe_: true)
      refute get_in(document.options, [:render, :unsafe_])
      assert get_in(document.options, [:render, :unsafe])
    end
  end

  describe "rust_options!" do
    test "merges options onto the defaults" do
      options = Document.rust_options!(extension: [table: true], render: [escape: true, escape: false, unsafe: true, unsafe: false])

      # The deprecated :header_ids is migrated to :header_id_prefix, never passed on.
      expected_extension = Document.default_extension_options() |> Keyword.delete(:header_ids) |> Keyword.put(:table, true)
      assert options.extension == Map.new(expected_extension)
      assert options.parse == Map.new(Document.default_parse_options())
      # As in a keyword list, the last value of a repeated key wins, except :unsafe, read first.
      assert options.render.escape == false
      assert options.render.unsafe == true
    end
  end

  describe "put_sanitize_options with mdex_core's sanitize rules" do
    test "stores a map of sanitize options as a keyword list" do
      assert Document.put_sanitize_options(%Document{}, %{rm_tags: ["h1"]}).options[:sanitize] == [rm_tags: ["h1"]]
    end

    test "raises on an unknown sanitize option with keys_path [:sanitize]" do
      error = assert_raise NimbleOptions.ValidationError, fn -> Document.put_sanitize_options(%Document{}, nope: 1) end

      assert {error.keys_path, error.key} == {[:sanitize], [:nope]}
    end

    test "raises on a struct with a message that names only its module" do
      error = assert_raise NimbleOptions.ValidationError, fn -> MDEx.new(sanitize: %URI{}) end

      assert Exception.message(error) ==
               "invalid value for :sanitize option: expected nil, false, :clean, a keyword list or a map of sanitize options, got: a %URI{} struct"
    end

    test "raises on a list that is not a keyword list with mdex_core's message" do
      error = assert_raise NimbleOptions.ValidationError, fn -> Document.put_sanitize_options(%Document{}, [:a]) end

      assert Exception.message(error) ==
               "invalid value for :sanitize option: expected nil, false, :clean, a keyword list or a map of sanitize options, got: [:a]"
    end

    test "stores :default as :clean" do
      assert Document.put_sanitize_options(%Document{}, :default).options[:sanitize] == :clean
    end

    test "new/1 stores sanitize: :default as :clean" do
      assert MDEx.new(sanitize: :default).options[:sanitize] == :clean
    end
  end

  describe "get_sanitize_option without sanitize options" do
    test "returns the default" do
      assert Document.get_sanitize_option(MDEx.new(), :link_rel, :none) == :none
    end
  end

  describe "get_sanitize_option on a :clean document" do
    test "reads a key from MDEx.Options.clean_sanitize_options/0" do
      assert Document.get_sanitize_option(%Document{options: [sanitize: :clean]}, :filter_style_properties, :none) == nil
    end

    test "returns the default for a key that MDEx.Options.clean_sanitize_options/0 leaves out" do
      assert Document.get_sanitize_option(%Document{options: [sanitize: :clean]}, :add_tags, :none) == :none
    end
  end

  describe "sanitize_enabled? on a :clean document" do
    test "is true" do
      assert Document.sanitize_enabled?(%Document{options: [sanitize: :clean]})
    end
  end

  describe "put_sanitize_options" do
    test "validates the given options" do
      assert_raise NimbleOptions.ValidationError, ~r/:rm_tags option/, fn ->
        Document.put_sanitize_options(%Document{}, rm_tags: "em")
      end

      assert Document.put_sanitize_options(%Document{}, Document.default_sanitize_options()).options[:sanitize] ==
               Document.default_sanitize_options()
    end

    test ":clean replaces a stored keyword list" do
      document = %Document{} |> Document.put_sanitize_options(rm_tags: ["em"]) |> Document.put_sanitize_options(:clean)

      assert document.options[:sanitize] == :clean
    end

    test "an empty keyword list keeps :clean" do
      document = Document.put_sanitize_options(%Document{options: [sanitize: :clean]}, [])

      assert document.options[:sanitize] == :clean
    end

    test "a keyword list on a :clean document merges over MDEx.Options.clean_sanitize_options/0" do
      document = Document.put_sanitize_options(%Document{options: [sanitize: :clean]}, add_tags: ["video"])

      assert document.options[:sanitize] == Keyword.merge(MDEx.Options.clean_sanitize_options(), add_tags: ["video"])
    end

    @tag :sanitize
    test "a list on a :clean document keeps :clean's allowlists" do
      assert MDEx.new(markdown: ~s|<span class="y">s</span> <video>v</video>|, render: [unsafe: true], sanitize: :clean)
             |> Document.put_sanitize_options(add_tags: ["video"])
             |> MDEx.to_html() == {:ok, "<p><span>s</span> <video>v</video></p>"}
    end

    test "can disable" do
      document = Document.put_sanitize_options(%Document{options: [sanitize: [rm_tags: ["a"]]]}, nil)
      refute get_in(document.options, [:sanitize])
    end

    test "can disable with false" do
      document = Document.put_sanitize_options(%Document{options: [sanitize: [rm_tags: ["a"]]]}, false)
      refute get_in(document.options, [:sanitize])
    end

    test "merges into earlier calls" do
      document =
        %Document{}
        |> Document.put_sanitize_options(rm_tags: ["em"])
        |> Document.put_sanitize_options(link_rel: "nofollow")

      assert Document.get_option(document, :sanitize) == [rm_tags: ["em"], link_rel: "nofollow"]
    end

    test "accepts an update that is valid only with the stored options" do
      document =
        [sanitize: [link_rel: nil]]
        |> MDEx.new()
        |> Document.put_sanitize_options(add_tag_attributes: %{"a" => ["rel"]})

      assert Document.get_option(document, :sanitize) == [link_rel: nil, add_tag_attributes: %{"a" => ["rel"]}]
    end

    # https://github.com/leandrocp/mdex/issues/416
    test "converts partial options on top of the defaults" do
      defaults = Document.default_sanitize_options()

      sanitize = Document.rust_options!(sanitize: [rm_tags: ["em"]]).sanitize
      assert sanitize.link_rel == "noopener noreferrer"
      assert {sanitize.tags, sanitize.add_tags, sanitize.rm_tags} == {defaults[:tags], [], ["em"]}
      assert sanitize.tag_attributes == defaults[:tag_attributes]
    end

    test "keeps an explicit nil over the default" do
      assert %{link_rel: nil} = Document.rust_options!(sanitize: [link_rel: nil]).sanitize
    end

    test "drops the default class attribute from tags with allowed classes" do
      sanitize = Document.rust_options!(sanitize: [add_allowed_classes: %{"code" => ["language-elixir"]}]).sanitize
      assert sanitize.tag_attributes["code"] == ["style", "translate", "tabindex"]
      assert sanitize.tag_attributes["span"] == ["class", "style", "data-line"]
    end

    test "refuses given tag attributes that allow class next to allowed classes" do
      error =
        assert_raise NimbleOptions.ValidationError, fn ->
          Document.rust_options!(sanitize: [tag_attributes: %{"code" => ["class"]}, allowed_classes: %{"code" => []}])
        end

      assert {error.keys_path, error.key} == {[], :sanitize}
      assert Exception.message(error) =~ "remove `class` from :tag_attributes for `code`"
    end

    @styled_div ~S|<div style="color: red; position: fixed; z-index: 9999; background-image: url(https://evil.example)">hi</div>|

    @tag :sanitize
    test "filters CSS style properties by default" do
      styled =
        ~S|<div style="text-align: center; font-size: 2em; margin: -999px 0; padding: 4px; border: 1px solid #ccc; cursor: url(https://evil.example/c.png), auto">hi</div>|

      assert MDEx.to_html!(styled, render: [unsafe: true], sanitize: []) ==
               ~s|<div style="text-align:center;font-size:2em;padding:4px;border:1px solid #ccc">hi</div>|
    end

    @tag :sanitize
    test ~s(filter_style_properties: ["color"] keeps only color) do
      assert MDEx.to_html!(@styled_div, render: [unsafe: true], sanitize: [filter_style_properties: ["color"]]) ==
               ~s|<div style="color:red">hi</div>|
    end

    @tag :sanitize
    test ~s(filter_style_properties: ["position"] keeps only position) do
      assert MDEx.to_html!(@styled_div,
               render: [unsafe: true],
               sanitize: [filter_style_properties: ["position"]]
             ) == ~s|<div style="position:fixed">hi</div>|
    end

    @tag :sanitize
    test "default_sanitize_options/0 filters CSS style properties" do
      assert MDEx.to_html!(@styled_div, render: [unsafe: true], sanitize: MDEx.Document.default_sanitize_options()) ==
               ~s|<div style="color:red">hi</div>|
    end

    @tag :sanitize
    test "filter_style_properties: nil turns the style property filter off" do
      assert MDEx.to_html!(@styled_div, render: [unsafe: true], sanitize: [filter_style_properties: nil]) =~
               "color: red; position: fixed; z-index: 9999"
    end

    @tag :sanitize
    @tag :syntax_highlight
    test "the default filter keeps the html_multi_themes CSS variables" do
      markdown = ~s|```elixir\n:ok\n```\n<div style="--custom-other:red; position: fixed; color: red">x</div>|

      html =
        MDEx.to_html!(markdown,
          render: [unsafe: true],
          syntax_highlight: [
            formatter: {:html_multi_themes, themes: [light: "github_light", "my theme.v1": "github_dark"], css_variable_prefix: "--custom"}
          ],
          sanitize: []
        )

      assert html =~ "--custom-light:"
      assert html =~ "--custom-light-bg:"
      assert html =~ "--custom-my-theme-v1:"
      assert html =~ ~s(<div style="color:red">x</div>)
    end

    @tag :sanitize
    test "allowing the style tag turns the style property filter off" do
      html =
        MDEx.to_html!(~s|<style>p{color:red}</style><div style="position: fixed">hi</div>|,
          render: [unsafe: true],
          sanitize: [add_tags: ["style"], rm_clean_content_tags: ["style"], filter_style_properties: ["color"]]
        )

      assert html =~ "<style>p{color:red}</style>"
      assert html =~ ~s(<div style="position: fixed">hi</div>)
    end
  end

  describe "put_syntax_highlight_options" do
    test "can disable" do
      document = Document.put_syntax_highlight_options(%Document{}, nil)
      refute get_in(document.options, [:syntax_highlight])
    end

    test "can disable with false" do
      document = Document.put_syntax_highlight_options(%Document{}, false)
      refute get_in(document.options, [:syntax_highlight])
    end

    test "accept short config" do
      document = Document.put_syntax_highlight_options(%Document{}, formatter: :html_inline)
      assert get_in(document.options, [:syntax_highlight, :formatter]) == :html_inline
    end

    test "accept formatter extended options" do
      document = Document.put_syntax_highlight_options(%Document{}, formatter: {:html_inline, theme: "github_light"})
      assert {:html_inline, formatter_opts} = get_in(document.options, [:syntax_highlight, :formatter])
      assert formatter_opts[:theme] == "github_light"
    end

    test "accept engine and opts" do
      document =
        Document.put_syntax_highlight_options(%Document{},
          engine: :lumis,
          opts: [formatter: {:html_inline, theme: "github_light", pre_class: "code-block-example"}]
        )

      assert get_in(document.options, [:syntax_highlight, :engine]) == :lumis
      assert {:html_inline, formatter_opts} = get_in(document.options, [:syntax_highlight, :opts, :formatter])
      assert formatter_opts[:theme] == "github_light"
      assert formatter_opts[:pre_class] == "code-block-example"
    end

    test "accept syntect engine and opts" do
      document =
        Document.put_syntax_highlight_options(%Document{},
          engine: :syntect,
          opts: [theme: "Catppuccin Macchiato"]
        )

      assert get_in(document.options, [:syntax_highlight, :engine]) == :syntect
      assert get_in(document.options, [:syntax_highlight, :opts, :theme]) == "Catppuccin Macchiato"
    end

    test "converts legacy formatter options to lumis opts" do
      options = Document.rust_options!(syntax_highlight: [formatter: {:html_inline, theme: "github_light"}])

      assert options.syntax_highlight == parser_syntax_highlight(engine: :lumis, opts: [formatter: {:html_inline, theme: "github_light"}])
    end

    test "preserves the MDEx theme for legacy formatter: :html_inline" do
      options = Document.rust_options!(syntax_highlight: [formatter: :html_inline])

      assert options.syntax_highlight == parser_syntax_highlight(engine: :lumis, opts: [formatter: {:html_inline, theme: "onedark"}])
    end

    test "preserves the MDEx theme for legacy html_inline formatter options without a theme" do
      options = Document.rust_options!(syntax_highlight: [formatter: {:html_inline, pre_class: "code"}])

      assert options.syntax_highlight ==
               parser_syntax_highlight(engine: :lumis, opts: [formatter: {:html_inline, theme: "onedark", pre_class: "code"}])
    end

    test "allows theme-less html_inline output through explicit Lumis opts" do
      options = Document.rust_options!(syntax_highlight: [engine: :lumis, opts: [formatter: :html_inline]])

      assert options.syntax_highlight == parser_syntax_highlight(engine: :lumis, opts: [formatter: :html_inline])
    end

    test "passes lumis opts to the parser package unconverted" do
      opts = [formatter: {:html_inline, theme: "github_light", pre_class: "code-block-example"}]

      options = Document.rust_options!(syntax_highlight: [engine: :lumis, opts: opts])

      assert options.syntax_highlight == parser_syntax_highlight(engine: :lumis, opts: opts)
    end

    test "passes syntect opts to the parser package unconverted" do
      options =
        Document.rust_options!(syntax_highlight: [engine: :syntect, opts: [theme: "Catppuccin Macchiato"]])

      assert options.syntax_highlight == parser_syntax_highlight(engine: :syntect, opts: [theme: "Catppuccin Macchiato"])
    end

    test "does not support legacy formatter syntax with syntect" do
      assert_raise ArgumentError,
                   "legacy :formatter syntax is only supported with syntax_highlight engine :lumis",
                   fn ->
                     Document.rust_options!(syntax_highlight: [engine: :syntect, formatter: :html_inline])
                   end
    end
  end

  describe "fragment?" do
    test "accepts every node in the md_node type" do
      assert {:ok, types} = Code.Typespec.fetch_types(MDEx.Parser)

      assert {:type, {:md_node, {:type, _, :union, node_types}, []}} =
               Enum.find(types, fn {_kind, {name, _, _}} -> name == :md_node end)

      modules = for {:remote_type, _, [{:atom, _, module}, {:atom, _, :t}, []]} <- node_types, do: module

      assert length(modules) == length(node_types)
      assert Enum.reject(modules -- [MDEx.Root], &Document.fragment?(struct!(&1))) == []
    end

    test "continues to accept lists of fragments for rendering" do
      assert Document.fragment?([%MDEx.Paragraph{}])
      assert Document.fragment?([%MDEx.HeexBlock{}])
      assert Document.fragment?([%MDEx.HeexInline{}])
    end

    test "rejects non-fragment values" do
      for node <- [nil, :invalid, "text", 1, %{}, %Document{}, %MDEx.Sourcepos{}, []] do
        refute Document.fragment?(node)
      end
    end
  end

  describe "put_node_in_document_root" do
    setup do
      document = MDEx.new(markdown: "# Test") |> Document.run()
      [document: document]
    end

    test "top", %{document: document} do
      assert %MDEx.Document{nodes: [%MDEx.HtmlBlock{literal: "<p>top</p>"}, %MDEx.Heading{level: 1}]} =
               Document.put_node_in_document_root(document, %MDEx.HtmlBlock{literal: "<p>top</p>"}, :top)
    end

    test "bottom", %{document: document} do
      assert %Document{nodes: [%MDEx.Heading{level: 1}, %MDEx.HtmlBlock{literal: "<p>bottom</p>"}]} =
               Document.put_node_in_document_root(document, %MDEx.HtmlBlock{literal: "<p>bottom</p>"}, :bottom)
    end

    test "defaults to the top", %{document: document} do
      node = %MDEx.HtmlBlock{literal: "<hr>"}
      assert Document.put_node_in_document_root(document, node) == %{document | nodes: [node | document.nodes]}
    end

    test "leaves the document unchanged for invalid nodes", %{document: document} do
      for node <- [nil, :invalid, "text", 1, %{}, %Document{}, %MDEx.Sourcepos{}] do
        assert Document.put_node_in_document_root(document, node) == document
        assert Document.put_node_in_document_root(document, node, :top) == document
        assert Document.put_node_in_document_root(document, node, :bottom) == document
      end
    end

    test "rejects lists without inserting nested nodes", %{document: document} do
      node = %MDEx.HtmlBlock{literal: "<hr>"}

      for nodes <- [[], [node], [node, node], [[node]], [node, nil], [node | :invalid]] do
        assert Document.put_node_in_document_root(document, nodes) == document

        for position <- [:top, :bottom] do
          result = Document.put_node_in_document_root(document, nodes, position)
          assert result == document
          assert MDEx.to_html(result) == {:ok, "<h1>Test</h1>"}
        end
      end
    end

    test "inserts HEEx nodes at either position", %{document: document} do
      for node <- [
            %MDEx.HeexBlock{literal: ~s(<.icon name="hero-x-mark" />), node: "component"},
            %MDEx.HeexInline{literal: "{@name}"}
          ] do
        assert Document.put_node_in_document_root(document, node) == %{document | nodes: [node | document.nodes]}
        assert Document.put_node_in_document_root(document, node, :top) == %{document | nodes: [node | document.nodes]}
        assert Document.put_node_in_document_root(document, node, :bottom) == %{document | nodes: document.nodes ++ [node]}
      end
    end

    test "renders HEEx nodes inserted by plugin steps", %{document: parsed} do
      for node <- [
            %MDEx.HeexBlock{literal: ~s(<.icon name="hero-x-mark" />), node: "component"},
            %MDEx.HeexInline{literal: "{@name}"}
          ] do
        for position <- [:top, :bottom] do
          document =
            MDEx.new(markdown: "# Test")
            |> Document.append_steps(inject: &Document.put_node_in_document_root(&1, node, position))

          nodes =
            case position do
              :top -> [node | parsed.nodes]
              :bottom -> parsed.nodes ++ [node]
            end

          options = [extension: [phoenix_heex: true], render: [unsafe: true]]
          assert {:ok, expected} = MDEx.to_html(%Document{nodes: nodes}, options)
          assert MDEx.to_html(document, options) == {:ok, expected}
        end
      end
    end
  end

  describe "update_nodes" do
    test "root nodes" do
      document =
        MDEx.new(
          markdown: """
          # Test

          ```mermaid
          1
          ```

          ```elixir
          foo = :bar
          ```

          ```mermaid
          2
          ```

          ## Done
          """
        )
        |> Document.run()

      selector = fn
        %MDEx.CodeBlock{info: "mermaid"} -> true
        _ -> false
      end

      assert %MDEx.Document{
               nodes: [
                 %MDEx.Heading{nodes: [%MDEx.Text{literal: "Test"}], level: 1, setext: false},
                 %MDEx.HtmlBlock{nodes: [], literal: "<pre>1</pre>", block_type: 0},
                 %MDEx.CodeBlock{info: "elixir"},
                 %MDEx.HtmlBlock{nodes: [], literal: "<pre>2</pre>", block_type: 0},
                 %MDEx.Heading{nodes: [%MDEx.Text{literal: "Done"}], level: 2, setext: false}
               ]
             } =
               Document.update_nodes(document, selector, fn node ->
                 %MDEx.HtmlBlock{
                   literal: "<pre>#{String.trim(node.literal)}</pre>",
                   nodes: []
                 }
               end)
    end

    # issue #202
    defp upcase(document, selector) do
      Document.update_nodes(document, selector, fn node ->
        %{node | literal: String.upcase(node.literal)}
      end)
    end

    test "all nested nodes" do
      markdown = """
      # foo
      bar
      ## baz
      foo
      """

      expected = "<h1>FOO</h1>\n<p>BAR</p>\n<h2>BAZ</h2>\n<p>FOO</p>"

      document =
        MDEx.new(markdown: markdown, render: [hardbreaks: true])
        |> Document.run()

      assert document
             |> Document.append_steps(upcase: fn document -> upcase(document, :text) end)
             |> MDEx.to_html!() == expected

      assert document
             |> Document.append_steps(upcase: fn document -> upcase(document, MDEx.Text) end)
             |> MDEx.to_html!() == expected

      selector = fn
        %MDEx.Text{} -> true
        _ -> false
      end

      assert document
             |> Document.append_steps(upcase: fn document -> upcase(document, selector) end)
             |> MDEx.to_html!() == expected

      assert document
             |> Document.append_steps(upcase: fn document -> upcase(document, %MDEx.Text{literal: "foo"}) end)
             |> MDEx.to_html!() == "<h1>FOO</h1>\n<p>bar</p>\n<h2>baz</h2>\n<p>FOO</p>"
    end
  end

  test "register_options" do
    assert %{registered_options: opts} = Document.register_options(%MDEx.Document{}, [])

    assert MapSet.equal?(
             opts,
             MapSet.new([
               :extension,
               :parse,
               :render,
               :sanitize,
               :budget,
               :auto_close,
               :streaming,
               :syntax_highlight,
               :assigns,
               :plugins,
               :codefence_renderers
             ])
           )

    assert %{registered_options: opts} = Document.register_options(%MDEx.Document{}, [:foo])

    assert MapSet.equal?(
             opts,
             MapSet.new([
               :extension,
               :parse,
               :render,
               :sanitize,
               :budget,
               :auto_close,
               :streaming,
               :syntax_highlight,
               :assigns,
               :plugins,
               :codefence_renderers,
               :foo
             ])
           )

    assert %{registered_options: opts} = Document.register_options(%MDEx.Document{}, [:foo, :foo])

    assert MapSet.equal?(
             opts,
             MapSet.new([
               :extension,
               :parse,
               :render,
               :sanitize,
               :budget,
               :auto_close,
               :streaming,
               :syntax_highlight,
               :assigns,
               :plugins,
               :codefence_renderers,
               :foo
             ])
           )
  end

  describe "get_option" do
    test "get registered option" do
      document =
        MDEx.new()
        |> Document.register_options([:foo])
        |> Document.put_options(foo: 1)

      assert Document.get_option(document, :foo) == 1
    end

    test "returns default when not registered" do
      refute Document.get_option(MDEx.new(), :foo)
    end
  end

  describe "assign" do
    test "assign/2 with keyword list" do
      document = Document.assign(MDEx.new(), title: "Hello", author: "Jane")

      assert Document.get_option(document, :assigns) == %{title: "Hello", author: "Jane"}
    end

    test "assign/2 with map" do
      document = Document.assign(MDEx.new(), %{title: "Hello", count: 42})

      assert Document.get_option(document, :assigns) == %{title: "Hello", count: 42}
    end

    test "assign/3 with key and value" do
      document = Document.assign(MDEx.new(), :title, "Hello")

      assert Document.get_option(document, :assigns) == %{title: "Hello"}
    end

    test "assigns option accepts a keyword list" do
      document =
        MDEx.new(assigns: [title: "Hello"])
        |> Document.assign(:author, "Jane")

      assert Document.get_option(document, :assigns) == %{title: "Hello", author: "Jane"}
    end

    test "assign merges with existing assigns" do
      document =
        MDEx.new(assigns: %{existing: true})
        |> Document.assign(:new_key, "new_value")

      assert Document.get_option(document, :assigns) == %{existing: true, new_key: "new_value"}
    end

    test "assign overwrites existing key" do
      document =
        MDEx.new(assigns: %{title: "Old"})
        |> Document.assign(:title, "New")

      assert Document.get_option(document, :assigns) == %{title: "New"}
    end

    test "assign/2 merges multiple keys" do
      document =
        MDEx.new(assigns: %{a: 1})
        |> Document.assign(b: 2, c: 3)

      assert Document.get_option(document, :assigns) == %{a: 1, b: 2, c: 3}
    end

    test "chained assigns" do
      document =
        MDEx.new()
        |> Document.assign(:first, 1)
        |> Document.assign(:second, 2)
        |> Document.assign(third: 3, fourth: 4)

      assert Document.get_option(document, :assigns) == %{first: 1, second: 2, third: 3, fourth: 4}
    end
  end

  describe "private storage" do
    test "get_private" do
      document = Document.put_private(%Document{}, :foo, :bar)
      assert Document.get_private(document, :foo) == :bar
    end

    test "get_private with default" do
      assert Document.get_private(%Document{}, :foo, :default) == :default
    end

    test "update_private" do
      document =
        %Document{}
        |> Document.put_private(:counter, 0)
        |> Document.update_private(:counter, 0, &(&1 + 1))

      assert Document.get_private(document, :counter) == 1
    end
  end

  describe "pipeline management" do
    test "append_steps" do
      document =
        MDEx.new()
        |> Document.append_steps(step1: fn doc -> doc end)

      assert :step1 in document.current_steps
      assert Keyword.has_key?(document.steps, :step1)
    end

    test "halt" do
      document = Document.halt(MDEx.new())

      assert document.halted
    end

    test "halt with exception" do
      {document, exception} = Document.halt(MDEx.new(), %RuntimeError{message: "test"})

      assert document.halted
      assert exception.message == "test"
    end
  end

  describe "run" do
    test "with no steps" do
      assert %MDEx.Document{halted: false} = Document.run(MDEx.new())
    end

    test "with single function step" do
      assert %MDEx.Document{private: %{title: "Test"}} =
               MDEx.new()
               |> Document.append_steps(add_title: fn doc -> Document.put_private(doc, :title, "Test") end)
               |> Document.run()
    end

    test "with multiple function steps" do
      assert %MDEx.Document{private: %{counter: 4}} =
               MDEx.new()
               |> Document.append_steps(
                 step1: fn doc -> Document.put_private(doc, :counter, 1) end,
                 step2: fn doc -> Document.update_private(doc, :counter, 0, &(&1 + 1)) end,
                 step3: fn doc -> Document.update_private(doc, :counter, 0, &(&1 * 2)) end
               )
               |> Document.run()
    end

    test "with MFA step" do
      defmodule TestMFA do
        def add_meta(doc, key, value), do: MDEx.Document.put_private(doc, key, value)
      end

      assert %MDEx.Document{private: %{author: "Jane"}} =
               MDEx.new()
               |> Document.append_steps(add: {TestMFA, :add_meta, [:author, "Jane"]})
               |> Document.run()
    end

    test "halts when step returns halted document" do
      assert %MDEx.Document{halted: true, private: %{before: true}} =
               MDEx.new()
               |> Document.append_steps(
                 before: fn doc -> Document.put_private(doc, :before, true) end,
                 halt: fn doc -> Document.halt(doc) end,
                 after: fn doc -> Document.put_private(doc, :after, true) end
               )
               |> Document.run()
    end

    test "runs no steps when the document is already halted" do
      document =
        MDEx.new()
        |> Document.halt()
        |> Document.append_steps(
          first: fn doc -> Document.put_private(doc, :first, true) end,
          second: fn doc -> Document.put_private(doc, :second, true) end
        )
        |> Document.run()

      assert document.halted
      assert document.private == %{}
    end

    test "halts with exception" do
      assert {%MDEx.Document{halted: true}, %RuntimeError{message: "error"}} =
               MDEx.new()
               |> Document.append_steps(
                 error: fn doc -> Document.halt(doc, %RuntimeError{message: "error"}) end,
                 skip: fn doc -> Document.put_private(doc, :skipped, true) end
               )
               |> Document.run()
    end

    test "modifies document nodes" do
      assert %MDEx.Document{nodes: [%MDEx.Heading{}, %MDEx.Paragraph{}]} =
               MDEx.new(markdown: "# Test")
               |> Document.append_steps(
                 add: fn doc ->
                   %{doc | nodes: doc.nodes ++ [%MDEx.Paragraph{nodes: [%MDEx.Text{literal: "new"}]}]}
                 end
               )
               |> Document.run()
    end

    test "preserves state across steps" do
      assert %MDEx.Document{private: %{count: 3, valid: true}} =
               MDEx.new(markdown: "# Title")
               |> Document.append_steps(
                 count: fn doc -> Document.put_private(doc, :count, Enum.count(doc)) end,
                 validate: fn doc -> Document.put_private(doc, :valid, Document.get_private(doc, :count) > 0) end
               )
               |> Document.run()
    end

    test "executes prepended steps first" do
      assert %MDEx.Document{private: %{order: [1, 2]}} =
               MDEx.new()
               |> Document.append_steps(second: fn doc -> Document.update_private(doc, :order, [], &(&1 ++ [2])) end)
               |> Document.prepend_steps(first: fn doc -> Document.put_private(doc, :order, [1]) end)
               |> Document.run()
    end

    test "with empty current_steps" do
      assert %MDEx.Document{private: %{}} =
               %MDEx.Document{steps: [test: fn doc -> Document.put_private(doc, :run, true) end], current_steps: []}
               |> Document.run()
    end

    test "with empty nodes and empty buffer" do
      assert %MDEx.Document{nodes: []} =
               %MDEx.Document{nodes: [], buffer: []}
               |> Document.run()
    end

    test "with empty nodes and buffer content" do
      assert %MDEx.Document{
               nodes: [
                 %MDEx.Heading{
                   nodes: [%MDEx.Text{literal: "Title"}],
                   level: 1,
                   setext: false
                 }
               ]
             } =
               %MDEx.Document{nodes: [], buffer: ["# Title"]}
               |> Document.run()
    end

    test "with nodes and empty buffer" do
      assert %MDEx.Document{
               nodes: [
                 %MDEx.Heading{
                   nodes: [%MDEx.Text{literal: "Existing"}],
                   level: 1,
                   setext: false
                 }
               ]
             } =
               MDEx.new(markdown: "# Existing")
               |> Document.run()
    end

    test "with nodes and buffer content" do
      assert %MDEx.Document{
               nodes: [
                 %MDEx.Heading{
                   nodes: [%MDEx.Text{literal: "First"}],
                   level: 1,
                   setext: false
                 },
                 %MDEx.Heading{
                   nodes: [%MDEx.Text{literal: "Second"}],
                   level: 1,
                   setext: false
                 }
               ]
             } =
               MDEx.new(markdown: "# First\n")
               |> Document.put_markdown("# Second")
               |> Document.run()
    end

    test "with nodes already parsed and buffer content" do
      assert %MDEx.Document{
               nodes: [
                 %MDEx.Heading{
                   nodes: [%MDEx.Text{literal: "First"}],
                   level: 1,
                   setext: false
                 },
                 %MDEx.Heading{
                   nodes: [%MDEx.Text{literal: "Second"}],
                   level: 1,
                   setext: false
                 }
               ]
             } =
               MDEx.new(markdown: "# First")
               |> Document.run()
               |> Document.put_markdown("# Second")
               |> Document.run()
    end

    test "flushes buffered markdown between steps" do
      assert %MDEx.Document{
               nodes: [
                 %MDEx.Heading{
                   nodes: [%MDEx.Text{literal: "First"}],
                   level: 1,
                   setext: false
                 },
                 %MDEx.Heading{
                   nodes: [%MDEx.Text{literal: "Second"}],
                   level: 1,
                   setext: false
                 }
               ],
               buffer: []
             } =
               MDEx.new()
               |> Document.append_steps(
                 step1: fn doc -> Document.put_markdown(doc, "# First\n") end,
                 step2: fn doc -> Document.put_markdown(doc, "# Second\n") end
               )
               |> Document.run()
    end

    test "default options" do
      assert %MDEx.Document{options: options} = MDEx.new() |> Document.run()

      refute options[:sanitize]
      refute options[:syntax_highlight]
    end

    test "preserves custom options" do
      assert %MDEx.Document{options: options} = MDEx.new(extension: [table: true]) |> Document.run()

      assert options[:extension][:table]
      refute options[:extension][:strikethrough]
    end
  end

  defp parser_syntax_highlight(options) do
    {:ok, validated} = @parser.validate_options(syntax_highlight: options)
    validated.syntax_highlight
  end
end

defmodule MDEx.DocumentTest.SanitizeOptionsDoctest do
  use ExUnit.Case, async: true

  @moduletag :sanitize

  doctest MDEx.Document, import: true, only: [sanitize_options: 0]
end
