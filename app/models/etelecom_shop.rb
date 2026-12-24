# == Schema Information
#
# Table name: etelecom_shops
#
#  id          :bigint           not null, primary key
#  api_key     :text             not null
#  environment :string           default("production"), not null
#  shop_name   :string
#  created_at  :datetime         not null
#  updated_at  :datetime         not null
#  account_id  :bigint           not null
#  shop_id     :string
#
# Indexes
#
#  index_etelecom_shops_on_account_id  (account_id) UNIQUE
#
# The eTelecom shop an account uses for Zalo OA chat and calls. eTelecom issues a separate
# api_key per environment, so the environment decides which API host the key works against.
class EtelecomShop < ApplicationRecord
  BASE_URLS = {
    'production' => 'https://api.etelecom.vn/v1/shop',
    'sandbox' => 'https://api-sandbox.etelecom.vn/v1/shop'
  }.freeze

  belongs_to :account

  # Same guard as Channel::ZaloOa: installs without encryption keys keep the key in plain text.
  encrypts :api_key if Chatwoot.encryption_configured?

  validates :account_id, uniqueness: true
  validates :environment, inclusion: { in: BASE_URLS.keys }
  validates :api_key, presence: true

  def client
    Etelecom::Client.new(base_url: BASE_URLS.fetch(environment), api_key: api_key)
  end
end
