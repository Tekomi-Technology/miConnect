# == Schema Information
#
# Table name: channel_zalo_oa
#
#  id                      :bigint           not null, primary key
#  access_token            :text
#  app_secret              :text             not null
#  backfill_watermark_ms   :bigint           default(0), not null
#  etelecom_expires_at     :datetime
#  etelecom_webhook_token  :string
#  oa_name                 :string
#  oa_secret_key           :text
#  provider                :string           default("direct"), not null
#  refresh_token           :text
#  token_expires_at        :datetime
#  zbs_templates           :jsonb            not null
#  zbs_templates_synced_at :datetime
#  created_at              :datetime         not null
#  updated_at              :datetime         not null
#  account_id              :integer          not null
#  app_id                  :string           not null
#  oa_id                   :string           not null
#
# Indexes
#
#  index_channel_zalo_oa_on_etelecom_webhook_token  (etelecom_webhook_token) UNIQUE
#  index_channel_zalo_oa_on_oa_id                   (oa_id) UNIQUE
#
class Channel::ZaloOa < ApplicationRecord
  include Channelable

  self.table_name = 'channel_zalo_oa'

  # TODO: Remove guard once encryption keys become mandatory (target 3-4 releases out).
  if Chatwoot.encryption_configured?
    encrypts :app_secret
    encrypts :oa_secret_key
    encrypts :access_token
    encrypts :refresh_token
  end

  # Channels are created via the OAuth callback (not the generic inbox-create endpoint), so
  # oa_id is intentionally absent here; this list only governs credential rotation on update.
  EDITABLE_ATTRS = [:app_id, :app_secret, :oa_secret_key].freeze

  # direct: miConnect holds the Zalo tokens and receives Zalo's webhook itself.
  # etelecom: eTelecom holds the tokens; messages go through its API and events arrive forwarded.
  PROVIDERS = %w[direct etelecom].freeze

  validates :oa_id, presence: true, uniqueness: true
  validates :app_id, presence: true
  validates :app_secret, presence: true
  validates :oa_secret_key, presence: true
  validates :provider, inclusion: { in: PROVIDERS }

  before_create :generate_etelecom_webhook_token, if: :etelecom?

  def name
    'Zalo OA'
  end

  def etelecom?
    provider == 'etelecom'
  end

  def etelecom_client
    account.etelecom_shop.client
  end

  # Where eTelecom forwards this OA's Zalo events (registered with Zalo/UpdateShopOA).
  def etelecom_webhook_url
    "#{ENV.fetch('FRONTEND_URL')}/webhooks/etelecom/zalo_oa/#{etelecom_webhook_token}"
  end

  TOKEN_REFRESH_LEEWAY = 5.minutes

  def valid_access_token
    raise ArgumentError, "Zalo OA channel #{id} is connected through eTelecom and has no Zalo access token" if etelecom?
    return access_token if token_expires_at.present? && token_expires_at > Time.current + TOKEN_REFRESH_LEEWAY

    refresh_access_token!
  end

  def refresh_access_token!
    lock_manager = Redis::LockManager.new
    # Another process is already refreshing; the current token is still valid for
    # TOKEN_REFRESH_LEEWAY, so use it rather than racing for a rotated refresh token.
    return access_token unless lock_manager.lock(refresh_lock_key, 30.seconds)

    begin
      tokens = ZaloOa::Client.refresh_token(app_id: app_id, app_secret: app_secret, refresh_token: refresh_token)
      update!(
        access_token: tokens[:access_token],
        refresh_token: tokens[:refresh_token],
        token_expires_at: Time.current + tokens[:expires_in].seconds
      )
      access_token
    ensure
      lock_manager.unlock(refresh_lock_key)
    end
  end

  private

  def generate_etelecom_webhook_token
    self.etelecom_webhook_token = SecureRandom.base58(32)
  end

  def refresh_lock_key
    format(::Redis::Alfred::ZALO_OA_REFRESH_TOKEN_MUTEX, channel_id: id)
  end
end

Channel::ZaloOa.prepend_mod_with('Channel::ZaloOa')
