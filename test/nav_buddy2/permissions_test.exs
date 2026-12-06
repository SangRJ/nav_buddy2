defmodule NavBuddy2.PermissionsTest do
  # Changes application env, so it cannot run concurrently with other tests.
  use ExUnit.Case, async: false

  alias NavBuddy2.{Item, Permissions}

  defmodule ListResolver do
    @behaviour NavBuddy2.PermissionResolver

    # Pattern matches on a map on purpose: calling it with a nil user crashes.
    @impl true
    def can?(%{permissions: permissions}, permission), do: permission in permissions
  end

  defmodule TruthyResolver do
    @behaviour NavBuddy2.PermissionResolver

    @impl true
    def can?(_user, _permission), do: :yes
  end

  defmodule NotAResolver do
  end

  setup do
    previous = Application.get_env(:nav_buddy2, :permission_resolver)
    Application.delete_env(:nav_buddy2, :permission_resolver)

    on_exit(fn ->
      if previous,
        do: Application.put_env(:nav_buddy2, :permission_resolver, previous),
        else: Application.delete_env(:nav_buddy2, :permission_resolver)
    end)
  end

  defp use_resolver(resolver),
    do: Application.put_env(:nav_buddy2, :permission_resolver, resolver)

  test "elements without a permission always render" do
    item = %Item{label: "Open", permission: nil}
    assert Permissions.can_render?(item, nil)
    assert Permissions.can_render?(item, %{})

    use_resolver(ListResolver)
    assert Permissions.can_render?(item, nil)
    assert Permissions.can_render?(item, %{permissions: []})
  end

  test "elements without a :permission key render" do
    assert Permissions.can_render?(%{label: "plain map"}, nil)
  end

  describe "without a resolver" do
    test "permission-gated elements render for a user" do
      assert Permissions.can_render?(%Item{label: "Admin", permission: :admin}, %{})
    end

    test "permission-gated elements render for a nil user too" do
      assert Permissions.can_render?(%Item{label: "Admin", permission: :admin}, nil)
    end
  end

  describe "with a resolver" do
    setup do
      use_resolver(ListResolver)
      :ok
    end

    test "the resolver decides" do
      item = %Item{label: "Admin", permission: :admin}
      assert Permissions.can_render?(item, %{permissions: [:admin]})
      refute Permissions.can_render?(item, %{permissions: [:view]})
    end

    test "a nil user sees no gated element and the resolver is not called" do
      refute Permissions.can_render?(%Item{label: "Admin", permission: :admin}, nil)
    end

    test "only a literal true grants access" do
      use_resolver(TruthyResolver)
      refute Permissions.can_render?(%Item{label: "Admin", permission: :admin}, %{})
    end

    test "a module without can?/2 raises a helpful error" do
      use_resolver(NotAResolver)

      assert_raise ArgumentError, ~r/must implement/, fn ->
        Permissions.can_render?(%Item{label: "Admin", permission: :admin}, %{})
      end
    end
  end
end
