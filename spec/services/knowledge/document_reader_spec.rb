require 'rails_helper'

RSpec.describe Knowledge::DocumentReader do
  let(:document) { build(:knowledge_document) }

  def read(html)
    allow(Resolv).to receive(:getaddresses).and_return(['93.184.216.34'])
    stub_request(:get, document.url).to_return(body: html, headers: { 'Content-Type' => 'text/html' })
    described_class.new(document).perform.content
  end

  it 'marks questions set as plain, bold or numbered text' do
    content = read(<<~HTML)
      <p>Can I visit?</p><p>Yes.</p>
      <p><b>(1) How do I apply?</b></p><p>Online.</p>
      <p>2. <b>When does term start?</b></p><p>In May.</p>
      <p>Q: Do you offer hostels?</p><p>Yes, two.</p>
    HTML

    expect(content.lines(chomp: true).grep(/^## /)).to eq(
      ['## Can I visit?', '## How do I apply?', '## When does term start?', '## Do you offer hostels?']
    )
  end

  it 'reads the answer to a question, not the contents list that links to it' do
    content = read(<<~HTML)
      <ol><li><a href="#q1">How do I apply?</a></li><li><a href="#q2">Opening hours</a></li></ol>
      <p><b>(1) How do I apply?</b></p><p>Online.</p>
    HTML

    expect(content.squeeze("\n").strip).to eq("## How do I apply?\nOnline.")
  end

  it 'separates an answer from the numbered bold heading after it' do
    content = read('<p><b>(1) Can I visit?</b></p><blockquote>Yes.</blockquote><p><b>(2) My form does not open.</b></p><p>Try again.</p>')

    expect(content.squeeze("\n").strip).to eq("## Can I visit?\nYes.\n## My form does not open.\nTry again.")
  end
end
