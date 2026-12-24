class ZaloOa::CallbacksController < ApplicationController
  def show
    raw = ::Redis::Alfred.get(cache_key)
    pending = raw.present? ? JSON.parse(raw).with_indifferent_access : nil
    # Capture the account before any early return so error redirects land on the right account.
    @account_id = pending[:account_id] if pending.present?
    return redirect_to_dashboard_with_error if pending.blank? || params[:code].blank?

    ::Redis::Alfred.delete(cache_key)
    inbox = pending[:provider] == 'etelecom' ? build_etelecom_inbox(pending) : build_direct_inbox(pending)
    redirect_to app_zalo_oa_inbox_agents_url(account_id: @account_id, inbox_id: inbox.id)
  rescue StandardError => e
    ChatwootExceptionTracker.new(e).capture_exception
    redirect_to_dashboard_with_error
  end

  private

  # eTelecom exchanges the code and keeps the Zalo tokens; we keep the app credentials (the OA
  # secret key is needed to verify forwarded events) and tell eTelecom where to forward them.
  def build_etelecom_inbox(pending)
    account = Account.find(pending[:account_id])
    client = account.etelecom_shop.client
    connected_oa = client.connect_oa(code: params[:code], oa_id: params[:oa_id], state: params[:state])

    inbox = ActiveRecord::Base.transaction do
      channel = account.zalo_oa_channels.create!(etelecom_channel_attributes(pending, connected_oa))
      account.inboxes.create!(name: connected_oa['name'].presence || channel.name, channel: channel)
    end
    client.update_oa_webhook(oa_id: inbox.channel.oa_id, webhook_url: inbox.channel.etelecom_webhook_url)
    inbox
  end

  def etelecom_channel_attributes(pending, connected_oa)
    {
      provider: 'etelecom',
      oa_id: connected_oa['oa_id'].presence || params[:oa_id],
      oa_name: connected_oa['name'],
      app_id: pending[:app_id],
      app_secret: pending[:app_secret],
      oa_secret_key: pending[:oa_secret_key],
      etelecom_expires_at: connected_oa['expires_at']
    }
  end

  # Backfill reads Zalo's conversation history directly, which an eTelecom-connected OA can't.
  def build_direct_inbox(pending)
    inbox = build_inbox(pending)
    ZaloOa::BackfillJob.perform_later(inbox.channel.id)
    inbox
  end

  def build_inbox(pending)
    tokens = ZaloOa::Client.exchange_code(app_id: pending[:app_id], app_secret: pending[:app_secret], code: params[:code])
    profile = ZaloOa::Client.fetch_oa_profile(tokens[:access_token])
    account = Account.find(pending[:account_id])

    ActiveRecord::Base.transaction do
      channel = account.zalo_oa_channels.create!(channel_attributes(pending, tokens, profile))
      account.inboxes.create!(name: profile[:name].presence || channel.name, channel: channel)
    end
  end

  def channel_attributes(pending, tokens, profile)
    {
      oa_id: profile[:oa_id],
      oa_name: profile[:name],
      app_id: pending[:app_id],
      app_secret: pending[:app_secret],
      oa_secret_key: pending[:oa_secret_key],
      access_token: tokens[:access_token],
      refresh_token: tokens[:refresh_token],
      token_expires_at: Time.current + tokens[:expires_in].seconds
    }
  end

  def cache_key
    "zalo_oa:pending:#{params[:state]}"
  end

  def redirect_to_dashboard_with_error
    return redirect_to '/app' if @account_id.blank?

    redirect_to "/app/accounts/#{@account_id}/settings/inboxes/new"
  end
end
