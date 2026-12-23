# == Schema Information
#
# Table name: agent_bot_accesses
#
#  id           :bigint           not null, primary key
#  created_at   :datetime         not null
#  updated_at   :datetime         not null
#  account_id   :bigint           not null
#  agent_bot_id :bigint           not null
#
# Indexes
#
#  index_agent_bot_accesses_on_account_id                   (account_id)
#  index_agent_bot_accesses_on_agent_bot_id_and_account_id  (agent_bot_id,account_id) UNIQUE
#
class AgentBotAccess < ApplicationRecord
  belongs_to :agent_bot
  belongs_to :account

  validates :account_id, uniqueness: { scope: :agent_bot_id }
  validate :agent_bot_is_typebot

  after_destroy_commit :deactivate_account_inboxes

  private

  def agent_bot_is_typebot
    errors.add(:agent_bot, :invalid) unless agent_bot&.typebot?
  end

  # Taking an account's access away stops the bot in every inbox of that account.
  def deactivate_account_inboxes
    AgentBotInbox.where(agent_bot_id: agent_bot_id, account_id: account_id).destroy_all
  end
end
