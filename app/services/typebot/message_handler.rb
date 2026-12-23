# Lets a Typebot bot answer one customer message: starts the flow, or continues the session of the conversation,
# and posts what the flow says. When the flow is over, or breaks, the conversation goes to the agents.
class Typebot::MessageHandler
  def initialize(message)
    @message = message
    @conversation = message.conversation
  end

  def perform
    return unless eligible?
    return tell_text_only if @message.content.blank?

    reply = next_reply
    Typebot::ReplySender.new(@conversation, agent_bot).deliver(reply)
    reply.finished? ? finish(reply) : remember_progress
  rescue Typebot::Client::ConnectionError
    raise
  rescue StandardError => e
    ChatwootExceptionTracker.new(e, account: @conversation.account).capture_exception
    hand_over_to_agents
  end

  def hand_over_to_agents
    @conversation.typebot_session&.destroy!
    return unless @conversation.pending?
    return if @conversation.account.keep_pending_on_bot_failure

    @conversation.bot_handoff!
    Conversations::ActivityMessageJob.perform_later(@conversation, activity_message_params)
  end

  private

  def agent_bot
    @agent_bot ||= begin
      link = @conversation.inbox.agent_bot_inbox
      link.agent_bot if link&.active? && link.agent_bot.typebot?
    end
  end

  def session
    @conversation.typebot_session
  end

  def eligible?
    Typebot::Settings.enabled? && @message.incoming? && @conversation.pending? && agent_bot.present? && !session&.already_processed?(@message)
  end

  def tell_text_only
    I18n.with_locale(@conversation.account.locale) do
      Typebot::ReplySender.new(@conversation, agent_bot).deliver_text(I18n.t('conversations.typebot.text_only'))
    end
  end

  def next_reply
    return start_session if session.blank?

    client.continue_chat(session.session_id, @message.content)
  rescue Typebot::Client::SessionNotFound
    session.destroy!
    start_session
  end

  def start_session
    reply = client.start_chat(client.public_id(agent_bot.typebot_id), prefilled_variables)
    TypebotSession.create!(conversation: @conversation, agent_bot: agent_bot, session_id: reply.session_id)
    reply
  end

  def remember_progress
    @conversation.reload_typebot_session.update!(last_message_id: @message.id)
  end

  def finish(reply)
    session&.destroy!
    reply.action == :resolve ? @conversation.resolved! : @conversation.bot_handoff!
  end

  def prefilled_variables
    contact = @conversation.contact
    {
      chatwoot_conversation_id: @conversation.display_id, chatwoot_account_id: @conversation.account_id,
      chatwoot_inbox_id: @conversation.inbox_id, chatwoot_contact_name: contact.name, chatwoot_contact_email: contact.email,
      chatwoot_contact_phone: contact.phone_number, chatwoot_first_message: @message.content
    }.compact.transform_values(&:to_s)
  end

  def activity_message_params
    {
      account_id: @conversation.account_id, inbox_id: @conversation.inbox_id, message_type: :activity,
      content: I18n.t('conversations.activity.agent_bot.error_moved_to_open')
    }
  end

  def client
    @client ||= Typebot::Client.new
  end
end
