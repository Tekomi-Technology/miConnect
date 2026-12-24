# Keeps the most recent raw requests eTelecom sent us (headers, query, body) in Redis. eTelecom
# documents neither the format nor the signature of what it forwards, so these samples are what
# the real event handling is written against. Read them from a Rails console:
#   Etelecom::WebhookCapture.recent(10)
class Etelecom::WebhookCapture
  REDIS_KEY = 'etelecom:webhook_captures'.freeze
  MAX_ENTRIES = 500
  RETENTION = 14.days
  MAX_BODY_BYTES = 64.kilobytes

  def self.recent(limit = 20)
    ::Redis::Alfred.lrange(REDIS_KEY, 0, limit - 1).map { |entry| JSON.parse(entry) }
  end

  # source says where the request came in, e.g. "capture" or "zalo_oa:<channel id>".
  def self.store(request, source:)
    body = request.raw_post.to_s
    entry = {
      source: source,
      received_at: Time.current.iso8601(3),
      remote_ip: request.remote_ip,
      query: request.query_parameters,
      headers: headers_of(request),
      body_bytes: body.bytesize,
      body: body.byteslice(0, MAX_BODY_BYTES).to_s.scrub
    }
    ::Redis::Alfred.with do |conn|
      conn.multi do |tx|
        tx.lpush(REDIS_KEY, entry.to_json)
        tx.ltrim(REDIS_KEY, 0, MAX_ENTRIES - 1)
        tx.expire(REDIS_KEY, RETENTION.to_i)
      end
    end
  end

  # Every HTTP header the caller sent, with Rack's HTTP_FOO_BAR keys turned back into Foo-Bar.
  def self.headers_of(request)
    headers = request.headers.env.filter_map do |key, value|
      next unless key.start_with?('HTTP_')

      [key.delete_prefix('HTTP_').split('_').map(&:capitalize).join('-'), value.to_s]
    end.to_h
    headers['Content-Type'] = request.content_type.to_s if request.content_type.present?
    headers
  end
  private_class_method :headers_of
end
