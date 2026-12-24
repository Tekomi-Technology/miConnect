# Temporary endpoint that records whatever eTelecom posts to it, so we can learn the real payload
# format and signature scheme of its Zalo OA forwarding (Zalo/UpdateShopOA) and shop webhooks
# (call_log, zl_oa_message) before building the real handlers. eTelecom publishes neither.
#
# Point a test OA's webhook_url (or a shop webhook) at /webhooks/etelecom/capture/<ETELECOM_CAPTURE_TOKEN>,
# trigger events, then read them back from a Rails console:
#   Webhooks::Etelecom::CapturesController.recent(10)
class Webhooks::Etelecom::CapturesController < ActionController::API
  REDIS_KEY = 'etelecom:webhook_captures'.freeze
  MAX_ENTRIES = 500
  RETENTION = 14.days
  MAX_BODY_BYTES = 64.kilobytes

  def self.recent(limit = 20)
    ::Redis::Alfred.lrange(REDIS_KEY, 0, limit - 1).map { |entry| JSON.parse(entry) }
  end

  def create
    return head :not_found unless valid_token?

    entry = capture_entry
    store(entry)
    Rails.logger.info({ event: 'etelecom_webhook.captured', content_type: entry[:headers]['Content-Type'],
                        body_bytes: entry[:body_bytes] }.to_json)

    # eTelecom treats anything but HTTP 200 with the exact body "ok" as a failure, retries, and
    # eventually disables the webhook.
    render plain: 'ok', status: :ok
  end

  private

  def valid_token?
    expected = ENV.fetch('ETELECOM_CAPTURE_TOKEN', nil).to_s
    received = params[:token].to_s
    expected.present? && received.bytesize == expected.bytesize &&
      ActiveSupport::SecurityUtils.secure_compare(received, expected)
  end

  def capture_entry
    body = request.raw_post.to_s
    {
      received_at: Time.current.iso8601(3),
      remote_ip: request.remote_ip,
      query: request.query_parameters,
      headers: captured_headers,
      body_bytes: body.bytesize,
      body: body.byteslice(0, MAX_BODY_BYTES).to_s.scrub
    }
  end

  # Every HTTP header the caller sent, with Rack's HTTP_FOO_BAR keys turned back into Foo-Bar.
  def captured_headers
    headers = request.headers.env.filter_map do |key, value|
      next unless key.start_with?('HTTP_')

      [key.delete_prefix('HTTP_').split('_').map(&:capitalize).join('-'), value.to_s]
    end.to_h
    headers['Content-Type'] = request.content_type.to_s if request.content_type.present?
    headers
  end

  def store(entry)
    $alfred.with do |conn|
      conn.multi do |tx|
        tx.lpush(REDIS_KEY, entry.to_json)
        tx.ltrim(REDIS_KEY, 0, MAX_ENTRIES - 1)
        tx.expire(REDIS_KEY, RETENTION.to_i)
      end
    end
  end
end
