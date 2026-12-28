/* global axios */
import ApiClient from './ApiClient';

class WorkflowsAPI extends ApiClient {
  constructor() {
    super('workflows', { accountScoped: true });
  }

  clone(id) {
    return axios.post(`${this.url}/${id}/clone`);
  }

  test(payload) {
    return axios.post(`${this.url}/test`, payload);
  }

  runs(id, page = 1) {
    return axios.get(`${this.url}/${id}/runs`, { params: { page } });
  }
}

export default new WorkflowsAPI();
