# Sends a template designed in miConnect to Zalo for review: a draft is created, a template Zalo
# rejected is edited and resubmitted. The designer stores its own simple layout (header, title,
# paragraph/table blocks, buttons); this maps it to Zalo's header/body/footer components.
class ZaloOa::Zbs::TemplateSubmitService
  pattr_initialize [:design!]

  def perform
    access_token = design.inbox.channel.valid_access_token
    data = if design.rejected? && design.zalo_template_id.present?
             ZaloOa::Client.edit_zbs_template(access_token, design.zalo_template_id, template)
           else
             ZaloOa::Client.create_zbs_template(access_token, template)
           end
    design.update!(status: :pending_review, zalo_template_id: data['template_id'].to_s, preview_url: data['preview_url'],
                   rejection_reason: nil, submitted_at: Time.current)
  end

  private

  def layout
    design.layout.with_indifferent_access
  end

  def template
    {
      template_name: design.name,
      template_type: design.template_type.to_s,
      tag: design.tag.to_s,
      layout: { header: { components: [header] }, body: { components: body }, footer: footer }.compact,
      params: zalo_params,
      note: design.note.presence,
      tracking_id: "design-#{design.id}"
    }.compact
  end

  def zalo_params
    design.params.map { |param| { name: param['name'], type: param['type'].to_s, sample_value: param['sample_value'].to_s } }
  end

  def header
    header = layout[:header] || {}
    return { IMAGES: { items: [attachment(header[:image])] } } if header[:type] == 'image'

    { LOGO: { light: attachment(header[:light]), dark: attachment(header[:dark]) } }
  end

  def attachment(image)
    { type: 'IMAGE', media_id: image&.dig(:media_id) }
  end

  def body
    [{ TITLE: { value: layout[:title] } }] + Array(layout[:blocks]).map do |block|
      next { TABLE: { rows: block[:rows].map { |row| row.slice(:title, :value) } } } if block[:type] == 'table'

      { PARAGRAPH: { value: block[:text] } }
    end
  end

  def footer
    buttons = Array(layout[:buttons]).map { |button| { type: button[:type].to_i, title: button[:title], content: button[:content] } }
    { components: [{ BUTTONS: { items: buttons } }] } if buttons.any?
  end
end
