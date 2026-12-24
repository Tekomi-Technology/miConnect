class CreateEtelecomShops < ActiveRecord::Migration[7.2]
  def change
    create_table :etelecom_shops do |t|
      t.references :account, null: false, index: { unique: true }
      t.string :environment, null: false, default: 'production'
      t.text :api_key, null: false
      t.string :shop_id
      t.string :shop_name
      t.timestamps
    end
  end
end
