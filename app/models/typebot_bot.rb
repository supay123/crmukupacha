# A Typebot bot as the Super Admin manages it: an AgentBot of type `typebot`, backed by one published Typebot flow.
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
class TypebotBot < AgentBot
  default_scope { typebot }

  attr_accessor :assign_to_all_accounts

  after_save :grant_all_accounts, if: -> { ActiveModel::Type::Boolean.new.cast(assign_to_all_accounts) }

  def typebot_id=(value)
    self.bot_config = bot_config.merge('typebot_id' => value)
  end

  def auto_assign_new_accounts=(value)
    self.bot_config = bot_config.merge('auto_assign_new_accounts' => ActiveModel::Type::Boolean.new.cast(value))
  end

  private

  def grant_all_accounts
    Account.where.not(id: agent_bot_accesses.select(:account_id)).find_each do |account|
      agent_bot_accesses.create!(account: account)
    end
  end
end
