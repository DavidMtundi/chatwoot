class Workflow < ApplicationRecord
  EVENTS = %w[message_created conversation_created conversation_opened conversation_resolved].freeze

  belongs_to :account
  has_many :runs, class_name: 'WorkflowRun', dependent: :delete_all

  validates :name, presence: true, length: { maximum: 255 }
  validates :event_name, inclusion: { in: EVENTS }
  validates_with WorkflowDefinitionValidator

  after_update :cancel_unfinished_runs, if: -> { saved_change_to_active? && !active? }

  scope :active, -> { where(active: true) }

  private

  # Without this, a workflow turned off during a wait would still act once the wait is over.
  def cancel_unfinished_runs
    runs.unfinished.find_each { |run| run.with_lock { run.cancelled! if run.unfinished? } }
  end
end
