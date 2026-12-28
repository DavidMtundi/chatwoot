import { questionBefore } from '../knowledgeHelper';

const incoming = (id, content) => ({ id, content, message_type: 0 });
const outgoing = (id, content) => ({ id, content, message_type: 1 });

describe('#questionBefore', () => {
  it('finds the question in the last customer message before the reply', () => {
    const messages = [
      incoming(1, 'Where are you?'),
      incoming(2, 'Hello sir.\nHow much are the fees? Thanks'),
      outgoing(3, 'They are 500'),
      incoming(4, 'Can I visit?'),
    ];

    expect(questionBefore(messages, 3)).toBe('How much are the fees?');
  });

  it('uses the whole message when it has no question mark', () => {
    expect(questionBefore([incoming(1, ' Fees please ')], 2)).toBe(
      'Fees please'
    );
    expect(questionBefore([incoming(1, 'a'.repeat(300))], 2)).toHaveLength(255);
  });

  it('is empty when the customer wrote nothing before the reply', () => {
    expect(questionBefore([outgoing(1, 'Hi'), incoming(3, 'Hi?')], 2)).toBe('');
  });
});
