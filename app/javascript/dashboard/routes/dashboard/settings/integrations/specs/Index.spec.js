import { mount } from '@vue/test-utils';
import Index from '../Index.vue';

const mocks = vi.hoisted(() => ({ push: vi.fn() }));

vi.mock('vue-router', () => ({ useRouter: () => ({ push: mocks.push }) }));
vi.mock('dashboard/modules/command-bar/composables/usePageCommands', () => ({
  usePageCommands: vi.fn(),
  recordCommands: vi.fn(),
}));
vi.mock('shared/composables/useBranding', () => ({
  useBranding: () => ({ replaceInstallationName: text => text }),
}));
vi.mock('dashboard/composables/useAccount', async () => {
  const { ref } = await import('vue');
  return {
    useAccount: () => ({
      accountId: ref(1),
      currentAccount: ref({ features: { channel_email: true } }),
      isOnChatwootCloud: ref(false),
    }),
  };
});
vi.mock('dashboard/composables/store', async () => {
  const { ref } = await import('vue');
  return {
    useStore: () => ({ dispatch: vi.fn() }),
    useMapGetter: () => ref({ apiChannelName: 'Custom API' }),
    useStoreGetters: () => ({
      'integrations/getUIFlags': ref({}),
      'integrations/getAppIntegrations': ref([
        { id: 'substack', name: 'Substack', description: 'Newsletter' },
      ]),
    }),
  };
});

const mountPage = () =>
  mount(Index, {
    global: {
      mocks: { $t: key => key },
      stubs: {
        SettingsLayout: {
          template: '<div><slot name="header" /><slot name="body" /></div>',
        },
        BaseSettingsHeader: {
          emits: ['update:searchQuery'],
          template:
            '<input @input="$emit(\'update:searchQuery\', $event.target.value)" />',
        },
        IntegrationItem: {
          props: ['name'],
          template: '<i class="app">{{ name }}</i>',
        },
        ChannelItem: {
          props: ['channel'],
          emits: ['channelItemClick'],
          template:
            '<button @click="$emit(\'channelItemClick\', channel.key)">{{ channel.title }}</button>',
        },
      },
    },
  });

describe('Integrations page', () => {
  it('opens the setup page of a channel', async () => {
    const wrapper = mountPage();
    const email = wrapper
      .findAll('button')
      .find(button => button.text().includes('EMAIL'));
    await email.trigger('click');

    expect(mocks.push).toHaveBeenCalledWith({
      name: 'settings_inboxes_page_channel',
      params: { sub_page: 'email', accountId: 1 },
    });
  });

  it('searches apps and channels together', async () => {
    const wrapper = mountPage();
    const search = wrapper.find('input');

    await search.setValue('Substack');
    expect(wrapper.findAll('.app')).toHaveLength(1);
    expect(wrapper.findAll('button')).toHaveLength(0);

    await search.setValue('Custom API');
    expect(wrapper.findAll('.app')).toHaveLength(0);
    expect(wrapper.findAll('button')).toHaveLength(1);

    await search.setValue('zzzzqqqq');
    expect(wrapper.text()).toContain('INTEGRATION_SETTINGS.NO_RESULTS');
  });
});
