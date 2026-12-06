defmodule NavBuddy2.LabelsTest do
  use ExUnit.Case, async: true

  alias NavBuddy2.Labels

  test "defaults/0 lists every label in English" do
    defaults = Labels.defaults()
    assert defaults.search == "Search"
    assert defaults.skip_to_content == "Skip to content"

    assert Enum.all?(defaults, fn {key, value} ->
             is_atom(key) and is_binary(value) and value != ""
           end)
  end

  describe "merge/1" do
    test "nil, an empty map and an empty list give the defaults" do
      assert Labels.merge(nil) == Labels.defaults()
      assert Labels.merge(%{}) == Labels.defaults()
      assert Labels.merge([]) == Labels.defaults()
    end

    test "overrides win and the rest falls back to the defaults" do
      labels = Labels.merge(%{search: "Suchen"})
      assert labels.search == "Suchen"
      assert labels.no_results == Labels.defaults().no_results
    end

    test "accepts a keyword list" do
      assert Labels.merge(search: "Buscar").search == "Buscar"
    end

    test "raises on unknown keys so typos are caught" do
      assert_raise ArgumentError, ~r/unknown nav_buddy2 label\(s\) \[:serch\]/, fn ->
        Labels.merge(%{serch: "Search"})
      end
    end
  end

  describe "t/3" do
    test "returns the label" do
      assert Labels.t(Labels.defaults(), :open_menu) == "Open menu"
    end

    test "falls back to the default for a missing key" do
      assert Labels.t(%{}, :open_menu) == "Open menu"
    end

    test "interpolates %{label}" do
      assert Labels.t(Labels.defaults(), :toggle_children, "Projects") ==
               "Show pages under Projects"

      assert Labels.t(
               %{toggle_children: "Unterseiten von %{label}"},
               :toggle_children,
               "Projekte"
             ) ==
               "Unterseiten von Projekte"
    end

    test "raises for a key that does not exist" do
      assert_raise KeyError, fn -> Labels.t(%{}, :not_a_label) end
    end
  end
end
