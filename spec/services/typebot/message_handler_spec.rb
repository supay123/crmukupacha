require 'rails_helper'

RSpec.describe Typebot::MessageHandler do
  let(:account) { create(:account) }
  let(:inbox) { create(:inbox, account: account) }
  let(:typebot) { create(:agent_bot, :typebot, name: 'Sales typebot', bot_config: { 'typebot_id' => 'flow-1' }) }
  let(:contact) { create(:contact, account: account, name: 'Ana', email: 'ana@example.com', phone_number: '+15551234567') }
  let(:contact_inbox) { create(:contact_inbox, contact: contact, inbox: inbox) }
  let(:conversation) { create(:conversation, account: account, inbox: inbox, contact: contact, contact_inbox: contact_inbox, status: :pending) }
  let(:message) { create(:message, conversation: conversation, account: account, inbox: inbox, message_type: :incoming, content: 'Hello') }
  let(:client) { instance_double(Typebot::Client) }

  def reply(body, session_id: 'session-1')
    Typebot::Reply.new(body, session_id: session_id)
  end

  def bot_messages
    conversation.messages.outgoing.order(:id)
  end

  before do
    create(:installation_config, name: 'ENABLE_TYPEBOT_INTEGRATION', value: true, locked: false)
    GlobalConfig.clear_cache
    AgentBotAccess.create!(agent_bot: typebot, account: account)
    AgentBotInbox.create!(agent_bot: typebot, inbox: inbox)
    allow(Typebot::Client).to receive(:new).and_return(client)
    allow(client).to receive(:public_id).with('flow-1').and_return('sales-flow')
  end

  describe 'the first customer message' do
    let(:greeting) do
      reply({ 'messages' => [{ 'content' => { 'markdown' => 'Hi Ana' } }, { 'content' => { 'markdown' => 'What do you need?' } }],
              'input' => { 'type' => 'choice input', 'items' => [{ 'content' => 'Sales' }, { 'content' => 'Support' }] } })
    end

    before { allow(client).to receive(:start_chat).and_return(greeting) }

    it 'starts the flow with what Chatwoot knows about the contact' do
      described_class.new(message).perform

      expect(client).to have_received(:start_chat).with(
        'sales-flow',
        chatwoot_conversation_id: conversation.display_id.to_s, chatwoot_account_id: account.id.to_s, chatwoot_inbox_id: inbox.id.to_s,
        chatwoot_contact_name: 'Ana', chatwoot_contact_email: 'ana@example.com', chatwoot_contact_phone: '+15551234567',
        chatwoot_first_message: 'Hello'
      )
    end

    it 'posts what the flow says as the bot, with the options on the last text' do
      described_class.new(message).perform

      greeting_message, question = bot_messages.to_a
      expect(greeting_message).to have_attributes(content: 'Hi Ana', content_type: 'text', sender: typebot)
      expect(question).to have_attributes(content: 'What do you need?', content_type: 'input_select', sender: typebot)
      expect(question.content_attributes['items']).to eq([{ 'title' => 'Sales', 'value' => 'Sales' }, { 'title' => 'Support', 'value' => 'Support' }])
    end

    it 'keeps the session and leaves the conversation with the bot' do
      described_class.new(message).perform

      expect(conversation.reload.typebot_session).to have_attributes(session_id: 'session-1', agent_bot: typebot, last_message_id: message.id)
      expect(conversation).to be_pending
    end
  end

  describe 'a later customer message' do
    let(:next_message) { create(:message, conversation: conversation, account: account, inbox: inbox, message_type: :incoming, content: 'Sales') }
    let(:answer) { reply({ 'messages' => [{ 'content' => { 'markdown' => 'Great' } }], 'input' => { 'type' => 'text input' } }) }

    before do
      TypebotSession.create!(conversation: conversation, agent_bot: typebot, session_id: 'session-1', last_message_id: message.id)
      allow(client).to receive(:continue_chat).and_return(answer)
    end

    it 'continues the session of the conversation' do
      described_class.new(next_message).perform

      expect(client).to have_received(:continue_chat).with('session-1', 'Sales')
      expect(bot_messages.pluck(:content)).to eq(['Great'])
      expect(conversation.reload.typebot_session.last_message_id).to eq(next_message.id)
    end

    it 'does not answer the same message twice' do
      described_class.new(message).perform

      expect(client).not_to have_received(:continue_chat)
    end

    it 'starts over when Typebot no longer has the session' do
      allow(client).to receive(:continue_chat).and_raise(Typebot::Client::SessionNotFound)
      allow(client).to receive(:start_chat).and_return(reply({ 'messages' => [{ 'content' => { 'markdown' => 'Hi again' } }],
                                                               'input' => { 'type' => 'text input' } }, session_id: 'session-2'))

      described_class.new(next_message).perform

      expect(bot_messages.pluck(:content)).to eq(['Hi again'])
      expect(conversation.reload.typebot_session.session_id).to eq('session-2')
    end
  end

  describe 'when the flow ends' do
    let(:closing) { reply({ 'messages' => [{ 'content' => { 'markdown' => 'Thanks' } }] }) }

    before do
      TypebotSession.create!(conversation: conversation, agent_bot: typebot, session_id: 'session-1')
      allow(client).to receive(:continue_chat).and_return(closing)
    end

    it 'gives the conversation to the agents and drops the session' do
      described_class.new(message).perform

      expect(bot_messages.pluck(:content)).to eq(['Thanks'])
      expect(conversation.reload).to be_open
      expect(conversation.typebot_session).to be_nil
    end

    it 'hands over when the flow asks for it, even with an answer still expected' do
      body = { 'messages' => [{ 'content' => { 'markdown' => 'One moment' } }], 'input' => { 'type' => 'text input' },
               'clientSideActions' => [{ 'type' => 'redirect', 'redirect' => { 'url' => 'https://chatwoot://handoff' } }] }
      allow(client).to receive(:continue_chat).and_return(reply(body))

      described_class.new(message).perform

      expect(conversation.reload).to be_open
      expect(conversation.typebot_session).to be_nil
    end

    it 'resolves the conversation when the flow asks for it' do
      body = { 'clientSideActions' => [{ 'type' => 'redirect', 'redirect' => { 'url' => 'https://chatwoot://resolve' } }] }
      allow(client).to receive(:continue_chat).and_return(reply(body))

      described_class.new(message).perform

      expect(conversation.reload).to be_resolved
      expect(conversation.typebot_session).to be_nil
    end
  end

  describe 'messages the bot leaves alone' do
    before { allow(client).to receive(:start_chat) }

    it 'ignores conversations the agents already took' do
      conversation.open!

      described_class.new(message).perform

      expect(client).not_to have_received(:start_chat)
    end

    it 'ignores messages that are not from the customer' do
      agent_message = create(:message, conversation: conversation, account: account, inbox: inbox, message_type: :outgoing, content: 'Hi')

      described_class.new(agent_message).perform

      expect(client).not_to have_received(:start_chat)
    end

    it 'does nothing while the integration is turned off' do
      InstallationConfig.find_by!(name: 'ENABLE_TYPEBOT_INTEGRATION').update!(value: false)
      GlobalConfig.clear_cache

      described_class.new(message).perform

      expect(client).not_to have_received(:start_chat)
    end

    it 'does nothing in an inbox whose bot is not a Typebot bot' do
      AgentBotInbox.find_by!(agent_bot: typebot).destroy!
      AgentBotInbox.create!(agent_bot: create(:agent_bot), inbox: inbox)

      described_class.new(message).perform

      expect(client).not_to have_received(:start_chat)
    end
  end

  describe 'a message without text' do
    it 'asks for text and does not bother Typebot' do
      allow(client).to receive(:start_chat)
      message.update!(content: nil)

      described_class.new(message).perform

      expect(bot_messages.pluck(:content)).to eq(['I can only read text messages. Please write your message.'])
      expect(client).not_to have_received(:start_chat)
    end
  end

  describe 'when Typebot fails' do
    before { allow(client).to receive(:start_chat).and_raise(Typebot::Client::Error, 'Typebot answered 500') }

    it 'gives the conversation to the agents and leaves a note' do
      expect { described_class.new(message).perform }.to have_enqueued_job(Conversations::ActivityMessageJob)

      expect(conversation.reload).to be_open
      expect(conversation.typebot_session).to be_nil
    end

    it 'keeps the conversation with the bot when the account asks to' do
      account.update!(keep_pending_on_bot_failure: true)

      expect { described_class.new(message).perform }.not_to have_enqueued_job(Conversations::ActivityMessageJob)

      expect(conversation.reload).to be_pending
    end

    it 'lets the job retry when Typebot could not be reached' do
      allow(client).to receive(:start_chat).and_raise(Typebot::Client::ConnectionError)

      expect { described_class.new(message).perform }.to raise_error(Typebot::Client::ConnectionError)
      expect(conversation.reload).to be_pending
    end
  end
end
