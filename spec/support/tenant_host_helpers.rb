# frozen_string_literal: true

# An account only accepts API requests whose host matches its `subdomain`
# (see EnsureCurrentAccountHelper#account_host_matches?). Request specs call
# account-scoped paths on the default integration host (www.example.com) and
# `*_url` helpers on the default URL host of the test environment (localhost,
# see config/environments/test.rb), so send each such request to the host of
# the account named in its path. A spec that picks another host, with `host!`
# or a full URL on a different host, keeps it.
module TenantHostHelpers
  ACCOUNT_PATH = %r{/accounts/(\d+)(?=[/?.]|\z)}

  def process(method, path, **)
    tenant_host = tenant_host_for(path)
    return super unless tenant_host

    default_host = host
    self.host = tenant_host
    begin
      super(method, path_without_host(path), **)
    ensure
      self.host = default_host
    end
  end

  private

  def tenant_host_for(path)
    return unless host == ActionDispatch::Integration::Session::DEFAULT_HOST

    uri = URI.parse(path.to_s)
    return if uri.host && default_hosts.exclude?(uri.host)

    account_id = uri.path.to_s[ACCOUNT_PATH, 1]
    Account.find_by(id: account_id)&.subdomain if account_id
  rescue URI::InvalidURIError
    nil
  end

  def default_hosts
    url_host = Rails.application.routes.default_url_options[:host].to_s
    [ActionDispatch::Integration::Session::DEFAULT_HOST, URI.parse(url_host).host || url_host]
  end

  def path_without_host(path)
    uri = URI.parse(path.to_s)
    uri.host ? uri.request_uri : path
  end
end

ActionDispatch::Integration::Session.prepend(TenantHostHelpers)
