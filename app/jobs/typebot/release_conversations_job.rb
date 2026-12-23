# A Typebot bot that no longer serves an inbox gives its conversations to the agents.
class Typebot::ReleaseConversationsJob < ApplicationJob
  queue_as :low

  def perform(agent_bot_id, inbox_id)
    TypebotSession.joins(:conversation).where(agent_bot_id: agent_bot_id, conversations: { inbox_id: inbox_id }).find_each(&:release)
  end
end
