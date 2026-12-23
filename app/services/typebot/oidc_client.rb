# Registers Typebot as the OpenID Connect client of this Chatwoot. The id and secret are fixed by the
# deployment (the same values are given to the Typebot builder), the callback follows the builder URL.
class Typebot::OidcClient
  CLIENT_ID = 'typebot'.freeze
  SCOPES = 'openid profile email'.freeze
  CALLBACK_PATH = '/api/auth/callback/custom-oauth'.freeze

  def self.sync!
    new.sync!
  end

  def sync!
    application = Doorkeeper::Application.find_or_initialize_by(uid: CLIENT_ID)
    application.update!(name: 'Typebot', secret: stored_secret, redirect_uri: callback_url, scopes: SCOPES, confidential: true)
    application
  end

  private

  # Doorkeeper only hashes the secrets it generates itself, so the shared secret is hashed here.
  def stored_secret
    Doorkeeper.config.application_secret_strategy.transform_secret(ENV.fetch('TYPEBOT_OIDC_CLIENT_SECRET'))
  end

  def callback_url
    "#{GlobalConfig.get_value('TYPEBOT_BUILDER_URL').to_s.chomp('/')}#{CALLBACK_PATH}"
  end
end
