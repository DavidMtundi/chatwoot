FactoryBot.define do
  factory :knowledge_answer do
    account
    sequence(:question) { |n| "How do I reset password number #{n}?" }
    answer { 'Use the reset link.' }
  end
end
