require 'rails_helper'
require Rails.root.join 'spec/models/concerns/access_tokenable_shared.rb'
require Rails.root.join 'spec/models/concerns/avatarable_shared.rb'

RSpec.describe AgentBot do
  describe 'associations' do
    it { is_expected.to have_many(:agent_bot_inboxes) }
    it { is_expected.to have_many(:inboxes) }
    it { is_expected.to have_many(:platform_app_permissibles) }
  end

  describe 'concerns' do
    it_behaves_like 'access_tokenable'
    it_behaves_like 'avatarable'
  end

  describe 'typebot bots' do
    it 'is valid with a Typebot flow and no account' do
      expect(build(:agent_bot, :typebot)).to be_valid
    end

    it 'cannot belong to an account, so accounts cannot create or convert one' do
      agent_bot = build(:agent_bot, :typebot, account: create(:account))

      expect(agent_bot).not_to be_valid
      expect(agent_bot.errors[:account_id]).to be_present
    end

    it 'needs a Typebot flow' do
      agent_bot = build(:agent_bot, :typebot, bot_config: {})

      expect(agent_bot).not_to be_valid
      expect(agent_bot.errors[:typebot_id]).to be_present
    end

    it 'only accepts a boolean for auto_assign_new_accounts' do
      agent_bot = build(:agent_bot, :typebot, bot_config: { 'typebot_id' => 'flow-1', 'auto_assign_new_accounts' => 'yes' })

      expect(agent_bot).not_to be_valid
    end

    it 'does not turn a webhook bot of an account into a Typebot bot' do
      agent_bot = create(:agent_bot, account: create(:account))

      expect(agent_bot.update(bot_type: 'typebot', bot_config: { 'typebot_id' => 'flow-1' })).to be(false)
    end
  end

  describe '.accessible_to' do
    let(:account) { create(:account) }
    let!(:installation_bot) { create(:agent_bot, name: 'Installation bot') }
    let!(:account_bot) { create(:agent_bot, account: account, name: 'Own bot') }
    let!(:other_account_bot) { create(:agent_bot, account: create(:account), name: 'Other account bot') }
    let!(:shared_typebot) { create(:agent_bot, :typebot, name: 'Shared typebot') }
    let!(:private_typebot) { create(:agent_bot, :typebot, name: 'Private typebot') }

    before { AgentBotAccess.create!(agent_bot: shared_typebot, account: account) }

    it 'lists installation and own bots plus the Typebot bots shared with the account' do
      expect(described_class.accessible_to(account)).to contain_exactly(installation_bot, account_bot, shared_typebot)
      expect(described_class.accessible_to(account)).not_to include(other_account_bot, private_typebot)
    end
  end

  describe '.auto_assigned_to_new_accounts' do
    it 'returns only the Typebot bots flagged for new accounts' do
      flagged = create(:agent_bot, :typebot, bot_config: { 'typebot_id' => 'flow-1', 'auto_assign_new_accounts' => true })
      create(:agent_bot, :typebot)
      create(:agent_bot, bot_config: { 'auto_assign_new_accounts' => true })

      expect(described_class.auto_assigned_to_new_accounts).to eq([flagged])
    end
  end

  context 'when it validates outgoing_url length' do
    let(:agent_bot) { create(:agent_bot) }

    it 'valid when within limit' do
      agent_bot.outgoing_url = 'a' * Limits::URL_LENGTH_LIMIT
      expect(agent_bot.valid?).to be true
    end

    it 'invalid when crossed the limit' do
      agent_bot.outgoing_url = 'a' * (Limits::URL_LENGTH_LIMIT + 1)
      agent_bot.valid?
      expect(agent_bot.errors[:outgoing_url]).to include("is too long (maximum is #{Limits::URL_LENGTH_LIMIT} characters)")
    end
  end

  context 'when agent bot is deleted' do
    let(:agent_bot) { create(:agent_bot) }
    let(:message) { create(:message, sender: agent_bot) }

    it 'nullifies the message sender key' do
      expect(message.sender).to eq agent_bot
      agent_bot.destroy!

      expect(message.reload.sender).to be_nil
    end

    it 'destroys associated platform_app_permissibles' do
      platform_app = create(:platform_app)
      create(:platform_app_permissible, platform_app: platform_app, permissible: agent_bot)

      expect { agent_bot.destroy! }.to change(PlatformAppPermissible, :count).by(-1)
    end
  end

  describe '#system_bot?' do
    context 'when account_id is nil' do
      let(:agent_bot) { create(:agent_bot, account_id: nil) }

      it 'returns true' do
        expect(agent_bot.system_bot?).to be true
      end
    end

    context 'when account_id is present' do
      let(:account) { create(:account) }
      let(:agent_bot) { create(:agent_bot, account: account) }

      it 'returns false' do
        expect(agent_bot.system_bot?).to be false
      end
    end
  end
end
