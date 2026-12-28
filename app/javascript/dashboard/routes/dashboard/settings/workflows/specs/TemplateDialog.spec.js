import { flushPromises, mount } from '@vue/test-utils';
import { ref } from 'vue';
import WorkflowsAPI from 'dashboard/api/workflows';
import TemplateDialog from '../components/TemplateDialog.vue';

const alert = vi.hoisted(() => vi.fn());
const dispatch = vi.hoisted(() => vi.fn());
vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
vi.mock('dashboard/composables', () => ({ useAlert: alert }));
vi.mock('dashboard/composables/store', () => ({
  useStore: () => ({ dispatch }),
  useMapGetter: () =>
    ref([
      { id: 1, name: 'Personal', working_hours_enabled: false },
      { id: 2, name: 'Support', working_hours_enabled: true },
    ]),
}));
vi.mock('dashboard/api/workflows', () => ({ default: { create: vi.fn() } }));

const close = vi.fn();
const DialogStub = {
  template: '<div><slot /><slot name="footer" /></div>',
  methods: { open: vi.fn(), close },
};

const button = (wrapper, text) =>
  wrapper.findAll('button').find(item => item.text().includes(text));

const openTemplate = async key => {
  const wrapper = mount(TemplateDialog, {
    global: { stubs: { Dialog: DialogStub } },
  });
  await button(wrapper, `ITEMS.${key}.NAME`).trigger('click');
  return wrapper;
};

const isDisabled = (wrapper, text) =>
  button(wrapper, text).attributes('disabled') !== undefined;

describe('TemplateDialog', () => {
  beforeEach(() => {
    vi.clearAllMocks();
    WorkflowsAPI.create.mockResolvedValue({ data: { id: 9 } });
  });

  it('chooses no inbox by default and waits for one', async () => {
    const wrapper = await openTemplate('EMAIL_RECEIVED');

    expect(wrapper.findAll('input:checked')).toHaveLength(0);
    expect(isDisabled(wrapper, 'TURN_ON')).toBe(true);
    expect(isDisabled(wrapper, 'CUSTOMIZE')).toBe(true);
  });

  it('turns the workflow on for the chosen inbox', async () => {
    const wrapper = await openTemplate('EMAIL_RECEIVED');
    await wrapper.findAll('input')[1].setValue(true);
    await button(wrapper, 'TURN_ON').trigger('click');
    await flushPromises();

    const workflow = WorkflowsAPI.create.mock.calls[0][0];
    expect(workflow).toMatchObject({
      event_name: 'conversation_created',
      active: true,
    });
    expect(workflow.definition.steps[0].conditions[0].values).toEqual([2]);
    expect(wrapper.emitted('created')).toEqual([[{ id: 9 }]]);
    expect(close).toHaveBeenCalled();
  });

  it('saves a switched-off workflow when customizing', async () => {
    const wrapper = await openTemplate('REFUND');
    await wrapper.findAll('input')[0].setValue(true);
    await button(wrapper, 'CUSTOMIZE').trigger('click');
    await flushPromises();

    expect(WorkflowsAPI.create.mock.calls[0][0].active).toBe(false);
    expect(wrapper.emitted('customize')).toEqual([[{ id: 9 }]]);
  });

  it('asks for business hours before an out-of-hours reply', async () => {
    const wrapper = await openTemplate('OUT_OF_HOURS');
    const [personal, support] = wrapper.findAll('input');

    await personal.setValue(true);
    expect(wrapper.text()).toContain('HOURS_MISSING');
    expect(isDisabled(wrapper, 'TURN_ON')).toBe(true);

    await personal.setValue(false);
    await support.setValue(true);
    expect(isDisabled(wrapper, 'TURN_ON')).toBe(false);
  });

  it('stays open and explains when saving fails', async () => {
    WorkflowsAPI.create.mockRejectedValue(new Error('No'));
    const wrapper = await openTemplate('URGENT');
    await wrapper.findAll('input')[1].setValue(true);
    await button(wrapper, 'TURN_ON').trigger('click');
    await flushPromises();

    expect(alert).toHaveBeenCalled();
    expect(close).not.toHaveBeenCalled();
    expect(isDisabled(wrapper, 'TURN_ON')).toBe(false);
  });

  it('creates the label and uses the words and details of the user', async () => {
    const wrapper = await openTemplate('MISSING_DETAILS');
    await wrapper.find('input[type="checkbox"]').setValue(true);
    const words = wrapper.find('textarea');

    await words.setValue(' , ');
    expect(isDisabled(wrapper, 'TURN_ON')).toBe(true);

    await words.setValue('broken, not working');
    await button(wrapper, 'TURN_ON').trigger('click');
    await flushPromises();

    expect(dispatch).toHaveBeenCalledWith(
      'labels/create',
      expect.objectContaining({ title: 'details-requested' })
    );
    const { steps } = WorkflowsAPI.create.mock.calls[0][0].definition;
    expect(steps.find(({ type }) => type === 'details').details).toHaveLength(
      2
    );
    expect(
      steps.some(({ conditions }) =>
        conditions?.[0].values.includes('not working')
      )
    ).toBe(true);
  });
});
