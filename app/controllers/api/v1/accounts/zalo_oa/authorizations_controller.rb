class Api::V1::Accounts::ZaloOa::AuthorizationsController < Api::V1::Accounts::BaseController
  before_action :authorize_request

  rescue_from Etelecom::Client::Error do |error|
    render_could_not_create_error(error.message)
  end

  # Both providers end at ZaloOa::CallbacksController, which finds the pending request by the
  # state Zalo echoes back. Directly we choose the state; through eTelecom, eTelecom builds the
  # permission URL and picks the state itself, so we read it out of that URL.
  def create
    url, state = etelecom? ? etelecom_permission : direct_permission
    ::Redis::Alfred.setex(cache_key(state), pending_payload.to_json, 15.minutes)
    render json: { redirect_url: url }
  end

  private

  def direct_permission
    state = SecureRandom.hex(24)
    [ZaloOa::Client.permission_url(app_id: permitted_params[:app_id], redirect_uri: callback_url, state: state), state]
  end

  def etelecom_permission
    url = etelecom_shop.client.authorize_oa(app_id: permitted_params[:app_id], app_secret: permitted_params[:app_secret],
                                            redirect_uri: callback_url)
    state = Rack::Utils.parse_query(URI.parse(url).query)['state']
    raise Etelecom::Client::Error, "eTelecom permission URL has no state: #{url}" if state.blank?

    [url, state]
  end

  def authorize_request
    raise Pundit::NotAuthorizedError unless Current.account.feature_enabled?('channel_zalo_oa')

    authorize ::Inbox, :create?
  end

  def etelecom?
    permitted_params[:provider] == 'etelecom'
  end

  def etelecom_shop
    Current.account.etelecom_shop || raise(Etelecom::Client::Error, I18n.t('errors.zalo_oa.etelecom.shop_missing'))
  end

  def callback_url
    "#{ENV.fetch('FRONTEND_URL', nil)}/zalo_oa/callback"
  end

  def pending_payload
    {
      account_id: Current.account.id,
      provider: etelecom? ? 'etelecom' : 'direct',
      app_id: permitted_params[:app_id],
      app_secret: permitted_params[:app_secret],
      oa_secret_key: permitted_params[:oa_secret_key]
    }
  end

  def cache_key(state)
    "zalo_oa:pending:#{state}"
  end

  def permitted_params
    params.permit(:app_id, :app_secret, :oa_secret_key, :provider)
  end
end
