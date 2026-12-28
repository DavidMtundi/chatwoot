import {
  ANSWER_MATCHES,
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

// Added when the customer is asked, so nobody is asked twice, and removed once all details are there.
const DETAILS_LABEL = 'details-requested';
const ANSWERED_LABEL = 'auto-answered';

// `follow` is the output that leads to the next step: decisions use `yes` unless stated otherwise.
// Their other output runs the steps in `otherwise`, or ends the workflow.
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

const hasLabel = (label, follow) =>
  condition('labels', 'equal_to', [label], follow);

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
  {
    key: 'ANSWER_QUESTIONS',
    icon: 'i-lucide-book-open-check',
    eventName: 'message_created',
    hasMessage: true,
    label: ANSWERED_LABEL,
    steps: ({ message }) => [
      {
        type: STEP_TYPES.ANSWER,
        settings: { match: ANSWER_MATCHES.CLOSE },
      },
      action('send_message', message),
      // Lets the team find and check what was answered for them.
      action('add_label', ANSWERED_LABEL),
    ],
  },
  {
    key: 'MISSING_DETAILS',
    icon: 'i-lucide-clipboard-check',
    eventName: 'message_created',
    hasMessage: true,
    hasNote: true,
    // The dialog lets the user change the words and details below before turning it on.
    needsDetails: true,
    detailExamples: {
      FIRST_DETAIL: 'ABC/1234/2024',
      SECOND_DETAIL: 'COMP 101, Bachelor, BSc, Diploma',
    },
    label: DETAILS_LABEL,
    steps: ({ message, note, words, details }) => [
      {
        type: STEP_TYPES.DETAILS,
        follow: 'no',
        settings: { details },
        otherwise: [
          hasLabel(DETAILS_LABEL, 'yes'),
          action('remove_label', DETAILS_LABEL),
        ],
      },
      hasLabel(DETAILS_LABEL, 'no'),
      mentions(words),
      action('add_label', DETAILS_LABEL),
      action('send_message', message),
      wait(MINUTES_PER_DAY),
      hasLabel(DETAILS_LABEL, 'yes'),
      isOpen(),
      action('add_private_note', note),
    ],
  },
];

const addSteps = (definition, source, steps, eventName) => {
  let result = definition;
  let from = source;

  steps.forEach(({ type, follow = 'yes', settings, otherwise = [] }) => {
    const added = addStep(result, from, { type, eventName });
    result = updateStep(added.definition, added.step.id, settings);
    const stepId = added.step.id;
    if (otherwise.length) {
      const output = follow === 'yes' ? 'no' : 'yes';
      result = addSteps(result, { stepId, output }, otherwise, eventName);
    }
    from = { stepId, output: isDecision(added.step) ? follow : 'next' };
  });

  return result;
};

// Templates always start by checking the inbox, so they never act on one that wasn't chosen.
export const buildTemplateDefinition = (template, { inboxIds, ...values }) =>
  addSteps(
    emptyDefinition(),
    { stepId: TRIGGER_ID, output: 'next' },
    [condition('inbox_id', 'equal_to', inboxIds), ...template.steps(values)],
    template.eventName
  );
