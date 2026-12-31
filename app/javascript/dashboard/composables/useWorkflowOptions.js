import { computed, h } from 'vue';
import { useI18n } from 'vue-i18n';
import { useMapGetter, useStore } from 'dashboard/composables/store';
import { useAutomation } from 'dashboard/composables/useAutomation';
import { useEditableAutomation } from 'dashboard/composables/useEditableAutomation';
import { useOperators } from 'dashboard/components-next/filter/operators';
import { getAttributeIcon } from 'dashboard/components-next/filter/helper/filterAttributeIcons';
import { formatDelay, getActionIcon } from 'dashboard/helper/automationHelper';
import { AUTOMATION_ACTION_TYPES } from 'dashboard/routes/dashboard/settings/automation/constants';
import { OPERATOR_TYPES_2 } from 'dashboard/routes/dashboard/settings/automation/operators';
import {
  EXCLUDED_CONDITIONS,
  STEP_ICONS,
  STEP_TYPES,
  WORKFLOW_ACTIONS,
} from 'dashboard/routes/dashboard/settings/workflows/constants';

const INPUT_TYPES = {
  multi_select: 'multiSelect',
  search_select: 'searchSelect',
  plain_text: 'plainText',
  multi_text: 'multiText',
  date: 'date',
};

// Automation rules offer the subject only when a conversation starts. A workflow also needs it on
// each email that arrives.
const MAIL_SUBJECT_CONDITION = {
  key: 'mail_subject',
  name: 'MAIL_SUBJECT',
  inputType: 'plain_text',
  filterOperators: OPERATOR_TYPES_2,
};

/**
 * Condition, action and label options shared by the workflow canvas and its step settings.
 * @param {import('vue').Ref<string>} eventName - The trigger event of the workflow.
 */
export function useWorkflowOptions(eventName) {
  const { t } = useI18n();
  const store = useStore();
  const { operators } = useOperators();
  const customAttributes = useMapGetter('attributes/getAttributes');
  const { formatAutomation } = useEditableAutomation();
  const {
    automationTypes,
    getConditionDropdownValues,
    getActionDropdownValues,
    manifestCustomAttributes,
  } = useAutomation();

  const loadOptions = async () => {
    await Promise.all(
      ['inboxes', 'agents', 'teams', 'labels', 'attributes'].map(module =>
        store.dispatch(`${module}/get`)
      )
    );
    manifestCustomAttributes();
    automationTypes.message_created.conditions.splice(
      EXCLUDED_CONDITIONS.length,
      0,
      MAIL_SUBJECT_CONDITION
    );
  };

  const attributeLabel = attribute =>
    attribute.customAttributeType || attribute.disabled
      ? attribute.name
      : t(`AUTOMATION.ATTRIBUTES.${attribute.name}`);

  const filterTypes = computed(() =>
    automationTypes[eventName.value].conditions
      .filter(({ key }) => !EXCLUDED_CONDITIONS.includes(key))
      .map(attribute => {
        const label = attributeLabel(attribute);
        if (attribute.disabled) {
          return { value: attribute.key, label, disabled: true };
        }
        return {
          attributeKey: attribute.key,
          value: attribute.key,
          attributeName: label,
          label,
          icon: getAttributeIcon({
            attributeKey: attribute.key,
            attributeDisplayType: attribute.attributeDisplayType,
          }),
          inputType: INPUT_TYPES[attribute.inputType],
          options: getConditionDropdownValues(attribute.key) || [],
          filterOperators: attribute.filterOperators.map(
            ({ value }) =>
              operators.value[value] || {
                value,
                label: t(`FILTER.OPERATOR_LABELS.${value}`),
                hasInput: true,
                icon: h('span', { class: 'i-ph-equals-bold !text-n-blue-11' }),
              }
          ),
          dataType: 'text',
          attributeModel: attribute.customAttributeType || 'standard',
        };
      })
  );

  const attributeKeys = computed(() =>
    filterTypes.value.map(({ attributeKey }) => attributeKey).filter(Boolean)
  );

  const actionTypes = computed(() =>
    WORKFLOW_ACTIONS.map(name => {
      const action = AUTOMATION_ACTION_TYPES.find(({ key }) => key === name);
      return {
        ...action,
        label: t(`AUTOMATION.ACTIONS.${action.label}`),
        icon: getActionIcon(name),
      };
    })
  );

  // Turns the saved ids of a step into the option objects the form inputs work with.
  const toForm = step =>
    formatAutomation(
      {
        event_name: eventName.value,
        conditions: step.conditions || [],
        actions: step.action_name
          ? [
              {
                action_name: step.action_name,
                action_params: step.action_params || [],
              },
            ]
          : [],
      },
      customAttributes.value,
      automationTypes,
      actionTypes.value
    );

  const optionNames = (values, options) =>
    values
      .map(value => options?.find(({ id }) => id === value)?.name ?? value)
      .join(', ');

  const describeCondition = condition => {
    const type = filterTypes.value.find(
      ({ attributeKey }) => attributeKey === condition.attribute_key
    );
    const operator = type?.filterOperators.find(
      ({ value }) => value === condition.filter_operator
    );
    return [
      type?.label,
      operator?.label,
      optionNames(condition.values, type?.options),
    ]
      .filter(Boolean)
      .join(' ');
  };

  const describeAction = ({
    action_name: name,
    action_params: params = [],
  }) => {
    if (params[0]?.message) return params[0].message;
    return optionNames(params, getActionDropdownValues(name));
  };

  const describeStep = step => {
    switch (step.type) {
      case STEP_TYPES.CONDITION:
        return step.conditions.map(describeCondition).join(' · ');
      case STEP_TYPES.REPLIED:
        return t(`WORKFLOWS.REPLIED_BY.${step.by.toUpperCase()}`);
      case STEP_TYPES.DETAILS:
        return step.details.map(({ name }) => name).join(', ');
      case STEP_TYPES.ANSWER:
        return t(`WORKFLOWS.ANSWER.${step.match.toUpperCase()}`);
      case STEP_TYPES.WAIT:
        return step.minutes ? formatDelay(step.minutes) : '';
      case STEP_TYPES.ACTION:
        return describeAction(step);
      case STEP_TYPES.API_CALL:
        return [step.method, step.url].join(' ');
      case STEP_TYPES.AI_SORT:
        return step.categories.map(({ name }) => name).join(', ');
      case STEP_TYPES.AI_DRAFT:
        return step.guidance || t('WORKFLOWS.AI_DRAFT.HINT');
      default:
        return t('WORKFLOWS.BUSINESS_HOURS_HINT');
    }
  };

  const actionLabel = name =>
    actionTypes.value.find(({ key }) => key === name)?.label;

  const stepTitle = ({ type, action_name: name }) =>
    type === STEP_TYPES.ACTION
      ? actionLabel(name)
      : t(`WORKFLOWS.STEPS.${type.toUpperCase()}`);

  const stepIcon = ({ type, action_name: name }) =>
    type === STEP_TYPES.ACTION ? getActionIcon(name) : STEP_ICONS[type];

  return {
    loadOptions,
    filterTypes,
    attributeKeys,
    actionTypes,
    getActionDropdownValues,
    toForm,
    describeStep,
    stepTitle,
    stepIcon,
  };
}
