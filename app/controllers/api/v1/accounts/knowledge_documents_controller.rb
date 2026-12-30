class Api::V1::Accounts::KnowledgeDocumentsController < Api::V1::Accounts::BaseController
  before_action :check_authorization
  before_action :fetch_document, only: [:destroy, :sync]

  def index
    @documents = Current.account.knowledge_documents.with_attached_file.order(:title)
  end

  def create
    @document = Current.account.knowledge_documents.create!(params.permit(:url, :file).merge(created_by: Current.user))
  end

  def destroy
    @document.destroy!
    head :ok
  end

  def sync
    @document.pending!
    @document.read_later
  end

  private

  def fetch_document
    @document = Current.account.knowledge_documents.find(params[:id])
  end
end
