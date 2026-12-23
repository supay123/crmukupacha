require 'rails_helper'

RSpec.describe 'Super Admin Application Config API', type: :request do
  let(:super_admin) { create(:super_admin) }

  describe 'GET /super_admin/app_config' do
    context 'when it is an unauthenticated super admin' do
      it 'returns unauthorized' do
        get '/super_admin/app_config'
        expect(response).to have_http_status(:redirect)
      end
    end

    context 'when it is an authenticated super admin' do
      let!(:config) { create(:installation_config, { name: 'FB_APP_ID', value: 'TESTVALUE' }) }

      it 'shows the app_config page' do
        sign_in(super_admin, scope: :super_admin)
        get '/super_admin/app_config?config=facebook'
        expect(response).to have_http_status(:success)
        expect(response.body).to include(config.value)
      end

      it 'shows the Typebot settings page with its fields' do
        sign_in(super_admin, scope: :super_admin)
        get '/super_admin/app_config?config=typebot'

        expect(response).to have_http_status(:success)
        expect(response.body).to include('TYPEBOT_BUILDER_URL', 'TYPEBOT_BUILDER_API_URL', 'TYPEBOT_VIEWER_API_URL', 'TYPEBOT_API_TOKEN')
      end
    end
  end

  describe 'POST /super_admin/app_config' do
    context 'when it is an unauthenticated super admin' do
      it 'returns unauthorized' do
        post '/super_admin/app_config', params: { app_config: { TESTKEY: 'TESTVALUE' } }
        expect(response).to have_http_status(:redirect)
      end
    end

    context 'when it is an aunthenticated super admin' do
      it 'shows the app_config page' do
        sign_in(super_admin, scope: :super_admin)
        post '/super_admin/app_config?config=facebook', params: { app_config: { FB_APP_ID: 'FB_APP_ID' } }

        expect(response).to have_http_status(:found)
        expect(response).to redirect_to(super_admin_app_config_path(config: 'facebook'))
        expect(flash[:notice]).to be_present
        expect(flash[:alert]).to be_blank
        expect(flash[:success]).to be_blank

        config = GlobalConfig.get('FB_APP_ID')
        expect(config['FB_APP_ID']).to eq('FB_APP_ID')
      end

      it 'asks admins to restart web and worker processes for runtime config changes' do
        sign_in(super_admin, scope: :super_admin)
        post '/super_admin/app_config?config=captain', params: { app_config: { CAPTAIN_OPEN_AI_ENDPOINT: 'https://api.openai.com' } }

        expect(response).to have_http_status(:found)
        expect(response).to redirect_to(super_admin_app_config_path(config: 'captain'))
        expect(flash[:success]).to be_present
        expect(flash[:alert]).to be_blank
        expect(flash[:notice]).to be_blank
      end

      it 'saves the Typebot settings and ignores keys outside the Typebot page' do
        sign_in(super_admin, scope: :super_admin)

        post '/super_admin/app_config?config=typebot',
             params: { app_config: { ENABLE_TYPEBOT_INTEGRATION: 'true', TYPEBOT_BUILDER_URL: 'https://typebot.example.com',
                                     TYPEBOT_API_TOKEN: 'typebot-token', FB_APP_ID: 'ignored' } }

        expect(response).to redirect_to(super_admin_app_config_path(config: 'typebot'))
        expect(GlobalConfig.get_value('TYPEBOT_BUILDER_URL')).to eq('https://typebot.example.com')
        expect(GlobalConfig.get_value('TYPEBOT_API_TOKEN')).to eq('typebot-token')
        expect(GlobalConfig.get('ENABLE_TYPEBOT_INTEGRATION')['ENABLE_TYPEBOT_INTEGRATION']).to be(true)
        expect(GlobalConfig.get_value('FB_APP_ID')).not_to eq('ignored')
      end

      it 'registers Typebot as the OpenID Connect client when its settings are saved' do
        sign_in(super_admin, scope: :super_admin)

        with_modified_env(TYPEBOT_OIDC_CLIENT_SECRET: 'client-secret') do
          post '/super_admin/app_config?config=typebot', params: { app_config: { TYPEBOT_BUILDER_URL: 'https://typebot.example.com' } }
        end

        expect(flash[:alert]).to be_blank
        expect(Doorkeeper::Application.find_by!(uid: 'typebot').redirect_uri).to eq('https://typebot.example.com/api/auth/callback/custom-oauth')
      end

      it 'tells the Super Admin when the Typebot client secret is not configured' do
        sign_in(super_admin, scope: :super_admin)

        with_modified_env(TYPEBOT_OIDC_CLIENT_SECRET: nil) do
          post '/super_admin/app_config?config=typebot', params: { app_config: { TYPEBOT_BUILDER_URL: 'https://typebot.example.com' } }
        end

        expect(flash[:alert]).to include('TYPEBOT_OIDC_CLIENT_SECRET')
        expect(Doorkeeper::Application.find_by(uid: 'typebot')).to be_nil
      end

      it 'rejects invalid Shopify Partner configuration before persisting any submitted value' do
        create(:installation_config, name: 'SHOPIFY_PARTNER_ORGANIZATION_ID', value: '123', locked: false)
        sign_in(super_admin, scope: :super_admin)

        post '/super_admin/app_config?config=shopify',
             params: {
               app_config: {
                 SHOPIFY_PARTNER_ORGANIZATION_ID: 'not-numeric',
                 SHOPIFY_PARTNER_APP_ID: 'gid://shopify/App/456',
                 SHOPIFY_PARTNER_ACCESS_TOKEN: 'partner-token',
                 SHOPIFY_PARTNER_API_VERSION: '2026-07'
               }
             }

        expect(response).to redirect_to(super_admin_app_config_path(config: 'shopify'))
        expect(flash[:alert]).to eq('SHOPIFY_PARTNER_ORGANIZATION_ID must be numeric')
        expect(GlobalConfig.get('SHOPIFY_PARTNER_ORGANIZATION_ID')['SHOPIFY_PARTNER_ORGANIZATION_ID']).to eq('123')
        expect(GlobalConfig.get('SHOPIFY_PARTNER_APP_ID')['SHOPIFY_PARTNER_APP_ID']).to be_nil
      end

      it 'validates a partial Shopify Partner update against the saved configuration' do
        {
          'SHOPIFY_PARTNER_ORGANIZATION_ID' => '123',
          'SHOPIFY_PARTNER_APP_ID' => 'gid://shopify/App/456',
          'SHOPIFY_PARTNER_ACCESS_TOKEN' => 'partner-token',
          'SHOPIFY_PARTNER_API_VERSION' => '2026-07'
        }.each do |name, value|
          create(:installation_config, name: name, value: value, locked: false)
        end
        sign_in(super_admin, scope: :super_admin)

        post '/super_admin/app_config?config=shopify',
             params: { app_config: { SHOPIFY_PARTNER_API_VERSION: '2026-10' } }

        expect(response).to redirect_to(super_admin_app_config_path(config: 'shopify'))
        expect(flash[:alert]).to be_blank
        expect(GlobalConfig.get('SHOPIFY_PARTNER_API_VERSION')['SHOPIFY_PARTNER_API_VERSION']).to eq('2026-10')
      end
    end
  end
end
