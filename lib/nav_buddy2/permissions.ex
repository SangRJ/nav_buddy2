defmodule NavBuddy2.Permissions do
  @moduledoc """
  Permission checking utilities.

  Delegates to the configured `NavBuddy2.PermissionResolver` implementation
  to decide whether a navigation element should be rendered for a user.

  The rules, in order:

    1. Elements without a `:permission` (or with `permission: nil`) are always rendered.
    2. When no `:permission_resolver` is configured, every element is rendered.
    3. When a resolver is configured and the user is `nil` (for example a signed-out
       visitor), permission-gated elements are hidden and the resolver is not called.
    4. Otherwise the resolver's `can?/2` decides.
  """

  @doc """
  Returns `true` if the element should be rendered for the user.
  """
  @spec can_render?(map(), any()) :: boolean()
  def can_render?(%{permission: nil}, _user), do: true

  def can_render?(%{permission: permission}, user) do
    case Application.get_env(:nav_buddy2, :permission_resolver) do
      nil -> true
      _resolver when is_nil(user) -> false
      resolver -> resolve(resolver, user, permission)
    end
  end

  def can_render?(_element, _user), do: true

  defp resolve(resolver, user, permission) do
    if Code.ensure_loaded?(resolver) and function_exported?(resolver, :can?, 2) do
      resolver.can?(user, permission) == true
    else
      raise ArgumentError, """
      nav_buddy2 permission resolver #{inspect(resolver)} must implement:

          @behaviour NavBuddy2.PermissionResolver

          def can?(user, permission), do: ...
      """
    end
  end
end
