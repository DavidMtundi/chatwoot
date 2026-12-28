import {
  WORKFLOW_TEMPLATES,
  buildTemplateDefinition,
} from 'dashboard/helper/workflowTemplates';
import { isIncomplete, reachableIds } from 'dashboard/helper/workflowGraph';
import workflows from 'dashboard/i18n/locale/en/workflows.json';

const ACTION_TYPES = [
  { key: 'send_message', inputType: 'textarea' },
  { key: 'add_private_note', inputType: 'textarea' },
  { key: 'change_priority', inputType: 'search_select' },
  { key: 'resolve_conversation', inputType: null },
  { key: 'add_label', inputType: 'multi_select' },
  { key: 'remove_label', inputType: 'multi_select' },
];

const build = template =>
  buildTemplateDefinition(template, {
    inboxIds: [3, 5],
    message: 'Hello',
    note: 'Look here',
    words: ['missing marks'],
    details: [{ name: 'Admission number', value: 'ABC/1234/2024' }],
  });

describe('workflowTemplates', () => {
  describe.each(WORKFLOW_TEMPLATES.map(template => [template.key, template]))(
    '%s',
    (key, template) => {
      const definition = build(template);

      it('only continues for the chosen inboxes', () => {
        const [first] = definition.steps;

        expect(definition.start).toBe(first.id);
        expect(first.conditions).toMatchObject([
          {
            attribute_key: 'inbox_id',
            filter_operator: 'equal_to',
            values: [3, 5],
          },
        ]);
        expect(first.yes).toBeTruthy();
        expect(first.no).toBeFalsy();
      });

      it('is complete, with every step connected', () => {
        expect(reachableIds(definition).size).toBe(definition.steps.length);
        definition.steps.forEach(step =>
          expect(isIncomplete(step, ACTION_TYPES)).toBe(false)
        );
      });

      it('declares and describes the text it uses', () => {
        const actions = definition.steps.map(step => step.action_name);
        const text = workflows.WORKFLOWS.TEMPLATES.ITEMS[key];

        expect(actions.includes('send_message')).toBe(
          Boolean(template.hasMessage)
        );
        expect(actions.includes('add_private_note')).toBe(
          Boolean(template.hasNote)
        );
        expect(Boolean(text.MESSAGE)).toBe(Boolean(template.hasMessage));
        expect(Boolean(text.NOTE)).toBe(Boolean(template.hasNote));
        expect(text.NAME && text.DESCRIPTION).toBeTruthy();
      });
    }
  );

  it('only asks for details about a problem, and stops once they arrive', () => {
    const { steps } = build(
      WORKFLOW_TEMPLATES.find(({ key }) => key === 'MISSING_DETAILS')
    );
    const step = id => steps.find(item => item.id === id);
    const check = steps.find(({ type }) => type === 'details');
    const labelled = step(check.yes);
    const notAskedYet = step(check.no);
    const problem = step(notAskedYet.no);

    expect(step(labelled.yes).action_name).toBe('remove_label');
    expect(labelled.no).toBeFalsy();
    expect(notAskedYet.yes).toBeFalsy();
    expect(problem.conditions[0].values).toEqual(['missing marks']);
    expect(problem.no).toBeFalsy();
    expect(step(step(problem.yes).next).action_name).toBe('send_message');
  });
});
