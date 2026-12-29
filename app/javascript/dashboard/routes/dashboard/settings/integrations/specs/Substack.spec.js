import { mount, flushPromises } from '@vue/test-utils';
import { copyTextToClipboard } from 'shared/helpers/clipboard';
import Substack from '../Substack.vue';

const mocks = vi.hoisted(() => ({
  dispatch: vi.fn(),
  alert: vi.fn(),
  integration: {},
  inboxes: [],
}));

vi.mock('dashboard/composables', () => ({ useAlert: mocks.alert }));
vi.mock('shared/helpers/clipboard', () => ({ copyTextToClipboard: vi.fn() }));
vi.mock('dashboard/composables/store', async () => {
  const { computed } = await import('vue');
  return {
    useStore: () => ({ dispatch: mocks.dispatch }),
    useFunctionGetter: () => computed(() => mocks.integration),
    useMapGetter: name =>
      computed(() => (name === 'inboxes/getInboxes' ? mocks.inboxes : {})),
  };
});

const SUPPORT = {
  id: 1,
  name: 'Support',
  email: 'support@example.com',
  channel_type: 'Channel::Email',
};
const WEBSITE = { id: 2, name: 'Site', channel_type: 'Channel::WebWidget' };

const mountPage = () =>
  mount(Substack, {
    global: {
      stubs: {
        SettingsLayout: {
          template: '<div><slot name="body" /><slot /></div>',
        },
        BaseSettingsHeader: true,
        RouterLink: { template: '<a><slot /></a>' },
        'woot-delete-modal': {
          props: ['show', 'onConfirm'],
          template: '<button data-test="confirm" @click="onConfirm" />',
        },
      },
    },
  });

const buttonWith = (wrapper, text) =>
  wrapper.findAll('button').find(button => button.text().includes(text));

describe('Substack integration settings', () => {
  beforeEach(() => {
    vi.clearAllMocks();
    mocks.dispatch.mockResolvedValue();
    mocks.integration = { id: 'substack', hooks: [] };
    mocks.inboxes = [SUPPORT, WEBSITE];
  });

  it('offers only email inboxes and saves the chosen one', async () => {
    const wrapper = mountPage();
    expect(wrapper.text()).toContain('support@example.com');
    expect(wrapper.text()).not.toContain('Site');

    await wrapper.find('select').setValue(1);
    await buttonWith(wrapper, 'SUBSTACK.CHOOSE.SUBMIT').trigger('click');

    expect(mocks.dispatch).toHaveBeenCalledWith('integrations/createHook', {
      app_id: 'substack',
      inbox_id: 1,
    });
  });

  it('does not repeat an address already in the inbox name', () => {
    mocks.inboxes = [
      SUPPORT,
      { ...SUPPORT, id: 3, name: 'Fees (fees@a.com)', email: 'fees@a.com' },
    ];
    const labels = mountPage()
      .findAll('option')
      .map(option => option.text());

    expect(labels).toContain('Support (support@example.com)');
    expect(labels).toContain('Fees (fees@a.com)');
  });

  it('reports a failed save', async () => {
    const wrapper = mountPage();
    mocks.dispatch.mockRejectedValue(new Error('failed'));
    await wrapper.find('select').setValue(1);
    await buttonWith(wrapper, 'SUBSTACK.CHOOSE.SUBMIT').trigger('click');
    await flushPromises();

    expect(mocks.alert).toHaveBeenCalledWith(
      expect.stringContaining('SUBSTACK.API.CREATE_ERROR')
    );
  });

  it('asks for an email inbox when there is none', () => {
    mocks.inboxes = [WEBSITE];
    const wrapper = mountPage();

    expect(wrapper.find('select').exists()).toBe(false);
    expect(wrapper.text()).toContain('SUBSTACK.CHOOSE.EMPTY');
  });

  it('shows the address to paste and removes the connection', async () => {
    mocks.integration = {
      id: 'substack',
      hooks: [{ id: 9, inbox: { id: 1, name: 'Support' } }],
    };
    const wrapper = mountPage();
    expect(wrapper.text()).toContain('support@example.com');

    await buttonWith(wrapper, 'SUBSTACK.CONNECTED.COPY').trigger('click');
    expect(copyTextToClipboard).toHaveBeenCalledWith('support@example.com');

    await wrapper.find('[data-test="confirm"]').trigger('click');
    expect(mocks.dispatch).toHaveBeenCalledWith('integrations/deleteHook', {
      hookId: 9,
      appId: 'substack',
    });
  });
});
