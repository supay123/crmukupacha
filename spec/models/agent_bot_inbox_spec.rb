require 'rails_helper'

RSpec.describe AgentBotInbox do
  describe 'validations' do
    it { is_expected.to validate_presence_of(:inbox_id) }
    it { is_expected.to validate_presence_of(:agent_bot_id) }
  end

  describe 'typebot bots' do
    let(:account) { create(:account) }
    let(:inbox) { create(:inbox, account: account) }
    let(:typebot) { create(:agent_bot, :typebot) }

    it 'cannot be activated in an account that was not given access' do
      agent_bot_inbox = described_class.new(inbox: inbox, agent_bot: typebot)

      expect(agent_bot_inbox).not_to be_valid
      expect(agent_bot_inbox.errors[:agent_bot]).to include('This Typebot bot is not available to this account')
    end

    it 'can be activated in an account that was given access' do
      AgentBotAccess.create!(agent_bot: typebot, account: account)

      expect(described_class.new(inbox: inbox, agent_bot: typebot)).to be_valid
    end

    it 'leaves webhook bots without any access requirement' do
      expect(described_class.new(inbox: inbox, agent_bot: create(:agent_bot))).to be_valid
    end
  end

  describe 'associations' do
    it { is_expected.to belong_to(:agent_bot) }
    it { is_expected.to belong_to(:inbox) }
  end
end
