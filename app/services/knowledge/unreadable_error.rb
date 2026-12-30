# Raised when a document has no text to learn from. The reason is shown to the person who added it.
class Knowledge::UnreadableError < StandardError
  attr_reader :reason

  def initialize(reason)
    @reason = reason
    super("Document could not be read: #{reason}")
  end
end
