class Api::V1::Accounts::Inboxes::ZbsMessagesController < Api::V1::Accounts::BaseController
  before_action :fetch_inbox

  rescue_from(ZaloOa::Zbs::SendTemplateService::InvalidRequest) { |error| render_could_not_create_error(error.message) }

  def create
    message = ZaloOa::Zbs::SendTemplateService.new(
      inbox: @inbox,
      contact: Current.account.contacts.find(params.require(:contact_id)),
      template_id: params.require(:template_id),
      template_data: params.fetch(:template_data, {}).permit!.to_h,
      sender: Current.user
    ).perform
    render json: { message_id: message.id, conversation_id: message.conversation.display_id }, status: :created
  end

  private

  def fetch_inbox
    @inbox = Current.account.inboxes.where(channel_type: 'Channel::ZaloOa').find(params[:inbox_id])
    authorize @inbox, :show?
  end
end
