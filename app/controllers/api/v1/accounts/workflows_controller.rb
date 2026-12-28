class Api::V1::Accounts::WorkflowsController < Api::V1::Accounts::BaseController
  RUNS_PER_PAGE = 25

  before_action :check_authorization
  before_action :fetch_workflow, only: [:show, :update, :destroy, :clone, :runs]

  def index
    @workflows = Current.account.workflows.order(:id)
  end

  def show; end

  def create
    @workflow = Current.account.workflows.create!(workflow_params)
  end

  def update
    @workflow.update!(workflow_params)
  end

  def destroy
    @workflow.destroy!
    head :ok
  end

  def clone
    @workflow = @workflow.dup
    @workflow.update!(active: false)
  end

  # Tests the definition on screen, so changes can be tried before they are saved.
  def test
    workflow = Current.account.workflows.new(workflow_params.merge(name: 'test'))
    workflow.validate!
    conversation = Current.account.conversations.find_by!(display_id: params[:conversation_id])

    render json: { payload: Workflows::TestService.new(workflow: workflow, conversation: conversation).perform }
  end

  def runs
    @runs = @workflow.runs.includes(:conversation).order(created_at: :desc).page(params[:page]).per(RUNS_PER_PAGE)
  end

  private

  def fetch_workflow
    @workflow = Current.account.workflows.find(params[:id])
  end

  def workflow_params
    params.permit(:name, :description, :event_name, :active, definition: {})
  end
end
