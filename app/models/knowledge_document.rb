# A website page or PDF whose text can answer customers. Its text is read in the background.
class KnowledgeDocument < ApplicationRecord
  MAX_FILE_SIZE = 20.megabytes
  MAX_PER_ACCOUNT = 200

  belongs_to :account
  belongs_to :created_by, class_name: 'User', optional: true
  has_many :passages, as: :source, class_name: 'KnowledgePassage', dependent: :delete_all
  has_one_attached :file

  enum :status, { pending: 0, ready: 1, failed: 2 }

  before_validation :set_title, on: :create

  validates :title, presence: true, length: { maximum: 255 }
  validates :url, length: { maximum: 2048 }, uniqueness: { scope: :account_id }, allow_nil: true
  validate :must_have_one_source
  validate :url_must_be_a_web_address, if: :url
  validate :file_must_be_a_small_pdf, if: -> { file.attached? }
  validate :account_must_have_room, on: :create

  after_create_commit :read_later

  scope :website_pages, -> { where.not(url: nil) }

  def read_later
    Knowledge::ReadDocumentJob.perform_later(self)
  end

  private

  def set_title
    return if title.present?

    name = file.attached? ? File.basename(file.filename.to_s, '.*').tr('_-', ' ').squish : url
    self.title = name&.truncate(255)
  end

  def must_have_one_source
    errors.add(:base, I18n.t('errors.knowledge_documents.one_source')) if url.present? == file.attached?
  end

  def url_must_be_a_web_address
    uri = URI.parse(url)
    errors.add(:url, :invalid) unless uri.is_a?(URI::HTTP) && uri.host.present? && uri.userinfo.nil?
  rescue URI::InvalidURIError
    errors.add(:url, :invalid)
  end

  def file_must_be_a_small_pdf
    errors.add(:base, I18n.t('errors.knowledge_documents.not_a_pdf')) unless file.content_type == 'application/pdf'
    errors.add(:base, I18n.t('errors.knowledge_documents.too_large')) if file.byte_size > MAX_FILE_SIZE
  end

  def account_must_have_room
    return if account.nil? || account.knowledge_documents.count < MAX_PER_ACCOUNT

    errors.add(:base, I18n.t('errors.knowledge_documents.limit', count: MAX_PER_ACCOUNT))
  end
end
