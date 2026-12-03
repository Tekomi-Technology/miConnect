# Permission to call a contact through a Zalo OA inbox (Zalo Cloud Connect).
class Api::V1::Accounts::Inboxes::ZaloCallsController < Api::V1::Accounts::BaseController
  before_action :fetch_inbox

  rescue_from(ZaloOa::CallConsent::InvalidRequest) { |error| render_could_not_create_error(error.message) }
  rescue_from(ZaloOa::Client::Error) do |error|
    render_could_not_create_error(I18n.t("errors.zalo_oa.call_consent.codes.#{error.code}", default: "Zalo #{error.code}: #{error.message}"))
  end

  def consent
    render json: call_consent.status
  end

  # Zalo charges the OA 440đ per request.
  def request_consent
    render json: call_consent.request(reason_code: params.require(:reason_code), call_type: params.require(:call_type))
  end

  private

  def fetch_inbox
    @inbox = Current.account.inboxes.where(channel_type: 'Channel::ZaloOa').find(params[:inbox_id])
    authorize @inbox, :show?
  end

  def call_consent
    ZaloOa::CallConsent.new(inbox: @inbox, contact: Current.account.contacts.find(params.require(:contact_id)))
  end
end
