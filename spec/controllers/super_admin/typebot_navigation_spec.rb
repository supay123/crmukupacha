require 'rails_helper'

RSpec.describe 'Super Admin Typebot navigation', type: :request do
  let(:super_admin) { create(:super_admin) }
  let(:builder_url) { 'https://typebot.example.com' }

  before { sign_in(super_admin, scope: :super_admin) }

  def typebot_link
    Nokogiri::HTML(response.body).css("a[href='#{builder_url}']").first
  end

  context 'when Typebot is enabled and has a builder URL' do
    before do
      create(:installation_config, name: 'ENABLE_TYPEBOT_INTEGRATION', value: true, locked: false)
      create(:installation_config, name: 'TYPEBOT_BUILDER_URL', value: builder_url, locked: false)
      GlobalConfig.clear_cache
    end

    it 'links the builder from the navigation in a new tab' do
      get '/super_admin'

      expect(typebot_link).to be_present
      expect(typebot_link['target']).to eq('_blank')
      expect(typebot_link['rel']).to eq('noopener')
    end
  end

  context 'when Typebot is disabled' do
    before do
      create(:installation_config, name: 'ENABLE_TYPEBOT_INTEGRATION', value: false, locked: false)
      create(:installation_config, name: 'TYPEBOT_BUILDER_URL', value: builder_url, locked: false)
      GlobalConfig.clear_cache
    end

    it 'does not link the builder' do
      get '/super_admin'

      expect(typebot_link).to be_nil
    end
  end
end
