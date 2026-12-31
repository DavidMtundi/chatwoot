import {
  ANSWER_MATCHES,
  API_DATA,
  CARD_HEIGHT,
  CARD_WIDTH,
  COLUMN_GAP,
  DECISION_TYPES,
  DEFAULT_WAIT_MINUTES,
  MAX_CATEGORIES,
  MAX_DETAILS,
  REPLIED_BY,
  ROW_GAP,
  STEP_TYPES,
  TRIGGER_ID,
  TRIGGER_POSITION,
} from 'dashboard/routes/dashboard/settings/workflows/constants';
import { validateSingleFilter } from 'dashboard/helper/validations';

// A workflow definition is `{ start, steps }`. Steps point to each other by id through their
// outputs: decisions have `yes` and `no`, every other step has `next`. A connection is identified
// by where it leaves from: `{ stepId, output }`, with the trigger as the first source.

export const emptyDefinition = () => ({ start: null, steps: [] });

export const isDecision = step => DECISION_TYPES.includes(step.type);

export const outputsOf = step => (isDecision(step) ? ['yes', 'no'] : ['next']);

export const findStep = (definition, id) =>
  definition.steps.find(step => step.id === id);

const targetOf = (definition, { stepId, output }) =>
  stepId === TRIGGER_ID
    ? definition.start
    : findStep(definition, stepId)?.[output];

const withTarget = (definition, { stepId, output }, targetId) =>
  stepId === TRIGGER_ID
    ? { ...definition, start: targetId }
    : {
        ...definition,
        steps: definition.steps.map(step =>
          step.id === stepId ? { ...step, [output]: targetId } : step
        ),
      };

export const connectionsOf = definition =>
  [
    { stepId: TRIGGER_ID, output: 'next' },
    ...definition.steps.flatMap(step =>
      outputsOf(step).map(output => ({ stepId: step.id, output }))
    ),
  ]
    .map(source => ({ ...source, targetId: targetOf(definition, source) }))
    .filter(({ targetId }) => targetId);

export const reachableIds = (definition, fromId = definition.start) => {
  const visited = new Set();
  const pending = [fromId];
  while (pending.length) {
    const step = findStep(definition, pending.pop());
    if (step && !visited.has(step.id)) {
      visited.add(step.id);
      outputsOf(step).forEach(output => pending.push(step[output]));
    }
  }
  return visited;
};

export const canConnect = (definition, { stepId }, targetId) =>
  stepId === TRIGGER_ID || !reachableIds(definition, targetId).has(stepId);

export const connect = (definition, source, targetId) =>
  canConnect(definition, source, targetId)
    ? withTarget(definition, source, targetId)
    : definition;

export const disconnect = (definition, source) =>
  withTarget(definition, source, null);

export const updateStep = (definition, id, changes) => ({
  ...definition,
  steps: definition.steps.map(step =>
    step.id === id ? { ...step, ...changes } : step
  ),
});

export const defaultConditions = eventName => [
  {
    attribute_key: eventName === 'message_created' ? 'content' : 'inbox_id',
    filter_operator: eventName === 'message_created' ? 'contains' : 'equal_to',
    values: [],
    custom_attribute_type: '',
  },
];

const defaultSettings = (type, eventName) =>
  ({
    [STEP_TYPES.CONDITION]: { conditions: defaultConditions(eventName) },
    [STEP_TYPES.BUSINESS_HOURS]: {},
    [STEP_TYPES.REPLIED]: { by: REPLIED_BY.AGENT },
    [STEP_TYPES.DETAILS]: { details: [{ name: '', value: '' }] },
    [STEP_TYPES.ANSWER]: { match: ANSWER_MATCHES.CLOSE },
    [STEP_TYPES.WAIT]: { minutes: DEFAULT_WAIT_MINUTES },
    [STEP_TYPES.ACTION]: { action_name: 'send_message', action_params: [] },
    [STEP_TYPES.API_CALL]: {
      method: 'POST',
      url: '',
      headers: [],
      data: API_DATA.FIELDS,
      fields: [],
    },
    [STEP_TYPES.AI_SORT]: { categories: [{ name: '', value: '' }] },
    [STEP_TYPES.AI_DRAFT]: { guidance: '' },
  })[type];

const nextId = ({ steps }) => {
  const numbers = steps.map(step => Number(step.id.replace('step_', '')) || 0);
  return `step_${Math.max(0, ...numbers) + 1}`;
};

const overlaps = (position, step) =>
  Math.abs(step.position.x - position.x) < CARD_WIDTH &&
  Math.abs(step.position.y - position.y) < CARD_HEIGHT;

const freePosition = (definition, { stepId, output }) => {
  const source = findStep(definition, stepId)?.position || TRIGGER_POSITION;
  const offset = { yes: -COLUMN_GAP, no: COLUMN_GAP, next: 0 }[output];
  const position = {
    x: Math.max(0, source.x + offset),
    y: source.y + ROW_GAP,
  };
  while (definition.steps.some(step => overlaps(position, step))) {
    position.x += CARD_WIDTH + COLUMN_GAP / 2;
  }
  return position;
};

// Makes room for a step inserted in a connection by moving what follows one row down.
const shiftDown = (definition, fromId) => {
  const following = reachableIds(definition, fromId);
  return {
    ...definition,
    steps: definition.steps.map(step =>
      following.has(step.id)
        ? {
            ...step,
            position: { ...step.position, y: step.position.y + ROW_GAP },
          }
        : step
    ),
  };
};

// Adds a step after `source`. What already followed the source now follows the new step.
export const addStep = (definition, source, { type, eventName }) => {
  const previousTarget = targetOf(definition, source);
  const base = previousTarget
    ? shiftDown(definition, previousTarget)
    : definition;
  const step = {
    id: nextId(definition),
    type,
    position: freePosition(base, source),
    ...defaultSettings(type, eventName),
  };
  if (previousTarget) step[outputsOf(step)[0]] = previousTarget;

  return {
    definition: withTarget(
      { ...base, steps: [...base.steps, step] },
      source,
      step.id
    ),
    step,
  };
};

// Whatever pointed at the removed step continues with the step after it. A decision has two
// possible continuations, so its incoming connections are left open.
export const removeStep = (definition, id) => {
  const removed = findStep(definition, id);
  const replacement = isDecision(removed) ? null : removed.next || null;
  const relinked = connectionsOf(definition)
    .filter(({ targetId }) => targetId === id)
    .reduce(
      (result, source) => withTarget(result, source, replacement),
      definition
    );
  return {
    ...relinked,
    steps: relinked.steps.filter(step => step.id !== id),
  };
};

const isBlankParam = param => {
  if (param && typeof param === 'object') {
    return !param.team_ids?.length || !param.message;
  }
  return param === null || param === undefined || param === '';
};

const isIncompleteAction = (step, actionTypes) => {
  const needsParams = actionTypes.find(
    ({ key }) => key === step.action_name
  )?.inputType;
  if (!needsParams) return false;

  const params = step.action_params || [];
  return !params.length || params.some(isBlankParam);
};

// The server name has to be typed in: variables are only allowed after it.
const API_URL = /^https?:\/\/[^/?#\s{}]+([/?#].*)?$/;

const isIncompleteApiCall = ({ url, headers, fields }) =>
  !API_URL.test(url) ||
  headers.some(({ name, value }) => !/^[\w-]+$/.test(name) || !value.trim()) ||
  fields.some(({ name }) => !name.trim());

export const areDetailsIncomplete = details =>
  !details.length ||
  details.length > MAX_DETAILS ||
  details.some(({ name, value }) => !name.trim() || !/[\p{L}\d]/u.test(value));

const areCategoriesIncomplete = categories =>
  !categories.length ||
  categories.length > MAX_CATEGORIES ||
  categories.some(({ name }) => !name);

export const isIncomplete = (step, actionTypes) => {
  if (step.type === STEP_TYPES.CONDITION) {
    return (
      !step.conditions.length || step.conditions.some(validateSingleFilter)
    );
  }
  if (step.type === STEP_TYPES.WAIT) return !step.minutes;
  if (step.type === STEP_TYPES.ACTION) {
    return isIncompleteAction(step, actionTypes);
  }
  if (step.type === STEP_TYPES.DETAILS) {
    return areDetailsIncomplete(step.details);
  }
  if (step.type === STEP_TYPES.AI_SORT) {
    return areCategoriesIncomplete(step.categories);
  }
  if (step.type === STEP_TYPES.API_CALL) return isIncompleteApiCall(step);
  return false;
};

// Drops conditions the trigger or account no longer offers, so the step shows up as incomplete
// instead of failing to render.
export const withSupportedConditions = (
  definition,
  attributeKeys,
  eventName
) => ({
  ...definition,
  steps: definition.steps.map(step => {
    if (step.type !== STEP_TYPES.CONDITION) return step;

    const supported = step.conditions.filter(({ attribute_key: key }) =>
      attributeKeys.includes(key)
    );
    if (supported.length === step.conditions.length) return step;
    return {
      ...step,
      conditions: supported.length
        ? supported.map((condition, index) => ({
            ...condition,
            query_operator:
              index === supported.length - 1
                ? undefined
                : condition.query_operator || 'and',
          }))
        : defaultConditions(eventName),
    };
  }),
});

export const positionOf = (definition, id) =>
  id === TRIGGER_ID ? TRIGGER_POSITION : findStep(definition, id).position;

export const portPosition = ({ x, y }, output) => ({
  x: x + CARD_WIDTH * { yes: 0.25, no: 0.75, next: 0.5 }[output],
  y: y + CARD_HEIGHT,
});

export const connectionPath = (start, end) => {
  const bend = Math.max(40, Math.abs(end.y - start.y) / 2);
  return `M ${start.x} ${start.y} C ${start.x} ${start.y + bend}, ${end.x} ${end.y - bend}, ${end.x} ${end.y}`;
};
