import { mount, flushPromises } from '@vue/test-utils';
import KnowledgeDocumentsAPI from 'dashboard/api/knowledgeDocuments';
import DocumentList from '../components/DocumentList.vue';

const alert = vi.hoisted(() => vi.fn());

vi.mock('dashboard/composables', () => ({ useAlert: alert }));
vi.mock('dashboard/api/knowledgeDocuments', () => ({
  default: { get: vi.fn(), sync: vi.fn(), delete: vi.fn() },
}));

const PAGE = {
  id: 1,
  title: 'Fees',
  url: 'https://college.example.com/fees',
  status: 'pending',
};
const HANDBOOK = {
  id: 2,
  title: 'Handbook',
  file_name: 'handbook.pdf',
  status: 'failed',
  failure_reason: 'no_text',
};

const respondWith = (...documents) =>
  KnowledgeDocumentsAPI.get.mockResolvedValue({ data: { payload: documents } });

const mountList = async (props = {}) => {
  const wrapper = mount(DocumentList, {
    props,
    global: {
      stubs: {
        HoverActions: {
          emits: ['action'],
          template: `<div>
            <button data-test="sync" @click="$emit('action', 'sync')" />
            <button data-test="delete" @click="$emit('action', 'delete')" />
          </div>`,
        },
        'woot-delete-modal': {
          props: ['show', 'onConfirm'],
          template:
            '<button v-if="show" data-test="confirm" @click="onConfirm" />',
        },
      },
    },
  });
  await flushPromises();
  return wrapper;
};

describe('Websites and PDFs list', () => {
  beforeEach(() => {
    vi.useFakeTimers();
    vi.clearAllMocks();
  });

  afterEach(() => vi.useRealTimers());

  it('shows why a document could not be read', async () => {
    respondWith(HANDBOOK);
    const wrapper = await mountList();

    expect(wrapper.text()).toContain('handbook.pdf');
    expect(wrapper.text()).toContain('KNOWLEDGE.DOCUMENTS.FAILURES.NO_TEXT');
  });

  it('refreshes until every document has been read', async () => {
    respondWith(PAGE);
    const wrapper = await mountList();
    expect(wrapper.text()).toContain('KNOWLEDGE.DOCUMENTS.READING');

    respondWith({ ...PAGE, status: 'ready', sections_count: 3 });
    await vi.advanceTimersByTimeAsync(3000);
    expect(wrapper.text()).toContain('KNOWLEDGE.DOCUMENTS.READY');

    await vi.advanceTimersByTimeAsync(9000);
    expect(KnowledgeDocumentsAPI.get).toHaveBeenCalledTimes(2);
    wrapper.unmount();
  });

  it('reads a document again', async () => {
    respondWith(HANDBOOK);
    KnowledgeDocumentsAPI.sync.mockResolvedValue({
      data: { ...HANDBOOK, status: 'pending' },
    });
    const wrapper = await mountList();
    await wrapper.find('[data-test="sync"]').trigger('click');
    await flushPromises();

    expect(KnowledgeDocumentsAPI.sync).toHaveBeenCalledWith(2);
    expect(wrapper.text()).toContain('KNOWLEDGE.DOCUMENTS.READING');
    wrapper.unmount();
  });

  it('deletes a document only after confirmation', async () => {
    respondWith(HANDBOOK);
    KnowledgeDocumentsAPI.delete.mockResolvedValue();
    const wrapper = await mountList();
    await wrapper.find('[data-test="delete"]').trigger('click');
    expect(KnowledgeDocumentsAPI.delete).not.toHaveBeenCalled();

    await wrapper.find('[data-test="confirm"]').trigger('click');
    await flushPromises();
    expect(KnowledgeDocumentsAPI.delete).toHaveBeenCalledWith(2);
    expect(wrapper.text()).not.toContain('handbook.pdf');
  });
});
