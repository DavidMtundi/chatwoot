const MAX_QUESTION_LENGTH = 255;
const INCOMING = 0;

// The question a reply most likely answers: the first one in the customer's last message before it.
export const questionBefore = (messages, replyId) => {
  const message = messages.findLast(
    ({ id, message_type: type, content }) =>
      type === INCOMING && content && id < replyId
  );
  if (!message) return '';

  const text = message.content.trim();
  const sentences = text.split(/(?<=[.?!])\s+|\n+/);
  const question = sentences.find(sentence => sentence.trim().endsWith('?'));
  return (question ?? text).trim().slice(0, MAX_QUESTION_LENGTH);
};
