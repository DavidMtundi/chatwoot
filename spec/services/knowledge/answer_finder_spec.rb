require 'rails_helper'

RSpec.describe Knowledge::AnswerFinder do
  let(:account) { create(:account) }
  let(:portal) { create(:portal, account: account) }

  def save_answer(question, answer, variations = [])
    create(:knowledge_answer, account: account, question: question, answer: answer, variations: variations)
  end

  def publish(title, content, **attributes)
    article = create(:article, account: account, portal: portal, title: title, content: content, **attributes)
    Knowledge::IndexArticleJob.perform_now(article)
    article
  end

  def find(text, match: 'close')
    described_class.new(account: account, match: match).perform(text)
  end

  describe 'saved answers' do
    before do
      save_answer('How much are the fees?', 'FEES')
      save_answer('Can I come to the office?', 'OFFICE', ['Can I visit you?', 'Where is your office?'])
      save_answer('How do I register for units?', 'UNITS')
      save_answer('When does the next semester start?', 'SEMESTER')
      save_answer('How do I pay my fees?', 'PAY')
      save_answer('How do I get my admission letter?', 'LETTER')
      save_answer('I cannot log in to the student portal', 'LOGIN')
      save_answer('What are the fees for 2026?', 'FEES 2026')
    end

    {
      'How much are the fees?' => 'FEES',
      'what are your fee charges' => 'FEES',
      "Hi,\nI would like to know the fees.\nThanks\nMary" => 'FEES',
      'Good morning sir, can I please come to your office?' => 'OFFICE',
      "Hello, where's your office located?" => 'OFFICE',
      'How can I register my units?' => 'UNITS',
      'Kindly tell me how to get an admision letter' => 'LETTER',
      "I can't log in to the student portal." => 'LOGIN',
      'How much are the fees? And can I come to the office?' => "FEES\n\nOFFICE",
      'What are the fees for 2026?' => 'FEES 2026'
    }.each do |text, answer|
      it "answers '#{text}' with #{answer}" do
        expect(find(text)).to eq(answer)
      end
    end

    [
      nil,
      'Thanks for your help',
      'I paid the fees',
      'I paid my fees yesterday but my marks are missing',
      'When are the fees due?',
      'How do I drop my units?',
      'I did not register for units',
      "Why can't I register for units?",
      'Can I pay my fees in instalments?',
      'What are the fees for 2027?',
      'How much are the fees? Do you offer scholarships?',
      'I registered for units',
      'How much are the fees for the evening diploma in business administration and\nmanagement?',
      "How do I register for units? How do I drop units? #{'How do I pay fees? ' * 4}"
    ].each do |text|
      it "leaves #{text.inspect} to a person" do
        expect(find(text)).to be_nil
      end
    end

    it 'accepts one extra word only when similar questions are allowed' do
      expect(find('When does the semester start?')).to be_nil
      expect(find('When does the semester start?', match: 'similar')).to eq('SEMESTER')
      expect(find('When does the semester end?', match: 'similar')).to be_nil
    end

    it 'does not choose between different answers to the same question' do
      save_answer('What are your charges?', 'OTHER FEES')

      expect(find('How much are the fees?')).to be_nil
    end

    it 'never uses the answers of another account' do
      expect(described_class.new(account: create(:account)).perform('How much are the fees?')).to be_nil
    end
  end

  describe 'Help Center articles' do
    it 'answers with the matching section and a link to the article' do
      article = publish('Hostel booking', "Rooms open in May.\n\n## Requirements\n\nBring your ID.\n\n## Can I share a room?\n\nYes, two per room.")

      requirements = find('What are the hostel booking requirements?')
      expect(requirements).to start_with("Bring your ID.\n\n[Hostel booking](http")
      expect(requirements).to end_with("/hc/#{portal.slug}/articles/#{article.slug})")
      expect(find('Can I share a room?')).to start_with('Yes, two per room.')
      expect(find('How do I book a hostel?')).to start_with('Rooms open in May.')
      expect(find('I made a hostel booking')).to be_nil
    end

    it 'prefers a saved answer' do
      publish('Hostel booking', 'Rooms open in May.')
      save_answer('How do I book a hostel?', 'HOSTEL')

      expect(find('How do I book a hostel?')).to eq('HOSTEL')
    end

    it 'shortens a long section' do
      publish('Hostel booking', (['A sentence about rooms. ' * 10] * 10).join("\n\n"))

      expect(find('How do I book a hostel?').length).to be < 1_400
    end

    it 'skips articles customers cannot open' do
      draft = publish('Hostel booking', 'Rooms open in May.')
      draft.update!(status: :draft)
      expect(find('How do I book a hostel?')).to be_nil

      draft.update!(status: :published)
      portal.update!(archived: true)
      expect(find('How do I book a hostel?')).to be_nil
    end
  end
end
