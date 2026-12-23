require 'rails_helper'

RSpec.describe Typebot::OidcClient do
  let(:client_secret) { 'a-shared-client-secret' }

  before do
    create(:installation_config, name: 'TYPEBOT_BUILDER_URL', value: 'https://typebot.example.com/', locked: false)
    GlobalConfig.clear_cache
  end

  describe '.sync!' do
    it 'registers Typebot with the callback that follows the builder URL' do
      with_modified_env(TYPEBOT_OIDC_CLIENT_SECRET: client_secret) { described_class.sync! }

      application = Doorkeeper::Application.find_by!(uid: 'typebot')
      expect(application.redirect_uri).to eq('https://typebot.example.com/api/auth/callback/custom-oauth')
      expect(application.scopes.to_s).to eq('openid profile email')
      expect(application).to be_confidential
      expect(Doorkeeper::Application.by_uid_and_secret('typebot', client_secret)).to eq(application)
    end

    it 'updates the same client when the builder URL or the secret changes' do
      with_modified_env(TYPEBOT_OIDC_CLIENT_SECRET: client_secret) { described_class.sync! }
      InstallationConfig.find_by!(name: 'TYPEBOT_BUILDER_URL').update!(value: 'https://bots.example.com')
      GlobalConfig.clear_cache
      with_modified_env(TYPEBOT_OIDC_CLIENT_SECRET: 'rotated-secret') { described_class.sync! }

      expect(Doorkeeper::Application.where(uid: 'typebot').count).to eq(1)
      application = Doorkeeper::Application.find_by!(uid: 'typebot')
      expect(application.redirect_uri).to eq('https://bots.example.com/api/auth/callback/custom-oauth')
      expect(Doorkeeper::Application.by_uid_and_secret('typebot', 'rotated-secret')).to eq(application)
      expect(Doorkeeper::Application.by_uid_and_secret('typebot', client_secret)).to be_nil
    end

    it 'fails visibly when the client secret is not configured' do
      with_modified_env(TYPEBOT_OIDC_CLIENT_SECRET: nil) do
        expect { described_class.sync! }.to raise_error(KeyError, /TYPEBOT_OIDC_CLIENT_SECRET/)
      end
    end
  end
end
