# A question the team has answered once, so the same answer can be sent to the next person who asks it.
class KnowledgeAnswer < ApplicationRecord
  MAX_VARIATIONS = 20

  belongs_to :account
  belongs_to :created_by, class_name: 'User', optional: true
  has_many :passages, as: :source, class_name: 'KnowledgePassage', dependent: :delete_all

  before_validation :clean_variations

  validates :question, presence: true, length: { maximum: 255 }, uniqueness: { scope: :account_id }
  validates :answer, presence: true, length: { maximum: 10_000 }
  validates :variations, length: { maximum: MAX_VARIATIONS }
  validate :variations_must_be_short

  after_save :index_passages

  private

  def clean_variations
    self.variations = Array(variations).map { |variation| variation.to_s.strip }.compact_blank.uniq
  end

  def variations_must_be_short
    errors.add(:variations, :too_long, count: 255) if variations.any? { |variation| variation.length > 255 }
  end

  def index_passages
    KnowledgePassage.replace_for(self, [question, *variations].map { |phrase| { phrase: phrase, content: answer } })
  end
end
