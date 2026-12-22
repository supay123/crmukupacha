require 'rails_helper'

RSpec.describe Typebot::Client do
  let(:builder_url) { 'http://typebot-builder:3000' }

  def configure(name, value)
    create(:installation_config, name: name, value: value, locked: false)
  end

  def stub_typebot(path, body, query = nil)
    request = stub_request(:get, "#{builder_url}#{path}").with(headers: { 'Authorization' => 'Bearer typebot-token' })
    request = request.with(query: query) if query
    request.to_return(body: body.to_json, headers: { 'Content-Type' => 'application/json' })
  end

  before do
    configure('TYPEBOT_BUILDER_API_URL', builder_url)
    configure('TYPEBOT_API_TOKEN', 'typebot-token')
    GlobalConfig.clear_cache
  end

  describe '#published_flows' do
    it 'lists the published flows of every workspace with their ids' do
      stub_typebot('/api/v1/workspaces', workspaces: [{ id: 'ws1' }, { id: 'ws2' }])
      stub_typebot('/api/v1/typebots', { typebots: [{ id: 'a', name: 'Sales', publishedTypebotId: 'p1' }, { id: 'b', name: 'Draft' }] },
                   workspaceId: 'ws1')
      stub_typebot('/api/v1/typebots', { typebots: [{ id: 'c', name: 'Support', publishedTypebotId: 'p2' }] }, workspaceId: 'ws2')

      expect(described_class.new.published_flows).to eq([%w[Sales a], %w[Support c]])
    end

    it 'raises a clear error when Typebot rejects the token' do
      stub_request(:get, "#{builder_url}/api/v1/workspaces").to_return(status: 401, body: '{}')

      expect { described_class.new.published_flows }.to raise_error(described_class::Error, /401/)
    end

    it 'raises a clear error when Typebot cannot be reached' do
      stub_request(:get, "#{builder_url}/api/v1/workspaces").to_timeout

      expect { described_class.new.published_flows }.to raise_error(described_class::Error, /could not be reached/)
    end

    it 'raises a clear error when the API token is not configured' do
      InstallationConfig.find_by!(name: 'TYPEBOT_API_TOKEN').update!(value: '')
      GlobalConfig.clear_cache

      expect { described_class.new.published_flows }.to raise_error(described_class::Error, /token is not configured/)
    end
  end

  describe '#public_id' do
    it 'reads the public id of a flow from the builder' do
      stub_typebot('/api/v1/typebots/flow-1', typebot: { id: 'flow-1', publicId: 'sales-flow' })

      expect(described_class.new.public_id('flow-1')).to eq('sales-flow')
    end

    it 'fails visibly when the flow has no public id' do
      stub_typebot('/api/v1/typebots/flow-1', typebot: { id: 'flow-1', publicId: nil })

      expect { described_class.new.public_id('flow-1') }.to raise_error(described_class::Error, /no public id/)
    end
  end

  describe 'chat requests' do
    let(:viewer_url) { 'http://typebot-viewer:3000' }
    let(:json_headers) { { 'Content-Type' => 'application/json' } }

    before do
      configure('TYPEBOT_VIEWER_API_URL', viewer_url)
      GlobalConfig.clear_cache
    end

    it 'starts a chat with the prefilled variables and returns the reply with its session' do
      request = stub_request(:post, "#{viewer_url}/api/v1/typebots/sales-flow/startChat")
                .with(body: { prefilledVariables: { chatwoot_contact_name: 'Ana' }, textBubbleContentFormat: 'markdown' })
                .to_return(body: { sessionId: 'session-1', messages: [] }.to_json, headers: json_headers)

      reply = described_class.new.start_chat('sales-flow', chatwoot_contact_name: 'Ana')

      expect(request).to have_been_requested
      expect(reply.session_id).to eq('session-1')
    end

    it 'continues a chat with the customer message' do
      request = stub_request(:post, "#{viewer_url}/api/v1/sessions/session-1/continueChat")
                .with(body: { message: 'Sales', textBubbleContentFormat: 'markdown' })
                .to_return(body: { messages: [] }.to_json, headers: json_headers)

      reply = described_class.new.continue_chat('session-1', 'Sales')

      expect(request).to have_been_requested
      expect(reply.session_id).to eq('session-1')
    end

    it 'tells apart a session Typebot no longer has' do
      stub_request(:post, "#{viewer_url}/api/v1/sessions/gone/continueChat").to_return(status: 404, body: '{}')

      expect { described_class.new.continue_chat('gone', 'hi') }.to raise_error(described_class::SessionNotFound)
    end

    it 'treats a missing flow as an ordinary error' do
      stub_request(:post, "#{viewer_url}/api/v1/typebots/missing/startChat").to_return(status: 404, body: '{}')

      expect { described_class.new.start_chat('missing', {}) }.to raise_error(described_class::Error) { |error|
        expect(error).not_to be_a(described_class::SessionNotFound)
      }
    end

    it 'marks an unreachable Typebot as safe to retry' do
      stub_request(:post, "#{viewer_url}/api/v1/sessions/session-1/continueChat").to_raise(Errno::ECONNREFUSED)

      expect { described_class.new.continue_chat('session-1', 'hi') }.to raise_error(described_class::ConnectionError)
    end

    it 'does not mark a read timeout as safe to retry, because Typebot may have processed the message' do
      stub_request(:post, "#{viewer_url}/api/v1/sessions/session-1/continueChat").to_raise(Net::ReadTimeout)

      expect { described_class.new.continue_chat('session-1', 'hi') }.to raise_error(described_class::Error) { |error|
        expect(error).not_to be_a(described_class::ConnectionError)
      }
    end
  end
end
