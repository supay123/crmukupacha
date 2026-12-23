# Every Super Admin signs in to Typebot as this one user, so they all see the same bots.
module Typebot::SharedIdentity
  ID = 'chatwoot-super-admin'.freeze
  NAME = 'Chatwoot Super Admin'.freeze
  DEFAULT_EMAIL = 'typebot-admin@chatwoot.local'.freeze

  # Must match ADMIN_EMAIL in the Typebot containers: it is the only email allowed to sign up there.
  def self.email
    ENV.fetch('TYPEBOT_ADMIN_EMAIL', DEFAULT_EMAIL)
  end
end
