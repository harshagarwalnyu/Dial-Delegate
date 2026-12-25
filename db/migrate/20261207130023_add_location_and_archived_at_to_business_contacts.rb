class AddLocationAndArchivedAtToBusinessContacts < ActiveRecord::Migration[8.1]
  def change
    # Service Finder (feature 1) adds location in an earlier migration.
    add_column :business_contacts, :location, :string unless column_exists?(:business_contacts, :location)
    add_column :business_contacts, :archived_at, :datetime
  end
end
