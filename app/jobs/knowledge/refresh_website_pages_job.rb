# Reads website pages again every day, so customers are not sent text the website no longer shows.
class Knowledge::RefreshWebsitePagesJob < ApplicationJob
  queue_as :low

  def perform
    KnowledgeDocument.website_pages.find_each(&:read_later)
  end
end
