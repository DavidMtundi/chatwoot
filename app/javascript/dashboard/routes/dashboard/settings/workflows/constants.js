export const TRIGGER_ID = 'trigger';

export const WORKFLOW_EVENTS = [
  'message_created',
  'conversation_created',
  'conversation_opened',
  'conversation_resolved',
];

export const STEP_TYPES = {
  CONDITION: 'condition',
  BUSINESS_HOURS: 'business_hours',
  REPLIED: 'replied',
  DETAILS: 'details',
  ANSWER: 'answer',
  WAIT: 'wait',
  ACTION: 'action',
  API_CALL: 'api_call',
  AI_SORT: 'ai_sort',
  AI_DRAFT: 'ai_draft',
};

export const STEP_ICONS = {
  [STEP_TYPES.CONDITION]: 'i-lucide-split',
  [STEP_TYPES.BUSINESS_HOURS]: 'i-lucide-calendar-clock',
  [STEP_TYPES.REPLIED]: 'i-lucide-message-circle-question',
  [STEP_TYPES.DETAILS]: 'i-lucide-clipboard-check',
  [STEP_TYPES.ANSWER]: 'i-lucide-book-open-check',
  [STEP_TYPES.WAIT]: 'i-lucide-timer',
  [STEP_TYPES.ACTION]: 'i-lucide-zap',
  [STEP_TYPES.API_CALL]: 'i-lucide-plug',
  [STEP_TYPES.AI_SORT]: 'i-lucide-sparkles',
  [STEP_TYPES.AI_DRAFT]: 'i-lucide-pen-line',
};

export const DECISION_TYPES = [
  STEP_TYPES.CONDITION,
  STEP_TYPES.BUSINESS_HOURS,
  STEP_TYPES.REPLIED,
  STEP_TYPES.DETAILS,
  STEP_TYPES.ANSWER,
  STEP_TYPES.AI_SORT,
  STEP_TYPES.AI_DRAFT,
];

export const REPLIED_BY = { AGENT: 'agent', CUSTOMER: 'customer' };

// How alike a question and a saved one must be.
export const ANSWER_MATCHES = { CLOSE: 'close', SIMILAR: 'similar' };

export const API_METHODS = ['GET', 'POST', 'PUT', 'PATCH', 'DELETE'];
// These carry their data in the address, so they can only send chosen fields.
export const API_QUERY_METHODS = ['GET', 'DELETE'];
export const API_DATA = { CONVERSATION: 'conversation', FIELDS: 'fields' };

export const MAX_DETAILS = 10;
export const MAX_CATEGORIES = 10;
export const CATEGORY_DESCRIPTION_LIMIT = 500;
export const GUIDANCE_LIMIT = 1000;

export const DEFAULT_WAIT_MINUTES = 60;
export const MAX_WAIT_MINUTES = 43200; // 30 days
export const MAX_STEPS = 50;

// Automation actions a workflow step can run, in menu order.
export const WORKFLOW_ACTIONS = [
  'send_message',
  'add_private_note',
  'add_label',
  'remove_label',
  'assign_agent',
  'assign_team',
  'remove_assigned_agent',
  'remove_assigned_team',
  'change_priority',
  'open_conversation',
  'pending_conversation',
  'resolve_conversation',
  'snooze_conversation',
  'mute_conversation',
  'send_email_to_team',
  'send_email_transcript',
  'send_webhook_event',
];

// Workflows run on customer messages only, and never on AI conditions.
export const EXCLUDED_CONDITIONS = [
  'captain_condition',
  'message_type',
  'private_note',
];

// Canvas geometry, in the pixel units shared by the cards and the SVG connections.
export const CARD_WIDTH = 240;
export const CARD_HEIGHT = 88;
export const COLUMN_GAP = 150;
export const ROW_GAP = 140;
export const CANVAS_PADDING = 200;
export const TRIGGER_POSITION = { x: 200, y: 24 };
