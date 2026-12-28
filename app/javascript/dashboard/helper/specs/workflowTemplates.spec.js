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
];

const build = template =>
  buildTemplateDefinition(template, {
    inboxIds: [3, 5],
    message: 'Hello',
    note: 'Look here',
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
});
