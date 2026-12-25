class BackfillUserRoles < ActiveRecord::Migration[8.1]
  # The role default only covers new rows; accounts created before it can still have no role.
  def up
    execute "UPDATE users SET role = 'user' WHERE role IS NULL"
  end

  def down
    # Nothing to undo: we can't tell which accounts had no role before.
  end
end
