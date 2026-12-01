# ZBS templates designed in miConnect for one Zalo OA inbox. A draft or a template Zalo rejected can
# be edited; submit sends it to Zalo for review.
class Api::V1::Accounts::Inboxes::ZbsTemplateDesignsController < Api::V1::Accounts::BaseController
  before_action :check_admin_authorization?
  before_action :fetch_inbox
  before_action :fetch_design, except: [:index, :create, :upload_image]
  before_action :ensure_editable, only: [:update, :submit]

  rescue_from(ZaloOa::Client::Error) { |error| render_could_not_create_error(error.zbs_description) }

  def index
    render json: ZbsTemplateDesign.where(inbox: @inbox).order(updated_at: :desc).map { |design| design_payload(design) }
  end

  def show
    render json: design_payload(@design)
  end

  def create
    design = ZbsTemplateDesign.create!(design_params.merge(account: Current.account, inbox: @inbox, created_by: Current.user))
    render json: design_payload(design), status: :created
  end

  def update
    @design.update!(design_params)
    render json: design_payload(@design)
  end

  def destroy
    @design.destroy!
    head :no_content
  end

  def submit
    ZaloOa::Zbs::TemplateSubmitService.new(design: @design).perform
    render json: design_payload(@design)
  end

  # Logo and header images must be uploaded to Zalo first; the layout then references the media_id.
  def upload_image
    file = params.require(:file)
    render json: { media_id: ZaloOa::Client.upload_zbs_image(@inbox.channel.valid_access_token, file.tempfile) }
  end

  private

  def fetch_inbox
    @inbox = Current.account.inboxes.where(channel_type: 'Channel::ZaloOa').find(params[:inbox_id])
  end

  def fetch_design
    @design = ZbsTemplateDesign.find_by!(inbox: @inbox, id: params[:id])
  end

  # Zalo only lets a template be changed while it is a draft here or after Zalo rejected it.
  def ensure_editable
    return if @design.draft? || @design.rejected?

    render_could_not_create_error(I18n.t('errors.zalo_oa.zbs.design_locked'))
  end

  def design_params
    attributes = params.require(:zbs_template_design)
    attributes.permit(:name, :template_type, :tag, :note).merge(
      layout: attributes.fetch(:layout, {}).permit!.to_h,
      params: attributes.fetch(:params, []).map { |param| param.permit(:name, :type, :sample_value).to_h }
    )
  end

  def design_payload(design)
    design.slice(:id, :name, :template_type, :tag, :layout, :params, :note, :status, :zalo_template_id,
                 :rejection_reason, :preview_url, :submitted_at, :updated_at)
  end
end
