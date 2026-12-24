/* global axios */
import ApiClient from './ApiClient';

// The account's single eTelecom shop (api_key + environment), used by Zalo OA inboxes connected
// through eTelecom. The api_key is write-only: reads only say whether one is saved.
class EtelecomShopAPI extends ApiClient {
  constructor() {
    super('etelecom_shop', { accountScoped: true });
  }

  fetch() {
    return axios.get(this.url);
  }

  save(params) {
    return axios.put(this.url, params);
  }

  // SIP login for the current agent's eTelecom extension.
  sipCredentials() {
    return axios.get(`${this.url}/sip_credentials`);
  }

  getExtensions() {
    return axios.get(`${this.baseUrl()}/etelecom_extensions`);
  }

  updateExtension(userId, extensionNumber) {
    return axios.patch(`${this.baseUrl()}/etelecom_extensions/${userId}`, {
      extension_number: extensionNumber,
    });
  }
}

export default new EtelecomShopAPI();
