import {
  addStep,
  canConnect,
  connect,
  connectionsOf,
  disconnect,
  emptyDefinition,
  findStep,
  isIncomplete,
  reachableIds,
  removeStep,
  withSupportedConditions,
} from '../workflowGraph';

const fromTrigger = { stepId: 'trigger', output: 'next' };
const add = (definition, source, type) =>
  addStep(definition, source, { type, eventName: 'message_created' });

// trigger → step_1 (condition) → yes: step_2 (action), no: step_3 (wait)
const branching = () => {
  let { definition } = add(emptyDefinition(), fromTrigger, 'condition');
  ({ definition } = add(
    definition,
    { stepId: 'step_1', output: 'yes' },
    'action'
  ));
  ({ definition } = add(
    definition,
    { stepId: 'step_1', output: 'no' },
    'wait'
  ));
  return definition;
};

describe('workflowGraph', () => {
  it('adds steps to the output they were added from', () => {
    const definition = branching();

    expect(definition.start).toBe('step_1');
    expect(findStep(definition, 'step_1')).toMatchObject({
      yes: 'step_2',
      no: 'step_3',
    });
    const [yes, no] = ['step_2', 'step_3'].map(id => findStep(definition, id));
    expect(yes.position.x).toBeLessThan(no.position.x);
  });

  it('inserts a step into an existing connection', () => {
    const { definition, step } = add(branching(), fromTrigger, 'wait');

    expect(definition.start).toBe(step.id);
    expect(findStep(definition, step.id).next).toBe('step_1');
    expect(findStep(definition, 'step_1').position.y).toBeGreaterThan(
      step.position.y
    );
  });

  it('lets branches join but refuses loops', () => {
    const definition = branching();

    const joined = connect(
      definition,
      { stepId: 'step_2', output: 'next' },
      'step_3'
    );
    expect(findStep(joined, 'step_2').next).toBe('step_3');

    const loop = { stepId: 'step_3', output: 'next' };
    expect(canConnect(joined, loop, 'step_1')).toBe(false);
    expect(connect(joined, loop, 'step_1')).toBe(joined);
  });

  it('marks disconnected steps as unreachable', () => {
    const definition = disconnect(branching(), {
      stepId: 'step_1',
      output: 'no',
    });

    expect([...reachableIds(definition)].sort()).toEqual(['step_1', 'step_2']);
    expect(connectionsOf(definition)).toHaveLength(2);
  });

  it('reconnects around a removed step, and leaves no dangling links', () => {
    const { definition, step } = add(branching(), fromTrigger, 'wait');
    expect(removeStep(definition, step.id).start).toBe('step_1');

    const withoutDecision = removeStep(branching(), 'step_1');
    expect(withoutDecision.start).toBeNull();
    expect(connectionsOf(withoutDecision)).toEqual([]);
  });

  it('reports steps that still need to be filled in', () => {
    const actionTypes = [
      { key: 'send_message', inputType: 'textarea' },
      { key: 'send_email_to_team', inputType: 'team_message' },
      { key: 'resolve_conversation', inputType: null },
    ];
    const action = (name, params) => ({
      type: 'action',
      action_name: name,
      action_params: params,
    });

    expect(isIncomplete(action('send_message', []), actionTypes)).toBe(true);
    expect(isIncomplete(action('send_message', ['Hi']), actionTypes)).toBe(
      false
    );
    expect(isIncomplete(action('resolve_conversation'), actionTypes)).toBe(
      false
    );
    expect(
      isIncomplete(
        action('send_email_to_team', [{ team_ids: [], message: 'Hi' }]),
        actionTypes
      )
    ).toBe(true);
    expect(isIncomplete({ type: 'wait', minutes: null }, actionTypes)).toBe(
      true
    );
    expect(isIncomplete(findStep(branching(), 'step_1'), actionTypes)).toBe(
      true
    );
  });

  it('reports AI sorting without a label', () => {
    const { step } = add(emptyDefinition(), fromTrigger, 'ai_sort');
    const categories = [{ name: 'fees', value: '' }];

    expect(isIncomplete(step, [])).toBe(true);
    expect(isIncomplete({ ...step, categories: [] }, [])).toBe(true);
    expect(isIncomplete({ ...step, categories }, [])).toBe(false);
  });

  it('reports details checks without a name or an example', () => {
    const { step } = add(emptyDefinition(), fromTrigger, 'details');
    const withDetail = (name, value) => ({
      ...step,
      details: [{ name, value }],
    });

    expect(isIncomplete(step, [])).toBe(true);
    expect(isIncomplete({ ...step, details: [] }, [])).toBe(true);
    expect(isIncomplete(withDetail('Course', ' , '), [])).toBe(true);
    expect(isIncomplete(withDetail('Course', 'BSc'), [])).toBe(false);
  });

  it('reports API calls that still need to be filled in', () => {
    const { step } = add(emptyDefinition(), fromTrigger, 'api_call');
    const filled = { ...step, url: 'https://example.com/{{contact.email}}' };
    const pair = (name, value) => [{ name, value }];

    expect(isIncomplete(step, [])).toBe(true);
    expect(isIncomplete(filled, [])).toBe(false);
    expect(isIncomplete({ ...step, url: 'https://{{reply}}/a' }, [])).toBe(
      true
    );
    expect(isIncomplete({ ...filled, headers: pair('X-Key', '') }, [])).toBe(
      true
    );
    expect(isIncomplete({ ...filled, fields: pair('', 'a') }, [])).toBe(true);
    expect(isIncomplete({ ...filled, fields: pair('note', '') }, [])).toBe(
      false
    );
  });

  it('drops conditions the trigger does not offer', () => {
    const definition = {
      start: 'a',
      steps: [
        {
          id: 'a',
          type: 'condition',
          conditions: [
            { attribute_key: 'inbox_id', values: [1], query_operator: 'and' },
            { attribute_key: 'content', values: ['fees'] },
          ],
        },
      ],
    };

    const { conditions } = withSupportedConditions(
      definition,
      ['inbox_id'],
      'conversation_created'
    ).steps[0];
    expect(conditions).toEqual([
      { attribute_key: 'inbox_id', values: [1], query_operator: undefined },
    ]);
    expect(
      withSupportedConditions(definition, ['inbox_id', 'content'], 'x').steps[0]
    ).toBe(definition.steps[0]);
  });
});
