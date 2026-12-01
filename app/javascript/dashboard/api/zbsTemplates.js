/* global axios */
import ApiClient from './ApiClient';

class ZbsTemplatesAPI extends ApiClient {
  constructor() {
    super('inboxes', { accountScoped: true });
  }

  getAll(inboxId) {
    return axios.get(`${this.url}/${inboxId}/zbs_templates`);
  }

  sync(inboxId) {
    return axios.post(`${this.url}/${inboxId}/zbs_templates/sync`);
  }

  sendMessage(inboxId, { contactId, templateId, templateData }) {
    return axios.post(`${this.url}/${inboxId}/zbs_messages`, {
      contact_id: contactId,
      template_id: templateId,
      template_data: templateData,
    });
  }
}

export default new ZbsTemplatesAPI();
