FactoryBot.define do
  factory :knowledge_document do
    account
    sequence(:url) { |n| "https://college.example.com/pages/#{n}" }

    trait :pdf do
      url { nil }
      file { Rack::Test::UploadedFile.new(Rails.root.join('spec/assets/student_handbook.pdf'), 'application/pdf') }
    end
  end
end
