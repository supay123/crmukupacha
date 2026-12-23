require 'rails_helper'

RSpec.describe AgentBotAccess do
  let(:account) { create(:account) }
  let(:typebot) { create(:agent_bot, :typebot) }

  describe 'validations' do
    it 'is valid for a Typebot bot and an account' do
      expect(described_class.new(agent_bot: typebot, account: account)).to be_valid
    end

    it 'cannot grant the same account twice' do
      described_class.create!(agent_bot: typebot, account: account)

      expect(described_class.new(agent_bot: typebot, account: account)).not_to be_valid
    end

    it 'only applies to Typebot bots' do
      expect(described_class.new(agent_bot: create(:agent_bot), account: account)).not_to be_valid
    end
  end

  describe 'removing the access' do
    it 'stops the bot in the inboxes of that account only' do
      other_account = create(:account)
      access = described_class.create!(agent_bot: typebot, account: account)
      described_class.create!(agent_bot: typebot, account: other_account)
      AgentBotInbox.create!(agent_bot: typebot, inbox: create(:inbox, account: account))
      other_link = AgentBotInbox.create!(agent_bot: typebot, inbox: create(:inbox, account: other_account))

      access.destroy!

      expect(AgentBotInbox.where(agent_bot: typebot)).to contain_exactly(other_link)
    end
  end

  describe 'removing accounts through the bot' do
    let(:other_account) { create(:account) }
    let(:inbox_link) { AgentBotInbox.create!(agent_bot: typebot, inbox: create(:inbox, account: account)) }

    before do
      typebot.accessible_accounts = [account, other_account]
      inbox_link
    end

    it 'stops the bot in the inboxes of the accounts that lost access' do
      typebot.update!(accessible_account_ids: [other_account.id])

      expect(AgentBotInbox.exists?(inbox_link.id)).to be(false)
      expect(typebot.reload.accessible_accounts).to eq([other_account])
    end

    it 'never deletes the accounts themselves when the bot is destroyed' do
      typebot.destroy!

      expect(Account.exists?(account.id)).to be(true)
      expect(Account.exists?(other_account.id)).to be(true)
    end
  end
end
