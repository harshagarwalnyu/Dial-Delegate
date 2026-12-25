class AddUniqueIndexToUsersEmail < ActiveRecord::Migration[8.1]
  # Emails are stored lowercased (User normalizes them), so a plain unique index is enough.
  def change
    add_index :users, :email, unique: true
  end
end
