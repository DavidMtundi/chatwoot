require 'rails_helper'

RSpec.describe Knowledge::IndexArticleJob do
  let(:article) { create(:article, title: 'Fees', content: "Intro\n\n## Deadline\n\nMay\n\n```\n# not a heading\n```\n\n## Empty") }

  it 'runs when the text or status of an article changes' do
    article
    expect { article.update!(content: 'New') }.to have_enqueued_job(described_class).with(article)
    expect { article.update!(status: :archived) }.to have_enqueued_job(described_class).with(article)
    expect { article.update!(views: 5) }.not_to have_enqueued_job(described_class)
  end

  it 'stores a passage for every section with text, and removes them once unpublished' do
    2.times { described_class.perform_now(article) }
    expect(article.knowledge_passages.order(:id).pluck(:phrase, :content)).to eq(
      [%w[Fees Intro], ['Fees Deadline', "May\n\n```\n# not a heading\n```"]]
    )

    article.update!(status: :draft)
    described_class.perform_now(article)
    expect(article.knowledge_passages.reload).to be_empty
  end

  it 'is queued for articles published before the knowledge search existed' do
    article
    create(:article, status: :draft)

    expect { Migration::IndexKnowledgeArticlesJob.perform_now }.to have_enqueued_job(described_class).with(article).once
  end
end
