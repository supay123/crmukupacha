# == Schema Information
#
# Table name: agent_bot_inboxes
#
#  id           :bigint           not null, primary key
#  status       :integer          default("active")
#  created_at   :datetime         not null
#  updated_at   :datetime         not null
#  account_id   :integer
#  agent_bot_id :integer
#  inbox_id     :integer
#

class AgentBotInbox < ApplicationRecord
  validates :inbox_id, presence: true
  validates :agent_bot_id, presence: true
  validate :ensure_exclusive_bot_provider, if: :active?
  validate :ensure_typebot_access
  before_validation :ensure_account_id
  after_destroy_commit :release_typebot_conversations, if: -> { agent_bot&.typebot? }

  belongs_to :inbox
  belongs_to :agent_bot
  belongs_to :account
  enum :status, { active: 0, inactive: 1 }

  private

  def ensure_exclusive_bot_provider
    provider = inbox&.conflicting_bot_provider(:agent_bot)
    errors.add(:base, I18n.t('errors.inboxes.bot_provider_conflict', current_provider: provider, requested_provider: 'Agent Bot')) if provider
  end

  def ensure_typebot_access
    return unless agent_bot&.typebot?
    return if inbox && AgentBotAccess.exists?(agent_bot_id: agent_bot_id, account_id: inbox.account_id)

    errors.add(:agent_bot, I18n.t('errors.inboxes.typebot_access_missing'))
  end

  def release_typebot_conversations
    Typebot::ReleaseConversationsJob.perform_later(agent_bot_id, inbox_id)
  end

  def ensure_account_id
    self.account_id = inbox&.account_id
  end
end
