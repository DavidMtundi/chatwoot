import { flushPromises, mount } from '@vue/test-utils';
import SearchAPI from 'dashboard/api/search';
import ConversationSelect from '../components/ConversationSelect.vue';

const alert = vi.hoisted(() => vi.fn());
vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
vi.mock('dashboard/composables', () => ({ useAlert: alert }));
vi.mock('dashboard/api/search', () => ({
  default: { conversations: vi.fn() },
}));

const respondWith = conversations =>
  SearchAPI.conversations.mockResolvedValue({
    data: { payload: { conversations } },
  });

const openDropdown = async () => {
  const wrapper = mount(ConversationSelect);
  await wrapper.find('button').trigger('click');
  await flushPromises();
  return wrapper;
};

const labels = wrapper =>
  wrapper.findAll('[role="option"]').map(option => option.text());

describe('ConversationSelect', () => {
  beforeEach(() => {
    vi.clearAllMocks();
    respondWith([
      {
        id: 66,
        contact: { name: 'Jane' },
        additional_attributes: { mail_subject: 'Fees' },
      },
      { id: 65, contact: { name: '', email: 'sam@example.com' } },
    ]);
  });

  afterEach(() => vi.useRealTimers());

  it('lists the newest conversations when opened', async () => {
    const wrapper = await openDropdown();

    expect(SearchAPI.conversations.mock.calls[0][0].q).toBe('');
    expect(labels(wrapper)).toEqual([
      '#66 · Jane · Fees',
      '#65 · sam@example.com',
    ]);
  });

  it('selects a conversation and keeps showing it after another search', async () => {
    const wrapper = await openDropdown();
    await wrapper.find('[role="option"]').trigger('click');
    expect(wrapper.emitted('update:modelValue')).toEqual([[66]]);

    respondWith([]);
    await wrapper.find('button').trigger('click');
    await flushPromises();
    expect(wrapper.find('button').text()).toContain('#66 · Jane · Fees');
  });

  it('searches on the server', async () => {
    const wrapper = await openDropdown();
    vi.useFakeTimers();
    respondWith([{ id: 12, contact: { name: 'Old customer' } }]);
    await wrapper.find('input').setValue('12');
    await vi.advanceTimersByTimeAsync(300);

    expect(SearchAPI.conversations.mock.lastCall[0].q).toBe('12');
    expect(labels(wrapper)).toEqual(['#12 · Old customer']);
  });

  it('says when the conversations could not be loaded', async () => {
    SearchAPI.conversations.mockRejectedValue(new Error('offline'));
    const wrapper = await openDropdown();

    expect(alert).toHaveBeenCalledWith('WORKFLOWS.TEST.LOAD_ERROR');
    expect(labels(wrapper)).toEqual([]);
  });
});
