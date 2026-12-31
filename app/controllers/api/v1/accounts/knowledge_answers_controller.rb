class Api::V1::Accounts::KnowledgeAnswersController < Api::V1::Accounts::BaseController
  before_action :check_authorization
  before_action :fetch_answer, only: [:update, :destroy]

  def index
    @answers = Current.account.knowledge_answers.order(:question)
  end

  def create
    @answer = Current.account.knowledge_answers.create!(answer_params.merge(created_by: Current.user))
  end

  def update
    @answer.update!(answer_params)
  end

  def destroy
    @answer.destroy!
    head :ok
  end

  # Shows what a customer who writes this would be sent, and the private notes about it, which only the team may see.
  def search
    text = params.require(:text)
    @answer = Knowledge::AnswerFinder.new(account: Current.account).perform(text)
    @notes = Knowledge::NoteFinder.new(account: Current.account).perform(text)
  end

  private

  def fetch_answer
    @answer = Current.account.knowledge_answers.find(params[:id])
  end

  def answer_params
    params.permit(:question, :answer, variations: [])
  end
end
