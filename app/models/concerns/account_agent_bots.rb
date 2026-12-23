module AccountAgentBots
  extend ActiveSupport::Concern

  included do
    has_many :agent_bots, dependent: :destroy_async
    has_many :agent_bot_accesses, dependent: :destroy_async

    after_create_commit :grant_auto_assigned_typebot_bots
  end

  private

  def grant_auto_assigned_typebot_bots
    AgentBot.auto_assigned_to_new_accounts.each do |agent_bot|
      agent_bot.agent_bot_accesses.create!(account: self)
    end
  end
end
