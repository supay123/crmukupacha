# The Typebot chat session of a conversation while a Typebot bot is talking with the customer. Typebot keeps the
# flow state under `session_id`; Chatwoot decides when a session starts and ends, so the row is gone once the bot
# is done with the conversation.
# == Schema Information
#
# Table name: typebot_sessions
#
#  id              :bigint           not null, primary key
#  created_at      :datetime         not null
#  updated_at      :datetime         not null
#  agent_bot_id    :bigint           not null
#  conversation_id :bigint           not null
#  last_message_id :bigint
#  session_id      :string           not null
#
# Indexes
#
#  index_typebot_sessions_on_agent_bot_id     (agent_bot_id)
#  index_typebot_sessions_on_conversation_id  (conversation_id) UNIQUE
#
class TypebotSession < ApplicationRecord
  belongs_to :conversation
  belongs_to :agent_bot

  validates :session_id, presence: true
  validates :conversation_id, uniqueness: true

  def already_processed?(message)
    last_message_id.present? && last_message_id >= message.id
  end

  # The bot is no longer in charge: the conversation goes to the agents and the session is dropped.
  def release
    conversation.bot_handoff!
    destroy!
  end
end
