# Records whatever eTelecom posts here, for webhooks not yet tied to a channel (the shop's
# call_log / zl_oa_message webhooks, or a test OA). Enabled only when ETELECOM_CAPTURE_TOKEN is set:
#   POST /webhooks/etelecom/capture/<ETELECOM_CAPTURE_TOKEN>
class Webhooks::Etelecom::CapturesController < ActionController::API
  def create
    return head :not_found unless valid_token?

    Etelecom::WebhookCapture.store(request, source: 'capture')
    # eTelecom treats anything but HTTP 200 with the exact body "ok" as a failure, retries, and
    # eventually disables the webhook.
    render plain: 'ok'
  end

  private

  def valid_token?
    expected = ENV.fetch('ETELECOM_CAPTURE_TOKEN', nil).to_s
    received = params[:token].to_s
    expected.present? && received.bytesize == expected.bytesize &&
      ActiveSupport::SecurityUtils.secure_compare(received, expected)
  end
end
