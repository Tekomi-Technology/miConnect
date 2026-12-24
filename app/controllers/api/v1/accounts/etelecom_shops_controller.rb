# The account's eTelecom shop: the api_key Zalo OA inboxes connected through eTelecom use.
class Api::V1::Accounts::EtelecomShopsController < Api::V1::Accounts::BaseController
  # eTelecom's documented WebRTC endpoint, used when GetDriverConfig does not name one.
  DEFAULT_WSS_URL = 'wss://sip.etelecom.vn:10443'.freeze

  before_action :check_authorization

  rescue_from Etelecom::Client::Error do |error|
    render_could_not_create_error(error.message)
  end

  def show
    render json: serialize(Current.account.etelecom_shop)
  end

  # Saving verifies the key against eTelecom first, so a wrong key or environment is reported
  # here instead of when an agent connects an OA.
  def update
    shop = Current.account.etelecom_shop || Current.account.build_etelecom_shop
    shop.assign_attributes(permitted_params.compact_blank)
    shop.validate!
    current = shop.client.current_account
    details = current['shop'] || current
    shop.update!(shop_id: details['id'].to_s.presence, shop_name: details['name'].presence)
    render json: serialize(shop)
  end

  def destroy
    Current.account.etelecom_shop&.destroy!
    head :ok
  end

  # SIP login for the current agent's eTelecom extension, in the shape the dashboard softphone
  # takes for the company PBX (see InboxesController#phone_credentials).
  def sip_credentials
    shop = Current.account.etelecom_shop
    extension_number = Current.account_user.etelecom_extension_number
    missing = shop.blank? || extension_number.blank?
    return render json: { error: I18n.t('errors.zalo_oa.etelecom.extension_missing') }, status: :not_found if missing

    client = shop.client
    extension = client.extension_info(extension_number)
    render json: {
      wss_url: client.driver_config['websocket_url'].presence || DEFAULT_WSS_URL,
      sip_domain: extension.fetch('tenant_domain'),
      sip_username: extension_number,
      sip_password: extension.fetch('extension_password'),
      ice_servers: []
    }
  end

  private

  def check_authorization
    raise Pundit::NotAuthorizedError unless Current.account.feature_enabled?('channel_zalo_oa')

    authorize(EtelecomShop)
  end

  def permitted_params
    params.permit(:environment, :api_key)
  end

  # The api_key is write-only: the dashboard only learns whether one is saved.
  def serialize(shop)
    return { configured: false } if shop.blank?

    { configured: true, environment: shop.environment, shop_id: shop.shop_id, shop_name: shop.shop_name }
  end
end
