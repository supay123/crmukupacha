require 'rails_helper'

RSpec.describe 'Typebot OpenID Connect provider', type: :request do
  let(:super_admin) { create(:super_admin) }
  let(:client_secret) { 'a-shared-client-secret' }
  let(:issuer) { 'https://chatwoot.example.com' }
  let(:redirect_uri) { 'https://typebot.example.com/api/auth/callback/custom-oauth' }
  let(:signing_key) { OpenSSL::PKey::RSA.generate(2048) }
  let(:code_verifier) { SecureRandom.alphanumeric(64) }
  let(:code_challenge) { Base64.urlsafe_encode64(Digest::SHA256.digest(code_verifier), padding: false) }
  let(:authorize_params) do
    { client_id: 'typebot', redirect_uri: redirect_uri, response_type: 'code', scope: 'openid profile email', state: 'xyz',
      nonce: 'n-0S6_WzA2Mj', code_challenge: code_challenge, code_challenge_method: 'S256' }
  end

  around do |example|
    with_modified_env(TYPEBOT_OIDC_CLIENT_SECRET: client_secret, TYPEBOT_OIDC_ISSUER: issuer,
                      TYPEBOT_OIDC_SIGNING_KEY: Base64.strict_encode64(signing_key.to_pem),
                      TYPEBOT_ADMIN_EMAIL: 'typebot-admin@chatwoot.local') { example.run }
  end

  before do
    create(:installation_config, name: 'TYPEBOT_BUILDER_URL', value: 'https://typebot.example.com', locked: false)
    GlobalConfig.clear_cache
    Typebot::OidcClient.sync!
  end

  def authorization_code
    get '/oauth/authorize', params: authorize_params
    Rack::Utils.parse_query(URI.parse(response.location).query)['code']
  end

  def exchange(code, secret: client_secret)
    post '/oauth/token', params: { grant_type: 'authorization_code', code: code, redirect_uri: redirect_uri,
                                   client_id: 'typebot', client_secret: secret, code_verifier: code_verifier }
  end

  describe 'GET /.well-known/openid-configuration' do
    it 'describes the provider with the configured issuer' do
      get '/.well-known/openid-configuration'

      body = response.parsed_body
      expect(response).to have_http_status(:ok)
      expect(body['issuer']).to eq(issuer)
      expect(body['authorization_endpoint']).to end_with('/oauth/authorize')
      expect(body['token_endpoint']).to end_with('/oauth/token')
      expect(body['jwks_uri']).to be_present
    end
  end

  describe 'GET /oauth/authorize' do
    it 'sends a visitor who is not a Super Admin to the Super Admin sign-in' do
      get '/oauth/authorize', params: authorize_params

      expect(response).to redirect_to(new_super_admin_session_url)
    end

    it 'sends a signed-in agent to the Super Admin sign-in, because only Super Admins may authorize Typebot' do
      sign_in(create(:user), scope: :user)

      get '/oauth/authorize', params: authorize_params

      expect(response).to redirect_to(new_super_admin_session_url)
    end

    it 'returns a code to Typebot for a signed-in Super Admin without asking for consent' do
      sign_in(super_admin, scope: :super_admin)

      get '/oauth/authorize', params: authorize_params

      expect(response.location).to start_with("#{redirect_uri}?")
      query = Rack::Utils.parse_query(URI.parse(response.location).query)
      expect(query['code']).to be_present
      expect(query['state']).to eq('xyz')
    end

    it 'does not redirect to a callback that was not registered' do
      sign_in(super_admin, scope: :super_admin)

      get '/oauth/authorize', params: authorize_params.merge(redirect_uri: 'https://attacker.example.com/callback')

      expect(response.location.to_s).not_to include('attacker.example.com')
    end
  end

  describe 'POST /oauth/token' do
    def verified_claims(id_token)
      get '/oauth/discovery/keys'
      JWT.decode(id_token, nil, true, algorithms: ['RS256'], jwks: response.parsed_body.deep_symbolize_keys, aud: 'typebot', verify_aud: true).first
    end

    before { sign_in(super_admin, scope: :super_admin) }

    it 'issues an ID token signed by Chatwoot with the shared Typebot identity' do
      exchange(authorization_code)

      expect(response).to have_http_status(:ok)
      claims = verified_claims(response.parsed_body['id_token'])
      expect(claims).to include(
        'iss' => issuer, 'sub' => 'chatwoot-super-admin', 'aud' => 'typebot', 'nonce' => 'n-0S6_WzA2Mj',
        'email' => 'typebot-admin@chatwoot.local', 'name' => 'Chatwoot Super Admin'
      )
      expect(claims['auth_time']).to be_a(Integer)
    end

    it 'gives every Super Admin the same subject, so they share one Typebot workspace' do
      exchange(authorization_code)
      first_subject = verified_claims(response.parsed_body['id_token'])['sub']

      sign_in(create(:super_admin), scope: :super_admin)
      exchange(authorization_code)

      expect(verified_claims(response.parsed_body['id_token'])['sub']).to eq(first_subject)
    end

    it 'rejects a wrong client secret' do
      exchange(authorization_code, secret: 'wrong-secret')

      expect(response).to have_http_status(:unauthorized)
      expect(response.parsed_body['error']).to eq('invalid_client')
    end

    it 'rejects a code exchanged with a different PKCE verifier' do
      code = authorization_code
      post '/oauth/token', params: { grant_type: 'authorization_code', code: code, redirect_uri: redirect_uri,
                                     client_id: 'typebot', client_secret: client_secret, code_verifier: SecureRandom.alphanumeric(64) }

      expect(response).to have_http_status(:bad_request)
      expect(response.parsed_body['error']).to eq('invalid_grant')
    end
  end
end
