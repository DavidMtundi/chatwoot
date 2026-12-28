/* global axios */
import ApiClient from './ApiClient';

class KnowledgeAnswersAPI extends ApiClient {
  constructor() {
    super('knowledge_answers', { accountScoped: true });
  }

  search(text) {
    return axios.post(`${this.url}/search`, { text });
  }
}

export default new KnowledgeAnswersAPI();
