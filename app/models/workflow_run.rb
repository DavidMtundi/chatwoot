class WorkflowRun < ApplicationRecord
  # Stops two auto-responders from answering each other forever.
  MAX_RUNS_PER_CONVERSATION = 10
  RUN_LIMIT_WINDOW = 1.hour
  # A run whose worker has not reported for this long is treated as crashed.
  STALE_AFTER = 15.minutes
  # Waits overdue by more than this (for example after long downtime) are cancelled instead of acting late.
  OVERDUE_LIMIT = 3.days
  RETENTION_WINDOW = 30.days

  belongs_to :account
  belongs_to :workflow
  belongs_to :conversation
  belongs_to :message, optional: true

  enum :status, { queued: 0, running: 1, waiting: 2, completed: 3, failed: 4, cancelled: 5, skipped: 6 }

  scope :unfinished, -> { where(status: [:queued, :waiting]) }
  scope :finished, -> { where(status: [:completed, :failed, :cancelled, :skipped]) }
  scope :resumable, -> { waiting.where(resume_at: ..Time.current).or(queued.where(updated_at: ...STALE_AFTER.ago)) }
  scope :crashed, -> { running.where(updated_at: ...STALE_AFTER.ago) }

  # The unique event key makes a retried event start the workflow only once.
  def self.start(workflow:, conversation:, event_key:, message: nil)
    run = create!(
      workflow: workflow, account_id: workflow.account_id, conversation: conversation, message: message, event_key: event_key,
      definition: workflow.definition, current_step_id: workflow.definition['start'],
      status: limit_reached?(workflow, conversation) ? :skipped : :queued
    )
    Workflows::ExecuteRunJob.perform_later(run) if run.queued?
    run
  rescue ActiveRecord::RecordNotUnique
    nil
  end

  def self.limit_reached?(workflow, conversation)
    where(workflow: workflow, conversation: conversation, created_at: RUN_LIMIT_WINDOW.ago..)
      .where.not(status: :skipped).count >= MAX_RUNS_PER_CONVERSATION
  end

  def self.purge_finished!
    finished.where(updated_at: ...RETENTION_WINDOW.ago).in_batches(of: 1000).delete_all
  end

  def unfinished?
    queued? || waiting?
  end

  # Only one worker can take a run, so an overlapping sweep never repeats its actions.
  def claim!
    with_lock do
      next false unless queued? || (waiting? && resume_at <= Time.current)

      update!(status: :running, updated_at: Time.current)
      true
    end
  end

  def overdue?
    resume_at.present? && resume_at < OVERDUE_LIMIT.ago
  end

  # Reply decisions look at what happened after the event that started the run.
  def started_at
    message&.created_at || created_at
  end

  def add_log(entry)
    self.log += [entry.merge(at: Time.current.to_i)]
  end
end
