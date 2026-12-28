import { mount } from '@vue/test-utils';
import { computed, nextTick } from 'vue';
import DropdownMenu from 'dashboard/components-next/dropdown-menu/DropdownMenu.vue';
import WorkflowCanvas from '../components/WorkflowCanvas.vue';

vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));

const definition = {
  start: 'a',
  steps: [
    {
      id: 'a',
      type: 'wait',
      minutes: 5,
      next: 'b',
      position: { x: 0, y: 200 },
    },
    { id: 'b', type: 'wait', minutes: 5, position: { x: 0, y: 400 } },
    { id: 'c', type: 'wait', minutes: 5, position: { x: 400, y: 400 } },
  ],
};

const mountCanvas = () =>
  mount(WorkflowCanvas, {
    attachTo: document.body,
    props: {
      modelValue: definition,
      triggerLabel: 'Trigger',
      options: {
        actionTypes: computed(() => []),
        stepTitle: () => 'Wait',
        stepIcon: () => 'icon',
        describeStep: () => '5m',
      },
    },
  });

const movePointer = (type, clientX, clientY) =>
  window.dispatchEvent(new MouseEvent(type, { clientX, clientY }));

const pressPointer = wrapper =>
  wrapper.element.dispatchEvent(new MouseEvent('pointerdown'));

const ports = wrapper =>
  wrapper.findAll('[aria-label="WORKFLOWS.CANVAS.ADD_STEP"]');

const dragPortTo = async (port, target) => {
  document.elementFromPoint = () => target;
  pressPointer(port);
  movePointer('pointermove', 50, 50);
  movePointer('pointerup', 50, 50);
  await nextTick();
};

describe('WorkflowCanvas', () => {
  const scrollIntoView = vi.fn();
  let wrapper;

  beforeEach(() => {
    scrollIntoView.mockClear();
    Element.prototype.scrollIntoView = scrollIntoView;
    wrapper = mountCanvas();
  });

  afterEach(() => wrapper.unmount());

  it('selects a clicked step and moves a dragged one', async () => {
    const card = wrapper.find('[data-step-id="b"]');
    await card.trigger('click');
    expect(wrapper.emitted('select')).toEqual([['b']]);

    pressPointer(card);
    movePointer('pointermove', 30, 20);
    movePointer('pointerup', 30, 20);
    await card.trigger('click');

    const [moved] = wrapper.emitted('update:modelValue').at(-1);
    expect(moved.steps[1].position).toEqual({ x: 30, y: 420 });
    expect(wrapper.emitted('select')).toHaveLength(1);
  });

  it('connects steps by dragging from a port', async () => {
    const target = wrapper.find('[data-step-id="c"]').element;
    await dragPortTo(ports(wrapper)[2], target);

    const [connected] = wrapper.emitted('update:modelValue').at(-1);
    expect(connected.steps[1].next).toBe('c');
  });

  it('refuses a connection that would loop', async () => {
    const target = wrapper.find('[data-step-id="a"]').element;
    await dragPortTo(ports(wrapper)[2], target);

    expect(wrapper.emitted('rejected')).toHaveLength(1);
    expect(wrapper.emitted('update:modelValue')).toBeUndefined();
  });

  it('adds a step from the port menu', async () => {
    await ports(wrapper)[2].trigger('click');
    expect(scrollIntoView.mock.contexts).toEqual([
      wrapper.findComponent(DropdownMenu).element,
    ]);
    await wrapper
      .findAll('button')
      .find(button => button.text() === 'WORKFLOWS.STEPS.CONDITION')
      .trigger('click');

    expect(wrapper.emitted('add')[0][0]).toMatchObject({
      type: 'condition',
      source: { stepId: 'b', output: 'next' },
    });
  });

  it('marks steps nothing leads to', () => {
    expect(wrapper.find('[data-step-id="c"]').text()).toContain(
      'WORKFLOWS.CANVAS.UNREACHABLE'
    );
  });
});
