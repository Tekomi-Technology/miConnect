# Which eTelecom extension each agent's softphone uses for Zalo OA calls through eTelecom. The
# extension's outbound hotline (set in eTelecom) must be the OA for calls to go out over Zalo.
class Api::V1::Accounts::EtelecomExtensionsController < Api::V1::Accounts::BaseController
  before_action :check_authorization

  def index
    account_users = Current.account.account_users.includes(:user).order(:id)
    render json: { payload: account_users.map { |account_user| serialize(account_user) } }
  end

  # :id is the agent's user id.
  def update
    account_user = Current.account.account_users.find_by!(user_id: params[:id])
    account_user.update!(etelecom_extension_number: params[:extension_number].to_s.strip.presence)
    render json: serialize(account_user)
  end

  private

  def check_authorization
    raise Pundit::NotAuthorizedError unless Current.account.feature_enabled?('channel_zalo_oa')

    authorize(EtelecomShop, :update?)
  end

  def serialize(account_user)
    {
      user_id: account_user.user_id,
      name: account_user.user.name,
      email: account_user.user.email,
      extension_number: account_user.etelecom_extension_number
    }
  end
end
