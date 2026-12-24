class AddEtelecomFieldsToChannelZaloOa < ActiveRecord::Migration[7.2]
  def change
    # direct: miConnect holds the Zalo tokens and receives Zalo's webhook itself.
    # etelecom: eTelecom holds the tokens; messages go through its API and events arrive forwarded.
    add_column :channel_zalo_oa, :provider, :string, null: false, default: 'direct'
    add_column :channel_zalo_oa, :etelecom_webhook_token, :string
    add_column :channel_zalo_oa, :etelecom_expires_at, :datetime
    add_index :channel_zalo_oa, :etelecom_webhook_token, unique: true
  end
end
