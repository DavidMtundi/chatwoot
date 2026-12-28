import { mount } from '@vue/test-utils';
import ApiCallSettings from '../components/ApiCallSettings.vue';

vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));

const step = {
  id: 'step_1',
  type: 'api_call',
  method: 'POST',
  url: 'https://example.com',
  headers: [{ name: 'X-Api-Key', value: 'test-key' }],
  data: 'fields',
  fields: [],
};

const mountSettings = changes =>
  mount(ApiCallSettings, { props: { step: { ...step, ...changes } } });

const addField = wrapper =>
  wrapper
    .findAll('button')
    .find(button => button.text() === 'WORKFLOWS.API_CALL.ADD_FIELD');

describe('ApiCallSettings', () => {
  it('hides the values of headers', () => {
    const input = mountSettings().find('input[type="password"]');

    expect(input.element.value).toBe('test-key');
  });

  it('reports added fields and a changed method', async () => {
    const wrapper = mountSettings();

    await addField(wrapper).trigger('click');
    await wrapper.find('select').setValue('PUT');

    expect(wrapper.emitted('update')).toEqual([
      [{ fields: [{ name: '', value: '' }] }],
      [{ method: 'PUT' }],
    ]);
  });

  it('only asks for fields when they are sent', () => {
    expect(addField(mountSettings({ data: 'conversation' }))).toBeUndefined();

    const query = mountSettings({ method: 'GET', data: 'conversation' });
    expect(addField(query)).toBeDefined();
    expect(query.findAll('select')).toHaveLength(1);
  });
});
