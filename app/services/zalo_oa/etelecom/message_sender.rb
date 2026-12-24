# Sends replies for a Zalo OA connected through eTelecom, using eTelecom's OASend* APIs instead of
# Zalo's. It keeps ZaloOa::MessageSender's interface, errors and attachment preparation, so
# ZaloOa::SendOnZaloOaService works the same with either provider.
class ZaloOa::Etelecom::MessageSender < ZaloOa::MessageSender
  # eTelecom's text API has no quote field, so a reply is sent as a plain message.
  def send_text(user_id, text, _quoted_message_id = nil)
    deliver { client.send_text(oa_id: channel.oa_id, user_id: user_id, text: text) }
  end

  def send_attachment(user_id, attachment, caption)
    raise PermanentError, localized('errors.zalo_oa.etelecom.groups_unsupported') if group

    super
  end

  private

  def send_image(user_id, attachment, caption)
    token = upload('image', image_tempfile_path(attachment))
    deliver { client.send_image(oa_id: channel.oa_id, user_id: user_id, attachment_id: token, text: caption.presence) }
  end

  # eTelecom's file API takes no text, so a caption follows as its own message. Its id is marked as
  # ours so the forwarded echo of it is not shown as a second, incoming copy.
  def send_file(user_id, attachment, caption)
    token = upload('file', save_attachment_to_tempfile(attachment))
    message_id = deliver { client.send_file(oa_id: channel.oa_id, user_id: user_id, token: token) }
    if caption.present?
      caption_id = send_text(user_id, caption)
      ::Redis::Alfred.setex(format(::Redis::Alfred::ZALO_OA_SENT_MESSAGE, inbox_id: channel.inbox.id, zalo_message_id: caption_id), true)
    end
    message_id
  end

  def upload(type, temp_file_path)
    File.open(temp_file_path, 'rb') { |file| client.upload_file(oa_id: channel.oa_id, type: type, file: file) }
  rescue Etelecom::Client::Error => e
    raise RetryableError, e.message if e.transient?

    raise FileRejectedError, "upload rejected: #{e.message}"
  ensure
    File.delete(temp_file_path) if temp_file_path && File.exist?(temp_file_path)
  end

  def deliver
    raise PermanentError, localized('errors.zalo_oa.etelecom.groups_unsupported') if group

    yield
  rescue Etelecom::Client::Error => e
    raise RetryableError, e.message if e.transient?

    raise PermanentError, e.message
  end

  # Stored on the failed message, so it is shown in the account's language rather than the job's.
  def localized(key)
    I18n.with_locale(channel.account.locale) { I18n.t(key) }
  end

  def client
    @client ||= channel.etelecom_client
  end
end
