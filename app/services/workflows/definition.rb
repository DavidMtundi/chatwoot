class Workflows::Definition
  LINK_KEYS = %w[next yes no].freeze

  def self.links(step)
    step.values_at(*LINK_KEYS).compact_blank
  end

  def initialize(definition)
    @start_id = definition['start']
    @steps = definition['steps'].index_by { |step| step['id'] }
  end

  attr_reader :start_id

  def step(id)
    @steps[id]
  end
end
