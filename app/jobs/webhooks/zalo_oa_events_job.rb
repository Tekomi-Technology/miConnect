class Webhooks::ZaloOaEventsJob < MutexApplicationJob
  queue_as :low
  # Retry budget (19 × 2s = 38s) must exceed the 30s lock TTL set in `perform`, otherwise a
  # webhook arriving just after the lock is taken can exhaust retries and silently drop its message.
  retry_on LockAcquisitionError, wait: 2.seconds, attempts: 20

  # Delivery receipts for messages the OA sent (ZBS templates and CS messages). Unlike other user_*
  # events, the OA is the sender here and the recipient is the user (a phone number for ZBS).
  DELIVERY_EVENTS = %w[user_received_message].freeze

  def self.oa_id(params)
    event_name = params[:event_name].to_s
    oa_is_recipient = event_name.start_with?('user_') && DELIVERY_EVENTS.exclude?(event_name)
    (oa_is_recipient ? params.dig(:recipient, :id) : params.dig(:sender, :id)).to_s
  end

  def perform(params = {})
    params = params.with_indifferent_access
    channel = find_channel(params)
    return if channel.blank? || channel.inbox.blank?

    if params[:event_name].to_s == 'user_submit_info'
      ZaloOa::SharedInfoService.new(inbox: channel.inbox, params: params).perform
      return
    end

    return mark_delivered(channel.inbox, params) if DELIVERY_EVENTS.include?(params[:event_name].to_s)

    # Serialize per (inbox, user) so the first event creates the conversation and the rest append.
    # 30s TTL covers the attachment download; the 1s default expires mid-processing.
    key = format(::Redis::Alfred::ZALO_OA_MESSAGE_MUTEX, inbox_id: channel.inbox.id, user_id: user_id(params))
    with_lock(key, 30.seconds) do
      ZaloOa::IncomingMessageService.new(inbox: channel.inbox, params: params).perform
    end
  end

  private

  def find_channel(params)
    oa_id = self.class.oa_id(params)
    Channel::ZaloOa.find_by(oa_id: oa_id) if oa_id.present?
  end

  # A receipt can only move a sent message forward; a failed or already-read message keeps its status.
  def mark_delivered(inbox, params)
    message = inbox.messages.outgoing.find_by(source_id: params.dig(:message, :msg_id).to_s)
    message.update!(status: :delivered) if message&.sent?
  end

  def user_id(params)
    params['event_name'].to_s.start_with?('user_') ? params.dig('sender', 'id') : params.dig('recipient', 'id')
  end
end
