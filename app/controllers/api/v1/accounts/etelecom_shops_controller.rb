# The account's eTelecom shop: the api_key Zalo OA inboxes connected through eTelecom use.
class Api::V1::Accounts::EtelecomShopsController < Api::V1::Accounts::BaseController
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
