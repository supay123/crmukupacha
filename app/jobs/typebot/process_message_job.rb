class Typebot::ProcessMessageJob < MutexApplicationJob
  # Longer than a Typebot answer can take, so the next message of the conversation waits for this one.
  LOCK_TIMEOUT = 60.seconds

  queue_as :high

  retry_on_lock_conflict wait: 2.seconds, attempts: 15

  # Typebot was unreachable, so nothing happened yet and trying again is safe; after that the agents take over.
  retry_on Typebot::Client::ConnectionError, wait: 3.seconds, attempts: 3 do |job, _error|
    message = Message.find_by(id: job.arguments.first)
    Typebot::MessageHandler.new(message).hand_over_to_agents if message
  end

  def perform(message_id)
    message = Message.find_by(id: message_id)
    return if message.blank?

    with_lock(format(Redis::RedisKeys::TYPEBOT_CONVERSATION_MUTEX, conversation_id: message.conversation_id), LOCK_TIMEOUT) do
      Typebot::MessageHandler.new(message).perform
    end
  end
end
