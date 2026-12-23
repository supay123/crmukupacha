require 'rails_helper'

RSpec.describe Typebot::ReleaseConversationsJob do
  let(:account) { create(:account) }
  let(:inbox) { create(:inbox, account: account) }
  let(:other_inbox) { create(:inbox, account: account) }
  let(:typebot) { create(:agent_bot, :typebot) }

  def talking_with_bot(inbox)
    conversation = create(:conversation, account: account, inbox: inbox, status: :pending)
    TypebotSession.create!(conversation: conversation, agent_bot: typebot, session_id: SecureRandom.hex(4))
    conversation
  end

  it 'gives the conversations of that inbox to the agents' do
    served = talking_with_bot(inbox)
    elsewhere = talking_with_bot(other_inbox)

    described_class.perform_now(typebot.id, inbox.id)

    expect(served.reload).to be_open
    expect(served.typebot_session).to be_nil
    expect(elsewhere.reload).to be_pending
    expect(elsewhere.typebot_session).to be_present
  end

  it 'runs when a Typebot bot is taken out of an inbox' do
    link = AgentBotAccess.create!(agent_bot: typebot, account: account) && AgentBotInbox.create!(agent_bot: typebot, inbox: inbox)

    expect { link.destroy! }.to have_enqueued_job(described_class).with(typebot.id, inbox.id)
  end

  it 'does not run when a webhook bot is taken out of an inbox' do
    link = AgentBotInbox.create!(agent_bot: create(:agent_bot), inbox: inbox)

    expect { link.destroy! }.not_to have_enqueued_job(described_class)
  end

  it 'runs when an account loses access to the bot' do
    AgentBotAccess.create!(agent_bot: typebot, account: account).tap { AgentBotInbox.create!(agent_bot: typebot, inbox: inbox) }
    served = talking_with_bot(inbox)

    perform_enqueued_jobs { AgentBotAccess.find_by!(agent_bot: typebot, account: account).destroy! }

    expect(served.reload).to be_open
    expect(served.typebot_session).to be_nil
  end
end
