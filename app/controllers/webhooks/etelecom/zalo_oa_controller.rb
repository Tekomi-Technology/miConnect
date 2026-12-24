# Receives the Zalo events eTelecom forwards for one OA connected through eTelecom. The URL token
# identifies (and authenticates) the channel; see Channel::ZaloOa#etelecom_webhook_url.
#
# eTelecom has not documented the forwarded format or its signature, so for now every request is
# recorded with Etelecom::WebhookCapture; turning them into conversations comes once real samples
# are in.
class Webhooks::Etelecom::ZaloOaController < ActionController::API
  def create
    channel = Channel::ZaloOa.find_by(provider: 'etelecom', etelecom_webhook_token: params[:token].to_s)
    return head :not_found if channel.blank?

    Etelecom::WebhookCapture.store(request, source: "zalo_oa:#{channel.id}")
    render plain: 'ok'
  end
end
