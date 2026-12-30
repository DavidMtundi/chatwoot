require 'rails_helper'

RSpec.describe Knowledge::PageText do
  let(:page) do
    described_class.new(<<~HTML)
      <html><head><title>Fees | College</title><style>p { color: red }</style></head>
      <body>
        <header>Menu</header><nav><a href="/">Home</a></nav>
        <main>
          <h1>Fees and payments</h1>
          <p>All fees are in shillings.</p>
          <h2>Tuition</h2>
          <p>Pay <strong>KES 40,000</strong>. See <a href="/bank">bank details</a> or <a href="https://pay.example.com">pay online</a>.</p>
          <details><summary>Can I pay in instalments?</summary><p>Yes, in two parts.</p></details>
          <button>Share</button>
          <form><input name="email">Subscribe</form>
          <script>alert(1)</script>
        </main>
        <footer>Copyright</footer>
      </body></html>
    HTML
  end

  it 'takes the title from the main heading' do
    expect(page.title).to eq('Fees and payments')
  end

  it 'falls back to the title of the page' do
    expect(described_class.new('<title> Fees </title><p>Text</p>').title).to eq('Fees')
  end

  it 'keeps headings, questions and text' do
    expect(page.content).to include('All fees are in shillings.', '## Tuition', '**KES 40,000**')
    expect(page.content).to include('### Can I pay in instalments?', 'Yes, in two parts.')
  end

  it 'leaves out menus, forms, buttons and scripts' do
    expect(page.content).not_to match(/Menu|Home|Copyright|Subscribe|Share|alert|color/)
  end

  it 'keeps only links that work outside the page' do
    expect(page.content).to include('See bank details or [pay online](https://pay.example.com)')
  end

  it 'reads pages without a main area' do
    expect(described_class.new('<body><div><p>Open daily</p></div></body>').content).to eq('Open daily')
  end

  it 'leaves out lists of links to other questions, but keeps links to other sites' do
    content = described_class.new(<<~HTML).content
      <ol><li><a href="#q1">What are the fees?</a></li><li><a href="/visit">Can I visit?</a></li></ol>
      <ul><li><a href="https://pay.example.com">Pay online</a></li><li>See the <a href="/bank">bank details</a></li></ul>
    HTML

    expect(content).not_to match(/What are the fees|Can I visit/)
    expect(content).to include('[Pay online](https://pay.example.com)', 'See the bank details')
  end
end
