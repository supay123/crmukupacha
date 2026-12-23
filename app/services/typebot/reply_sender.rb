# Posts what Typebot said as messages of the bot in the conversation. The options of a choice input travel on the
# last text, so every channel shows them its own way (WhatsApp turns them into buttons or a list).
class Typebot::ReplySender
  def initialize(conversation, agent_bot)
    @conversation = conversation
    @agent_bot = agent_bot
  end

  def deliver(reply)
    messages_for(reply).each { |params| create_message(params) }
  end

  def deliver_text(text)
    create_message(content: text)
  end

  private

  def messages_for(reply)
    messages = reply.texts.map { |text| { content: text } }
    return messages if reply.choices.empty?

    items = reply.choices.map { |choice| { title: choice, value: choice } }
    prompt = messages.pop || { content: I18n.t('conversations.typebot.choose_option') }
    messages << prompt.merge(content_type: :input_select, content_attributes: { items: items })
  end

  def create_message(params)
    @conversation.messages.create!(
      { account_id: @conversation.account_id, inbox_id: @conversation.inbox_id, message_type: :outgoing, sender: @agent_bot }.merge(params)
    )
  end
end
