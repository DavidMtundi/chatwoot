import { flushPromises, mount } from '@vue/test-utils';
import { beforeEach, describe, expect, it, vi } from 'vitest';
import KnowledgeAnswersAPI from 'dashboard/api/knowledgeAnswers';
import TryQuestion from '../components/TryQuestion.vue';

vi.mock('dashboard/api/knowledgeAnswers', () => ({
  default: { search: vi.fn() },
}));
vi.mock('dashboard/composables', () => ({ useAlert: vi.fn() }));
vi.mock('vue-i18n', () => ({
  useI18n: () => ({
    t: (key, values) => (values ? `${key} ${values.author} ${values.id}` : key),
  }),
}));
vi.mock('shared/composables/useMessageFormatter', () => ({
  useMessageFormatter: () => ({ formatMessage: text => text }),
}));

const ask = async result => {
  KnowledgeAnswersAPI.search.mockResolvedValue({ data: result });
  const wrapper = mount(TryQuestion, {
    global: {
      directives: {
        dompurifyHtml: (element, { value }) => {
          element.innerHTML = value;
        },
      },
      stubs: {
        TextArea: {
          emits: ['update:modelValue'],
          template:
            '<textarea @input="$emit(\'update:modelValue\', $event.target.value)" />',
        },
        Button: true,
        RouterLink: { props: ['to'], template: '<a><slot /></a>' },
      },
    },
  });
  await wrapper.find('textarea').setValue('Hostel fees?');
  await wrapper.find('form').trigger('submit');
  await flushPromises();
  return wrapper;
};

describe('TryQuestion', () => {
  beforeEach(() => vi.clearAllMocks());

  it('shows private notes with a link to their conversation', async () => {
    const wrapper = await ask({
      answer: null,
      notes: [
        { id: 7, content: 'Pay in parts', author: 'Ann', conversation_id: 3 },
      ],
    });

    expect(wrapper.text()).toContain('KNOWLEDGE.TRY.NOT_FOUND');
    expect(wrapper.text()).toContain('Pay in parts');
    expect(wrapper.text()).toContain('KNOWLEDGE.TRY.NOTE_SOURCE Ann 3');
    expect(wrapper.findComponent('a').props('to')).toEqual({
      name: 'inbox_conversation',
      params: { conversation_id: 3 },
      query: { messageId: 7 },
    });
  });

  it('leaves the notes section out when no note matches', async () => {
    const wrapper = await ask({ answer: '500', notes: [] });

    expect(wrapper.text()).toContain('500');
    expect(wrapper.text()).not.toContain('KNOWLEDGE.TRY.NOTES');
  });
});
