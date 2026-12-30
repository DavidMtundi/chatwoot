/* global axios */
import ApiClient from './ApiClient';

class KnowledgeDocumentsAPI extends ApiClient {
  constructor() {
    super('knowledge_documents', { accountScoped: true });
  }

  upload(file) {
    const form = new FormData();
    form.append('file', file);
    return axios.post(this.url, form);
  }

  sync(id) {
    return axios.post(`${this.url}/${id}/sync`);
  }
}

export default new KnowledgeDocumentsAPI();
