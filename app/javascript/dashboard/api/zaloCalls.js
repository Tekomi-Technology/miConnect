/* global axios */
import ApiClient from './ApiClient';

class ZaloCallsAPI extends ApiClient {
  constructor() {
    super('inboxes', { accountScoped: true });
  }

  getConsent(inboxId, contactId) {
    return axios.get(`${this.url}/${inboxId}/zalo_calls/consent`, {
      params: { contact_id: contactId },
    });
  }

  requestConsent(inboxId, { contactId, reasonCode, callType }) {
    return axios.post(`${this.url}/${inboxId}/zalo_calls/consent`, {
      contact_id: contactId,
      reason_code: reasonCode,
      call_type: callType,
    });
  }
}

export default new ZaloCallsAPI();
