import { flushPromises, shallowMount } from '@vue/test-utils';
import { computed } from 'vue';
import { onBeforeRouteLeave } from 'vue-router';
import WorkflowsAPI from 'dashboard/api/workflows';
import WorkflowEditor from '../WorkflowEditor.vue';

vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
vi.mock('vue-router', () => ({
  useRoute: () => ({ params: { workflowId: 1 } }),
  useRouter: () => ({ push: vi.fn(), replace: vi.fn() }),
  onBeforeRouteLeave: vi.fn(),
}));
vi.mock('dashboard/composables', () => ({ useAlert: vi.fn() }));
vi.mock('dashboard/composables/useAccount', () => ({
  useAccount: () => ({ accountScopedRoute: vi.fn() }),
}));
vi.mock('dashboard/composables/useWorkflowOptions', () => ({
  useWorkflowOptions: () => ({
    loadOptions: () => Promise.resolve(),
    attributeKeys: computed(() => []),
    actionTypes: computed(() => []),
  }),
}));
vi.mock('dashboard/api/workflows', () => ({ default: { show: vi.fn() } }));

const workflow = {
  id: 1,
  name: 'Sort emails',
  event_name: 'message_created',
  active: false,
  definition: { start: null, steps: [] },
};

const refreshIsBlocked = () => {
  const event = new Event('beforeunload', { cancelable: true });
  window.dispatchEvent(event);
  return event.defaultPrevented;
};

describe('WorkflowEditor', () => {
  let wrapper;
  const showConfirmation = vi.fn(() => Promise.resolve(false));

  beforeEach(() => {
    showConfirmation.mockClear();
    onBeforeRouteLeave.mockClear();
    WorkflowsAPI.show.mockResolvedValue({ data: workflow });
    wrapper = shallowMount(WorkflowEditor, {
      global: {
        stubs: {
          'woot-loading-state': true,
          'woot-confirm-modal': {
            template: '<div />',
            methods: { showConfirmation },
          },
        },
      },
    });
  });

  afterEach(() => wrapper.unmount());

  const leave = () => onBeforeRouteLeave.mock.calls[0][0]();

  it('lets people leave while loading and when nothing changed', async () => {
    expect(leave()).toBe(true);
    expect(refreshIsBlocked()).toBe(false);

    await flushPromises();
    expect(leave()).toBe(true);
    expect(refreshIsBlocked()).toBe(false);
  });

  it('asks before leaving or refreshing with unsaved changes', async () => {
    await flushPromises();
    await wrapper
      .findComponent({ name: 'Input' })
      .vm.$emit('update:modelValue', 'Renamed');

    expect(await leave()).toBe(false);
    expect(showConfirmation).toHaveBeenCalledOnce();
    expect(refreshIsBlocked()).toBe(true);
  });
});
