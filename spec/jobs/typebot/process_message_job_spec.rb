require 'rails_helper'

RSpec.describe Typebot::ProcessMessageJob do
  let(:conversation) { create(:conversation, status: :pending) }
  let(:message) { create(:message, conversation: conversation, account: conversation.account, inbox: conversation.inbox, message_type: :incoming) }
  let(:handler) { instance_double(Typebot::MessageHandler, perform: nil, hand_over_to_agents: nil) }

  before { allow(Typebot::MessageHandler).to receive(:new).with(message).and_return(handler) }

  it 'is queued with the other bot jobs' do
    expect { described_class.perform_later(message.id) }.to have_enqueued_job.on_queue('high')
  end

  it 'lets the handler answer the message' do
    described_class.perform_now(message.id)

    expect(handler).to have_received(:perform)
  end

  it 'answers one message of a conversation at a time' do
    key = format(Redis::RedisKeys::TYPEBOT_CONVERSATION_MUTEX, conversation_id: conversation.id)
    allow(Redis::LockManager).to receive(:new).and_return(instance_double(Redis::LockManager, lock: false))

    expect { described_class.perform_now(message.id) }.to have_enqueued_job(described_class).with(message.id)

    expect(handler).not_to have_received(:perform)
    expect(key).to include(conversation.id.to_s)
  end

  it 'ignores a message that no longer exists' do
    expect { described_class.perform_now(0) }.not_to raise_error
  end

  it 'hands the conversation to the agents once Typebot stays unreachable' do
    allow(handler).to receive(:perform).and_raise(Typebot::Client::ConnectionError)

    perform_enqueued_jobs { described_class.perform_later(message.id) }

    expect(handler).to have_received(:hand_over_to_agents)
  end
end
