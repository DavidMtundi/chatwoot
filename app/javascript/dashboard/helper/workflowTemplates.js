import {
  REPLIED_BY,
  STEP_TYPES,
  TRIGGER_ID,
} from 'dashboard/routes/dashboard/settings/workflows/constants';
import {
  addStep,
  emptyDefinition,
  isDecision,
  updateStep,
} from 'dashboard/helper/workflowGraph';

const MINUTES_PER_HOUR = 60;
const MINUTES_PER_DAY = 24 * MINUTES_PER_HOUR;

const URGENT_WORDS = ['urgent', 'asap', 'emergency', 'immediately'];
const REFUND_WORDS = ['refund', 'cancel', 'money back', 'chargeback'];

// Every template is a single path. `follow` is the output that leads to the next step: decisions
// use `yes` unless stated otherwise, and their other output ends the workflow.
const condition = (attribute_key, filter_operator, values, follow = 'yes') => ({
  type: STEP_TYPES.CONDITION,
  follow,
  settings: {
    conditions: [
      { attribute_key, filter_operator, values, custom_attribute_type: '' },
    ],
  },
});

const mentions = words => ({
  type: STEP_TYPES.CONDITION,
  settings: {
    conditions: [
      {
        attribute_key: 'content',
        filter_operator: 'contains',
        values: words,
        query_operator: 'or',
        custom_attribute_type: '',
      },
      {
        attribute_key: 'mail_subject',
        filter_operator: 'contains',
        values: words,
        custom_attribute_type: '',
      },
    ],
  },
});

const isOpen = () => condition('status', 'equal_to', ['open']);

const hasPriority = priority =>
  condition('priority', 'equal_to', [priority], 'no');

const replied = (by, follow) => ({
  type: STEP_TYPES.REPLIED,
  follow,
  settings: { by },
});

const wait = minutes => ({ type: STEP_TYPES.WAIT, settings: { minutes } });

const action = (action_name, ...action_params) => ({
  type: STEP_TYPES.ACTION,
  settings: { action_name, action_params },
});

// `message` is sent to the customer and `note` is only seen by the team.
export const WORKFLOW_TEMPLATES = [
  {
    key: 'EMAIL_RECEIVED',
    icon: 'i-lucide-mail-check',
    eventName: 'conversation_created',
    hasMessage: true,
    steps: ({ message }) => [action('send_message', message)],
  },
  {
    key: 'OUT_OF_HOURS',
    icon: 'i-lucide-moon',
    eventName: 'conversation_created',
    hasMessage: true,
    needsBusinessHours: true,
    steps: ({ message }) => [
      { type: STEP_TYPES.BUSINESS_HOURS, follow: 'no', settings: {} },
      action('send_message', message),
    ],
  },
  {
    key: 'HOLDING_REPLY',
    icon: 'i-lucide-hourglass',
    eventName: 'conversation_created',
    hasMessage: true,
    steps: ({ message }) => [
      wait(MINUTES_PER_DAY),
      isOpen(),
      replied(REPLIED_BY.AGENT, 'no'),
      action('send_message', message),
    ],
  },
  {
    key: 'SILENT_CUSTOMER',
    icon: 'i-lucide-message-circle-off',
    eventName: 'message_created',
    hasMessage: true,
    steps: ({ message }) => [
      wait(3 * MINUTES_PER_DAY),
      replied(REPLIED_BY.CUSTOMER, 'no'),
      replied(REPLIED_BY.AGENT, 'yes'),
      isOpen(),
      action('send_message', message),
      wait(4 * MINUTES_PER_DAY),
      replied(REPLIED_BY.CUSTOMER, 'no'),
      isOpen(),
      action('resolve_conversation'),
    ],
  },
  {
    key: 'UNANSWERED',
    icon: 'i-lucide-alarm-clock',
    eventName: 'conversation_created',
    hasNote: true,
    steps: ({ note }) => [
      wait(4 * MINUTES_PER_HOUR),
      isOpen(),
      replied(REPLIED_BY.AGENT, 'no'),
      action('change_priority', 'high'),
      action('add_private_note', note),
    ],
  },
  {
    key: 'URGENT',
    icon: 'i-lucide-siren',
    eventName: 'message_created',
    steps: () => [mentions(URGENT_WORDS), action('change_priority', 'urgent')],
  },
  {
    key: 'REFUND',
    icon: 'i-lucide-receipt',
    eventName: 'message_created',
    hasNote: true,
    // Skipping conversations that are already high priority adds the note only once.
    steps: ({ note }) => [
      mentions(REFUND_WORDS),
      hasPriority('high'),
      action('change_priority', 'high'),
      action('add_private_note', note),
    ],
  },
  {
    key: 'REOPENED',
    icon: 'i-lucide-rotate-ccw',
    eventName: 'conversation_opened',
    hasNote: true,
    steps: ({ note }) => [
      action('change_priority', 'high'),
      action('add_private_note', note),
    ],
  },
];

// Templates always start by checking the inbox, so they never act on one that wasn't chosen.
export const buildTemplateDefinition = (template, { inboxIds, ...texts }) => {
  const steps = [
    condition('inbox_id', 'equal_to', inboxIds),
    ...template.steps(texts),
  ];
  let definition = emptyDefinition();
  let source = { stepId: TRIGGER_ID, output: 'next' };

  steps.forEach(({ type, follow = 'yes', settings }) => {
    const added = addStep(definition, source, {
      type,
      eventName: template.eventName,
    });
    definition = updateStep(added.definition, added.step.id, settings);
    source = {
      stepId: added.step.id,
      output: isDecision(added.step) ? follow : 'next',
    };
  });

  return definition;
};
