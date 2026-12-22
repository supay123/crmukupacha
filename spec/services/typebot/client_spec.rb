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
end
