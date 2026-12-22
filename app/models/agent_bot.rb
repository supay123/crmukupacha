# == Schema Information
#
# Table name: agent_bots
#
#  id           :bigint           not null, primary key
#  bot_config   :jsonb
#  bot_type     :integer          default("webhook")
#  description  :string
#  name         :string
#  outgoing_url :string
#  secret       :string
#  created_at   :datetime         not null
#  updated_at   :datetime         not null
#  account_id   :bigint
#
# Indexes
#
#  index_agent_bots_on_account_id  (account_id)
#

class AgentBot < ApplicationRecord
  include AccessTokenable
  include Avatarable

  include WebhookSecretable

  TYPEBOT_CONFIG_SCHEMA = {
    'type' => 'object',
    'properties' => {
      'typebot_id' => { 'type' => 'string' },
      'auto_assign_new_accounts' => { 'type' => 'boolean' }
    }
  }.to_json.freeze

  # Webhook bots belong to an account or to the installation; Typebot bots are shared with the accounts they were granted to.
  scope :accessible_to, lambda { |account|
    account_id = account&.id
    webhook.where(account_id: [nil, account_id])
           .or(typebot.where(id: AgentBotAccess.where(account_id: account_id).select(:agent_bot_id)))
  }

  has_many :agent_bot_inboxes, dependent: :destroy_async
  has_many :inboxes, through: :agent_bot_inboxes
  has_many :messages, as: :sender, dependent: :nullify
  has_many :platform_app_permissibles, as: :permissible, dependent: :destroy
  has_many :agent_bot_accesses, dependent: :destroy_async
  has_many :typebot_sessions, dependent: :destroy_async
  has_many :accessible_accounts, through: :agent_bot_accesses, source: :account, dependent: :destroy
  has_many :assigned_conversations, class_name: 'Conversation',
                                    foreign_key: :assignee_agent_bot_id,
                                    dependent: :nullify,
                                    as: :ai_assignee,
                                    inverse_of: :ai_assignee
  belongs_to :account, optional: true
  enum :bot_type, { webhook: 0, typebot: 1 }

  validates :outgoing_url, length: { maximum: Limits::URL_LENGTH_LIMIT }
  validates :account_id, absence: true, if: :typebot?
  validates :typebot_id, presence: true, if: :typebot?
  validates_with JsonSchemaValidator, schema: TYPEBOT_CONFIG_SCHEMA, attribute_resolver: ->(record) { record.bot_config }, if: :typebot?

  def self.auto_assigned_to_new_accounts
    typebot.select(&:auto_assign_new_accounts?)
  end

  def typebot_id
    bot_config['typebot_id']
  end

  def auto_assign_new_accounts
    ActiveModel::Type::Boolean.new.cast(bot_config['auto_assign_new_accounts']) || false
  end
  alias auto_assign_new_accounts? auto_assign_new_accounts

  def available_name
    name
  end

  def push_event_data(inbox = nil)
    {
      id: id,
      name: name,
      avatar_url: avatar_url || inbox&.avatar_url,
      type: 'agent_bot'
    }
  end

  def webhook_data
    {
      id: id,
      name: name,
      type: 'agent_bot'
    }
  end

  def system_bot?
    account.nil?
  end
end

AgentBot.include_mod_with('Audit::AgentBot')
