# eTelecom's shop API (https://docs.etelecom.vn/tich-hop-api): every call is
# `POST <base_url>.<Service>/<Method>` with a JSON body and a Bearer api_key. Errors come back
# as HTTP 4xx/5xx with `{ "code": "...", "msg": "..." }`.
class Etelecom::Client
  class Error < StandardError
    # Twirp-style codes that mean "try again later" rather than "this request is wrong". "internal" is
    # left out: the request may already have taken effect (a message sent), so retrying could duplicate it.
    TRANSIENT_CODES = %w[unavailable deadline_exceeded resource_exhausted].freeze

    attr_reader :code

    def initialize(message = nil, code: nil)
      super(message)
      @code = code
    end

    def transient?
      TRANSIENT_CODES.include?(code)
    end
  end

  TIMEOUT = 20

  pattr_initialize [:base_url!, :api_key!]

  def current_account
    call('Misc/CurrentAccount')
  end

  # Returns the Zalo permission URL that asks the OA admin to authorize the app for eTelecom.
  def authorize_oa(app_id:, app_secret:, redirect_uri:)
    call('Zalo/AuthorizeOA', app_id: app_id, app_secret: app_secret, redirect_uri: redirect_uri).fetch('url')
  end

  # Exchanges the code Zalo sent to our callback; eTelecom keeps the resulting tokens.
  def connect_oa(code:, oa_id:, state:)
    call('Zalo/ConnectOA', code: code, oa_id: oa_id, state: state.to_i)
  end

  def shop_oa(oa_id)
    call('Zalo/GetShopOA', oa_id: oa_id)
  end

  def update_oa_webhook(oa_id:, webhook_url:)
    call('Zalo/UpdateShopOA', oa_id: oa_id, webhook_url: webhook_url)
  end

  def follower(oa_id:, user_id:)
    call('Zalo/ListFollowers', filter: { oa_id: oa_id, zl_user_id: user_id }, paging: { limit: 1 })['followers']&.first
  end

  def send_text(oa_id:, user_id:, text:)
    send_message('Zalo/OASendText', oa_id, user_id, text: text)
  end

  def send_image(oa_id:, user_id:, attachment_id:, text: nil)
    send_message('Zalo/OASendImage', oa_id, user_id, { attachment_id: attachment_id, text: text }.compact)
  end

  def send_file(oa_id:, user_id:, token:)
    send_message('Zalo/OASendFile', oa_id, user_id, token: token)
  end

  # Returns error_code (Zalo's call consent code), message and expired_time.
  def check_consent(oa_id:, phone:)
    call('Zalo/CheckConsent', oa_id: oa_id, phone: phone)
  end

  # reason_code is one of eTelecom's names (product_service_consulting, ...); see ZaloOa::CallConsent.
  def request_consent(oa_id:, phone:, call_type:, reason_code:)
    call('Zalo/RequestConsent', oa_id: oa_id, phone: phone, call_type: call_type, reason_code: reason_code)
  end

  # SIP login for one extension: extension_password and tenant_domain.
  def extension_info(extension_number)
    call('Etelecom/GetExtensionInfo', extension_number: extension_number)
  end

  # PBX connection details, including websocket_url for WebRTC softphones.
  def driver_config
    call('Etelecom/GetDriverConfig')
  end

  # type is "image" or "file"; the returned token is what OASendImage / OASendFile take.
  def upload_file(oa_id:, type:, file:)
    response = HTTParty.post("#{base_url}.OA/UploadFile", headers: auth_header, timeout: TIMEOUT,
                                                          body: { type: type, oa_id: oa_id, file: file })
    parse(response).fetch('token')
  end

  def call(method_path, body = {})
    response = HTTParty.post("#{base_url}.#{method_path}", headers: auth_header.merge('Content-Type' => 'application/json'),
                                                           body: body.to_json, timeout: TIMEOUT)
    parse(response)
  rescue Net::OpenTimeout, Net::ReadTimeout, Errno::ECONNREFUSED, Errno::ECONNRESET, SocketError => e
    raise Error.new("eTelecom #{method_path}: #{e.message}", code: 'unavailable')
  end

  private

  def send_message(method_path, oa_id, user_id, message)
    call(method_path, oa_id: oa_id, recipient: { user_id: user_id }, message: message).fetch('msg_id')
  end

  def auth_header
    { 'Authorization' => "Bearer #{api_key}" }
  end

  def parse(response)
    body = response.parsed_response
    body = {} unless body.is_a?(Hash)
    return body if response.code == 200

    raise Error.new("eTelecom #{response.request.path}: #{body['msg'].presence || "HTTP #{response.code}"}",
                    code: body['code'].presence || 'unavailable')
  end
end
