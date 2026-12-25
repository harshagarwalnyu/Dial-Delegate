class AddLocationToBusinessContacts < ActiveRecord::Migration[8.1]
  def change
    add_column :business_contacts, :location, :string
  end
end
