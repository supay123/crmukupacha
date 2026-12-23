require 'rails_helper'

RSpec.describe 'Super Admin Typebot bots', type: :request do
  let(:super_admin) { create(:super_admin) }
  let(:builder_url) { 'http://typebot-builder:3000' }
  let(:json_headers) { { 'Content-Type' => 'application/json' } }

  before do
    create(:installation_config, name: 'TYPEBOT_BUILDER_API_URL', value: builder_url, locked: false)
    create(:installation_config, name: 'TYPEBOT_API_TOKEN', value: 'typebot-token', locked: false)
    GlobalConfig.clear_cache
  end

  def stub_published_flows
    flows = [{ id: 'flow-1', name: 'Sales flow', publishedTypebotId: 'p1' }]
    stub_request(:get, "#{builder_url}/api/v1/workspaces").to_return(body: { workspaces: [{ id: 'ws1' }] }.to_json, headers: json_headers)
    stub_request(:get, "#{builder_url}/api/v1/typebots").with(query: { workspaceId: 'ws1' })
                                                        .to_return(body: { typebots: flows }.to_json, headers: json_headers)
  end

  context 'when it is an unauthenticated super admin' do
    it 'redirects to the sign-in' do
      get '/super_admin/typebot_bots'

      expect(response).to have_http_status(:redirect)
    end
  end

  context 'when it is an authenticated super admin' do
    before { sign_in(super_admin, scope: :super_admin) }

    describe 'GET /super_admin/typebot_bots' do
      it 'lists the Typebot bots and keeps them out of the regular bots page' do
        typebot = create(:agent_bot, :typebot, name: 'Sales typebot')
        webhook = create(:agent_bot, name: 'Plain webhook bot')

        get '/super_admin/typebot_bots'
        expect(response.body).to include(typebot.name)
        expect(response.body).not_to include(webhook.name)

        get '/super_admin/agent_bots'
        expect(response.body).to include(webhook.name)
        expect(response.body).not_to include(typebot.name)
      end
    end

    describe 'GET /super_admin/typebot_bots/new' do
      it 'offers the published flows and every account' do
        stub_published_flows
        account = create(:account, name: 'Acme Corp')

        get '/super_admin/typebot_bots/new'

        expect(response).to have_http_status(:success)
        expect(response.body).to include('Sales flow', account.name)
      end

      it 'tells the Super Admin when Typebot cannot be reached' do
        stub_request(:get, "#{builder_url}/api/v1/workspaces").to_return(status: 401, body: '{}')

        get '/super_admin/typebot_bots/new'

        expect(response).to have_http_status(:success)
        expect(response.body).to include('Typebot answered 401')
      end
    end

    describe 'POST /super_admin/typebot_bots' do
      let!(:account) { create(:account) }
      let!(:other_account) { create(:account) }

      it 'creates a shared bot for the chosen accounts' do
        stub_published_flows

        post '/super_admin/typebot_bots',
             params: { typebot_bot: { name: 'Sales typebot', typebot_id: 'flow-1', accessible_account_ids: ['', account.id.to_s] } }

        bot = AgentBot.typebot.find_by!(name: 'Sales typebot')
        expect(bot.account_id).to be_nil
        expect(bot.typebot_id).to eq('flow-1')
        expect(bot.accessible_accounts).to eq([account])
      end

      it 'gives access to every existing account when asked, without covering accounts created later' do
        stub_published_flows

        post '/super_admin/typebot_bots',
             params: { typebot_bot: { name: 'Everyone bot', typebot_id: 'flow-1', assign_to_all_accounts: '1', auto_assign_new_accounts: '0' } }

        bot = AgentBot.typebot.find_by!(name: 'Everyone bot')
        expect(bot.accessible_accounts).to contain_exactly(account, other_account)
        expect(bot.auto_assign_new_accounts?).to be(false)
        expect(create(:account).agent_bot_accesses).to be_empty
      end

      it 'gives access to accounts created afterwards when flagged' do
        stub_published_flows
        post '/super_admin/typebot_bots', params: { typebot_bot: { name: 'Default bot', typebot_id: 'flow-1', auto_assign_new_accounts: '1' } }

        new_account = create(:account)

        expect(AgentBot.accessible_to(new_account).map(&:name)).to include('Default bot')
      end

      it 'does not create a bot without a flow' do
        stub_published_flows

        expect do
          post '/super_admin/typebot_bots', params: { typebot_bot: { name: 'No flow bot', typebot_id: '' } }
        end.not_to change(AgentBot, :count)
      end
    end

    describe 'PATCH /super_admin/typebot_bots/:id' do
      it 'takes the bot away from the accounts that are unchecked, in their inboxes too' do
        stub_published_flows
        account = create(:account)
        other_account = create(:account)
        bot = create(:agent_bot, :typebot)
        bot.accessible_accounts = [account, other_account]
        inbox_link = AgentBotInbox.create!(agent_bot: bot, inbox: create(:inbox, account: account))

        patch "/super_admin/typebot_bots/#{bot.id}", params: { typebot_bot: { accessible_account_ids: ['', other_account.id.to_s] } }

        expect(bot.reload.accessible_accounts).to eq([other_account])
        expect(AgentBotInbox.exists?(inbox_link.id)).to be(false)
      end
    end

    describe 'DELETE /super_admin/typebot_bots/:id' do
      it 'removes the bot' do
        bot = create(:agent_bot, :typebot)

        delete "/super_admin/typebot_bots/#{bot.id}"

        expect(AgentBot.exists?(bot.id)).to be(false)
      end
    end
  end
end
