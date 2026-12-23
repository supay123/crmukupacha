require 'rails_helper'

RSpec.describe TypebotSession do
  let(:account) { create(:account) }
  let(:inbox) { create(:inbox, account: account) }
  let(:conversation) { create(:conversation, account: account, inbox: inbox, status: :pending) }
  let(:typebot) { create(:agent_bot, :typebot) }
  let(:session) { described_class.create!(conversation: conversation, agent_bot: typebot, session_id: 'abc') }

  describe 'validations' do
    it 'allows one session per conversation' do
      session

      expect(described_class.new(conversation: conversation, agent_bot: typebot, session_id: 'other')).not_to be_valid
    end

    it 'needs the Typebot session id' do
      expect(described_class.new(conversation: conversation, agent_bot: typebot)).not_to be_valid
    end
  end

  describe '#already_processed?' do
    let(:message) { create(:message, conversation: conversation) }

    it 'is false until a message was recorded' do
      expect(session.already_processed?(message)).to be(false)
    end

    it 'is true for the recorded message and the ones before it' do
      session.update!(last_message_id: message.id)

      expect(session.already_processed?(message)).to be(true)
      expect(session.already_processed?(create(:message, conversation: conversation))).to be(false)
    end
  end

  describe '#release' do
    it 'moves a pending conversation to the agents and drops the session' do
      session.release

      expect(conversation.reload).to be_open
      expect(described_class.exists?(session.id)).to be(false)
    end
  end
end
